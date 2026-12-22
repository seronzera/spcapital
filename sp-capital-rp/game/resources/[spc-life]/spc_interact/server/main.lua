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

-- ===== carregar no ombro e porta-malas (specs/vida-basica.md §3b) =====
local core = exports.spc_core
local function st(src) return core:GetStates(src) end
local function put(src, key, value) core:SetState(src, key, value) end
local function ped(src) return GetPlayerPed(src) end
local function near(a, b, d) return ped(a) ~= 0 and ped(b) ~= 0 and #(GetEntityCoords(ped(a)) - GetEntityCoords(ped(b))) <= d end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Interação', description = msg, type = kind or 'inform' }) end
local function ilog(action, data) pcall(function() exports.spc_logs:Log('interact', action, data) end) end

local function release(carrier)
    local t = st(carrier).carrying
    put(carrier, 'carrying', nil)
    if t then put(t, 'carriedBy', nil) end
    return t
end

lib.callback.register('spc_interact:carry', function(src, target)
    target = tonumber(target)
    if not target or target == src or not near(src, target, I.CARRY_DIST + 0.5) then return { ok = false } end
    local mode, why = I.carryCheck(st(src), st(target))
    if not mode then return { ok = false, error = why == 'busy' and 'Você está ocupado.' or 'Não dá para carregar essa pessoa agora.' } end
    if mode == 'ask' then
        local ok, yes = pcall(lib.callback.await, 'spc_interact:askCarry', target, src)
        if not ok or not yes then return { ok = false, error = 'A pessoa não aceitou.' } end
        if not near(src, target, I.CARRY_DIST + 1.5) or not I.carryCheck(st(src), st(target)) then return { ok = false } end
    end
    put(src, 'carrying', target)
    put(target, 'carriedBy', src)
    ilog('carry', { src = src, target = target, consent = mode == 'ask' })
    return { ok = true }
end)

RegisterNetEvent('spc_interact:drop', function()
    local src = source
    if st(src).carrying then release(src) end
end)

-- o carregado sem algema e acordado pode se soltar
RegisterNetEvent('spc_interact:breakFree', function()
    local src = source
    local s = st(src)
    if s.carriedBy and not s.handcuffed and not s.downed then release(s.carriedBy) end
end)

local function vehicleNear(src, netId)
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return nil end
    if #(GetEntityCoords(ped(src)) - GetEntityCoords(veh)) > I.TRUNK_DIST + 1.0 then return nil end
    return veh
end

lib.callback.register('spc_interact:toTrunk', function(src, netId)
    local t = st(src).carrying
    local veh = vehicleNear(src, netId)
    if not t or not veh then return { ok = false } end
    if GetVehicleDoorLockStatus(veh) == 2 then return { ok = false, error = 'O carro está trancado.' } end
    for _, id in ipairs(GetPlayers()) do
        if st(tonumber(id)).inTrunk == tonumber(netId) then return { ok = false, error = 'O porta-malas já está ocupado.' } end
    end
    release(src)
    put(t, 'inTrunk', tonumber(netId))
    ilog('trunk_in', { src = src, target = t, netId = netId })
    return { ok = true }
end)

lib.callback.register('spc_interact:fromTrunk', function(src, netId)
    local veh = vehicleNear(src, netId)
    if not veh then return { ok = false } end
    if GetVehicleDoorLockStatus(veh) == 2 then return { ok = false, error = 'O carro está trancado.' } end
    local n = 0
    for _, id in ipairs(GetPlayers()) do
        local s = tonumber(id)
        if st(s).inTrunk == tonumber(netId) then put(s, 'inTrunk', nil) n = n + 1 ilog('trunk_out', { src = src, target = s }) end
    end
    return { ok = n > 0, error = n == 0 and 'Não tem ninguém no porta-malas.' or nil }
end)

RegisterNetEvent('spc_interact:leaveTrunk', function()
    local src = source
    local s = st(src)
    if not s.inTrunk then return end
    local veh = NetworkGetEntityFromNetworkId(s.inTrunk)
    local locked = veh ~= 0 and DoesEntityExist(veh) and GetVehicleDoorLockStatus(veh) == 2
    if not I.canLeaveTrunk(s, locked) then return notify(src, locked and 'O porta-malas está trancado.' or 'Você não consegue sair.', 'error') end
    put(src, 'inTrunk', nil)
end)

-- carro sumiu: solta quem estava dentro
CreateThread(function()
    while true do
        Wait(5000)
        for _, id in ipairs(GetPlayers()) do
            local s = tonumber(id)
            local n = st(s).inTrunk
            if n then
                local veh = NetworkGetEntityFromNetworkId(n)
                if veh == 0 or not DoesEntityExist(veh) then put(s, 'inTrunk', nil) end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    if st(src).carrying then release(src) end
    local by = st(src).carriedBy
    if by then put(by, 'carrying', nil) end
end)
