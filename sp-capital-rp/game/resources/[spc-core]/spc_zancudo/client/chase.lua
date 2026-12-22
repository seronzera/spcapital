-- Alarme (sirene), perseguição 5 estrelas e captura não letal. Spec §6 e §7.
local U, Cfg = SPCZC.U, SPCZ.Config
local chasing = false
local chasers, ufo = {}, nil

RegisterNetEvent('spc_zancudo:client:alarm', function(ms)
    local near = U.dist(U.playerPos(), Cfg.Base) <= Cfg.NearBaseRadius or LocalPlayer.state.zancudoUnder
    if not near then return end
    local name = Cfg.Alarm.SoundName
    CreateThread(function()
        local t = GetGameTimer() + 5000
        while not PrepareAlarm(name) and GetGameTimer() < t do Wait(0) end
        StartAlarm(name, false)
        U.notify('SIRENE! A segurança das duas bases foi acionada. Sua melhor opção é FUGIR.', 'error')
        Wait(ms)
        StopAlarm(name, true)
    end)
end)

local function spawnChaser(model, c, weapon)
    local ped = U.spawnPed(model, c, true)
    if not ped then return end
    SetBlockingOfNonTemporaryEvents(ped, false)
    SetPedRelationshipGroupHash(ped, GetHashKey(model == 's_m_m_movalien_01' and 'SPCZ_ALIEN' or 'SPCZ_ARMY'))
    U.giveWeapon(ped, weapon)
    TaskCombatPed(ped, PlayerPedId(), 0, 16)
    chasers[#chasers + 1] = ped
    return ped
end

local function spawnSurfaceChase()
    local me = U.playerPos()
    -- 2 veículos militares com soldados
    local vh = U.loadModel('crusader')
    local sh = U.loadModel('s_m_y_marine_01')
    for k = 1, 2 do
        if vh and sh then
            local c = Cfg.Base
            local veh = CreateVehicle(vh, c.x + k * 8.0, c.y, c.z, 0.0, true, true)
            local driver = CreatePedInsideVehicle(veh, 4, sh, -1, true, true)
            local gunner = CreatePedInsideVehicle(veh, 4, sh, 0, true, true)
            for _, p in ipairs({ driver, gunner }) do
                SetPedRelationshipGroupHash(p, GetHashKey('SPCZ_ARMY'))
                U.giveWeapon(p, 'WEAPON_STUNGUN') -- não letal
                chasers[#chasers + 1] = p
            end
            TaskVehicleChase(driver, PlayerPedId())
            chasers[#chasers + 1] = veh
        end
    end
    -- 2 caças sobrevoando o perseguido (só acompanham: não atacam, a captura é por terra ou pela nave)
    local jh, ph = U.loadModel('lazer'), U.loadModel('s_m_y_pilot_01')
    for k = 1, 2 do
        if jh and ph then
            local veh = CreateVehicle(jh, me.x - 800.0 * k, me.y, me.z + 300.0, 0.0, true, true)
            local pilot = CreatePedInsideVehicle(veh, 4, ph, -1, true, true)
            SetVehicleEngineOn(veh, true, true, false); ControlLandingGear(veh, 3); SetVehicleForwardSpeed(veh, 70.0)
            chasers[#chasers + 1] = veh; chasers[#chasers + 1] = pilot
            CreateThread(function()
                while chasing and DoesEntityExist(veh) do
                    local p = U.playerPos()
                    TaskPlaneMission(pilot, veh, 0, 0, p.x, p.y, p.z + 150.0, 4, 90.0, 0.0, 90.0, 0, 150.0)
                    Wait(3000)
                end
            end)
        end
    end
    -- Nave alienígena
    local uh = U.loadModel(SPCZ.Ufo.model)
    if uh then
        ufo = CreateObject(uh, me.x, me.y - 400.0, me.z + SPCZ.Ufo.height, true, true, false)
        FreezeEntityPosition(ufo, true)
        chasers[#chasers + 1] = ufo
    end
end

local function spawnUndergroundChase()
    local me = U.playerPos()
    for k = 1, 4 do
        local ped = spawnChaser('s_m_m_movalien_01', { x = me.x + 10.0 * math.cos(k), y = me.y + 10.0 * math.sin(k), z = me.z, h = 0.0 }, 'WEAPON_XENOPISTOL')
        if ped and GetResourceState('spc_xeno') == 'started' then exports.spc_xeno:Track(ped) end
    end
end

local function cleanup()
    chasing = false
    SetFakeWantedLevel(0)
    U.setHostile(false)
    for _, e in ipairs(chasers) do U.delete(e) end
    chasers, ufo = {}, nil
end

local function captured(by)
    if not chasing then return end
    chasing = false
    lib.callback.await('spc_zancudo:captured', false, by)
end

-- Nave: persegue pelo ar; se ficar UfoBeamMs sobre o jogador, abduz
local function ufoLoop()
    local beam = 0
    while chasing and ufo and DoesEntityExist(ufo) do
        local me = U.playerPos()
        local u = GetEntityCoords(ufo)
        local target = vector3(me.x, me.y, me.z + SPCZ.Ufo.height)
        local step = u + (target - u) * 0.02
        SetEntityCoordsNoOffset(ufo, step.x, step.y, step.z, false, false, false)
        local horizontal = #(vector2(u.x, u.y) - vector2(me.x, me.y))
        if horizontal <= Cfg.Chase.UfoBeamRadius then
            DrawSpotLight(u.x, u.y, u.z - 2.0, 0.0, 0.0, -1.0, 120, 255, 140, SPCZ.Ufo.height + 10.0, 10.0, 0.0, 20.0, 1.0)
            beam = beam + 10
            if beam >= Cfg.Chase.UfoBeamMs then
                -- Abdução: o jogador sobe no raio até a nave
                local ped = PlayerPedId()
                for _ = 1, 150 do SetEntityVelocity(ped, 0.0, 0.0, 6.0); Wait(10) end
                StartScreenEffect('DeathFailOut', 1500, false)
                return captured('alien')
            end
        else
            beam = 0
        end
        Wait(10)
    end
end

-- Captura não letal por vida baixa ou por perseguidor colado em você
local function guardLoop(by)
    local closeMs = 0
    while chasing do
        local ped = PlayerPedId()
        if not IsEntityDead(ped) and GetEntityHealth(ped) <= Cfg.Chase.CaptureHealth then
            SetEntityHealth(ped, Cfg.Chase.CaptureHealth + 20)
            return captured(by)
        end
        local me, close = GetEntityCoords(ped), false
        for _, e in ipairs(chasers) do
            if DoesEntityExist(e) and IsEntityAPed(e) and not IsEntityDead(e) and #(GetEntityCoords(e) - me) <= 2.0 then close = true break end
        end
        closeMs = close and closeMs + 100 or 0
        if closeMs >= 3000 then return captured(by) end
        Wait(100)
    end
end

RegisterNetEvent('spc_zancudo:client:chase', function(data)
    if chasing then return end
    chasing = true
    SetFakeWantedLevel(data.stars or 5)
    U.setHostile(true)
    U.notify('★★★★★ O Exército e os alienígenas estão atrás de você!', 'error')
    if data.underground then spawnUndergroundChase() else spawnSurfaceChase() end
    CreateThread(function() guardLoop(data.underground and 'alien' or 'army') end)
    if ufo then CreateThread(ufoLoop) end
end)

-- Saiu do subsolo durante a perseguição: a caçada continua na superfície
AddStateBagChangeHandler('zancudoUnder', ('player:%s'):format(GetPlayerServerId(PlayerId())), function(_, _, value)
    if chasing and value == false then
        for _, e in ipairs(chasers) do U.delete(e) end
        chasers, ufo = {}, nil
        spawnSurfaceChase()
        if ufo then CreateThread(ufoLoop) end
    end
end)

RegisterNetEvent('spc_zancudo:client:chaseEnd', function() cleanup() end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then cleanup() end end)
