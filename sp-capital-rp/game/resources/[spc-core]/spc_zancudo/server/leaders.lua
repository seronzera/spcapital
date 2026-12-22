-- Os 3 líderes: não renascem. Depois da perseguição, funeral do(s) líder(es) morto(s) e cerimônia de nomeação
-- do(s) novo(s) (A4). Novo líder só tem arma se uma das 3 voltou ao trono (E1); nunca existe uma 4ª (D2).
local Z, Cfg, S = SPCZ.Core, SPCZ.Config, SPCZ.S
local state = SPCZ.State

local L = { slots = {}, ceremony = nil }
SPCZ.Leaders = L

local function xeno(fn, ...)
    if not S.started('spc_xeno') then return nil end
    local args = { ... }
    local ok, r = pcall(function() return exports.spc_xeno[fn](exports.spc_xeno, table.unpack(args)) end)
    return ok and r or nil
end

function L.load()
    for slot = 1, 3 do
        S.db(MySQL.update.await, 'INSERT IGNORE INTO zancudo_leaders (slot) VALUES (?)', { slot })
    end
    for _, r in ipairs(S.db(MySQL.query.await, 'SELECT slot, status, weapon_serial, generation FROM zancudo_leaders') or {}) do
        L.slots[tonumber(r.slot)] = { status = r.status, weapon = r.weapon_serial, generation = tonumber(r.generation) }
    end
    local weapons = xeno('EnsureLeaderWeapons') or {}
    for slot, serial in pairs(weapons) do
        local l = L.slots[tonumber(slot)]
        if l and l.status == 'alive' and l.weapon ~= serial then
            l.weapon = serial
            S.db(MySQL.update.await, 'UPDATE zancudo_leaders SET weapon_serial = ? WHERE slot = ?', { serial, slot })
        end
    end
    -- reinício no meio de uma cerimônia: recomeça do funeral
    for _, l in pairs(L.slots) do if l.status == 'mourning' or l.status == 'appointing' then l.status = 'dead' end end
end

function L.armed(slot)
    local l = L.slots[slot]
    return l ~= nil and l.status == 'alive' and l.weapon ~= nil
end

function L.ceremonyActive() return L.ceremony ~= nil end

function L.onDeath(slot)
    local l = L.slots[slot]
    if not l or l.status ~= 'alive' then return end
    l.status = 'dead'
    S.db(MySQL.update.await, "UPDATE zancudo_leaders SET status = 'dead', died_at = NOW() WHERE slot = ?", { slot })
    S.log('leader_died', { slot = slot }, 'warn')
end

function L.weaponLost(slot, serial)
    local l = L.slots[slot]
    if not l then return end
    l.weapon = nil
    S.db(MySQL.update.await, 'UPDATE zancudo_leaders SET weapon_serial = NULL WHERE slot = ?', { slot })
    S.log('leader_weapon_dropped', { slot = slot, serial = serial }, 'warn')
end

local function setStatus(slots, status)
    for _, slot in ipairs(slots) do
        L.slots[slot].status = status
        S.db(MySQL.update.await, 'UPDATE zancudo_leaders SET status = ? WHERE slot = ?', { status, slot })
    end
end

local function broadcast(event, data)
    for src in pairs(state.underground) do TriggerClientEvent(event, src, data) end
end

--- Arma que voltou ao trono (E1) vai para um líder vivo desarmado.
local function assignReturned()
    local returned = xeno('ReturnedLeaderSerials') or {}
    for slot = 1, 3 do
        local l = L.slots[slot]
        if #returned == 0 then break end
        if l and l.status == 'alive' and not l.weapon then
            local serial = table.remove(returned, 1)
            if xeno('AssignLeader', serial, slot) then
                l.weapon = serial
                S.db(MySQL.update.await, 'UPDATE zancudo_leaders SET weapon_serial = ? WHERE slot = ?', { serial, slot })
                local rec = SPCZ.Npcs.recs['leader_' .. slot]
                if rec then SPCZ.Npcs.publish(rec) end
                S.log('leader_rearmed', { slot = slot, serial = serial }, 'warn')
            end
        end
    end
end

function L.tick()
    local t = S.now()
    local c = L.ceremony
    if not c then
        if S.countChases('under') == 0 then
            local dead = Z.deadLeaderSlots(L.slots)
            if #dead > 0 then
                L.ceremony = { phase = 'funeral', slots = dead, untilT = t + Cfg.Ceremony.FuneralMs }
                setStatus(dead, 'mourning')
                SPCZ.Npcs.sync()
                broadcast('spc_zancudo:client:ceremony', { phase = 'funeral', slots = dead, ms = Cfg.Ceremony.FuneralMs })
                S.log('leader_funeral', { slots = dead }, 'warn')
            end
        end
    elseif t >= c.untilT then
        if c.phase == 'funeral' then
            c.phase, c.untilT = 'appoint', t + Cfg.Ceremony.AppointMs
            setStatus(c.slots, 'appointing')
            for _, slot in ipairs(c.slots) do SPCZ.Npcs.revive('leader_' .. slot) end
            SPCZ.Npcs.sync()
            broadcast('spc_zancudo:client:ceremony', { phase = 'appoint', slots = c.slots, ms = Cfg.Ceremony.AppointMs })
        else
            for _, slot in ipairs(c.slots) do
                local l = L.slots[slot]
                l.status, l.generation, l.weapon = 'alive', (l.generation or 1) + 1, nil
                S.db(MySQL.update.await, "UPDATE zancudo_leaders SET status = 'alive', generation = ?, weapon_serial = NULL, died_at = NULL, appointed_at = NOW() WHERE slot = ?",
                    { l.generation, slot })
            end
            L.ceremony = nil
            broadcast('spc_zancudo:client:ceremony', { phase = 'done', slots = c.slots })
            S.log('leader_appointed', { slots = c.slots }, 'warn')
        end
    end
    assignReturned()
end

--- Cerimônia em andamento (para quem desce no meio dela).
function L.current()
    local c = L.ceremony
    if not c then return nil end
    return { phase = c.phase, slots = c.slots, ms = math.max(0, c.untilT - S.now()) }
end
