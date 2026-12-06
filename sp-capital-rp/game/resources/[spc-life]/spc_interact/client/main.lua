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

-- ===== carregar no ombro e porta-malas (specs/vida-basica.md §3b) =====
local I = SPCInteract
local function inotify(msg, kind) lib.notify({ title = 'Interação', description = msg, type = kind or 'inform' }) end
local function sidOf(ent) return GetPlayerServerId(NetworkGetPlayerIndexFromPed(ent)) end
local function stOf(ent) return Player(sidOf(ent)).state end

exports.ox_target:addGlobalPlayer({
    { name = 'spc_interact_carry', icon = 'fa-solid fa-person-carry-box', label = 'Carregar no ombro', distance = I.CARRY_DIST,
        canInteract = function(e)
            local me = LocalPlayer.state
            return not me.carrying and not me.handcuffed and not IsPedInAnyVehicle(cache.ped, false) and I.carryCheck(me, stOf(e)) ~= nil
        end,
        onSelect = function(d)
            local r = lib.callback.await('spc_interact:carry', false, sidOf(d.entity))
            if r and r.ok then inotify('Carregando. /largar para soltar; mire num carro para pôr no porta-malas.') elseif r and r.error then inotify(r.error, 'error') end
        end },
})

local function trunkOccupied(veh)
    local net = VehToNet(veh)
    for _, pid in ipairs(GetActivePlayers()) do
        if Player(GetPlayerServerId(pid)).state.inTrunk == net then return true end
    end
    return false
end

exports.ox_target:addGlobalVehicle({
    { name = 'spc_interact_trunk_in', icon = 'fa-solid fa-car-rear', label = 'Colocar no porta-malas', distance = I.TRUNK_DIST, bones = { 'boot' },
        canInteract = function() return LocalPlayer.state.carrying ~= nil end,
        onSelect = function(d)
            local r = lib.callback.await('spc_interact:toTrunk', false, VehToNet(d.entity))
            if r and r.error then inotify(r.error, 'error') end
        end },
    { name = 'spc_interact_trunk_out', icon = 'fa-solid fa-person-walking-arrow-right', label = 'Tirar do porta-malas', distance = I.TRUNK_DIST, bones = { 'boot' },
        canInteract = function(e) return not LocalPlayer.state.carrying and trunkOccupied(e) end,
        onSelect = function(d)
            local r = lib.callback.await('spc_interact:fromTrunk', false, VehToNet(d.entity))
            if r and r.error then inotify(r.error, 'error') end
        end },
})

RegisterCommand('largar', function()
    if LocalPlayer.state.carrying then TriggerServerEvent('spc_interact:drop')
    elseif LocalPlayer.state.carriedBy then TriggerServerEvent('spc_interact:breakFree') end
end, false)

lib.callback.register('spc_interact:askCarry', function(from)
    local answer = nil
    SetTimeout(10000, function() if answer == nil then lib.closeAlertDialog() end end)
    answer = lib.alertDialog({ header = 'Carregar', content = ('A pessoa (ID %d) quer te carregar no ombro. Aceita?'):format(from),
        centered = true, cancel = true, labels = { confirm = 'Aceitar', cancel = 'Não' } }) == 'confirm'
    return answer
end)

-- animações e prender ao outro / ao carro
CreateThread(function()
    local mode, attachedTo = nil, nil
    while true do
        local sleep = 400
        local me = LocalPlayer.state
        local ped = cache.ped
        if me.carriedBy then
            sleep = 0
            if mode ~= 'carried' or attachedTo ~= me.carriedBy then
                local pl = GetPlayerFromServerId(me.carriedBy)
                if pl ~= -1 then
                    lib.requestAnimDict('nm')
                    AttachEntityToEntity(ped, GetPlayerPed(pl), 0, 0.27, 0.15, 0.63, 0.5, 0.5, 180.0, false, false, false, false, 2, false)
                    mode, attachedTo = 'carried', me.carriedBy
                end
            end
            if not IsEntityPlayingAnim(ped, 'nm', 'firemans_carry', 3) then TaskPlayAnim(ped, 'nm', 'firemans_carry', 8.0, -8.0, -1, 33, 0, false, false, false) end
            for _, c in ipairs({ 21, 22, 23, 24, 25, 44, 37, 140, 141, 142 }) do DisableControlAction(0, c, true) end
            if not me.handcuffed and not me.downed and IsControlJustReleased(0, 73) then TriggerServerEvent('spc_interact:breakFree') end -- X: se soltar
        elseif me.inTrunk then
            sleep = 0
            local veh = NetToVeh(me.inTrunk)
            if veh ~= 0 and (mode ~= 'trunk' or attachedTo ~= me.inTrunk) then
                lib.requestAnimDict('timetable@floyd@cryingonbed@base')
                local bone = GetEntityBoneIndexByName(veh, 'boot')
                AttachEntityToEntity(ped, veh, bone ~= -1 and bone or 0, 0.0, -0.4, 0.2, 0.0, 0.0, 0.0, false, false, false, false, 20, true)
                mode, attachedTo = 'trunk', me.inTrunk
                inotify('Você está no porta-malas. E para tentar sair.')
            end
            if not IsEntityPlayingAnim(ped, 'timetable@floyd@cryingonbed@base', 'base', 3) then
                TaskPlayAnim(ped, 'timetable@floyd@cryingonbed@base', 'base', 8.0, -8.0, -1, 1, 0, false, false, false)
            end
            for _, c in ipairs({ 21, 22, 23, 24, 25, 44, 37, 140, 141, 142, 75 }) do DisableControlAction(0, c, true) end
            if IsControlJustReleased(0, 38) then TriggerServerEvent('spc_interact:leaveTrunk') end
        elseif me.carrying then
            sleep = 0
            if not IsEntityPlayingAnim(ped, 'missfinale_c2mcs_1', 'fin_c2_mcs_1_camman', 3) then
                lib.requestAnimDict('missfinale_c2mcs_1')
                TaskPlayAnim(ped, 'missfinale_c2mcs_1', 'fin_c2_mcs_1_camman', 8.0, -8.0, -1, 49, 0, false, false, false)
            end
            DisableControlAction(0, 21, true); DisableControlAction(0, 22, true); DisableControlAction(0, 24, true)
            mode = 'carrying'
        elseif mode then
            if mode ~= 'carrying' then
                DetachEntity(ped, true, false)
                if mode == 'trunk' then
                    local v = attachedTo and NetToVeh(attachedTo) or 0
                    if v ~= 0 then SetEntityCoords(ped, GetOffsetFromEntityInWorldCoords(v, 0.0, -3.5, 0.0), false, false, false, false) end
                end
            end
            ClearPedTasks(ped)
            mode, attachedTo = nil, nil
        end
        Wait(sleep)
    end
end)
