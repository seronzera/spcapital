-- Servidor da mecânica v1: kit de reparo, reparo/lavagem da oficina e autopeças. Spec: specs/mecanica.md
local M = SPCMechanic
local core = exports.spc_core
local inv = exports.ox_inventory
local jobs = {}   -- src → { kind, at, veh }

local function log(action, data, level) pcall(function() exports.spc_logs:Log('mechanic', action, data, level) end) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function pos(src) local v = GetEntityCoords(GetPlayerPed(src)) return { x = v.x, y = v.y, z = v.z } end
local function moneyErr(e) return e == 'insufficient_funds' and 'Saldo insuficiente no banco.' or 'Pagamento não concluído.' end

local function workshop(src)
    local ok, id = pcall(function() return exports.spc_business:GetDuty(src) end)
    if not ok or not id then return nil end
    local ok2, b = pcall(function() return exports.spc_business:GetBusiness(id) end)
    if ok2 and M.canWorkshop(b, pos(src)) then return b end
end

local function vehicleNear(src, netId)
    local ent = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not ent or ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then return nil end
    local ped = GetPlayerPed(src)
    if GetVehiclePedIsIn(ped, false) ~= 0 then return nil end
    if #(GetEntityCoords(ped) - GetEntityCoords(ent)) > M.VEH_DIST then return nil end
    return ent
end

local function check(src, kind, ent)
    if kind == 'kit' then
        if (inv:GetItemCount(src, 'repairkit') or 0) < 1 then return 'Você não tem kit de reparo.' end
        if not M.kitHelps(GetVehicleEngineHealth(ent)) then return 'O motor está razoável; o kit não ajuda mais.' end
    elseif kind == 'repair' or kind == 'wash' then
        if not workshop(src) then return 'Só funcionário em serviço de uma oficina, perto dela.' end
        if kind == 'repair' and (inv:GetItemCount(src, 'car_parts') or 0) < 1 then return 'Precisa de 1 peça automotiva.' end
    else
        return 'Inválido.'
    end
end

lib.callback.register('spc_mechanic:start', function(src, kind, netId)
    if not char(src) or jobs[src] then return { ok = false } end
    local ent = vehicleNear(src, netId)
    if not ent then return { ok = false, error = 'Fique a pé, perto do veículo.' } end
    local err = check(src, kind, ent)
    if err then return { ok = false, error = err } end
    jobs[src] = { kind = kind, at = os.time(), veh = ent }
    local secs = ({ kit = M.KIT_S, repair = M.REPAIR_S, wash = M.WASH_S })[kind]
    return { ok = true, secs = secs }
end)

lib.callback.register('spc_mechanic:finish', function(src, done)
    local j = jobs[src]; jobs[src] = nil
    if not j or done ~= true or not M.timeOk(j, j.kind, os.time()) then return { ok = false } end
    local ent = j.veh
    if not DoesEntityExist(ent) then return { ok = false } end
    local netId = NetworkGetNetworkIdFromEntity(ent)
    if vehicleNear(src, netId) ~= ent then return { ok = false, error = 'Você se afastou do veículo.' } end
    local err = check(src, j.kind, ent)
    if err then return { ok = false, error = err } end
    if j.kind == 'kit' and not inv:RemoveItem(src, 'repairkit', 1) then return { ok = false } end
    if j.kind == 'repair' and not inv:RemoveItem(src, 'car_parts', 1) then return { ok = false } end
    local owner = NetworkGetEntityOwner(ent)
    TriggerClientEvent('spc_mechanic:apply', (owner and owner > 0) and owner or src, netId, j.kind, M.KIT_ENGINE)
    local b = j.kind ~= 'kit' and workshop(src) or nil
    log(j.kind == 'kit' and 'kit' or j.kind, { src = src, plate = GetVehicleNumberPlateText(ent), business = b and b.id })
    return { ok = true }
end)

lib.callback.register('spc_mechanic:isMechanic', function(src) return workshop(src) ~= nil end)

lib.callback.register('spc_mechanic:buyParts', function(src, n)
    local c = char(src); n = M.partsCount(n)
    if not c or not n then return { ok = false } end
    local p = M.PARTS_SHOP
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(p.x, p.y, p.z)) > 5.0 then return { ok = false } end
    if not inv:CanCarryItem(src, 'car_parts', n) then return { ok = false, error = 'Mochila cheia.' } end
    local ok, err = core:Charge(src, n * M.PARTS_PRICE, 'SINK_SHOP', 'mechanic.parts', { type = 'item', id = 'car_parts' })
    if not ok then return { ok = false, error = moneyErr(err) } end
    if not inv:AddItem(src, 'car_parts', n) then
        -- a mochila mudou entre a conferência e a entrega: o dinheiro volta
        core:Pay(src, n * M.PARTS_PRICE, 'SINK_SHOP', 'mechanic.refund', { type = 'tx', id = err and err.txId })
        return { ok = false, error = 'Mochila cheia. O dinheiro voltou.' }
    end
    log('parts_buy', { src = src, citizenid = c.citizenid, n = n })
    return { ok = true }
end)

AddEventHandler('playerDropped', function() jobs[source] = nil end)
