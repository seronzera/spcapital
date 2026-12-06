-- Motor (Z), trancar (L), cinto (G), limitador (B no carro), piscas (← → ↓). Spec: specs/vida-basica.md §2
local V = SPCVehicles
local belted = false
local manualOff = {}          -- carros que o jogador desligou com Z (o GTA não religa sozinho)
local limiter = false

local function myCid() return LocalPlayer.state.citizenid end
local function keysOf(veh) return Entity(veh).state.keys end
local function notify(msg, kind) lib.notify({ description = msg, type = kind or 'inform' }) end

local function driverVehicle()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then return veh end
    return nil
end

local function setBelt(on)
    belted = on
    LocalPlayer.state:set('cinto', on, true)
end

-- Motor
RegisterCommand('motor', function()
    local veh = driverVehicle()
    if not veh then return end
    if not V.hasAccess(keysOf(veh), myCid()) then return notify('Você não tem a chave deste veículo.', 'error') end
    if GetIsVehicleEngineRunning(veh) then
        manualOff[veh] = true
        SetVehicleEngineOn(veh, false, false, true)
        notify('Motor desligado.')
    else
        local fuel = Entity(veh).state.fuel
        if fuel ~= nil and fuel <= 0 then return notify('Sem combustível. Vá a um posto (ou chame um guincho).', 'error') end
        manualOff[veh] = nil
        SetVehicleNeedsToBeHotwired(veh, false)
        SetVehicleEngineOn(veh, true, false, true)
        notify('Motor ligado.')
    end
end, false)
RegisterKeyMapping('motor', 'Veículo: ligar/desligar motor', 'keyboard', 'Z')

-- Trancar (o servidor decide)
RegisterCommand('trancar', function()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        local c = GetEntityCoords(ped)
        veh = lib.getClosestVehicle(c, V.LOCK_DISTANCE, false)
    end
    if not veh or veh == 0 then return end
    if not V.isOwned(keysOf(veh)) then return notify('Este veículo não tem chave com você.', 'error') end
    TriggerServerEvent('spc_vehicles:lock', VehToNet(veh))
end, false)
RegisterKeyMapping('trancar', 'Veículo: trancar/destrancar', 'keyboard', 'L')

RegisterNetEvent('spc_vehicles:lockfx', function(netId, locked, who)
    if not NetworkDoesNetworkIdExist(netId) then return end
    local veh = NetToVeh(netId)
    if veh == 0 or #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(veh)) > 40.0 then return end
    SetVehicleLights(veh, 2); Wait(150); SetVehicleLights(veh, 0); Wait(150)
    SetVehicleLights(veh, 2); Wait(150); SetVehicleLights(veh, 0)
    if who == GetPlayerServerId(PlayerId()) then
        StartVehicleHorn(veh, 80, GetHashKey("HELDDOWN"), false)
        notify(locked and 'Veículo trancado.' or 'Veículo destrancado.', locked and 'error' or 'success')
    end
end)

-- Cinto
RegisterCommand('cinto', function()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then return end
    local cls = GetVehicleClass(veh)
    if cls == 8 or cls == 13 or cls == 14 or cls == 15 or cls == 16 then return end   -- moto, bike, barco, heli, avião
    setBelt(not belted)
    notify(belted and 'Cinto colocado.' or 'Cinto solto.', belted and 'success' or 'inform')
end, false)
RegisterKeyMapping('cinto', 'Veículo: cinto de segurança', 'keyboard', 'G')

-- Limitador (B no carro; a pé o B é "apontar", no spc_interact)
RegisterCommand('limitador', function()
    local veh = driverVehicle()
    if not veh then return end
    limiter = not limiter
    if limiter then
        local speed = GetEntitySpeed(veh)
        if speed < 5.0 then limiter = false; return notify('Ande um pouco antes de ligar o limitador.', 'error') end
        SetVehicleMaxSpeed(veh, speed)
        notify(('Limitador: %d km/h'):format(math.floor(speed * 3.6 + 0.5)))
    else
        SetVehicleMaxSpeed(veh, 0.0)
        notify('Limitador desligado.')
    end
end, false)
RegisterKeyMapping('limitador', 'Veículo: limitador de velocidade', 'keyboard', 'B')

-- Piscas (sincronizados pelo statebag do veículo)
local function indicator(wanted)
    local veh = driverVehicle()
    if not veh then return end
    local st = Entity(veh).state
    st:set('pisca', V.toggleIndicator(st.pisca or 0, wanted), true)
end
RegisterCommand('pisca_esq', function() indicator(1) end, false)
RegisterCommand('pisca_dir', function() indicator(2) end, false)
RegisterCommand('pisca_alerta', function() indicator(3) end, false)
RegisterKeyMapping('pisca_esq', 'Veículo: pisca esquerdo', 'keyboard', 'LEFT')
RegisterKeyMapping('pisca_dir', 'Veículo: pisca direito', 'keyboard', 'RIGHT')
RegisterKeyMapping('pisca_alerta', 'Veículo: pisca-alerta', 'keyboard', 'DOWN')

AddStateBagChangeHandler('pisca', nil, function(bagName, _, value)
    local veh = GetEntityFromStateBagName(bagName)
    if veh == 0 then return end
    value = value or 0
    SetVehicleIndicatorLights(veh, 1, value == 1 or value == 3)   -- 1 = esquerda
    SetVehicleIndicatorLights(veh, 0, value == 2 or value == 3)   -- 0 = direita
end)

-- Laço do motorista: liga o carro com acesso ao entrar, ejeção sem cinto, solta o cinto ao sair
CreateThread(function()
    local lastVeh, prevSpeed = 0, 0.0
    while true do
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetPedConfigFlag(ped, 32, false)             -- quem decide a ejeção somos nós
            if veh ~= lastVeh then
                lastVeh, prevSpeed = veh, 0.0
                if GetPedInVehicleSeat(veh, -1) == ped and V.isOwned(keysOf(veh)) and V.hasAccess(keysOf(veh), myCid()) then
                    SetVehicleNeedsToBeHotwired(veh, false)
                    SetVehicleUndriveable(veh, false)
                    local fuel = Entity(veh).state.fuel
                    if fuel == nil and GetVehicleFuelLevel(veh) < 1.0 then SetVehicleFuelLevel(veh, 65.0) end
                    if not manualOff[veh] and (fuel == nil or fuel > 0) then SetVehicleEngineOn(veh, true, false, true) end
                end
            end
            if belted then DisableControlAction(0, 75, true)  -- F com cinto: primeiro solta o cinto
                if IsDisabledControlJustPressed(0, 75) then setBelt(false); notify('Cinto solto.') end
            end
            local speed = GetEntitySpeed(veh)
            if V.shouldEject(prevSpeed, speed, belted) and GetVehicleClass(veh) ~= 8 then
                local fwd = GetEntityForwardVector(veh)
                local c = GetEntityCoords(ped)
                SetEntityCoords(ped, c.x + fwd.x, c.y + fwd.y, c.z + 0.6, false, false, false, false)
                SetEntityVelocity(ped, fwd.x * prevSpeed, fwd.y * prevSpeed, 2.0)
                Wait(1)
                SetPedToRagdoll(ped, 3000, 3000, 0, false, false, false)
                ApplyDamageToPed(ped, 25, false)
            end
            prevSpeed = speed
            Wait(0)
        else
            if lastVeh ~= 0 then
                if limiter then SetVehicleMaxSpeed(lastVeh, 0.0); limiter = false end
                lastVeh = 0
            end
            if belted then setBelt(false) end
            Wait(300)
        end
    end
end)
