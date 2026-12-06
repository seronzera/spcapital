-- Efeitos visuais de necessidades. Nenhum valor é decidido aqui.
RegisterNetEvent('spc_needs:client:starve', function(damage)
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return end
    SetEntityHealth(ped, math.max(0, GetEntityHealth(ped) - (tonumber(damage) or 0)))
end)

local shaking = 0
AddStateBagChangeHandler('status', ('player:%s'):format(GetPlayerServerId(PlayerId())), function(_, _, value)
    local stress = type(value) == 'table' and tonumber(value.stress) or 0
    local level = stress >= 85 and 2 or (stress >= 60 and 1 or 0)
    if level == shaking then return end
    shaking = level
    if level == 0 then StopGameplayCamShaking(false)
    else ShakeGameplayCam('HAND_SHAKE', level == 2 and 1.2 or 0.4) end
end)

-- Embriaguez: andar torto, câmera balançando e, muito bêbado, tropeções. O nível vem do servidor (statebag `drunk`).
local drunkStage = 0
CreateThread(function()
    while true do
        Wait(1000)
        local lvl = LocalPlayer.state.drunk or 0
        local stage = lvl >= 70 and 3 or (lvl >= 40 and 2 or (lvl >= 15 and 1 or 0))
        local ped = PlayerPedId()
        if stage ~= drunkStage then
            drunkStage = stage
            if stage == 0 then
                ResetPedMovementClipset(ped, 0.5); StopGameplayCamShaking(true); ClearTimecycleModifier()
            else
                local clip = stage == 1 and 'move_m@drunk@slightlydrunk' or (stage == 2 and 'move_m@drunk@moderatedrunk' or 'move_m@drunk@verydrunk')
                lib.requestAnimSet(clip)
                SetPedMovementClipset(ped, clip, 1.0)
                ShakeGameplayCam('DRUNK_SHAKE', stage * 0.5)
                if stage >= 2 then SetTimecycleModifier('drug_drive_blend01'); SetTimecycleModifierStrength(stage * 0.25) else ClearTimecycleModifier() end
            end
        end
        if stage == 3 and not IsPedInAnyVehicle(ped, false) and IsPedRunning(ped) and math.random(1, 100) <= 8 then
            SetPedToRagdoll(ped, 2500, 2500, 0, false, false, false)
        end
    end
end)
