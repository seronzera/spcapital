-- Cliente da locadora: atendente, blip e tela. Nenhuma regra aqui — o servidor decide preço, vaga e placa.
-- A página avisa quando carregou; até lá as mensagens ficam guardadas (senão se perdem logo depois de iniciar)
local pageReady, pending = false, {}
RegisterNUICallback('ready', function(_, cb)
    pageReady = true
    cb({ ok = true })
    for _, m in ipairs(pending) do SendNUIMessage(m) end
    pending = {}
end)
local function nui(m) if pageReady then SendNUIMessage(m) else pending[#pending + 1] = m end end

local Cfg = SPCRental.Config
local open = false

local ERRORS = {
    too_far = 'Chegue mais perto do balcão.', rate_limited = 'Aguarde um instante.',
    already_renting = 'Você já tem um carro alugado. Devolva antes de alugar outro.',
    invalid_option = 'Opção inválida.', insufficient_funds = 'Saldo insuficiente na conta.',
    account_frozen = 'Sua conta está bloqueada.', no_spot = 'Todas as vagas estão ocupadas. Tente em instantes.',
    spawn_failed = 'Não foi possível liberar o carro. O valor foi devolvido.', no_rental = 'Você não tem carro alugado.',
    not_loaded = 'Personagem ainda carregando.',
}

local function notify(text, kind)
    lib.notify({ title = 'Locadora Capital', description = text, type = kind or 'inform' })
end

local function setOpen(v, data)
    open = v
    SetNuiFocus(v, v)
    nui({ t = v and 'open' or 'close', v = data })
end

local function openScreen()
    local data = lib.callback.await('spc_rental:info', false)
    if not data or not data.ok then return notify(ERRORS[data and data.error] or 'Locadora indisponível.', 'error') end
    setOpen(true, data)
end

RegisterNUICallback('close', function(_, cb) setOpen(false); cb({}) end)

RegisterNUICallback('rent', function(body, cb)
    local r = lib.callback.await('spc_rental:rent', false, tonumber(body.car), tonumber(body.pkg))
    cb(r or { ok = false })
    if r and r.ok then
        setOpen(false)
        notify(('Carro liberado! Placa %s, %d h. Boa viagem.'):format(r.plate, r.hours), 'success')
        local veh = NetToVeh(r.netId)
        local t = GetGameTimer() + 3000
        while not DoesEntityExist(veh) and GetGameTimer() < t do Wait(50); veh = NetToVeh(r.netId) end
        if DoesEntityExist(veh) then SetVehicleFuelLevel(veh, 100.0) end
        -- câmera atrás do carro (sem isso ela fica de frente e parece que o carro está virado para o canteiro)
        Wait(300); SetGameplayCamRelativeHeading(0.0); SetGameplayCamRelativePitch(-10.0, 1.0)
    else
        notify(ERRORS[r and r.error] or 'Não foi possível alugar.', 'error')
    end
end)

local function giveBack()
    local r = lib.callback.await('spc_rental:return', false)
    if not (r and r.ok) then notify(ERRORS[r and r.error] or 'Não foi possível devolver.', 'error') end
end

-- Atendente (ped local, não sincronizado) e blip
CreateThread(function()
    local c = Cfg.Counter
    local model = joaat(Cfg.ClerkModel)
    RequestModel(model)
    local t = GetGameTimer() + 10000
    while not HasModelLoaded(model) and GetGameTimer() < t do Wait(50) end
    local ped = CreatePed(4, model, c.x, c.y, c.z - 1.0, c.h, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
    SetModelAsNoLongerNeeded(model)

    exports.ox_target:addLocalEntity(ped, {
        { name = 'spc_rental_open', icon = 'fa-solid fa-car', label = 'Alugar um carro', distance = 2.5, onSelect = openScreen },
        { name = 'spc_rental_return', icon = 'fa-solid fa-key', label = 'Devolver carro alugado', distance = 2.5, onSelect = giveBack },
    })

    local blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, 225); SetBlipColour(blip, 5); SetBlipScale(blip, 0.75); SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentString('Locadora Capital'); EndTextCommandSetBlipName(blip)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and open then SetNuiFocus(false, false) end
end)
