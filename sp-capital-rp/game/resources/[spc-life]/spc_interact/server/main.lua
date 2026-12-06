-- /me e /do: o servidor decide quem vê (≤ 15 m). Spec: specs/vida-basica.md §3
local I = SPCInteract
local last = {}

local function broadcast(src, kind, text)
    local now = GetGameTimer()
    if last[src] and now - last[src] < I.ME_COOLDOWN_MS then return end
    text = I.cleanText(text)
    if not text then return end
    last[src] = now
    local origin = GetEntityCoords(GetPlayerPed(src))
    for _, id in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(id)
        if ped ~= 0 and #(GetEntityCoords(ped) - origin) <= I.ME_RANGE then
            TriggerClientEvent('spc_interact:3dtext', id, src, kind, text)
        end
    end
    pcall(function() exports.spc_logs:Log('chat', kind, { src = src, text = text }) end)
end

RegisterCommand('me', function(src, args) if src > 0 then broadcast(src, 'me', table.concat(args, ' ')) end end, false)
RegisterCommand('do', function(src, args) if src > 0 then broadcast(src, 'do', table.concat(args, ' ')) end end, false)
AddEventHandler('playerDropped', function() last[source] = nil end)
