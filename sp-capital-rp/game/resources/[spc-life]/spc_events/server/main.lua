-- Servidor dos eventos da staff v1: criar, inscrever, trazer e premiar com limites. Spec: specs/eventos.md
local E = SPCEvents
local core = exports.spc_core
local event = nil   -- { id, name, x, y, z, bucket, by, joined = { [src] = cid }, names = { [src] = nome }, paid = {}, total = 0 }
local nextId = 0

local function log(action, data, level) pcall(function() exports.spc_logs:Log('events', action, data, level) end) end
local function audit(src, action, target, after) pcall(function() exports.spc_admin:Audit(src, action, target, nil, after) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Evento', description = msg, type = kind or 'inform', duration = 8000 }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function stateOf(src)
    local st = core:GetStates(src)
    return { jailed = st.jailed, cuffed = st.handcuffed, downed = st.downed }
end
local function public() return event and { id = event.id, name = event.name, x = event.x, y = event.y, z = event.z } or nil end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function staff(src) return core:HasPermission(src, 'server.announce') end

-- para outros sistemas (ex.: spc_zancudo não captura quem está num evento)
exports('IsJoined', function(src) return event ~= nil and event.joined[tonumber(src)] ~= nil end)

lib.callback.register('spc_events:current', function() return public() end)

lib.addCommand('participar', { help = 'Entra na lista do evento aberto' }, function(src)
    if not event then return notify(src, 'Nenhum evento aberto agora.', 'error') end
    local c = char(src); if not c then return end
    local ok, why = E.canJoin(stateOf(src))
    if not ok then return notify(src, why, 'error') end
    if event.joined[src] then return notify(src, 'Você já está inscrito.') end
    event.joined[src] = c.citizenid
    event.names[src] = c.firstName .. ' ' .. c.lastName
    log('join', { id = event.id, src = src, citizenid = c.citizenid })
    notify(src, ('Inscrito no evento "%s". Siga o blip ou aguarde a staff te levar.'):format(event.name), 'success')
end)

lib.addCommand('sairevento', { help = 'Sai da lista do evento' }, function(src)
    if event and event.joined[src] then event.joined[src], event.names[src] = nil, nil notify(src, 'Você saiu da lista do evento.') end
end)

local function close(src)
    local ev = event
    event = nil
    TriggerClientEvent('spc_events:update', -1, nil)
    local summary = ('Evento "%s" encerrado · %d inscritos · R$ %d em prêmios.'):format(ev.name, count(ev.joined), ev.total // 100)
    for s in pairs(ev.joined) do if GetPlayerPing(s) > 0 then notify(s, summary) end end
    if src then notify(src, summary, 'success') end
    log('close', { id = ev.id, by = src, joined = count(ev.joined), total = ev.total })
    if src then audit(src, 'event_close', tostring(ev.id), { total = ev.total }) end
end

lib.addCommand('evento', {
    help = 'Eventos (staff): criar <nome> · encerrar · trazer · lista · premiar <id> <R$>',
    params = { { name = 'acao', type = 'string' }, { name = 'a', type = 'string', optional = true }, { name = 'b', type = 'string', optional = true } },
}, function(src, args, raw)
    if not staff(src) then return notify(src, 'Sem permissão.', 'error') end
    local a = args.acao
    if a == 'criar' then
        if event then return notify(src, 'Já tem um evento aberto. Use /evento encerrar.', 'error') end
        local name = (raw or ''):match('^%S+%s+criar%s+(.+)$')
        name = name and name:sub(1, 40) or nil
        if not name or #name < 3 then return notify(src, 'Use: /evento criar <nome do evento>', 'error') end
        local v = GetEntityCoords(GetPlayerPed(src))
        nextId = nextId + 1
        event = { id = nextId, name = name, x = v.x, y = v.y, z = v.z, bucket = GetPlayerRoutingBucket(src), by = src,
            joined = {}, names = {}, paid = {}, total = 0 }
        TriggerClientEvent('spc_events:update', -1, public())
        TriggerClientEvent('spc_events:announce', -1, name)
        log('create', { id = nextId, by = src, name = name, x = v.x, y = v.y })
        audit(src, 'event_create', tostring(nextId), { name = name })
    elseif a == 'encerrar' then
        if not event then return notify(src, 'Nenhum evento aberto.', 'error') end
        close(src)
    elseif a == 'lista' then
        if not event then return notify(src, 'Nenhum evento aberto.', 'error') end
        local l = {}
        for s, n in pairs(event.names) do l[#l + 1] = ('[%d] %s'):format(s, n) end
        notify(src, #l > 0 and table.concat(l, ' · ') or 'Ninguém inscrito ainda.')
    elseif a == 'trazer' then
        if not event then return notify(src, 'Nenhum evento aberto.', 'error') end
        local i, brought, skipped = 0, 0, 0
        for s in pairs(event.joined) do
            local ped = GetPlayerPed(s)
            local b = GetPlayerRoutingBucket(s)
            if ped == 0 or not E.canJoin(stateOf(s)) or GetVehiclePedIsIn(ped, false) ~= 0 or (b ~= 0 and b ~= event.bucket) then
                skipped = skipped + 1
                if ped ~= 0 then notify(s, 'A staff chamou para o evento, mas você não pôde ser levado (veículo, imóvel, corrida ou detido).', 'error') end
            else
                i = i + 1
                local p = E.spread(event, i)
                SetPlayerRoutingBucket(s, event.bucket)
                SetEntityCoords(ped, p.x, p.y, p.z, false, false, false, false)
                notify(s, ('Você foi levado ao evento "%s".'):format(event.name), 'success')
                brought = brought + 1
            end
        end
        notify(src, ('Trazidos: %d · não puderam: %d.'):format(brought, skipped), 'success')
        log('bring', { id = event.id, by = src, brought = brought, skipped = skipped })
        audit(src, 'event_bring', tostring(event.id), { brought = brought })
    elseif a == 'premiar' then
        if not event then return notify(src, 'Nenhum evento aberto.', 'error') end
        local target = tonumber(args.a)
        local cents = E.parseReais(args.b)
        if not target or not cents then return notify(src, 'Use: /evento premiar <id> <valor em R$>', 'error') end
        local cid = event.joined[target]
        if not cid then return notify(src, 'Esse jogador não está inscrito no evento.', 'error') end
        local ok, why = E.canPrize(event, cid, cents)
        if not ok then return notify(src, why, 'error') end
        local ev = event   -- o evento pode ser encerrado enquanto o pagamento espera
        local paid = core:Pay(target, cents, 'MINT_EVENT', 'event.prize', { type = 'event', id = tostring(ev.id) })
        if not paid then return notify(src, 'Pagamento não concluído.', 'error') end
        E.addPrize(ev, cid, cents)
        notify(target, ('Você ganhou R$ %d no evento "%s"! Está no banco.'):format(cents // 100, ev.name), 'success')
        notify(src, ('Prêmio pago a %s: R$ %d (total do evento R$ %d).'):format(ev.names[target], cents // 100, ev.total // 100), 'success')
        log('prize', { id = event.id, by = src, to = target, citizenid = cid, cents = cents })
        audit(src, 'event_prize', cid, { cents = cents, event = event.id })
    else
        notify(src, 'Use: criar, encerrar, trazer, lista, premiar.', 'error')
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    if event then event.joined[src], event.names[src] = nil, nil end
end)
