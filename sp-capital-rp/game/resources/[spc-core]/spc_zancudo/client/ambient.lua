-- Superfície: soldados treinando, pelotão marchando, estande de tiro, hangar, caças e funeral.
-- NPCs locais (não sincronizados); mortes viram anúncios do servidor pelo índice (spec §2).
local U, Cfg = SPCZC.U, SPCZ.Config
local spawned = false
local peds, jets = {}, {}
local dead = {}       -- índice → horário (GetGameTimer) em que o soldado volta
local reported = {}   -- índice → já avisei o servidor
local funeralRunning = false

local function task(i, ped)
    local s = SPCZ.Soldiers[i]
    SetPedRelationshipGroupHash(ped, GetHashKey('SPCZ_ARMY'))
    U.giveWeapon(ped, s.weapon)
    if s.scenario then
        TaskStartScenarioInPlace(ped, s.scenario, 0, true)
    elseif s.role == 'range' then
        TaskAimGunAtCoord(ped, s.target.x, s.target.y, s.target.z, -1, false, false)
    end
end

local function spawnSoldier(i)
    local s = SPCZ.Soldiers[i]
    local ped = U.spawnPed(s.model, s.coords)
    if ped then
        peds[i] = ped
        task(i, ped)
    end
end

local function spawnJet(j)
    local hash = U.loadModel(j.model)
    local pilotHash = U.loadModel(j.pilot)
    if not hash or not pilotHash then return end
    local veh = CreateVehicle(hash, j.start.x, j.start.y, j.start.z, j.start.h, false, true)
    local pilot = CreatePedInsideVehicle(veh, 4, pilotHash, -1, false, true)
    SetEntityInvincible(veh, true)
    SetVehicleEngineOn(veh, true, true, false)
    ControlLandingGear(veh, 3)
    SetVehicleForwardSpeed(veh, 70.0)
    SetBlockingOfNonTemporaryEvents(pilot, true)
    jets[#jets + 1] = { veh = veh, pilot = pilot, wp = 1 }
end

local function spawnAll()
    spawned = true
    for _, idx in ipairs(lib.callback.await('spc_zancudo:deadSoldiers', false) or {}) do
        dead[idx] = GetGameTimer() + Cfg.Funeral.RespawnMs
    end
    for i = 1, #SPCZ.Soldiers do
        if not dead[i] then spawnSoldier(i) end
    end
    for _, j in ipairs(SPCZ.Jets) do spawnJet(j) end
end

local function despawnAll()
    spawned = false
    for i, ped in pairs(peds) do U.delete(ped); peds[i] = nil end
    for _, j in ipairs(jets) do U.delete(j.pilot); U.delete(j.veh) end
    jets = {}
end

-- Pelotão: cada um segue o ponto da rota, em fila (offset pelo slot)
local marchWp = 1
local function updateMarch()
    local target = SPCZ.MarchRoute[marchWp]
    local arrived = true
    for i, s in ipairs(SPCZ.Soldiers) do
        local ped = peds[i]
        if s.role == 'march' and ped and not IsEntityDead(ped) then
            local t = { x = target.x - s.slot * 1.8, y = target.y, z = target.z }
            if U.dist(GetEntityCoords(ped), t) > 2.0 then
                arrived = false
                if GetScriptTaskStatus(ped, 0x7D8F4411) == 7 then -- sem tarefa ativa: TaskGoStraightToCoord
                    TaskGoStraightToCoord(ped, t.x, t.y, t.z, 1.0, -1, 0.0, 0.0)
                end
            end
        end
    end
    if arrived then marchWp = marchWp % #SPCZ.MarchRoute + 1 end
end

-- Caças: circuito de pilotagem
local function updateJets()
    for _, j in ipairs(jets) do
        if DoesEntityExist(j.veh) then
            local wp = SPCZ.JetRoute[j.wp]
            if U.dist(GetEntityCoords(j.veh), wp) < 350.0 then j.wp = j.wp % #SPCZ.JetRoute + 1; wp = SPCZ.JetRoute[j.wp] end
            TaskPlaneMission(j.pilot, j.veh, 0, 0, wp.x, wp.y, wp.z, 4, 100.0, 0.0, 90.0, 0, 200.0)
        end
    end
end

-- Detecção de morte causada por mim → aviso ao servidor (ele valida e anuncia a todos)
local function checkDeaths()
    local me = PlayerPedId()
    for i, ped in pairs(peds) do
        if IsEntityDead(ped) and not reported[i] and not dead[i] then
            reported[i] = true
            if GetPedSourceOfDeath(ped) == me then
                lib.callback('spc_zancudo:soldierKilled', false, function() end, i)
            end
        end
    end
end

---------------------------------------------------------------------------
-- Funeral (spec §2.1)
---------------------------------------------------------------------------
local function runFuneral()
    if funeralRunning then return end
    funeralRunning = true
    CreateThread(function()
        local L, spot = SPCZ.FuneralLayout, Cfg.Funeral.Spot
        local created = {}
        local function at(off) return { x = spot.x + off.x, y = spot.y + off.y, z = spot.z, h = off.h or spot.h } end
        local coffinHash = U.loadModel(L.coffin.model)
        if coffinHash then
            local c = at(L.coffin.offset)
            local coffin = CreateObject(coffinHash, c.x, c.y, c.z - 1.0, false, false, false)
            PlaceObjectOnGroundProperly(coffin)
            created[#created + 1] = coffin
        end
        local chaplain = U.spawnPed(L.chaplain.model, at(L.chaplain.offset))
        if chaplain then created[#created + 1] = chaplain; TaskStartScenarioInPlace(chaplain, 'WORLD_HUMAN_CLIPBOARD', 0, true) end

        local guard = {}
        for k, p in ipairs(L.honorGuard) do
            local ped = U.spawnPed('s_m_y_marine_01', at({ x = p[1], y = p[2], h = spot.h }))
            if ped then
                U.giveWeapon(ped, 'WEAPON_CARBINERIFLE')
                guard[#guard + 1] = ped
                created[#created + 1] = ped
            end
        end
        U.notify('Toque de silêncio em Fort Zancudo: a tropa presta honras a um soldado.', 'inform')

        -- Continência (validar nome da animação no staging, spec §10)
        if U.loadDict('anim@mp_player_intcelebrationmale@salute') then
            for _, ped in ipairs(guard) do TaskPlayAnim(ped, 'anim@mp_player_intcelebrationmale@salute', 'salute', 2.0, 2.0, 6000, 0, 0, false, false, false) end
        end
        Wait(20000)
        -- 3 salvas de tiros para o alto
        for _ = 1, 3 do
            for _, ped in ipairs(guard) do
                local c = GetEntityCoords(ped)
                TaskShootAtCoord(ped, c.x, c.y + 2.0, c.z + 40.0, 600, GetHashKey('FIRING_PATTERN_SINGLE_SHOT'))
            end
            Wait(5000)
        end
        Wait(60000)
        for _, e in ipairs(created) do U.delete(e) end
        funeralRunning = false
    end)
end

RegisterNetEvent('spc_zancudo:client:soldierDied', function(index, funeral, respawnMs)
    -- index numérico = soldado decorativo deste arquivo; texto = soldado de rede (o servidor cuida dele)
    if type(index) ~= 'number' then
        if funeral and spawned then runFuneral() end
        return
    end
    dead[index] = GetGameTimer() + respawnMs
    local ped = peds[index]
    if ped and DoesEntityExist(ped) and not IsEntityDead(ped) then SetEntityHealth(ped, 0) end
    if funeral and spawned then runFuneral() end
end)

---------------------------------------------------------------------------
-- Laço principal: nascer/sumir por distância, marcha, caças, mortes e retorno de soldados
---------------------------------------------------------------------------
CreateThread(function()
    while true do
        local d = U.dist(U.playerPos(), Cfg.Base)
        if not spawned and d <= Cfg.SpawnRadius and not LocalPlayer.state.zancudoUnder then
            spawnAll()
        elseif spawned and (d > Cfg.DespawnRadius or LocalPlayer.state.zancudoUnder) then
            despawnAll()
        end
        if spawned then
            updateMarch()
            updateJets()
            checkDeaths()
            local t = GetGameTimer()
            for i, back in pairs(dead) do
                if back <= t then
                    dead[i], reported[i] = nil, nil
                    U.delete(peds[i]); peds[i] = nil
                    spawnSoldier(i)
                end
            end
            Wait(1000)
        else
            Wait(2500)
        end
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then despawnAll() end end)
