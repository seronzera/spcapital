-- Subsolo do Projeto ET: escotilha, avistamento (rádio), perseguição 5 estrelas, sala do trono, laboratório,
-- minimapa e captura. Spec §7, §8, §10, §12.
local Z, Cfg, S = SPCZ.Core, SPCZ.Config, SPCZ.S
local state = SPCZ.State
local N = SPCZ.Npcs
local UNARMED = GetHashKey('WEAPON_UNARMED')

local Under = {}
SPCZ.Under = Under

local function setUnder(src, v)
    state.underground[src] = v or nil
    Player(src).state:set('zancudoUnder', v == true, true)
    S.savePosition(src, v and Cfg.Underground.Exit or nil) -- subsolo: grava a saída ao lado da escotilha; fora: limpa
    if v then N.sync() end
    TriggerClientEvent('spc_zancudo:client:minimap', src, v and N.underNetIds() or false)
end
Under.setUnder = setUnder

function Under.enterHatch(src)
    if not S.character(src) then return { ok = false, error = 'not_loaded' } end
    if state.captures[src] or state.conducts[src] then return { ok = false, error = 'busy' } end
    if S.blocked(src) then return { ok = false, error = 'blocked' } end
    if not Z.near(S.posOf(src), Cfg.Hatch, Cfg.HatchRadius + 1.0) then return { ok = false, error = 'too_far' } end
    -- visitante que desce vira invasor do subsolo (B2): só é perseguido se for visto
    S.teleport(src, Cfg.Underground.Arrival)
    setUnder(src, true)
    S.log('enter', { src = src, visitor = SPCZ.Surface.visitValid(src) })
    return { ok = true }
end

function Under.exitLadder(src)
    if not state.underground[src] then return { ok = false, error = 'not_underground' } end
    if not Z.near(S.posOf(src), Cfg.Underground.Ladder, 3.0) then return { ok = false, error = 'too_far' } end
    setUnder(src, false)
    S.teleport(src, Cfg.Underground.Exit)
    S.leaveInterior(src, Cfg.Underground.Exit)
    return { ok = true }
end

---------------------------------------------------------------------------
-- Perseguição do subsolo
---------------------------------------------------------------------------
local function isUnderAlien(rec) return rec.def.area == 'under' and N.isAlien(rec) end

function Under.startChase(src, reason)
    if state.chases[src] or state.captures[src] or state.conducts[src] then return false end
    state.spotting[src] = nil
    local ch = { area = 'under', kind = 'underground', startedAt = S.now(), heldMs = 0, entities = {}, ufos = {}, ufoMs = 0, closeMs = 0, reason = reason }
    state.chases[src] = ch
    N.engage(function(rec) return isUnderAlien(rec) and rec.def.role ~= 'leader' end, src, 'attack')
    S.alarm()
    Player(src).state:set('zancudoChased', true, true)
    TriggerClientEvent('spc_zancudo:client:chase', src, { area = 'under', kind = 'underground', stars = Cfg.Chase.Stars })
    S.log('spotted', { src = src, reason = reason }, 'warn')
    return true
end

--- Sacou arma na sala do trono: TODOS os alienígenas atacam; os líderes atiram do trono (spec §8).
function Under.throne(src)
    local ch = state.chases[src]
    if ch and ch.throne then return false end
    if not ch then Under.startChase(src, 'throne'); ch = state.chases[src] end
    if not ch then return false end
    ch.throne = true
    N.engage(function(rec) return isUnderAlien(rec) and rec.def.role ~= 'leader' end, src, 'attack')
    N.engage(function(rec) return rec.def.role == 'leader' end, src, 'throne')
    S.log('throne_triggered', { src = src }, 'warn')
    return true
end

function Under.alienAttacked(src, rec)
    src = tonumber(src)
    if not src or not state.underground[src] then return end
    if Z.near(rec.def.coords, SPCZ.ThroneRoom.center, SPCZ.ThroneRoom.radius + 2.0) then Under.throne(src)
    else Under.startChase(src, 'attacked') end
end

--- Cliente avisa: um alienígena me viu (linha de visão). O servidor confere e começa o rádio.
function Under.spotted(src, npcId)
    if not S.character(src) then return { ok = false, error = 'not_loaded' } end
    if not state.underground[src] then return { ok = false, error = 'not_underground' } end
    if state.chases[src] or state.captures[src] then return { ok = false, error = 'busy' } end
    local rec = N.recs[npcId]
    if not rec or not isUnderAlien(rec) or not rec.alive or not rec.entity then return { ok = false, error = 'invalid_npc' } end
    if Z.distance(GetEntityCoords(rec.entity), S.posOf(src)) > Cfg.Spot.Distance + 5.0 then return { ok = false, error = 'too_far' } end
    Under.beginRadio(src, rec)
    return { ok = true, radioMs = Cfg.Spot.RadioMs }
end

function Under.beginRadio(src, rec)
    if state.spotting[src] or state.chases[src] then return end
    state.spotting[src] = { npcId = rec.def.id, at = S.now() }
    N.publish(rec, { radio = src })
    TriggerClientEvent('spc_zancudo:client:spotted', src, rec.def.id, Cfg.Spot.RadioMs)
end

---------------------------------------------------------------------------
-- Captura
---------------------------------------------------------------------------
local function endChase(src, reason)
    local ch = state.chases[src]
    if not ch then return end
    state.chases[src] = nil
    S.delete(ch.entities)
    S.delete(ch.ufos)
    N.disengage(src)
    Player(src).state:set('zancudoChased', false, true)
    TriggerClientEvent('spc_zancudo:client:chaseEnd', src, reason)
    S.log('chase_end', { src = src, area = 'under', reason = reason })
end
Under.endChase = endChase

function Under.capture(src, by)
    if not state.chases[src] then return { ok = false, error = 'not_chased' } end
    if not Z.validCaptor(by) then return { ok = false, error = 'invalid_captor' } end
    local blockedBy = S.blocked(src)
    if blockedBy then endChase(src, 'blocked_' .. blockedBy); return { ok = false, error = blockedBy } end
    endChase(src, 'captured')
    setUnder(src, false)
    return SPCZ.Interrogation.start(src, by)
end

--- Chamado pela spc_xeno quando um tiro de Xeno derrubaria um invasor em perseguição: vira captura.
function Under.onLethalXeno(victim)
    local ch = state.chases[victim]
    if not ch or ch.area ~= 'under' then return false end
    local r = Under.capture(victim, 'alien')
    return r and r.ok == true
end
exports('OnLethalXeno', Under.onLethalXeno)

--- Fase de superfície da perseguição do subsolo: Exército, caças em rasante e várias naves com alienígenas.
local function surfacePhase(src, ch)
    if ch.surfaced then return end
    ch.surfaced = true
    local p = S.posOf(src)
    for i = 1, Cfg.Army.Squad do
        local a = i * (math.pi * 2 / Cfg.Army.Squad)
        local c = { x = p.x + math.cos(a) * 50.0, y = p.y + math.sin(a) * 50.0, z = p.z, h = 0.0 }
        local ped = S.spawnPed('s_m_y_marine_01', c, { id = 'uarmy_' .. src .. '_' .. i, role = 'army', target = src, mode = 'chase', weapon = 'WEAPON_CARBINERIFLE', human = true })
        if ped then ch.entities[#ch.entities + 1] = ped end
    end
    for i = 1, 2 do
        local c = { x = p.x + (i == 1 and 1200.0 or -1200.0), y = p.y, z = p.z + 200.0, h = 0.0 }
        local jet = S.spawnVehicle('lazer', c, { id = 'strafer_' .. src .. '_' .. i, role = 'strafer', target = src, lethal = false })
        local pilot = jet and S.spawnPed('s_m_y_pilot_01', c, { id = 'strafer_pilot_' .. src .. '_' .. i, role = 'strafer_pilot', target = src,
            jet = NetworkGetNetworkIdFromEntity(jet), human = true })
        ch.entities[#ch.entities + 1] = jet
        ch.entities[#ch.entities + 1] = pilot
    end
    for i = 1, Cfg.Ufos do
        local a = i * (math.pi * 2 / Cfg.Ufos)
        local c = { x = p.x + math.cos(a) * 250.0, y = p.y + math.sin(a) * 250.0, z = p.z + SPCZ.Ufo.height, h = 0.0 }
        local ufo = CreateObject(GetHashKey(SPCZ.Ufo.model), c.x, c.y, c.z, true, true, false)
        if ufo and ufo ~= 0 then
            SetEntityOrphanMode(ufo, 2)
            exports.spc_core:SetEntityState(ufo, 'spcz', { id = 'ufo_' .. src .. '_' .. i, role = 'ufo', target = src, crew = 2 })
            ch.ufos[#ch.ufos + 1] = ufo
            for k = 1, 2 do -- tripulação visível dentro da nave
                local crew = S.spawnPed('s_m_m_movalien_01', c, { id = 'ufocrew_' .. src .. '_' .. i .. '_' .. k, role = 'ufo_crew',
                    ufo = NetworkGetNetworkIdFromEntity(ufo), seat = k })
                if crew then ch.entities[#ch.entities + 1] = crew end
            end
        end
    end
    TriggerClientEvent('spc_zancudo:client:chase', src, { area = 'surface', kind = 'underground', stars = Cfg.Chase.Stars })
end

---------------------------------------------------------------------------
-- Laboratório de munição (C6)
---------------------------------------------------------------------------
function Under.labGrab(src)
    if not state.underground[src] then return { ok = false, error = 'not_underground' } end
    if not Z.near(S.posOf(src), SPCZ.Lab.coords, 3.0) then return { ok = false, error = 'too_far' } end
    if state.lab.stock <= 0 then return { ok = false, error = 'empty' } end
    local inv = exports.ox_inventory
    if not inv:CanCarryItem(src, 'ammo-plasma', Cfg.Lab.Ammo) then return { ok = false, error = 'cannot_carry' } end
    if not inv:AddItem(src, 'ammo-plasma', Cfg.Lab.Ammo) then return { ok = false, error = 'cannot_carry' } end
    state.lab.stock = state.lab.stock - 1
    S.log('lab_grab', { src = src, stock = state.lab.stock })
    -- furto: se algum alienígena do laboratório estiver perto e vivo, ele viu (rádio)
    if not state.chases[src] then
        for _, rec in pairs(N.recs) do
            if isUnderAlien(rec) and rec.alive and rec.entity and DoesEntityExist(rec.entity)
                and Z.distance(GetEntityCoords(rec.entity), SPCZ.Lab.coords) <= 12.0 then
                Under.beginRadio(src, rec)
                break
            end
        end
    end
    return { ok = true, amount = Cfg.Lab.Ammo, stock = state.lab.stock }
end

---------------------------------------------------------------------------
-- Laço do subsolo (1 s)
---------------------------------------------------------------------------
function Under.tick(deltaMs)
    local t = S.now()
    -- rádio: se o alienígena ainda vive depois do tempo, alarme e perseguição; morto antes, cancela
    for src, sp in pairs(state.spotting) do
        local rec = N.recs[sp.npcId]
        if not rec or not rec.alive or not state.underground[src] then
            state.spotting[src] = nil
            if rec then N.publish(rec, { radio = false }) end
        elseif t - sp.at >= Cfg.Spot.RadioMs then
            state.spotting[src] = nil
            N.publish(rec, { radio = false })
            Under.startChase(src, 'radio')
        end
    end
    for src in pairs(state.underground) do
        local p = S.posOf(src)
        if not state.chases[src] and Z.distance(p, Cfg.Underground.Interior) > Cfg.Underground.LeftRadius then
            -- saiu do subsolo sem a escada (acordou no hospital, staff, morte): tira a marca e a posição de saída
            setUnder(src, false)
            S.log('left_underground', { src = src })
        elseif not state.chases[src] and not state.spotting[src] then
            -- sala do trono: arma na mão = ataque geral
            if Z.near(p, SPCZ.ThroneRoom.center, SPCZ.ThroneRoom.radius) and GetSelectedPedWeapon(GetPlayerPed(src)) ~= UNARMED then
                Under.throne(src)
            else
                -- encostado num alienígena por 2 s: visto mesmo que o cliente não avise
                local found
                for _, rec in pairs(N.recs) do
                    if isUnderAlien(rec) and rec.alive and rec.entity and DoesEntityExist(rec.entity) and Z.distance(GetEntityCoords(rec.entity), p) <= 3.0 then
                        found = rec; break
                    end
                end
                local nr = state.near[src]
                if found then
                    if not nr or nr.npcId ~= found.def.id then state.near[src] = { npcId = found.def.id, since = t }
                    elseif t - nr.since >= 2000 then Under.beginRadio(src, found) end
                else
                    state.near[src] = nil
                end
            end
        end
    end
    for src, ch in pairs(state.chases) do
        if ch.area == 'under' then
            local p = S.posOf(src)
            if not state.underground[src] then surfacePhase(src, ch) end
            -- captura por proximidade sustentada de um perseguidor (alienígena ou soldado)
            local closest, by = math.huge, 'alien'
            for _, rec in pairs(N.recs) do
                if rec.target == src and rec.alive and rec.entity and DoesEntityExist(rec.entity) then
                    local d = Z.distance(GetEntityCoords(rec.entity), p)
                    if d < closest then closest, by = d, N.isAlien(rec) and 'alien' or 'army' end
                end
            end
            for _, e in ipairs(ch.entities) do
                if DoesEntityExist(e) and GetEntityType(e) == 1 then
                    local d = Z.distance(GetEntityCoords(e), p)
                    if d < closest then closest, by = d, GetEntityModel(e) == GetHashKey('s_m_m_movalien_01') and 'alien' or 'army' end
                end
            end
            ch.closeMs = closest <= Cfg.Army.CaptureDistance and (ch.closeMs + deltaMs) or 0
            -- raio de abdução: nave sobre o jogador
            local under = false
            for _, u in ipairs(ch.ufos) do
                if DoesEntityExist(u) then
                    local up = GetEntityCoords(u)
                    if Z.distance({ x = up.x, y = up.y, z = 0 }, { x = p.x, y = p.y, z = 0 }) <= Cfg.Chase.UfoBeamRadius and up.z > p.z then under = true end
                end
            end
            ch.ufoMs = under and (ch.ufoMs + deltaMs) or 0
            local escaped = false
            if not state.underground[src] then
                ch.heldMs, escaped = Z.escapeProgress(p, Cfg.Base, Cfg.Chase, ch.heldMs, deltaMs)
            else
                ch.heldMs = 0
            end
            if ch.ufoMs >= Cfg.Chase.UfoBeamMs then Under.capture(src, 'alien')
            elseif ch.closeMs >= Cfg.Army.RestrainMs or S.lowHealth(src) then Under.capture(src, by)
            elseif escaped then endChase(src, 'escaped'); S.notify(src, 'Você despistou todos eles... por enquanto.', 'success')
            elseif Z.chaseExpired(ch.startedAt, t, Cfg.Chase) then endChase(src, 'timeout'); S.notify(src, 'A perseguição perdeu o seu rastro.', 'inform')
            end
        end
    end
    -- tudo calmo: alienígenas renascem (npcs.lua) e o laboratório se reabastece
    if Z.canRespawnAliens(S.countChases('under')) then state.lab.stock = Cfg.Lab.Stock end
end

--- Minimapa: lista de NPCs do subsolo para quem está lá dentro (C2), a cada 2 s.
function Under.minimapTick()
    if not next(state.underground) then return end
    local ids = N.underNetIds()
    for src in pairs(state.underground) do TriggerClientEvent('spc_zancudo:client:minimap', src, ids) end
end
