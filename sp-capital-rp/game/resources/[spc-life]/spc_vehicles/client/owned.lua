-- Cliente: concessionária, garagens, postos, pátio e consumo de combustível. O servidor decide e cobra. Spec: veiculos.md §6
local V, D = SPCVehicles, SPCVehicles.Data
local function notify(msg, kind) lib.notify({ title = 'Veículos', description = msg, type = kind or 'inform' }) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end

local function blip(p, sprite, color, label, scale)
    local b = AddBlipForCoord(p.x, p.y, p.z or 0.0)
    SetBlipSprite(b, sprite); SetBlipColour(b, color); SetBlipScale(b, scale or 0.75); SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(label); EndTextCommandSetBlipName(b)
end

local peds = {}
local function npc(model, p, h)
    local hash = GetHashKey(model)
    RequestModel(hash)
    local t = GetGameTimer() + 10000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(50) end
    local ped = CreatePed(4, hash, p.x, p.y, p.z - 1.0, h or 0.0, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(hash)
    peds[#peds + 1] = ped
    return ped
end

-- ===== concessionária =====
local function buyFlow(car)
    local opts = {}
    for _, c in ipairs(D.COLORS) do opts[#opts + 1] = { value = tostring(c.id), label = c.label } end
    local r = lib.inputDialog(car.label .. ' · ' .. brl(car.price), { { type = 'select', label = 'Cor', options = opts, default = '0', required = true } })
    if not r then return end
    local ok = lib.alertDialog({ header = 'Confirmar compra', centered = true, cancel = true,
        content = ('Comprar **%s** por **%s**? O valor sai do seu banco e o carro vai para a %s.'):format(car.label, brl(car.price), D.GARAGES[D.DEFAULT_GARAGE].label) })
    if ok ~= 'confirm' then return end
    local res = lib.callback.await('spc_vehicles:buy', false, car.model, tonumber(r[1]))
    if res and res.ok then notify(('Parabéns! Placa %s. Retire na %s.'):format(res.plate, res.garage), 'success')
    else notify(res and res.error or 'Compra não concluída.', 'error') end
end

local function catalog()
    local cats, order = {}, {}
    for _, c in ipairs(D.CATALOG) do
        if not cats[c.cat] then cats[c.cat] = {}; order[#order + 1] = c.cat end
        table.insert(cats[c.cat], c)
    end
    local top = {}
    for _, cat in ipairs(order) do
        top[#top + 1] = { title = cat, arrow = true, onSelect = function()
            local o = {}
            for _, car in ipairs(cats[cat]) do o[#o + 1] = { title = car.label, description = brl(car.price), onSelect = function() buyFlow(car) end } end
            lib.registerContext({ id = 'spc_dealer_cat', title = cat, menu = 'spc_dealer', options = o })
            lib.showContext('spc_dealer_cat')
        end }
    end
    lib.registerContext({ id = 'spc_dealer', title = D.DEALER.name, options = top })
    lib.showContext('spc_dealer')
end

-- ===== garagens =====
local function nearestOwnVehicle(maxDist)
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then return veh end
    local v = lib.getClosestVehicle(GetEntityCoords(ped), maxDist, false)
    return v
end

local function store(garageId)
    local veh = nearestOwnVehicle(10.0)
    if not veh or veh == 0 then return notify('Nenhum veículo perto.', 'error') end
    if not Entity(veh).state.spc_vid then return notify('Esse veículo não pode ser guardado aqui.', 'error') end
    local ped = PlayerPedId()
    if GetVehiclePedIsIn(ped, false) == veh then TaskLeaveVehicle(ped, veh, 0); Wait(1500) end
    local r = lib.callback.await('spc_vehicles:store', false, VehToNet(veh), garageId)
    if r and r.ok then notify('Veículo guardado.', 'success') else notify(r and r.error or 'Não foi possível guardar.', 'error') end
end

local function stateLabel(v)
    if v.state == 'garage' then return v.garageLabel or 'Na garagem' end
    if v.state == 'out' then return 'Na rua' end
    if v.state == 'impound' then return 'No pátio do DETRAN' end
    return v.state
end

local function takeMenu(garageId)
    local list = lib.callback.await('spc_vehicles:list', false, garageId) or {}
    local o = {}
    for _, v in ipairs(list) do
        local here = v.state == 'garage' and v.garage == garageId
        o[#o + 1] = { title = ('%s · %s'):format(v.label, v.plate), description = ('%s · combustível %d%%'):format(stateLabel(v), v.fuel),
            disabled = not here, onSelect = function()
                local r = lib.callback.await('spc_vehicles:take', false, v.id, garageId)
                if r and r.ok then notify(('Retirado (%s). Taxa %s.'):format(r.plate, brl(D.TAKE_FEE)), 'success')
                else notify(r and r.error or 'Não foi possível.', 'error') end
            end }
    end
    if #o == 0 then o[1] = { title = 'Você não tem veículos.', description = 'Compre na Capital Motors.', readOnly = true } end
    lib.registerContext({ id = 'spc_garage_take', title = D.GARAGES[garageId].label, options = o })
    lib.showContext('spc_garage_take')
end

local function impoundMenu()
    local list = lib.callback.await('spc_vehicles:impoundList', false) or {}
    local o = {}
    for _, v in ipairs(list) do
        o[#o + 1] = { title = ('%s · %s'):format(v.label, v.plate), description = 'Liberar por ' .. brl(D.IMPOUND.fee), onSelect = function()
            local r = lib.callback.await('spc_vehicles:impoundTake', false, v.id)
            if r and r.ok then notify('Veículo liberado.', 'success') else notify(r and r.error or 'Não foi possível.', 'error') end
        end }
    end
    if #o == 0 then o[1] = { title = 'Nenhum veículo seu no pátio.', readOnly = true } end
    lib.registerContext({ id = 'spc_impound', title = D.IMPOUND.label, options = o })
    lib.showContext('spc_impound')
end

-- ===== postos =====
local function refuel()
    local veh = nearestOwnVehicle(D.PUMP_VEHICLE_DIST)
    if not veh or veh == 0 then return notify('Encoste o veículo na bomba.', 'error') end
    local current = Entity(veh).state.fuel
    if current == nil then current = GetVehicleFuelLevel(veh) end
    local room = math.floor(100 - current)
    if room < 1 then return notify('O tanque já está cheio.') end
    local r = lib.inputDialog(('Abastecer (tanque em %d%%)'):format(math.floor(current)), {
        { type = 'slider', label = ('Quanto colocar (%%) · %s por 1%%'):format('R$ 3,25'), min = 1, max = room, default = room, required = true } })
    if not r then return end
    local pts = math.floor(r[1])
    if not lib.progressBar({ duration = 1500 + pts * 60, label = ('Abastecendo %d%%… (%s)'):format(pts, brl(pts * D.FUEL_PRICE_PER_POINT)),
        canCancel = true, disable = { move = true, car = true, combat = true }, anim = { dict = 'timetable@gardener@filling_can', clip = 'gar_ig_5_filling_can' } }) then return end
    local res = lib.callback.await('spc_vehicles:refuel', false, VehToNet(veh), pts)
    if res and res.ok then notify(('Abastecido +%d%% por %s.'):format(res.points, brl(res.cost)), 'success')
    else notify(res and res.error or 'Não foi possível.', 'error') end
end

-- ===== montagem =====
CreateThread(function()
    blip(D.DEALER.npc, 326, 3, D.DEALER.name, 0.8)
    local dealer = npc('s_m_m_autoshop_01', D.DEALER.npc, D.DEALER.npc.h)
    exports.ox_target:addLocalEntity(dealer, { { name = 'spc_dealer', icon = 'fa-solid fa-car', label = 'Ver carros à venda', distance = 2.5, onSelect = catalog } })

    for id, g in pairs(D.GARAGES) do
        blip(g.point, 357, 3, g.label, 0.7)
        local ped = npc('s_m_y_valet_01', g.point, g.point.h or 0.0)
        exports.ox_target:addLocalEntity(ped, {
            { name = 'spc_garage_take_' .. id, icon = 'fa-solid fa-warehouse', label = ('Retirar veículo (%s)'):format(brl(D.TAKE_FEE)), distance = 2.5, onSelect = function() takeMenu(id) end },
            { name = 'spc_garage_store_' .. id, icon = 'fa-solid fa-square-parking', label = 'Guardar veículo', distance = 2.5, onSelect = function() store(id) end },
        })
    end

    blip(D.IMPOUND.point, 68, 17, D.IMPOUND.label, 0.7)
    local ip = npc('s_m_m_dockwork_01', D.IMPOUND.point, 0.0)
    exports.ox_target:addLocalEntity(ip, { { name = 'spc_impound', icon = 'fa-solid fa-truck-pickup', label = 'Liberar veículo do pátio', distance = 2.5, onSelect = impoundMenu } })

    for _, s in ipairs(D.STATIONS) do blip(s, 361, 1, 'Posto de combustível', 0.55) end
    exports.ox_target:addModel(D.PUMP_MODELS, { { name = 'spc_refuel', icon = 'fa-solid fa-gas-pump', label = 'Abastecer', distance = 2.5, onSelect = refuel } })
end)

-- ===== consumo (motorista) =====
local localFuel, reportAt, warned = nil, 0, false
local applied = {}

AddStateBagChangeHandler('fuel', nil, function(bagName, _, value)
    local veh = GetEntityFromStateBagName(bagName)
    if veh == 0 or value == nil then return end
    SetVehicleFuelLevel(veh, value + 0.0)
    if veh == GetVehiclePedIsIn(PlayerPedId(), false) and (localFuel == nil or value > localFuel + 0.5) then localFuel = value; warned = false end
end)

-- aplica o dano salvo (motor/lataria) e avisa o servidor, que só então passa a gravar a vida do carro
local function applyDamage(veh)
    local dmg = Entity(veh).state.spc_dmg
    if not dmg or applied[veh] or not NetworkHasControlOfEntity(veh) then return end
    applied[veh] = true
    SetVehicleEngineHealth(veh, dmg.engine + 0.0); SetVehicleBodyHealth(veh, dmg.body + 0.0)
    TriggerServerEvent('spc_vehicles:dmgApplied', VehToNet(veh))
end

-- quem fica dono do carro ao ele aparecer (normalmente quem o retirou) aplica o dano na hora
AddStateBagChangeHandler('spc_dmg', nil, function(bagName, _, value)
    if not value then return end
    CreateThread(function()
        local t = GetGameTimer() + 5000
        local veh = GetEntityFromStateBagName(bagName)
        while (veh == 0 or not NetworkHasControlOfEntity(veh)) and GetGameTimer() < t do
            Wait(250); veh = GetEntityFromStateBagName(bagName)
        end
        if veh ~= 0 then applyDamage(veh) end
    end)
end)

CreateThread(function()
    local lastVeh = 0
    while true do
        Wait(1000)
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped and Entity(veh).state.fuel ~= nil then
            local st = Entity(veh).state
            if veh ~= lastVeh then
                lastVeh, localFuel, warned = veh, st.fuel, false
                applyDamage(veh)
            end
            if GetIsVehicleEngineRunning(veh) and localFuel > 0 then
                localFuel = math.max(0, localFuel - V.fuelUse(GetVehicleCurrentRpm(veh), D.CLASS_FUEL[GetVehicleClass(veh)] or 1.0, 1.0))
                SetVehicleFuelLevel(veh, localFuel)
                if localFuel <= 10 and not warned then warned = true; notify('Combustível na reserva. Procure um posto (ícone de bomba no mapa).', 'warning') end
                if GetGameTimer() > reportAt then
                    reportAt = GetGameTimer() + 10000
                    TriggerServerEvent('spc_vehicles:fuel', VehToNet(veh), localFuel)
                end
                if localFuel <= 0 then
                    TriggerServerEvent('spc_vehicles:fuel', VehToNet(veh), 0)
                    SetVehicleEngineOn(veh, false, true, true)
                    notify('Acabou o combustível.', 'error')
                end
            end
        else
            if lastVeh ~= 0 and localFuel and DoesEntityExist(lastVeh) and NetworkGetEntityIsNetworked(lastVeh) then
                TriggerServerEvent('spc_vehicles:fuel', VehToNet(lastVeh), localFuel)
            end
            lastVeh, localFuel = 0, nil
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, p in ipairs(peds) do DeleteEntity(p) end
end)

-- Interior da concessionária (o showroom original do GTA). Sem carregar, o prédio fica oco: o vendedor e quem entra
-- caem para baixo do mapa (visto no teste de 23/12).
CreateThread(function()
    RemoveIpl('fakeint')
    RequestIpl('shr_int')
    local t = GetGameTimer() + 10000
    local id = GetInteriorAtCoords(-44.0, -1097.0, 26.4)
    while id == 0 and GetGameTimer() < t do Wait(200) id = GetInteriorAtCoords(-44.0, -1097.0, 26.4) end
    if id ~= 0 then
        ActivateInteriorEntitySet(id, 'csr_beforeMission')
        ActivateInteriorEntitySet(id, 'shutter_closed')
        RefreshInterior(id)
    end
end)
