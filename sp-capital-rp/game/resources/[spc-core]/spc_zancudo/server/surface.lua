-- Superfície de Fort Zancudo: visita paga, invasão, agressão a soldado, sobrevoo e condução à delegacia.
-- Spec §3, §5, §6. A detecção roda no servidor a partir das posições (o cliente só ajuda avisando "fui visto").
local Z, Cfg, S = SPCZ.Core, SPCZ.Config, SPCZ.S
local state = SPCZ.State
local core = exports.spc_core
local N = SPCZ.Npcs

local Surface = {}
SPCZ.Surface = Surface

local function nowSec() return os.time() end
local function inside(src) return Z.inRestricted(S.posOf(src), Cfg.Restricted) end

---------------------------------------------------------------------------
-- Visita (R$ 1.000, 1 h ou até sair da base)
---------------------------------------------------------------------------
function Surface.visitValid(src) return Z.visitValid(state.visits[src] and { status = 'active', expiresAt = state.visits[src].expiresAt }, nowSec()) end

function Surface.buyVisit(src)
    local c = S.character(src)
    if not c then return { ok = false, error = 'not_loaded' } end
    if not Z.near(S.posOf(src), Cfg.Visit.Desk, 4.0) then return { ok = false, error = 'too_far' } end
    if S.exempt(src) then return { ok = false, error = 'exempt' } end
    if Surface.visitValid(src) then return { ok = false, error = 'already' } end
    local expires = nowSec() + Cfg.Visit.DurationSec
    local id = S.db(MySQL.insert.await, 'INSERT INTO zancudo_visits (character_id, expires_at) VALUES (?, FROM_UNIXTIME(?))', { c.id, expires })
    local ok, res = core:Charge(src, Cfg.Visit.PriceReais * 100, 'SINK_FEE', 'zancudo.visit', { type = 'zancudo_visit', id = id })
    if not ok then
        S.db(MySQL.update.await, "UPDATE zancudo_visits SET status = 'revoked', ended_at = NOW() WHERE id = ?", { id })
        return { ok = false, error = res }
    end
    S.db(MySQL.update.await, 'UPDATE zancudo_visits SET tx_id = ? WHERE id = ?', { res.txId, id })
    state.visits[src] = { id = id, expiresAt = expires, entered = false }
    state.warns[src] = nil
    S.log('visit', { src = src, visit = id, tx = res.txId })
    TriggerClientEvent('spc_zancudo:client:visit', src, { expiresIn = Cfg.Visit.DurationSec })
    return { ok = true, expiresIn = Cfg.Visit.DurationSec }
end

function Surface.endVisit(src, status, msg)
    local v = state.visits[src]
    if not v then return end
    state.visits[src] = nil
    S.db(MySQL.update.await, 'UPDATE zancudo_visits SET status = ?, ended_at = NOW() WHERE id = ?', { status, v.id })
    TriggerClientEvent('spc_zancudo:client:visit', src, false)
    if msg then S.notify(src, msg, 'inform') end
    S.log('visit_end', { src = src, visit = v.id, status = status })
end

function Surface.loadVisit(src, characterId)
    local row = S.db(MySQL.single.await,
        "SELECT id, UNIX_TIMESTAMP(expires_at) AS exp FROM zancudo_visits WHERE character_id = ? AND status = 'active' ORDER BY id DESC LIMIT 1", { characterId })
    if not row then return end
    if tonumber(row.exp) <= nowSec() then
        S.db(MySQL.update.await, "UPDATE zancudo_visits SET status = 'expired', ended_at = NOW() WHERE id = ?", { row.id })
        return
    end
    state.visits[src] = { id = tonumber(row.id), expiresAt = tonumber(row.exp), entered = true }
    TriggerClientEvent('spc_zancudo:client:visit', src, { expiresIn = tonumber(row.exp) - nowSec() })
end

---------------------------------------------------------------------------
-- Perseguição do Exército (não letal) e condução
---------------------------------------------------------------------------
local function squadAround(src, n)
    local p = S.posOf(src)
    local out = {}
    for i = 1, n do
        local a = (i / n) * math.pi * 2
        out[#out + 1] = { x = p.x + math.cos(a) * 45.0, y = p.y + math.sin(a) * 45.0, z = p.z, h = 0.0 }
    end
    return out
end

function Surface.startArmyChase(src, kind)
    if state.chases[src] or state.captures[src] or state.conducts[src] then return false end
    if S.blocked(src) then return false end
    local ch = { area = 'surface', kind = kind, startedAt = S.now(), heldMs = 0, entities = {}, close = {} }
    state.chases[src] = ch
    state.warns[src] = nil
    -- pelotão a pé + viatura militar; os guardas de rede próximos também entram
    for i, c in ipairs(squadAround(src, Cfg.Army.Squad)) do
        local ped = S.spawnPed(i % 2 == 0 and 's_m_y_marine_03' or 's_m_y_marine_01', c,
            { id = 'army_' .. src .. '_' .. i, role = 'army', target = src, mode = 'chase', weapon = 'WEAPON_CARBINERIFLE', human = true })
        if ped then ch.entities[#ch.entities + 1] = ped end
    end
    local vc = squadAround(src, 1)[1]
    local veh = S.spawnVehicle(Cfg.Army.Vehicles.ground, vc, { id = 'army_car_' .. src, role = 'army_vehicle', target = src, mode = 'chase' })
    if veh then
        ch.entities[#ch.entities + 1] = veh
        local driver = S.spawnPed('s_m_y_marine_01', vc, { id = 'army_driver_' .. src, role = 'army_driver', target = src, mode = 'chase',
            vehicle = NetworkGetNetworkIdFromEntity(veh), human = true })
        if driver then ch.entities[#ch.entities + 1] = driver end
    end
    -- helicóptero do Exército acompanhando do alto
    local p = S.posOf(src)
    local hc = { x = p.x + 250.0, y = p.y, z = p.z + 80.0, h = 0.0 }
    local heli = S.spawnVehicle(Cfg.Army.Vehicles.air, hc, { id = 'army_heli_' .. src, role = 'army_heli', target = src, mode = 'chase' })
    if heli then
        ch.entities[#ch.entities + 1] = heli
        local pilot = S.spawnPed('s_m_y_pilot_01', hc, { id = 'army_heli_pilot_' .. src, role = 'army_heli_pilot', target = src, mode = 'chase',
            vehicle = NetworkGetNetworkIdFromEntity(heli), human = true })
        if pilot then ch.entities[#ch.entities + 1] = pilot end
    end
    N.engage(function(rec) return rec.def.area == 'surface' end, src, 'chase')
    S.alarm()
    Player(src).state:set('zancudoChased', true, true)
    TriggerClientEvent('spc_zancudo:client:chase', src, { area = 'surface', kind = kind, stars = 3 })
    S.log('army_chase', { src = src, kind = kind }, 'warn')
    return true
end

--- Visitante (ou invasor) atacou um soldado (spec §5.3, A3).
function Surface.soldierAttacked(src, rec)
    src = tonumber(src)
    if not src or not S.character(src) or state.captures[src] or state.conducts[src] then return end
    if state.chases[src] then
        if state.chases[src].area == 'surface' and Surface.visitValid(src) then state.chases[src].kind = 'assault' end
        return
    end
    local kind = 'intrusion'
    if Surface.visitValid(src) then
        kind = 'assault'
        Surface.endVisit(src, 'revoked', 'Você atacou um militar. Sua visita foi cancelada.')
    end
    Surface.startArmyChase(src, kind)
end

--- Soldado de rede morreu: funeral para todos (o mesmo do soldado decorativo).
function Surface.soldierDied(rec)
    local t = S.now()
    local funeral = Z.canAlarm(t, state.lastFuneralAt, Cfg.Funeral.CooldownMs)
    if funeral then state.lastFuneralAt = t end
    TriggerClientEvent('spc_zancudo:client:soldierDied', -1, rec.def.id, funeral, Cfg.Funeral.RespawnMs)
end

local function endChase(src, reason)
    local ch = state.chases[src]
    if not ch then return end
    state.chases[src] = nil
    S.delete(ch.entities)
    N.disengage(src)
    Player(src).state:set('zancudoChased', false, true)
    TriggerClientEvent('spc_zancudo:client:chaseEnd', src, reason)
    S.log('chase_end', { src = src, area = ch.area, reason = reason })
end
Surface.endChase = endChase

--- Captura pelo Exército: algema, condução (viatura ou helicóptero, alternando) e delegacia (spec §5.3).
function Surface.captureByArmy(src, kind)
    local blockedBy = S.blocked(src)
    if blockedBy then endChase(src, 'blocked_' .. blockedBy); return false end
    endChase(src, 'captured')
    local c = S.character(src)
    if not c then return false end
    core:SetState(src, 'handcuffed', true)
    S.setPending(c.id, kind)
    state.conductCount = state.conductCount + 1
    local air = state.conductCount % 2 == 0
    local p = S.posOf(src)
    local vc = { x = p.x + 6.0, y = p.y + 6.0, z = p.z + (air and 2.0 or 0.0), h = 0.0 }
    local model = air and Cfg.Army.Vehicles.air or Cfg.Army.Vehicles.ground
    local station = (S.started('spc_police') and exports.spc_police:GetStation()) or { x = 441.0, y = -982.0, z = 30.69 }
    station = { x = station.x, y = station.y, z = station.z }
    local veh = S.spawnVehicle(model, vc, { id = 'conduct_' .. src, role = 'conduct', target = src, air = air })
    local driver = veh and S.spawnPed('s_m_y_marine_01', vc, { id = 'conduct_driver_' .. src, role = 'conduct_driver', target = src, human = true,
        vehicle = NetworkGetNetworkIdFromEntity(veh), air = air, station = station }) or nil
    state.conducts[src] = { kind = kind, startedAt = S.now(), vehicle = veh, entities = { veh, driver }, station = station, characterId = c.id }
    TriggerClientEvent('spc_zancudo:client:conduct', src, {
        vehicle = veh and NetworkGetNetworkIdFromEntity(veh), driver = driver and NetworkGetNetworkIdFromEntity(driver),
        air = air, station = station,
    })
    S.notify(src, 'Você foi imobilizado e algemado pelo Exército. Vai para a delegacia.', 'error')
    S.log('army_capture', { src = src, kind = kind, air = air }, 'warn')
    return true
end

--- Chegou (ou o tempo acabou): entrega à polícia. Sem policial, o spc_police aplica os 15 meses sozinho (E3).
function Surface.deliver(src)
    local cd = state.conducts[src]
    if not cd then return end
    state.conducts[src] = nil
    S.delete(cd.entities)
    local charges = Z.charges(cd.kind, Cfg.Army)
    local result = false
    if S.started('spc_police') then
        local ok, r = pcall(function() return exports.spc_police:Deliver(src, { articles = charges.articles, reason = charges.reason }) end)
        result = ok and r or false
    end
    S.setPending(cd.characterId, nil)
    if not result then
        -- nunca fica no limbo: solto fora da base, sem algema
        core:SetState(src, 'handcuffed', false)
        S.teleport(src, Cfg.ReleasePoint)
        S.notify(src, 'O Exército te largou na estrada. Não volte.', 'inform')
    end
    TriggerClientEvent('spc_zancudo:client:conductEnd', src, result)
    S.log('delivered', { src = src, kind = cd.kind, result = result }, 'warn')
    return result
end

---------------------------------------------------------------------------
-- Sobrevoo (spec §6): aviso, 20 s, caças com mísseis
---------------------------------------------------------------------------
local function aircraftOf(src)
    local ped = GetPlayerPed(src)
    local veh = GetVehiclePedIsIn(ped, false)
    if not veh or veh == 0 then return nil end
    local t = GetVehicleType(veh)
    if t ~= 'heli' and t ~= 'plane' then return nil end
    if GetPedInVehicleSeat(veh, -1) ~= ped then return nil end -- quem responde é o piloto
    if GetEntityCoords(veh).z < Cfg.Overflight.MinZ then return nil end -- pousada: vale a regra do chão
    return veh
end

local function occupants(veh)
    local out = {}
    for _, src in ipairs(S.players()) do
        if GetVehiclePedIsIn(GetPlayerPed(src), false) == veh then out[#out + 1] = src end
    end
    return out
end

function Surface.overflightStep(src, t)
    local veh = aircraftOf(src)
    local of = state.overflights[src]
    local isIn = veh ~= nil and not S.exempt(src) and Z.inRestricted(S.posOf(src), Cfg.Restricted)
    local st, ev = Z.warnStep(of and of.st, isIn, t, Cfg.Overflight.WarnMs)
    if ev == 'warn' then
        state.overflights[src] = { st = st, vehicle = veh, jets = {} }
        for _, o in ipairs(occupants(veh)) do TriggerClientEvent('spc_zancudo:client:airspace', o, 'warn', Cfg.Overflight.WarnMs) end
        S.log('overflight_warn', { src = src })
    elseif ev == 'engage' then
        of.st = st
        local p = S.posOf(src)
        for i = 1, Cfg.Overflight.Jets do
            local a = i * math.pi
            local c = { x = p.x + math.cos(a) * Cfg.Overflight.JetSpawnDistance, y = p.y + math.sin(a) * Cfg.Overflight.JetSpawnDistance, z = p.z + 150.0, h = 0.0 }
            local jet = S.spawnVehicle('lazer', c, { id = 'jet_' .. src .. '_' .. i, role = 'interceptor', target = src,
                targetVehicle = NetworkGetNetworkIdFromEntity(veh), lethal = true })
            local pilot = jet and S.spawnPed('s_m_y_pilot_01', c, { id = 'jetpilot_' .. src .. '_' .. i, role = 'interceptor_pilot', target = src,
                jet = NetworkGetNetworkIdFromEntity(jet), human = true })
            of.jets[#of.jets + 1] = jet
            of.jets[#of.jets + 1] = pilot
        end
        for _, o in ipairs(occupants(veh)) do TriggerClientEvent('spc_zancudo:client:airspace', o, 'engage') end
        S.alarm()
        S.log('overflight_engage', { src = src }, 'warn')
    elseif ev == 'clear' and of then
        TriggerClientEvent('spc_zancudo:client:airspace', src, 'clear')
        local jets = of.jets
        state.overflights[src] = nil
        SetTimeout(Cfg.Overflight.GraceMs, function() S.delete(jets) end)
        S.log('overflight_clear', { src = src })
    end
end

---------------------------------------------------------------------------
-- Detecção de invasores e laço da superfície (1 s)
---------------------------------------------------------------------------
--- Algum segurança de rede perto (servidor confere a distância; LOS é do cliente).
function Surface.guardNear(src, maxDist)
    local p = S.posOf(src)
    for _, rec in pairs(N.recs) do
        if rec.def.area == 'surface' and rec.alive and rec.entity and DoesEntityExist(rec.entity)
            and Z.distance(GetEntityCoords(rec.entity), p) <= maxDist then return rec end
    end
end

--- O cliente avisa que um segurança o viu (linha de visão). O servidor confere tudo.
function Surface.seen(src, npcId)
    local rec = N.recs[npcId]
    if not rec or rec.def.area ~= 'surface' or not rec.alive or not rec.entity then return { ok = false, error = 'invalid_npc' } end
    if Z.distance(GetEntityCoords(rec.entity), S.posOf(src)) > Cfg.Intruder.SeeDistance then return { ok = false, error = 'too_far' } end
    if not inside(src) or S.exempt(src) or Surface.visitValid(src) or state.underground[src] then return { ok = true, ignored = true } end
    if not state.warns[src] then Surface.intruderStep(src, true, S.now()) end
    return { ok = true }
end

function Surface.intruderStep(src, seen, t)
    local isIn = inside(src) and not S.exempt(src) and not Surface.visitValid(src)
    local cur = state.warns[src]
    if isIn and not cur and not seen then return end -- ainda não foi visto
    local st, ev = Z.warnStep(cur, isIn, t, Cfg.Intruder.WarnMs)
    state.warns[src] = st
    if ev == 'warn' then
        TriggerClientEvent('spc_zancudo:client:restricted', src, 'warn', Cfg.Intruder.WarnMs)
        S.log('intruder_warn', { src = src })
    elseif ev == 'engage' then
        state.warns[src] = nil
        Surface.startArmyChase(src, 'intrusion')
    elseif ev == 'clear' then
        TriggerClientEvent('spc_zancudo:client:restricted', src, 'clear')
    end
end

function Surface.tick(deltaMs)
    local t = S.now()
    for _, src in ipairs(S.players()) do
        -- desempenho (spec §17): longe da base e sem nada pendente, não há o que conferir
        local pending = state.visits[src] or state.warns[src] or state.overflights[src] or state.near[src]
        local far = not pending and Z.distance(S.posOf(src), Cfg.Base) > Cfg.FarSkipDistance
        if not far and S.character(src) and not state.captures[src] and not state.conducts[src] and not state.underground[src] then
            local v = state.visits[src]
            if v then
                if nowSec() >= v.expiresAt then Surface.endVisit(src, 'expired', 'Sua visita ao Fort Zancudo acabou.')
                elseif inside(src) then v.entered = true
                elseif v.entered then Surface.endVisit(src, 'left', 'Você saiu da base: a visita terminou.') end
            end
            Surface.overflightStep(src, t)
            if not state.chases[src] and not aircraftOf(src) then
                -- colado num segurança por 2 s conta como visto, mesmo que o cliente não avise
                local g = inside(src) and Surface.guardNear(src, 8.0)
                local nr = state.near[src]
                local seen = false
                if g then
                    if not nr or nr.npcId ~= g.def.id then state.near[src] = { npcId = g.def.id, since = t }
                    elseif t - nr.since >= 2000 then seen = true end
                else
                    state.near[src] = nil
                end
                Surface.intruderStep(src, seen, t)
            end
        end
    end
    -- perseguições do Exército: captura por proximidade sustentada, fuga e tempo
    for src, ch in pairs(state.chases) do
        if ch.area == 'surface' then
            local p = S.posOf(src)
            local closest = math.huge
            for _, e in ipairs(ch.entities) do
                if DoesEntityExist(e) and GetEntityType(e) == 1 then closest = math.min(closest, Z.distance(GetEntityCoords(e), p)) end
            end
            for _, rec in pairs(N.recs) do
                if rec.target == src and rec.entity and DoesEntityExist(rec.entity) then closest = math.min(closest, Z.distance(GetEntityCoords(rec.entity), p)) end
            end
            if closest <= Cfg.Army.CaptureDistance then ch.closeMs = (ch.closeMs or 0) + deltaMs else ch.closeMs = 0 end
            local escaped
            ch.heldMs, escaped = Z.escapeProgress(p, Cfg.Base, Cfg.Chase, ch.heldMs, deltaMs)
            if ch.closeMs >= Cfg.Army.RestrainMs or S.lowHealth(src) then
                Surface.captureByArmy(src, ch.kind)
            elseif escaped then
                endChase(src, 'escaped'); S.notify(src, 'Você despistou o Exército... por enquanto.', 'success')
            elseif Z.chaseExpired(ch.startedAt, t, Cfg.Chase) then
                endChase(src, 'timeout'); S.notify(src, 'O Exército perdeu o seu rastro.', 'inform')
            end
        end
    end
    -- condução: chegou à delegacia ou passou do tempo
    for src, cd in pairs(state.conducts) do
        local arrived = Z.near(S.posOf(src), cd.station, 40.0)
        if arrived or t - cd.startedAt >= Cfg.Army.ConductTimeoutMs then Surface.deliver(src) end
    end
end

--- Rendição: mãos para cima perto de um soldado da perseguição (o servidor confere a distância).
function Surface.surrender(src)
    local ch = state.chases[src]
    if not ch then return { ok = false, error = 'not_chased' } end
    local p, near = S.posOf(src), false
    for _, e in ipairs(ch.entities or {}) do
        if DoesEntityExist(e) and Z.distance(GetEntityCoords(e), p) <= 15.0 then near = true end
    end
    for _, rec in pairs(N.recs) do
        if rec.target == src and rec.entity and DoesEntityExist(rec.entity) and Z.distance(GetEntityCoords(rec.entity), p) <= 15.0 then near = true end
    end
    if not near then return { ok = false, error = 'too_far' } end
    if ch.area == 'surface' then Surface.captureByArmy(src, ch.kind) else SPCZ.Under.capture(src, 'army') end
    return { ok = true }
end
