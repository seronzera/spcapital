-- Ferimentos por parte do corpo e efeitos (o servidor guarda o estado `injuries` para os médicos verem)
local E = SPCEms
local injuries = {}
local painkillerUntil = 0
local bleeding = false

local function sync()
    local empty = next(injuries) == nil
    TriggerServerEvent('spc_ems:syncInjuries', not empty and injuries or nil)
end

local function recomputeBleeding()
    bleeding = false
    for _, v in pairs(injuries) do if E.bleeds(v.kind) then bleeding = true end end
end

AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' then return end
    local ped = PlayerPedId()
    if args[1] ~= ped then return end
    local weapon = args[7]
    local ok, bone = GetPedLastDamageBone(ped)
    local part = E.boneToPart(ok and bone or 0)
    local dt = GetWeaponDamageType(weapon)
    local blade = dt == 2 and GetWeapontypeGroup(weapon) == GetHashKey('GROUP_MELEE') and weapon ~= GetHashKey('WEAPON_UNARMED')
        and weapon ~= GetHashKey('WEAPON_BAT') and weapon ~= GetHashKey('WEAPON_NIGHTSTICK')
    if dt == 0 and weapon == GetHashKey('WEAPON_UNARMED') then dt = 2 end
    injuries = E.addInjury(injuries, part, E.kindFromDamageType(dt, blade))
    recomputeBleeding()
    sync()
    if IsEntityDead(ped) or GetEntityHealth(ped) <= 100 then TriggerEvent('spc_ems:client:died') end
end)

function SPCEmsClearInjuries()
    injuries, bleeding = {}, false
    sync()
end

RegisterNetEvent('spc_ems:healed', function()
    injuries, bleeding = {}, false
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    lib.notify({ title = 'Hospital', description = 'Você foi tratado.', type = 'success' })
end)

-- uso de itens médicos (a animação é do ox_inventory; aqui só o efeito)
RegisterNetEvent('spc_ems:item', function(name)
    local ped = PlayerPedId()
    if name == 'bandage' then
        for _, v in pairs(injuries) do if E.bleeds(v.kind) then v.kind = 'impact' end end
        SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + 15))
    elseif name == 'medkit' then
        injuries = {}
        SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + 50))
        ClearPedBloodDamage(ped)
    elseif name == 'painkiller' then
        painkillerUntil = GetGameTimer() + E.PAINKILLER_MS
    elseif name == 'splint' then
        injuries = E.applySplint(injuries)
    end
    recomputeBleeding()
    sync()
end)

-- efeitos e sangramento
CreateThread(function()
    local limping, lastBleed = false, 0
    RequestAnimSet('move_m@injured')
    while true do
        local ped = PlayerPedId()
        local sleep = 500
        if not LocalPlayer.state.downed and not IsEntityDead(ped) then
            local fx = E.effects(next(injuries) and injuries or nil, GetGameTimer() < painkillerUntil)
            if fx.limp then
                sleep = 0
                if not limping and HasAnimSetLoaded('move_m@injured') then SetPedMovementClipset(ped, 'move_m@injured', 1.0); limping = true end
                DisableControlAction(0, 21, true) -- correr
                DisableControlAction(0, 22, true) -- pular
            elseif limping then
                ResetPedMovementClipset(ped, 1.0); limping = false
            end
            if fx.shake and IsPlayerFreeAiming(PlayerId()) then
                sleep = 0
                ShakeGameplayCam('HAND_SHAKE', 0.6)
            end
            if fx.blur then
                if not IsScreenblurFadeRunning() and math.random(1, 100) == 1 then
                    TriggerScreenblurFadeIn(500.0); SetTimeout(1500, function() TriggerScreenblurFadeOut(800.0) end)
                end
                sleep = math.min(sleep, 100)
            end
            if bleeding and GetGameTimer() - lastBleed > E.BLEED_INTERVAL_MS then
                lastBleed = GetGameTimer()
                SetEntityHealth(ped, GetEntityHealth(ped) - E.BLEED_DAMAGE)
                if GetEntityHealth(ped) <= 100 then TriggerEvent('spc_ems:client:died') end
            end
        elseif limping then
            ResetPedMovementClipset(ped, 1.0); limping = false
        end
        Wait(sleep)
    end
end)

RegisterCommand('ferimentos', function()
    if next(injuries) == nil then return lib.notify({ title = 'Corpo', description = 'Nenhum ferimento.', type = 'inform' }) end
    local lines = {}
    for part, v in pairs(injuries) do
        lines[#lines + 1] = ('%s: %s (%dx)%s'):format(E.PART_LABEL[part], E.KIND_LABEL[v.kind], v.count, E.bleeds(v.kind) and ' — sangrando' or '')
    end
    lib.alertDialog({ header = 'Seus ferimentos', content = table.concat(lines, '  \n'), centered = true })
end, false)
