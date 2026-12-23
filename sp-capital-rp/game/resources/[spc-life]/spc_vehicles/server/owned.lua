-- Carros de jogador: concessionária, garagens, combustível e pátio. Spec: specs/veiculos.md §6
local V, D = SPCVehicles, SPCVehicles.Data
local core = exports.spc_core
local spawned = {}       -- vehicleId → entity
local busy = {}

local function log(action, data, level) pcall(function() exports.spc_logs:Log('vehicles', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Veículos', description = msg, type = kind or 'inform' }) end

local function me(src)
    local p = core:GetPlayer(src)
    return p and p.character and p or nil
end

local function near(src, point, radius)
    local c = GetEntityCoords(GetPlayerPed(src))
    return #(c - vector3(point.x, point.y, point.z)) <= radius
end

local function occupiedNear(point)
    local out = {}
    for _, v in ipairs(GetAllVehicles()) do
        local c = GetEntityCoords(v)
        if #(c - vector3(point.x, point.y, point.z)) < 60.0 then out[#out + 1] = { x = c.x, y = c.y, z = c.z } end
    end
    return out
end

local function moneyError(err) return err == 'insufficient_funds' and 'Saldo insuficiente no banco.' or 'Pagamento não concluído.' end

-- ===== concessionária =====
lib.callback.register('spc_vehicles:buy', function(src, model, color)
    local p = me(src); if not p then return { ok = false } end
    local car = V.findModel(D.CATALOG, model); if not car then return { ok = false, error = 'Modelo inválido.' } end
    color = tonumber(color) or 0
    local okColor = false
    for _, c in ipairs(D.COLORS) do if c.id == color then okColor = true end end
    if not okColor then color = 0 end
    if not near(src, D.DEALER.npc, 10.0) then return { ok = false, error = 'Vá até a concessionária.' } end
    local cat = car.type == 'bike' and 'A' or 'B'
    local okLic, has = pcall(function() return exports.spc_detran:HasLicense(src, cat) end)
    if not (okLic and has) then return { ok = false, error = ('Precisa de CNH categoria %s (DETRAN).'):format(cat) } end
    if busy[src] then return { ok = false } end
    busy[src] = true
    local plate, renavam
    for _ = 1, 20 do
        plate, renavam = V.newPlate(math.random), V.newRenavam(math.random)
        if not MySQL.scalar.await('SELECT 1 FROM vehicles WHERE plate = ? OR renavam = ?', { plate, renavam }) then break end
        plate = nil
    end
    if not plate then busy[src] = nil return { ok = false, error = 'Tente de novo.' } end
    local ok, res = core:Charge(src, car.price, 'SINK_SHOP', 'vehicle.buy', { type = 'vehicle', id = plate })
    if not ok then busy[src] = nil return { ok = false, error = moneyError(res) } end
    -- pago: se o carro não for gravado, o dinheiro volta (nunca paga sem levar). busy sempre é liberado.
    local okIns, id = pcall(MySQL.insert.await, [[INSERT INTO vehicles (owner_type, owner_id, model, plate, renavam, state, garage, fuel, mods)
        VALUES ('character', ?, ?, ?, ?, 'garage', ?, 100, ?)]], { p.character.id, car.model, plate, renavam, D.DEFAULT_GARAGE, json.encode({ color1 = color, color2 = color }) })
    busy[src] = nil
    if not okIns or not id then
        local back = core:Pay(src, car.price, 'SINK_SHOP', 'vehicle.refund', { type = 'tx', id = res.txId })
        log('buy_failed', { src = src, model = car.model, plate = plate, txId = res.txId, refunded = back and true or false, err = tostring(id) }, 'error')
        return { ok = false, error = back and 'Não deu para registrar o carro. O dinheiro voltou para sua conta.' or 'Erro ao registrar o carro. Chame a staff (fica no log).' }
    end
    log('buy', { src = src, citizenid = p.character.citizenid, model = car.model, plate = plate, price = car.price, id = id, txId = res and res.txId })
    return { ok = true, plate = plate, garage = D.GARAGES[D.DEFAULT_GARAGE].label }
end)

-- ===== garagens =====
lib.callback.register('spc_vehicles:list', function(src, where)
    local p = me(src); if not p then return {} end
    local rows = MySQL.query.await([[SELECT id, model, plate, state, garage, fuel, engine, body FROM vehicles
        WHERE owner_type = 'character' AND owner_id = ? ORDER BY id]], { p.character.id }) or {}
    for _, r in ipairs(rows) do
        local c = V.findModel(D.CATALOG, r.model)
        r.label = c and c.label or r.model
        r.garageLabel = r.garage and D.GARAGES[r.garage] and D.GARAGES[r.garage].label or nil
    end
    return rows
end)

-- O servidor só conhece o dano depois que um cliente o aplica no carro. Até lá, a vida lida aqui é 1000:
-- guardar sem isso apagaria o dano salvo (conserto grátis). Spec: specs/veiculos.md (dano).
local dmgApplied = {}

RegisterNetEvent('spc_vehicles:dmgApplied', function(netId)
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) or not core:GetEntityState(veh, 'spc_vid') then return end
    if dmgApplied[veh] then return end
    dmgApplied[veh] = true
    Entity(veh).state:set('spc_dmg', nil, true)   -- ninguém mais aplica o dano antigo por cima de dano novo
end)

local function spawnOwned(row, spot, cid)
    local c = V.findModel(D.CATALOG, row.model)
    local veh = CreateVehicleServerSetter(joaat(row.model), c and c.type or 'automobile', spot.x, spot.y, spot.z, spot.h)
    local timeout = GetGameTimer() + 5000
    while not DoesEntityExist(veh) and GetGameTimer() < timeout do Wait(0) end
    if not DoesEntityExist(veh) then return nil end
    SetEntityOrphanMode(veh, 2)
    SetVehicleNumberPlateText(veh, row.plate)
    local mods = row.mods and json.decode(row.mods) or {}
    SetVehicleColours(veh, tonumber(mods.color1) or 0, tonumber(mods.color2) or 0)
    SetVehicleDoorsLocked(veh, 1)
    local st = Entity(veh).state
    core:SetEntityState(veh, 'keys', { [cid] = true })
    core:SetEntityState(veh, 'fuel', (tonumber(row.fuel) or 100) + 0.0)
    core:SetEntityState(veh, 'spc_vid', tonumber(row.id))
    st:set('spc_dmg', { engine = tonumber(row.engine) or 1000, body = tonumber(row.body) or 1000 }, true)
    dmgApplied[veh] = nil
    spawned[tonumber(row.id)] = veh
    return veh
end

local function takeOut(src, vehId, place, fee, sink, fromState)
    local p = me(src); if not p then return { ok = false } end
    if not near(src, place.point, 20.0) then return { ok = false, error = 'Chegue mais perto do atendente.' } end
    local row = MySQL.single.await([[SELECT id, model, plate, state, garage, fuel, engine, body, mods FROM vehicles
        WHERE id = ? AND owner_type = 'character' AND owner_id = ?]], { tonumber(vehId) or 0, p.character.id })
    if not row or row.state ~= fromState then return { ok = false, error = 'Esse veículo não está aqui.' } end
    local spot = V.freeSpot(place.spots, occupiedNear(place.point))
    if not spot then return { ok = false, error = 'Todas as vagas estão ocupadas. Aguarde.' } end
    -- trava contra retirar duas vezes (critério 1): só uma chamada muda o estado
    local changed = MySQL.update.await('UPDATE vehicles SET state = ? WHERE id = ? AND state = ?', { 'out', row.id, fromState })
    if changed ~= 1 then return { ok = false, error = 'Esse veículo já saiu.' } end
    local veh = spawnOwned(row, spot, p.character.citizenid)
    if not veh then
        MySQL.update.await('UPDATE vehicles SET state = ? WHERE id = ?', { fromState, row.id })
        return { ok = false, error = 'Não foi possível tirar o veículo. Tente de novo.' }
    end
    local ok, res = core:Charge(src, fee, sink, fromState == 'impound' and 'vehicle.impound_release' or 'vehicle.garage_take', { type = 'vehicle', id = row.plate })
    if not ok then
        spawned[tonumber(row.id)] = nil
        DeleteEntity(veh)
        MySQL.update.await('UPDATE vehicles SET state = ? WHERE id = ?', { fromState, row.id })
        return { ok = false, error = moneyError(res) }
    end
    log(fromState == 'impound' and 'impound_release' or 'take', { src = src, id = row.id, plate = row.plate, txId = res and res.txId })
    return { ok = true, netId = NetworkGetNetworkIdFromEntity(veh), plate = row.plate }
end

lib.callback.register('spc_vehicles:take', function(src, vehId, garageId)
    local g = D.GARAGES[garageId]; if not g then return { ok = false } end
    if busy[src] then return { ok = false } end
    busy[src] = true
    local r = takeOut(src, vehId, g, D.TAKE_FEE, 'SINK_FEE', 'garage')
    busy[src] = nil
    return r
end)

lib.callback.register('spc_vehicles:impoundTake', function(src, vehId)
    if busy[src] then return { ok = false } end
    busy[src] = true
    local r = takeOut(src, vehId, D.IMPOUND, D.IMPOUND.fee, 'SINK_FINE', 'impound')
    busy[src] = nil
    return r
end)

local function saveAndDelete(veh, newState, garage)
    local id = core:GetEntityState(veh, 'spc_vid')
    if not id then return false end
    local fuel = math.floor(tonumber(core:GetEntityState(veh, 'fuel')) or 100)
    local engine, body
    if dmgApplied[veh] then
        engine = math.min(1000, math.max(0, math.floor(GetVehicleEngineHealth(veh))))
        body = math.min(1000, math.max(0, math.floor(GetVehicleBodyHealth(veh))))
    end
    -- garage/engine/body podem ser nil (pátio; dano nunca aplicado): COALESCE mantém o que está salvo
    MySQL.update.await(SPC.Util.bindNulls([[UPDATE vehicles SET state = ?, garage = COALESCE(?, garage), fuel = ?,
        engine = COALESCE(?, engine), body = COALESCE(?, body) WHERE id = ?]], { newState, garage, fuel, engine, body, id }))
    dmgApplied[veh] = nil
    spawned[id] = nil
    DeleteEntity(veh)
    return true
end

lib.callback.register('spc_vehicles:store', function(src, netId, garageId)
    local p = me(src); local g = D.GARAGES[garageId]
    if not p or not g then return { ok = false } end
    if not near(src, g.point, 25.0) then return { ok = false, error = 'Chegue mais perto da garagem.' } end
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) then return { ok = false, error = 'Veículo não encontrado.' } end
    local vid = core:GetEntityState(veh, 'spc_vid')
    if not vid then return { ok = false, error = 'Esse veículo não é de jogador (não dá para guardar).' } end
    local owner = MySQL.scalar.await("SELECT owner_id FROM vehicles WHERE id = ? AND owner_type = 'character'", { vid })
    if tonumber(owner) ~= tonumber(p.character.id) then return { ok = false, error = 'Esse veículo não é seu.' } end
    if #(GetEntityCoords(veh) - vector3(g.point.x, g.point.y, g.point.z)) > 30.0 then return { ok = false, error = 'Traga o veículo para perto da garagem.' } end
    for seat = -1, 6 do
        local ped = GetPedInVehicleSeat(veh, seat)
        if ped ~= 0 and ped ~= GetPlayerPed(src) then return { ok = false, error = 'Tem gente dentro do veículo.' } end
    end
    saveAndDelete(veh, 'garage', garageId)
    log('store', { src = src, id = vid, garage = garageId })
    return { ok = true }
end)

-- ===== combustível =====
RegisterNetEvent('spc_vehicles:fuel', function(netId, value)
    local src = source
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) then return end
    if GetPedInVehicleSeat(veh, -1) ~= GetPlayerPed(src) then return end
    local v = V.acceptFuel(core:GetEntityState(veh, 'fuel'), value)
    if v then core:SetEntityState(veh, 'fuel', v) end
end)

lib.callback.register('spc_vehicles:refuel', function(src, netId, points)
    if not me(src) then return { ok = false } end
    local pos = GetEntityCoords(GetPlayerPed(src))
    if not V.nearStation({ x = pos.x, y = pos.y }, D.STATIONS, D.STATION_RADIUS) then return { ok = false, error = 'Você não está num posto.' } end
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) then return { ok = false, error = 'Veículo não encontrado.' } end
    if #(GetEntityCoords(veh) - pos) > D.PUMP_VEHICLE_DIST then return { ok = false, error = 'Encoste o veículo na bomba.' } end
    if GetIsVehicleEngineRunning(veh) then return { ok = false, error = 'Desligue o motor (Z) antes de abastecer.' } end
    local current = core:GetEntityState(veh, 'fuel')
    if current == nil then current = 100.0 end   -- veículo sem controle de combustível: já está cheio
    local pts, cost = V.refuel(current, points, D.FUEL_PRICE_PER_POINT)
    if not pts then return { ok = false, error = 'O tanque já está cheio.' } end
    local ok, res = core:Charge(src, cost, 'SINK_FUEL', 'fuel.buy', { type = 'vehicle', id = ((GetVehicleNumberPlateText(veh) or ''):gsub('%s+', '')) })
    if not ok then return { ok = false, error = moneyError(res) } end
    core:SetEntityState(veh, 'fuel', math.min(100.0, current + pts))
    log('refuel', { src = src, points = pts, cost = cost })
    return { ok = true, points = pts, cost = cost }
end)

-- ===== pátio =====
lib.callback.register('spc_vehicles:impoundList', function(src)
    local p = me(src); if not p then return {} end
    if not near(src, D.IMPOUND.point, 20.0) then return {} end
    local rows = MySQL.query.await([[SELECT id, model, plate FROM vehicles WHERE owner_type = 'character' AND owner_id = ? AND state = 'impound']],
        { p.character.id }) or {}
    for _, r in ipairs(rows) do local c = V.findModel(D.CATALOG, r.model); r.label = c and c.label or r.model end
    return rows
end)

RegisterCommand('guinchar', function(src)
    if src == 0 or not core:HasPermission(src, 'vehicles.manage') then return notify(src, 'Sem permissão.', 'error') end
    local pos = GetEntityCoords(GetPlayerPed(src))
    local best, bd
    for _, v in ipairs(GetAllVehicles()) do
        local d = #(GetEntityCoords(v) - pos)
        if d < 5.0 and (not bd or d < bd) then best, bd = v, d end
    end
    if not best then return notify(src, 'Nenhum veículo a até 5 m.', 'error') end
    for seat = -1, 6 do if GetPedInVehicleSeat(best, seat) ~= 0 then return notify(src, 'Tem gente dentro.', 'error') end end
    local plate = (GetVehicleNumberPlateText(best) or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if core:GetEntityState(best, 'spc_vid') then
        saveAndDelete(best, 'impound', nil)
        notify(src, ('Veículo %s levado ao pátio.'):format(plate), 'success')
    else
        DeleteEntity(best)
        notify(src, 'Veículo sem dono removido.', 'success')
    end
    log('impound', { actor = src, plate = plate }, 'warn')
end, false)

-- ===== manutenção =====
-- início: carros que estavam na rua voltam para a garagem
MySQL.ready(function()
    MySQL.update("UPDATE vehicles SET state = 'garage' WHERE state = 'out'")
end)

-- carro na rua que sumiu (despawn/explodiu e foi limpo) volta para a última garagem
CreateThread(function()
    while true do
        Wait(30000)
        for id, veh in pairs(spawned) do
            if not DoesEntityExist(veh) then
                spawned[id] = nil
                MySQL.update("UPDATE vehicles SET state = 'garage' WHERE id = ? AND state = 'out'", { id })
            end
        end
    end
end)

-- ao parar o recurso, guarda tudo que está na rua (evita carro duplicado)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id, veh in pairs(spawned) do
        if DoesEntityExist(veh) then
            local okFuel, fuel = pcall(function() return core:GetEntityState(veh, 'fuel') end)
            MySQL.update.await("UPDATE vehicles SET state = 'garage', fuel = ? WHERE id = ?", { math.floor(okFuel and tonumber(fuel) or 100), id })
            DeleteEntity(veh)
        end
    end
end)

AddEventHandler('playerDropped', function() busy[source] = nil end)

--- veículos do personagem com onde estão (app Garagem do celular). Spec: specs/celular.md §apps
exports('MyVehicles', function(src)
    local p = me(src); if not p then return {} end
    local rows = MySQL.query.await([[SELECT id, model, plate, state, garage FROM vehicles
        WHERE owner_type = 'character' AND owner_id = ? ORDER BY id]], { p.character.id }) or {}
    local out = {}
    for vid, e in pairs(spawned) do
        if DoesEntityExist(e) then out[vid] = GetEntityCoords(e) end
    end
    local list = {}
    for _, r in ipairs(rows) do
        local c = V.findModel(D.CATALOG, r.model)
        local item = { plate = r.plate, label = c and c.label or r.model, state = r.state }
        if r.state == 'garage' and r.garage and D.GARAGES[r.garage] then
            local g = D.GARAGES[r.garage]
            item.where, item.x, item.y = g.label, g.point.x, g.point.y
        elseif r.state == 'impound' then
            item.where, item.x, item.y = D.IMPOUND.label .. ' (taxa)', D.IMPOUND.point.x, D.IMPOUND.point.y
        elseif out[r.id] then
            item.where, item.x, item.y = 'Na rua', out[r.id].x, out[r.id].y
        else
            item.where = 'Fora da garagem (sumido — vá ao pátio)'
        end
        list[#list + 1] = item
    end
    return list
end)

