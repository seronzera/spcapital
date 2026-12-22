-- Servidor da escolha de spawn: confere a opção e teleporta. Spec: specs/spc_multichar.md §spawn
local S = SPCSpawn
local loadedAt = {}

AddEventHandler('spc_core:server:characterLoaded', function(src) loadedAt[src] = os.time() end)
AddEventHandler('playerDropped', function() loadedAt[source] = nil end)

local function homes(src)
    local ok, list = pcall(function() return exports.spc_housing:MyHomes(src) end)
    return ok and list or {}
end

lib.callback.register('spc_spawn:options', function(src)
    if not loadedAt[src] then return nil end
    local st = exports.spc_core:GetStates(src)
    if st.jailed or st.downed or st.handcuffed then return nil end
    local opts = { { id = 'last', label = 'Onde parei' } }
    for _, h in ipairs(homes(src)) do opts[#opts + 1] = { id = 'home:' .. h.id, label = 'Casa — ' .. h.label } end
    opts[#opts + 1] = { id = 'bus', label = S.POINTS.bus.label }
    opts[#opts + 1] = { id = 'airport', label = S.POINTS.airport.label }
    return opts
end)

lib.callback.register('spc_spawn:choose', function(src, choice)
    local pt, why = S.resolve(choice, homes(src), exports.spc_core:GetStates(src), loadedAt[src], os.time())
    loadedAt[src] = nil   -- uma escolha por entrada
    if pt == false then return { ok = false, error = why } end
    if pt then
        SetPlayerRoutingBucket(src, 0)
        SetEntityCoords(GetPlayerPed(src), pt.x, pt.y, pt.z, false, false, false, false)
        SetEntityHeading(GetPlayerPed(src), pt.h or 0.0)
    end
    pcall(function() exports.spc_logs:Log('spawn', 'chosen', { src = src, choice = tostring(choice) }) end)
    return { ok = true }
end)
