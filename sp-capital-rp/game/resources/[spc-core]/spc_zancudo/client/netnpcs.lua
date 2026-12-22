-- Executor dos NPCs de REDE do Projeto ET (spec §7, §8, §11).
-- O servidor cria as entidades e publica o papel no state bag `spcz` (id, role, mode, target, weapon, dead...).
-- Aqui, o cliente que CONTROLA a entidade (dono de rede) aplica as tarefas. Quando o dono muda, o novo dono
-- reaplica sozinho (a assinatura é guardada por entidade e por "sou dono").
-- Também: detecção por linha de visão (o servidor confere distância e regras) e minimapa do subsolo.
local U, Cfg, Z = SPCZC.U, SPCZ.Config, SPCZ.Core
local applied = {}   -- entidade → assinatura aplicada enquanto eu era dono
local loops = {}     -- entidade → true enquanto há um laço de tarefa contínua rodando
local XENO = { common = 'WEAPON_XENOPISTOL_ALIEN', leader = 'WEAPON_XENOPISTOL_THRONE' }
local ALIEN = GetHashKey('s_m_m_movalien_01')
local me = function() return PlayerPedId() end

local function stateOf(e) local s = Entity(e).state; return s and s.spcz end
local function playerPedOf(serverId)
    if not serverId then return nil end
    local pl = GetPlayerFromServerId(serverId)
    if pl == -1 then return nil end
    local ped = GetPlayerPed(pl)
    return ped ~= 0 and ped or nil
end
local function entityOf(netId)
    if not netId or not NetworkDoesNetworkIdExist(netId) then return nil end
    local e = NetworkGetEntityFromNetworkId(netId)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end
local function signature(d)
    return table.concat({ d.role or '', d.mode or '', tostring(d.target or ''), tostring(d.dead), d.weapon or '',
        tostring(d.radio or ''), tostring(d.vehicle or ''), tostring(d.jet or ''), tostring(d.ufo or '') }, '|')
end

---------------------------------------------------------------------------
-- Configuração base do ped (uma vez por dono)
---------------------------------------------------------------------------
local function base(ped, d)
    local alien = GetEntityModel(ped) == ALIEN
    SetPedRelationshipGroupHash(ped, GetHashKey(alien and 'SPCZ_ALIEN' or 'SPCZ_ARMY'))
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCombatAttributes(ped, 46, true)   -- sempre luta
    SetPedCombatAttributes(ped, 5, true)    -- luta armado contra quem estiver desarmado
    SetPedKeepTask(ped, true)
    SetPedDropsWeaponsWhenDead(ped, false)  -- a arma que cai é a do registro (spc_xeno), não a do jogo
    SetPedCanRagdollFromPlayerImpact(ped, false)
    SetPedSuffersCriticalHits(ped, false)   -- a resistência dos alienígenas é decidida no servidor
    SetEntityAsMissionEntity(ped, true, true)
    local weapon = d.weapon
    if weapon == 'common' or weapon == 'leader' then weapon = XENO[weapon] end
    RemoveAllPedWeapons(ped, true)
    if weapon then
        GiveWeaponToPed(ped, GetHashKey(weapon), 9999, false, true)
        SetPedInfiniteAmmo(ped, true, GetHashKey(weapon))
    end
end

local function stopLoop(e) loops[e] = nil end

--- Laço contínuo enquanto eu for o dono e a assinatura não mudar.
local function keep(e, sig, fn, interval)
    loops[e] = sig
    CreateThread(function()
        while loops[e] == sig and DoesEntityExist(e) and NetworkHasControlOfEntity(e) do
            fn()
            Wait(interval or 1000)
        end
    end)
end

---------------------------------------------------------------------------
-- Papéis
---------------------------------------------------------------------------
local ANIM = {
    radio = { 'random@arrests', 'generic_radio_chatter' },
    bow = { 'amb@medic@standing@kneel@base', 'base' },
    pool = { 'mini@repair', 'fixing_a_ped' },
}
local function playAnim(ped, a, ms, flag)
    if U.loadDict(a[1]) then TaskPlayAnim(ped, a[1], a[2], 2.0, 2.0, ms or -1, flag or 1, 0, false, false, false) end
end

local function idle(ped, d, sig)
    local c = GetEntityCoords(ped)
    if d.role == 'patrol' and d.route then
        local i = d.start or 1
        keep(ped, sig, function()
            local wp = d.route[i]
            if #(GetEntityCoords(ped) - vector3(wp.x, wp.y, wp.z)) < 3.0 then i = i % #d.route + 1; wp = d.route[i] end
            if GetScriptTaskStatus(ped, 0x2183D2A1) == 7 then -- TaskGoToCoordAnyMeans terminou
                TaskGoToCoordAnyMeans(ped, wp.x, wp.y, wp.z, 1.0, 0, false, 786603, 0.0)
            end
        end, 2000)
    elseif d.role == 'wander' then
        TaskWanderInArea(ped, c.x, c.y, c.z, 12.0, 2.0, 3.0)
    elseif d.role == 'pool' then
        keep(ped, sig, function() -- os dois alternam a tacada a cada 8 s; as bolas são do client/underground.lua
            if (GetGameTimer() // 8000) % 2 == (d.slot or 0) then playAnim(ped, ANIM.pool, 4000, 0)
            else TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true) end
        end, 8000)
    elseif d.role == 'bow' then
        playAnim(ped, ANIM.bow, -1, 1)
    elseif d.role == 'leader' then
        local seat = SPCZC.throneSeat and SPCZC.throneSeat(d.slot)
        if seat then
            TaskStartScenarioAtPosition(ped, 'PROP_HUMAN_SEAT_CHAIR_UPRIGHT', seat.x, seat.y, seat.z, seat.h, -1, true, true)
        end
    elseif d.scenario then
        TaskStartScenarioInPlace(ped, d.scenario, 0, true)
    elseif d.role == 'guard' or d.role == 'lookout' then
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_GUARD_STAND_ARMY', 0, true)
    end
end

--- Exército: não letal. Corre até o alvo mirando, sem atirar; quem captura é o servidor (proximidade sustentada).
local function chaseOnFoot(ped, target, sig)
    keep(ped, sig, function()
        local t = playerPedOf(target)
        if t then TaskGoToEntityWhileAimingAtEntity(ped, t, t, 3.0, false, 1.0, 0.5, true, false, GetHashKey('FIRING_PATTERN_FULL_AUTO')) end
    end, 2500)
end

local function intoVehicle(ped, netId, seat)
    local veh = entityOf(netId)
    if not veh then return nil end
    if GetVehiclePedIsIn(ped, false) ~= veh then
        if not NetworkHasControlOfEntity(veh) then NetworkRequestControlOfEntity(veh) end
        TaskWarpPedIntoVehicle(ped, veh, seat or -1)
    end
    return veh
end

local function apply(ped, d, sig)
    stopLoop(ped)
    ClearPedTasks(ped)
    if d.dead then
        if not IsEntityDead(ped) then SetEntityHealth(ped, 0) end
        return
    end
    if d.radio then
        local t = playerPedOf(d.radio)
        if t then TaskTurnPedToFaceEntity(ped, t, 800) end
        playAnim(ped, ANIM.radio, Cfg.Spot.RadioMs, 49)
        return
    end
    local role, mode = d.role, d.mode
    if role == 'army_driver' or role == 'conduct_driver' then
        local veh = intoVehicle(ped, d.vehicle, -1)
        if not veh then return end
        if role == 'army_driver' then
            keep(ped, sig, function()
                local t = playerPedOf(d.target)
                if t then TaskVehicleChase(ped, t); SetTaskVehicleChaseBehaviorFlag(ped, 1, true) end
            end, 5000)
        else
            local s = d.station
            if d.air then
                TaskHeliMission(ped, veh, 0, 0, s.x, s.y, s.z + 40.0, 4, 40.0, 15.0, -1.0, 60, 30, -1.0, 32)
            else
                TaskVehicleDriveToCoordLongrange(ped, veh, s.x, s.y, s.z, 28.0, 786603, 15.0)
            end
            SetPedKeepTask(ped, true)
        end
        return
    end
    if role == 'army_heli_pilot' then
        local heli = intoVehicle(ped, d.vehicle, -1)
        if not heli then return end
        SetVehicleEngineOn(heli, true, true, false)
        SetHeliBladesFullSpeed(heli)
        keep(ped, sig, function()
            local t = playerPedOf(d.target)
            if t then TaskHeliChase(ped, t, 0.0, 0.0, 45.0) end
        end, 4000)
        return
    end
    if role == 'interceptor_pilot' or role == 'strafer_pilot' then
        local jet = intoVehicle(ped, d.jet, -1)
        if not jet then return end
        SetVehicleEngineOn(jet, true, true, false)
        ControlLandingGear(jet, 3)
        SetVehicleForwardSpeed(jet, 70.0)
        keep(ped, sig, function()
            local t = playerPedOf(d.target)
            if not t then return end
            if role == 'interceptor_pilot' then -- sobrevoo: ataque com mísseis à aeronave
                local veh = GetVehiclePedIsIn(t, false)
                if veh ~= 0 then TaskPlaneMission(ped, jet, veh, 0, 0.0, 0.0, 0.0, 6, 100.0, 0.0, 90.0, 0, 200.0) end
            else -- perseguição: rasantes sobre o perseguido e rajadas NÃO letais no chão ao redor (dano 0, a 10–18 m)
                local p = GetEntityCoords(t)
                TaskPlaneMission(ped, jet, 0, 0, p.x, p.y, p.z + 45.0, 4, 80.0, 0.0, 90.0, 0, 40.0)
                local jp = GetEntityCoords(jet)
                if #(jp - p) <= 350.0 then
                    local gun = GetHashKey('VEHICLE_WEAPON_PLAYER_LAZER')
                    for k = 1, 6 do
                        local a = math.random() * math.pi * 2
                        local r = 10.0 + math.random() * 8.0
                        ShootSingleBulletBetweenCoords(jp.x, jp.y, jp.z - 2.0, p.x + math.cos(a) * r, p.y + math.sin(a) * r, p.z - 1.0,
                            0, true, gun, ped, true, false, 1500.0)
                        Wait(60)
                    end
                end
            end
        end, 3000)
        return
    end
    if role == 'ufo_crew' then
        local ufo = entityOf(d.ufo)
        if ufo then
            local k = d.seat or 1
            AttachEntityToEntity(ped, ufo, 0, (k == 1 and -1.2 or 1.2), 0.0, 1.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
        end
        return
    end
    if mode == 'attack' or mode == 'throne' then
        local t = playerPedOf(d.target)
        if not t then return end
        if mode == 'throne' then SetPedCombatMovement(ped, 0) else SetPedCombatMovement(ped, 2) end -- líder não sai do trono
        SetPedCombatRange(ped, 2)
        TaskCombatPed(ped, t, 0, 16)
        keep(ped, sig, function()
            local tt = playerPedOf(d.target)
            if tt and not IsPedInCombat(ped, tt) then TaskCombatPed(ped, tt, 0, 16) end
        end, 3000)
        return
    end
    if mode == 'chase' or role == 'army' then
        chaseOnFoot(ped, d.target, sig)
        return
    end
    idle(ped, d, sig)
end

--- Nave (objeto de rede): o dono a leva até ficar sobre o perseguido; o raio é desenhado por todos (abaixo).
local function driveUfo(obj, d, sig)
    keep(obj, sig, function()
        local t = playerPedOf(d.target)
        if not t then return end
        local tp = GetEntityCoords(t)
        local u = GetEntityCoords(obj)
        local goal = vector3(tp.x, tp.y, tp.z + SPCZ.Ufo.height)
        local step = u + (goal - u) * 0.04
        SetEntityCoordsNoOffset(obj, step.x, step.y, step.z, false, false, false)
        SetEntityHeading(obj, (GetEntityHeading(obj) + 2.0) % 360.0)
    end, 0)
end

---------------------------------------------------------------------------
-- Laço do dono (500 ms): aplica quando a assinatura muda ou quando eu viro dono
---------------------------------------------------------------------------
-- Só as entidades com o state bag `spcz` entram na lista (desempenho: longe da base o custo é zero, spec §17)
local known = {} -- netId → true
AddStateBagChangeHandler('spcz', nil, function(bagName, _, value)
    local netId = tonumber(bagName:match('^entity:(%d+)$'))
    if netId then known[netId] = value ~= nil or nil end
end)
SPCZC.knownEntities = function()
    local out = {}
    for netId in pairs(known) do
        if NetworkDoesNetworkIdExist(netId) then
            local e = NetworkGetEntityFromNetworkId(netId)
            if e ~= 0 and DoesEntityExist(e) then out[#out + 1] = e end
        end
    end
    return out
end

exports('KnownEntities', function() return SPCZC.knownEntities() end) -- usado pela spc_xeno (raio dos NPCs)

local function step(e)
    local d = stateOf(e)
    if not d then return end
    if NetworkHasControlOfEntity(e) then
        local sig = signature(d)
        if applied[e] ~= sig then
            applied[e] = sig
            if IsEntityAPed(e) then
                base(e, d)
                apply(e, d, sig)
            elseif IsEntityAnObject(e) and d.role == 'ufo' then
                FreezeEntityPosition(e, true)
                driveUfo(e, d, sig)
            end
        end
    elseif applied[e] then
        applied[e], loops[e] = nil, nil -- perdi o controle: o novo dono reaplica
    end
end

CreateThread(function()
    while true do
        local list = SPCZC.knownEntities()
        for _, e in ipairs(list) do step(e) end
        for e in pairs(applied) do if not DoesEntityExist(e) then applied[e], loops[e] = nil, nil end end
        Wait(#list > 0 and 500 or 1500)
    end
end)

---------------------------------------------------------------------------
-- Raio de abdução: todos veem a luz da nave sobre o alvo
---------------------------------------------------------------------------
CreateThread(function()
    while true do
        local any = false
        for _, o in ipairs(SPCZC.knownEntities()) do
            local d = IsEntityAnObject(o) and stateOf(o)
            if d and d.role == 'ufo' then
                any = true
                local t = playerPedOf(d.target)
                local u = GetEntityCoords(o)
                if t then
                    local tp = GetEntityCoords(t)
                    if #(vector2(u.x, u.y) - vector2(tp.x, tp.y)) <= Cfg.Chase.UfoBeamRadius then
                        DrawSpotLight(u.x, u.y, u.z - 2.0, 0.0, 0.0, -1.0, 120, 255, 140, SPCZ.Ufo.height + 10.0, 10.0, 0.0, 20.0, 1.0)
                        if t == me() then
                            SetEntityVelocity(t, 0.0, 0.0, 1.2) -- começa a ser puxado; a captura é do servidor
                        end
                    end
                end
                DrawLightWithRange(u.x, u.y, u.z - 1.0, 120, 255, 140, 25.0, 4.0)
            end
        end
        Wait(any and 0 or 1000)
    end
end)

---------------------------------------------------------------------------
-- Detecção por linha de visão (o servidor confere distância, área, isenção e visita)
---------------------------------------------------------------------------
local seenMs = {}
SPCZC.visiting = false
CreateThread(function()
    local STEP = 250
    while true do
        local ped = me()
        local pos = GetEntityCoords(ped)
        local st = LocalPlayer.state
        local under = st.zancudoUnder
        local relevant = not st.zancudoChased and not st.zancudoCaptured and not IsEntityDead(ped)
            and (under or (not SPCZC.visiting and Z.inRestricted(pos, Cfg.Restricted)))
        if relevant then
            for _, e in ipairs(SPCZC.knownEntities()) do
                local d = IsEntityAPed(e) and stateOf(e)
                if d and not d.dead and d.id and ((under and d.area == 'under' and GetEntityModel(e) == ALIEN)
                    or (not under and d.area == 'surface')) then
                    local range = under and Cfg.Spot.Distance or Cfg.Intruder.SeeDistance
                    local sees = #(GetEntityCoords(e) - pos) <= range and HasEntityClearLosToEntityInFront(e, ped)
                    seenMs[d.id] = sees and (seenMs[d.id] or 0) + STEP or 0
                    if seenMs[d.id] >= (under and Cfg.Spot.SeeMs or 1000) then
                        seenMs = {}
                        lib.callback.await(under and 'spc_zancudo:spotted' or 'spc_zancudo:seen', false, d.id)
                        break
                    end
                end
            end
            Wait(STEP)
        else
            seenMs = {}
            Wait(1000)
        end
    end
end)

---------------------------------------------------------------------------
-- Minimapa: só os NPCs do subsolo, só para quem está lá dentro (C2)
---------------------------------------------------------------------------
local blips = {}
local function clearBlips() for _, b in pairs(blips) do RemoveBlip(b) end blips = {} end
RegisterNetEvent('spc_zancudo:client:minimap', function(ids)
    if type(ids) ~= 'table' then clearBlips() return end
    local keepIds = {}
    for _, netId in ipairs(ids) do
        keepIds[netId] = true
        local e = entityOf(netId)
        if e and not blips[netId] then
            local b = AddBlipForEntity(e)
            SetBlipSprite(b, 1); SetBlipScale(b, 0.55); SetBlipAsShortRange(b, true)
            local d = stateOf(e)
            SetBlipColour(b, d and d.role == 'leader' and 46 or (d and d.weapon and 1 or 2))
            BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(d and d.role == 'leader' and 'Líder' or 'Alienígena'); EndTextCommandSetBlipName(b)
            blips[netId] = b
        end
    end
    for netId, b in pairs(blips) do
        local e = entityOf(netId)
        if not keepIds[netId] or not e or IsEntityDead(e) then RemoveBlip(b); blips[netId] = nil end
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then clearBlips() end end)
