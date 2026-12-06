-- Corpo: mãos pra cima, apontar, agachar, cair; texto 3D do /me /do.
local handsUp, pointing, crouched, ragdoll = false, false, false, false

local function canAct()
    local ped = PlayerPedId()
    return not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) and not LocalPlayer.state.handcuffed
        and not IsPedSwimming(ped) and not IsPedFalling(ped)
end

local function loadDict(d) lib.requestAnimDict(d, 3000) end

-- Mãos pra cima (X)
RegisterCommand('maos', function()
    local ped = PlayerPedId()
    if handsUp then
        handsUp = false
        ClearPedSecondaryTask(ped)
        LocalPlayer.state:set('handsUp', false, true)
        return
    end
    if IsEntityDead(ped) or LocalPlayer.state.handcuffed then return end
    loadDict('missminuteman_1ig_2')
    TaskPlayAnim(ped, 'missminuteman_1ig_2', 'handsup_base', 8.0, 8.0, -1, 50, 0, false, false, false)
    handsUp = true
    LocalPlayer.state:set('handsUp', true, true)
    CreateThread(function()
        while handsUp do
            DisablePlayerFiring(PlayerId(), true)
            DisableControlAction(0, 24, true); DisableControlAction(0, 25, true)   -- atirar/mirar
            if not IsEntityPlayingAnim(ped, 'missminuteman_1ig_2', 'handsup_base', 3) and not IsPedRagdoll(ped) then
                TaskPlayAnim(ped, 'missminuteman_1ig_2', 'handsup_base', 8.0, 8.0, -1, 50, 0, false, false, false)
            end
            Wait(0)
        end
    end)
end, false)
RegisterKeyMapping('maos', 'Corpo: mãos pra cima', 'keyboard', 'X')

-- Apontar (B a pé) — tarefa de apontar do próprio GTA, a direção segue a câmera
local function stopPoint()
    local ped = PlayerPedId()
    RequestTaskMoveNetworkStateTransition(ped, 'Stop')
    if not IsPedInjured(ped) then ClearPedSecondaryTask(ped) end
    SetPedConfigFlag(ped, 36, false)
    pointing = false
end

RegisterCommand('apontar', function()
    if IsPedInAnyVehicle(PlayerPedId(), false) then return end   -- no carro o B é o limitador
    if pointing then return stopPoint() end
    if not canAct() or handsUp then return end
    local ped = PlayerPedId()
    lib.requestAnimDict('anim@mp_point', 3000)
    SetPedCurrentWeaponVisible(ped, false, true, true, true)
    SetPedConfigFlag(ped, 36, true)
    TaskMoveNetworkByName(ped, 'task_mp_pointing', 0.5, false, 'anim@mp_point', 24)
    pointing = true
    CreateThread(function()
        while pointing do
            local p = PlayerPedId()
            if not IsTaskMoveNetworkActive(p) or IsPedInAnyVehicle(p, false) or IsEntityDead(p) then stopPoint() break end
            local pitch = GetGameplayCamRelativePitch()
            pitch = math.max(-70.0, math.min(42.0, pitch))
            pitch = (pitch + 70.0) / 112.0
            local heading = GetGameplayCamRelativeHeading()
            heading = math.max(-180.0, math.min(180.0, heading))
            heading = (heading + 180.0) / 360.0
            local c = GetOffsetFromEntityInWorldCoords(p, (math.cos(math.rad(heading * 360 - 180)) * -0.2) - 0.0, 0.6, 0.6)
            local ray = StartShapeTestCapsule(c.x, c.y, c.z - 0.2, c.x, c.y, c.z + 0.2, 0.4, 95, p, 7)
            local _, blocked = GetShapeTestResult(ray)
            SetTaskMoveNetworkSignalFloat(p, 'Pitch', pitch)
            SetTaskMoveNetworkSignalFloat(p, 'Heading', heading * -1.0 + 1.0)
            SetTaskMoveNetworkSignalBool(p, 'isBlocked', blocked == 1)
            SetTaskMoveNetworkSignalBool(p, 'isFirstPerson', GetCamViewModeForContext(GetCamActiveViewModeContext()) == 4)
            Wait(0)
        end
    end)
end, false)
RegisterKeyMapping('apontar', 'Corpo: apontar com o dedo', 'keyboard', 'B')

-- Agachar (Ctrl esquerdo) — substitui o modo furtivo do GTA
RegisterCommand('agachar', function()
    local ped = PlayerPedId()
    if crouched then
        crouched = false
        ResetPedMovementClipset(ped, 0.3); ResetPedStrafeClipset(ped)
        return
    end
    if not canAct() then return end
    lib.requestAnimSet('move_ped_crouched', 3000)
    SetPedMovementClipset(ped, 'move_ped_crouched', 0.3)
    SetPedStrafeClipset(ped, 'move_ped_crouched_strafing')
    crouched = true
end, false)
RegisterKeyMapping('agachar', 'Corpo: agachar', 'keyboard', 'LCONTROL')

CreateThread(function()
    while true do
        local ped = PlayerPedId()
        if not IsPedInAnyVehicle(ped, false) then
            DisableControlAction(0, 36, true)            -- modo furtivo do GTA (Ctrl) desligado
            if crouched and (IsPedInAnyVehicle(ped, false) or IsEntityDead(ped)) then crouched = false end
            Wait(0)
        else
            if crouched then crouched = false; ResetPedMovementClipset(ped, 0.0) end
            Wait(500)
        end
    end
end)

-- Cair / levantar (U)
RegisterCommand('cair', function()
    if ragdoll then ragdoll = false return end
    if not canAct() then return end
    ragdoll = true
    CreateThread(function()
        while ragdoll do
            local ped = PlayerPedId()
            if IsEntityDead(ped) then ragdoll = false break end
            SetPedToRagdoll(ped, 1000, 1000, 0, false, false, false)
            Wait(0)
        end
    end)
end, false)
RegisterKeyMapping('cair', 'Corpo: cair/levantar', 'keyboard', 'U')

-- Texto 3D do /me e /do
local texts = {}
RegisterNetEvent('spc_interact:3dtext', function(src, kind, text)
    texts[src] = { kind = kind, text = (kind == 'me' and '* ' or '') .. text .. (kind == 'do' and ' *' or ''),
        untilT = GetGameTimer() + 7000 }
end)

CreateThread(function()
    while true do
        local now, any = GetGameTimer(), false
        for src, t in pairs(texts) do
            if now > t.untilT then texts[src] = nil else
                local player = GetPlayerFromServerId(src)
                if player ~= -1 then
                    any = true
                    local c = GetPedBoneCoords(GetPlayerPed(player), 31086, 0.0, 0.0, 0.0)
                    local ok, x, y = GetScreenCoordFromWorldCoord(c.x, c.y, c.z + 0.45)
                    if ok then
                        SetTextScale(0.0, 0.36); SetTextFont(4); SetTextCentre(true); SetTextOutline()
                        if t.kind == 'me' then SetTextColour(200, 160, 255, 230) else SetTextColour(255, 210, 80, 230) end
                        BeginTextCommandDisplayText('STRING'); AddTextComponentSubstringPlayerName(t.text)
                        EndTextCommandDisplayText(x, y)
                    end
                end
            end
        end
        Wait(any and 0 or 300)
    end
end)
