local D = SPCDocuments
local core = exports.spc_core
local last = {}

RegisterNetEvent('spc_documents:show', function()
    local src = source
    local now = GetGameTimer()
    if last[src] and now - last[src] < D.COOLDOWN_MS then return end
    last[src] = now
    local doc = D.buildId(core:GetPlayer(src))
    if not doc then return end
    local players = {}
    for _, id in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(id)
        if ped ~= 0 then players[#players + 1] = { id = tonumber(id), pos = GetEntityCoords(ped) } end
    end
    local origin = GetEntityCoords(GetPlayerPed(src))
    for _, id in ipairs(D.recipients(src, origin, players)) do
        TriggerClientEvent('spc_documents:card', id, doc, id ~= src)
    end
    pcall(function() exports.spc_logs:Log('documents', 'shown', { src = src, citizenid = doc.citizenid }) end)
end)

AddEventHandler('playerDropped', function() last[source] = nil end)
