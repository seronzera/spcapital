-- Superfície (spec §4–§6): recepção da visita, aviso de área restrita, sobrevoo, condução e rendição.
local U, Cfg = SPCZC.U, SPCZ.Config
local deskPed
local visitUntil = nil      -- GetGameTimer() em que a visita acaba (só para mostrar; quem decide é o servidor)
local warnUntil, airUntil, airEngaged = nil, nil, false
local conducting = nil

local function brl(v) return ('R$ %s'):format(tostring(v):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')) end

---------------------------------------------------------------------------
-- Recepção (portão principal)
---------------------------------------------------------------------------
local function buyVisit()
    local ok = lib.alertDialog({ header = 'Visita ao Fort Zancudo', centered = true, cancel = true,
        content = ('Visita guiada de 1 hora: %s, debitado da sua conta bancária.\n\nNão entre em áreas fechadas e não agrida nenhum militar: a visita é cancelada e você é preso.'):format(brl(Cfg.Visit.PriceReais)) })
    if ok ~= 'confirm' then return end
    local r = lib.callback.await('spc_zancudo:buyVisit', false)
    if r and r.ok then return end
    local why = { insufficient_funds = 'Saldo insuficiente na conta.', already = 'Você já tem uma visita ativa.',
        exempt = 'Em serviço você já tem acesso.', too_far = 'Chegue mais perto da recepção.', rate_limited = 'Aguarde um instante.' }
    U.notify(why[r and r.error] or 'Não foi possível comprar a visita.', 'error')
end

CreateThread(function()
    local d = Cfg.Visit.Desk
    while true do
        local near = #(U.playerPos() - vector3(d.x, d.y, d.z)) <= 120.0
        if near and not deskPed then
            deskPed = U.spawnPed(Cfg.Visit.DeskModel, d)
            if deskPed then
                FreezeEntityPosition(deskPed, true); SetEntityInvincible(deskPed, true)
                TaskStartScenarioInPlace(deskPed, 'WORLD_HUMAN_CLIPBOARD', 0, true)
                exports.ox_target:addLocalEntity(deskPed, { { name = 'spcz_visit', icon = 'fa-solid fa-ticket',
                    label = ('Comprar visita (%s)'):format(brl(Cfg.Visit.PriceReais)), distance = 2.5, onSelect = buyVisit } })
            end
        elseif not near and deskPed then
            exports.ox_target:removeLocalEntity(deskPed, 'spcz_visit'); U.delete(deskPed); deskPed = nil
        end
        Wait(2000)
    end
end)

RegisterNetEvent('spc_zancudo:client:visit', function(v)
    if v then
        SPCZC.visiting = true
        visitUntil = GetGameTimer() + v.expiresIn * 1000
        U.notify(('Visita liberada por %d min. Fique nas áreas abertas.'):format(math.floor(v.expiresIn / 60)), 'success')
    else
        SPCZC.visiting, visitUntil = false, nil
    end
end)

---------------------------------------------------------------------------
-- Avisos (área restrita no chão e espaço aéreo)
---------------------------------------------------------------------------
RegisterNetEvent('spc_zancudo:client:restricted', function(kind, ms)
    if kind == 'warn' then
        warnUntil = GetGameTimer() + (ms or Cfg.Intruder.WarnMs)
        U.beep('TIMER_STOP')
    else
        warnUntil = nil
    end
end)

RegisterNetEvent('spc_zancudo:client:airspace', function(kind, ms)
    if kind == 'warn' then
        airUntil, airEngaged = GetGameTimer() + (ms or Cfg.Overflight.WarnMs), false
    elseif kind == 'engage' then
        airUntil, airEngaged = nil, true
        U.subtitle('~r~Caças a caminho. Você foi considerado uma ameaça.', 6000)
        SetTimeout(30000, function() airEngaged = false end)
    else
        airUntil, airEngaged = nil, false
        U.subtitle('Você saiu do espaço aéreo restrito.', 3000)
    end
end)

CreateThread(function()
    local lastBeep = 0
    while true do
        local t = GetGameTimer()
        local busy = false
        if warnUntil then
            busy = true
            local left = math.max(0, math.ceil((warnUntil - t) / 1000))
            U.centerText(('~r~ÁREA MILITAR RESTRITA~s~\nSaia agora ou será detido (%d s)'):format(left), 0.12, 0.55)
            if left == 0 then warnUntil = nil end
        end
        if airUntil then
            busy = true
            local left = math.max(0, math.ceil((airUntil - t) / 1000))
            U.subtitle(('~r~Você está sobrevoando uma área restrita. Saia imediatamente.~s~ (%d s)'):format(left), 600)
            if t - lastBeep >= 1000 then lastBeep = t; U.beep('Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS') end
            if left == 0 then airUntil = nil end
        end
        if visitUntil and t < visitUntil and not busy then
            -- lembrete discreto só nos últimos 5 min
            local left = math.ceil((visitUntil - t) / 60000)
            if left <= 5 then U.centerText(('Visita termina em %d min'):format(left), 0.95, 0.35, 200, 200, 200); busy = true end
        end
        Wait(busy and 0 or 500)
    end
end)

---------------------------------------------------------------------------
-- Condução: algemado no banco de trás até a delegacia (o servidor entrega no fim ou no tempo limite)
---------------------------------------------------------------------------
local function entity(netId)
    if not netId or not NetworkDoesNetworkIdExist(netId) then return nil end
    local e = NetworkGetEntityFromNetworkId(netId)
    return e ~= 0 and e or nil
end

RegisterNetEvent('spc_zancudo:client:conduct', function(data)
    conducting = data
    DoScreenFadeOut(600); Wait(700)
    local ped = PlayerPedId()
    local t = GetGameTimer() + 5000
    local veh = entity(data.vehicle)
    while not veh and GetGameTimer() < t do Wait(100); veh = entity(data.vehicle) end
    if veh then
        TaskWarpPedIntoVehicle(ped, veh, data.air and 1 or 2) -- traseiro
    end
    Wait(500); DoScreenFadeIn(800)
    U.subtitle(data.air and 'Você está sendo levado de helicóptero até a delegacia.' or 'Você está sendo levado até a delegacia.', 6000)
    CreateThread(function()
        while conducting == data do
            DisableControlAction(0, 75, true)  -- sair do veículo
            DisableControlAction(0, 23, true)
            DisableControlAction(0, 24, true); DisableControlAction(0, 25, true)
            DisableControlAction(0, 140, true); DisableControlAction(0, 141, true); DisableControlAction(0, 142, true)
            local v = entity(data.vehicle)
            if v and GetVehiclePedIsIn(PlayerPedId(), false) ~= v and GetGameTimer() % 3000 < 20 then
                TaskWarpPedIntoVehicle(PlayerPedId(), v, data.air and 1 or 2)
            end
            Wait(0)
        end
    end)
end)

RegisterNetEvent('spc_zancudo:client:conductEnd', function(result)
    conducting = nil
    if result == 'custody' then U.subtitle('Entregue à polícia.', 4000)
    elseif result == 'jailed' then U.subtitle('Nenhum policial disponível: prisão aplicada.', 5000) end
end)

---------------------------------------------------------------------------
-- Rendição: mãos para o alto perto de um perseguidor (segurar X 3 s)
---------------------------------------------------------------------------
CreateThread(function()
    while true do
        if LocalPlayer.state.zancudoChased and not IsPedInAnyVehicle(PlayerPedId(), false) then
            U.help('Segure ~INPUT_VEH_DUCK~ para se render')
            if U.hold(73, Cfg.Army.SurrenderMs, 'Rendendo-se...') then
                local ped = PlayerPedId()
                if U.loadDict('random@mugging3') then TaskPlayAnim(ped, 'random@mugging3', 'handsup_standing_base', 4.0, 4.0, -1, 49, 0, false, false, false) end
                local r = lib.callback.await('spc_zancudo:surrender', false)
                if not r or not r.ok then
                    ClearPedTasks(ped)
                    U.notify(r and r.error == 'too_far' and 'Ninguém perto para se render.' or 'Não deu para se render agora.', 'error')
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if deskPed then U.delete(deskPed) end
end)
