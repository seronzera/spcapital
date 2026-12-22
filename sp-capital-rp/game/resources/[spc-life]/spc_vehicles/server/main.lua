local V = SPCVehicles
local core = exports.spc_core
local lastLock = {}

local function citizenOf(src)
    local p = core:GetPlayer(src)
    return p and p.character and p.character.citizenid
end

-- trancar/destrancar: o servidor confere acesso e distância (critério de aceite 2)
RegisterNetEvent('spc_vehicles:lock', function(netId)
    local src = source
    local now = GetGameTimer()
    if lastLock[src] and now - lastLock[src] < 800 then return end
    lastLock[src] = now
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return end
    local keys = core:GetEntityState(veh, 'keys')
    if not V.isOwned(keys) or not V.hasAccess(keys, citizenOf(src)) then
        TriggerClientEvent('ox_lib:notify', src, { description = 'Você não tem a chave deste veículo.', type = 'error' })
        return
    end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(veh)) > V.LOCK_DISTANCE then return end
    local locked = GetVehicleDoorLockStatus(veh) == 2
    SetVehicleDoorsLocked(veh, locked and 1 or 2)
    TriggerClientEvent('spc_vehicles:lockfx', -1, netId, not locked, src)
end)

AddEventHandler('playerDropped', function() lastLock[source] = nil end)
