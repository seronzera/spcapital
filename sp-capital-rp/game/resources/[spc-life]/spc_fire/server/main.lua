-- Servidor dos bombeiros v1: cria incêndios, confere quem apaga e paga o bônus. Spec: specs/bombeiros.md
local F = SPCFire
local core = exports.spc_core
local inv = exports.ox_inventory
local LOCKER = { x = 199.8, y = -1643.8, z = 29.8 }   -- posto do grupo `fire` (spc_groups)
local incident = nil   -- { id, place, points, startedAt, counts = {src=n} }
local nextId = 0

local function log(action, data, level) pcall(function() exports.spc_logs:Log('fire', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Bombeiros', description = msg, type = kind or 'inform' }) end
local function onDuty(src) return core:GetState(src, 'duty') == 'fire' end
local function firefighters()
    local list = {}
    for _, id in ipairs(GetPlayers()) do if onDuty(tonumber(id)) then list[#list + 1] = tonumber(id) end end
    return list
end

local function broadcast() TriggerClientEvent('spc_fire:state', -1, incident and { id = incident.id, points = incident.points, label = incident.place.label } or nil) end

local function finish(reason)
    local inc = incident
    if not inc then return end
    incident = nil
    broadcast()
    if reason == 'done' then
        for src, cents in pairs(F.bonuses(inc.counts)) do
            if GetPlayerPing(src) > 0 then
                local ok = exports.spc_economy:PayFromGovernment(src, cents, 'fire.bonus', { type = 'incident', id = tostring(inc.id) })
                if ok then notify(src, ('Incêndio controlado! Bônus: R$ %d.'):format(cents // 100), 'success') end
            end
        end
        log('done', { id = inc.id, counts = inc.counts })
    else
        for _, s in ipairs(firefighters()) do notify(s, 'O incêndio se apagou sozinho depois de destruir tudo.', 'error') end
        log('burned_out', { id = inc.id }, 'warn')
    end
end

local function start(place)
    nextId = nextId + 1
    incident = { id = nextId, place = place, points = F.makePoints(place, math.random, math.random), startedAt = os.time(), counts = {} }
    broadcast()
    for _, s in ipairs(firefighters()) do
        TriggerClientEvent('spc_fire:alert', s, { x = place.x, y = place.y, z = place.z }, place.label)
    end
    pcall(function() exports.spc_crime:Dispatch({ x = place.x, y = place.y, z = place.z }, '10-70', 'Incêndio: ' .. place.label, false) end)
    log('start', { id = nextId, place = place.label, points = #incident.points })
end

CreateThread(function()
    local wait = F.nextDelay(math.random)
    local since = 0
    while true do
        Wait(10000)
        since = since + 10
        if incident and os.time() - incident.startedAt > F.DURATION_S then finish('burned_out') end
        if since >= wait then
            since, wait = 0, F.nextDelay(math.random)
            if F.canStart(#firefighters(), incident ~= nil) then start(F.PLACES[math.random(1, #F.PLACES)]) end
        end
    end
end)

RegisterNetEvent('spc_fire:out', function(id, idx)
    local src = source
    local inc = incident
    idx = tonumber(idx)
    if not inc or inc.id ~= tonumber(id) or not idx or not inc.points[idx] or inc.points[idx].out then return end
    if not onDuty(src) then return end
    -- só apaga com o extintor na mão
    if GetSelectedPedWeapon(GetPlayerPed(src)) ~= joaat('WEAPON_FIREEXTINGUISHER') then return end
    local p = inc.points[idx]
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(p.x, p.y, p.z)) > F.OUT_RADIUS then return end
    p.out = true
    inc.counts[src] = (inc.counts[src] or 0) + 1
    log('out', { id = inc.id, idx = idx, src = src })
    if F.allOut(inc.points) then finish('done') else broadcast() end
end)

lib.callback.register('spc_fire:state', function()
    return incident and { id = incident.id, points = incident.points, label = incident.place.label } or nil
end)

lib.callback.register('spc_fire:locker', function(src)
    if not onDuty(src) then return { ok = false, error = 'Só bombeiro em serviço.' } end
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(LOCKER.x, LOCKER.y, LOCKER.z)) > F.LOCKER_RADIUS then return { ok = false } end
    if (inv:GetItemCount(src, 'WEAPON_FIREEXTINGUISHER') or 0) > 0 then return { ok = false, error = 'Você já tem um extintor.' } end
    if not inv:CanCarryItem(src, 'WEAPON_FIREEXTINGUISHER', 1) then return { ok = false, error = 'Mochila cheia.' } end
    inv:AddItem(src, 'WEAPON_FIREEXTINGUISHER', 1)
    log('locker', { src = src })
    return { ok = true }
end)

-- staff: incêndio de teste onde está
lib.addCommand('incendio', { help = 'Cria um incêndio de teste onde você está (staff)' }, function(src)
    if not core:HasPermission(src, 'server.manage') then return notify(src, 'Sem permissão.', 'error') end
    if incident then return notify(src, 'Já tem um incêndio ativo.', 'error') end
    local v = GetEntityCoords(GetPlayerPed(src))
    start({ label = 'Teste da staff', x = v.x + 5.0, y = v.y, z = v.z })
    pcall(function() exports.spc_admin:Audit(src, 'fire_test', nil, nil, { x = v.x, y = v.y }) end)
end)

exports('GetIncident', function() return incident and incident.id end)
