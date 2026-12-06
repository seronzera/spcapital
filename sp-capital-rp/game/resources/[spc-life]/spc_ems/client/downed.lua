-- Estado caído: o jogador não morre de verdade; fica no chão até médico, respawn liberado ou staff
local isDown = false

local function dict(d) RequestAnimDict(d); local t = GetGameTimer() + 3000; while not HasAnimDictLoaded(d) and GetGameTimer() < t do Wait(0) end end

local function fmt(sec) sec = math.max(0, sec); return ('%02d:%02d'):format(sec // 60, sec % 60) end

local function text(msg, y)
    SetTextFont(4); SetTextScale(0.45, 0.45); SetTextColour(255, 255, 255, 230); SetTextCentre(true); SetTextOutline()
    BeginTextCommandDisplayText('STRING'); AddTextComponentSubstringPlayerName(msg); EndTextCommandDisplayText(0.5, y)
end

local function goDown()
    if isDown then return end
    isDown = true
    TriggerServerEvent('spc_ems:down')
    CreateThread(function()
        local ped = PlayerPedId()
        local t = GetGameTimer() + 4000
        while not IsEntityDead(ped) and GetEntityHealth(ped) > 100 and GetGameTimer() < t do Wait(100) end
        while GetEntitySpeed(ped) > 0.5 and GetGameTimer() < t + 3000 do Wait(100) end
        local c = GetEntityCoords(ped)
        local veh = GetVehiclePedIsIn(ped, false)
        local seat
        if veh ~= 0 then for s = -1, GetVehicleMaxNumberOfPassengers(veh) - 1 do if GetPedInVehicleSeat(veh, s) == ped then seat = s end end end
        NetworkResurrectLocalPlayer(c.x, c.y, c.z, GetEntityHeading(ped), true, false)
        ped = PlayerPedId()
        if veh ~= 0 and seat then SetPedIntoVehicle(ped, veh, seat) end
        SetEntityInvincible(ped, true)
        SetEntityHealth(ped, 150)
        dict('dead'); dict('veh@low@front_ps@idle_duck')
        local holdE = 0
        while isDown do
            ped = PlayerPedId()
            DisableAllControlActions(0)
            EnableControlAction(0, 1, true); EnableControlAction(0, 2, true)        -- olhar
            EnableControlAction(0, 245, true); EnableControlAction(0, 249, true)    -- chat / voz
            EnableControlAction(0, 47, true); EnableControlAction(0, 38, true)      -- G / E
            if IsPedInAnyVehicle(ped, false) then
                if not IsEntityPlayingAnim(ped, 'veh@low@front_ps@idle_duck', 'sit', 3) then
                    TaskPlayAnim(ped, 'veh@low@front_ps@idle_duck', 'sit', 8.0, -8.0, -1, 1, 0, false, false, false)
                end
            elseif not IsEntityPlayingAnim(ped, 'dead', 'dead_a', 3) and not IsPedRagdoll(ped) then
                TaskPlayAnim(ped, 'dead', 'dead_a', 8.0, -8.0, -1, 1, 0, false, false, false)
            end
            text('~r~Você está ferido e caído', 0.80)
            local remain = SPCEmsRespawnLeft()
            if remain > 0 then
                text(('Socorro a caminho? ~y~G~w~ chama o SAMU · Hospital liberado em ~y~%s'):format(fmt(remain)), 0.84)
                holdE = 0
            else
                text('~y~G~w~ chama o SAMU · Segure ~y~E~w~ para ir ao hospital (R$ 4.000)', 0.84)
                if IsDisabledControlPressed(0, 38) or IsControlPressed(0, 38) then
                    holdE = holdE + 1
                    if holdE > 180 then holdE = -100000; TriggerServerEvent('spc_ems:respawn') end
                else
                    if holdE > 0 then holdE = 0 end
                end
            end
            if IsDisabledControlJustPressed(0, 47) or IsControlJustPressed(0, 47) then TriggerServerEvent('spc_ems:callSamu') end
            Wait(0)
        end
    end)
end

-- relógio do respawn: o servidor manda o momento em os.time(); medimos a diferença pelo relógio do jogo
local deadline
AddStateBagChangeHandler('emsRespawnAt', ('player:%s'):format(GetPlayerServerId(PlayerId())), function(_, _, value)
    if value then
        local now = lib.callback.await('spc_ems:now', false)
        deadline = GetGameTimer() + (value - (now or value)) * 1000
    else
        deadline = nil
    end
end)
function SPCEmsRespawnLeft() return deadline and math.ceil((deadline - GetGameTimer()) / 1000) or 0 end

AddEventHandler('spc_ems:client:died', function() if LocalPlayer.state.loaded ~= false then goDown() end end)
RegisterNetEvent('spc_ems:forceDown', function()
    local ped = PlayerPedId()
    SetEntityHealth(ped, 0)
    goDown()
end)

-- morte sem passar pelo evento de dano (queda, afogamento, explosão)
CreateThread(function()
    while true do
        Wait(500)
        if not isDown and LocalPlayer.state.citizenid and IsEntityDead(PlayerPedId()) then goDown() end
    end
end)

local function standUp(spawn)
    isDown = false
    local ped = PlayerPedId()
    DoScreenFadeOut(400); while not IsScreenFadedOut() do Wait(0) end
    local c = spawn or GetEntityCoords(ped)
    NetworkResurrectLocalPlayer(c.x, c.y, c.z, spawn and spawn.h or GetEntityHeading(ped), true, false)
    ped = PlayerPedId()
    if spawn then SetEntityCoordsNoOffset(ped, spawn.x, spawn.y, spawn.z, false, false, false); SetEntityHeading(ped, spawn.h) end
    SetEntityInvincible(ped, false)
    ClearPedTasksImmediately(ped)
    ClearPedBloodDamage(ped)
    SetEntityHealth(ped, spawn and GetEntityMaxHealth(ped) or 130)
    if SPCEmsClearInjuries then SPCEmsClearInjuries() end
    DoScreenFadeIn(600)
end

RegisterNetEvent('spc_ems:revived', function(how, spawn)
    if not isDown then return end
    standUp(how == 'respawn' and spawn or nil)
end)

-- /reviver do staff chega também por aqui (o servidor já limpou o estado)
RegisterNetEvent('spc_admin:client:revive', function() if isDown then standUp(nil) end end)

-- SAMU para médicos
RegisterNetEvent('spc_ems:samuCall', function(pos, name)
    lib.notify({ title = 'SAMU', description = ('Chamado: %s precisa de socorro. Marcado no GPS.'):format(name), type = 'warning', duration = 10000 })
    local blip = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(blip, 153); SetBlipColour(blip, 1); SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Chamado SAMU'); EndTextCommandSetBlipName(blip)
    SetNewWaypoint(pos.x, pos.y)
    SetTimeout(5 * 60 * 1000, function() RemoveBlip(blip) end)
end)

exports('IsDown', function() return isDown end)
