-- Retransmite o raio da Pistola Xeno para quem está por perto (só visual), com validação e limite.
local X = SPCX.Core
local Cfg = X.Config
local history = {}

RegisterNetEvent('spc_xeno:server:beam', function(from, to)
    local src = source
    local sender = GetEntityCoords(GetPlayerPed(src))
    local ok
    ok, history[src] = X.allowShot(history[src] or {}, GetGameTimer(), Cfg)
    if not ok or not X.validBeam(sender, from, to, Cfg) then return end
    for _, id in ipairs(GetPlayers()) do
        local p = tonumber(id)
        if p ~= src and X.distance(GetEntityCoords(GetPlayerPed(p)), from) <= Cfg.RelayRadius then
            TriggerClientEvent('spc_xeno:client:beam', p, from, to)
        end
    end
end)

AddEventHandler('playerDropped', function() history[source] = nil end)
