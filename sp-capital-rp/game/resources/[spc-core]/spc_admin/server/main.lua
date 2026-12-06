-- Comandos de staff. Spec: docs/sp-capital-rp/specs/spc_admin.md
-- Este recurso é o dono da escrita em bans, ban_identifiers, warnings e audit_log (o spc_core só lê bans).
local A = SPCAdmin.Core
local core = exports.spc_core
local staffMode = {} -- src → true

local MESSAGES = {
    no_permission = 'Você não tem permissão para isso.',
    staff_mode = 'Ative o modo staff (/staff) primeiro.',
    invalid_target = 'Jogador não encontrado (use o ID do servidor).',
    reason_required = 'Informe um motivo (mín. 5 caracteres).',
    invalid_duration = 'Duração inválida: use horas (1–8760) ou "perm".',
    temp_limit = 'Seu cargo só permite bans de até 72 horas.',
    outranked = 'Você não pode aplicar isso em staff de cargo igual ou superior.',
    invalid_points = 'Pontos devem ser 1, 2 ou 3.',
    not_found = 'Registro não encontrado ou já revogado.',
}

local function notify(src, msg, kind)
    if src == 0 then print('[spc_admin] ' .. msg) return end
    TriggerClientEvent('ox_lib:notify', src, { title = 'Staff', description = msg, type = kind or 'inform' })
end

local function fail(src, code) notify(src, MESSAGES[code] or code, 'error') end

local function log(action, data, level)
    if GetResourceState('spc_logs') == 'started' then exports.spc_logs:Log('admin', action, data, level) end
end

local function accountIdOf(src)
    if src == 0 then return nil end
    local p = core:GetPlayer(src)
    return p and p.accountId or nil
end

local function actorOf(src) return src == 0 and 'console' or ('staff:' .. tostring(accountIdOf(src))) end

local function audit(staffSrc, action, target, before, after)
    DB.insert('INSERT INTO audit_log (staff_account_id, action, target, before_data, after_data, ip) VALUES (?, ?, ?, ?, ?, ?)', {
        accountIdOf(staffSrc), action, target,
        before and json.encode(before) or nil, after and json.encode(after) or nil,
        staffSrc ~= 0 and GetPlayerEndpoint(staffSrc) or nil,
    })
end

local function allowed(src, perm)
    if core:HasPermission(src, perm) then return true end
    log('permission_denied', { src = src, perm = perm }, 'warn')
    fail(src, 'no_permission')
    return false
end

local function target(src, arg)
    local t = A.parseTarget(arg)
    if not t or not GetPlayerName(t) then fail(src, 'invalid_target') return nil end
    return t
end

local function inStaffMode(src)
    if src == 0 or staffMode[src] then return true end
    fail(src, 'staff_mode')
    return false
end

--- Identificadores + tokens de hardware do jogador para o ban.
local function allIdentifiers(src)
    local list = {}
    for _, t in ipairs({ 'license', 'license2', 'discord', 'fivem', 'steam' }) do
        local v = GetPlayerIdentifierByType(src, t)
        if v then list[#list + 1] = v end
    end
    for i = 0, GetNumPlayerTokens(src) - 1 do
        local tok = GetPlayerToken(src, i)
        if tok then list[#list + 1] = 'token:' .. tok end
    end
    return list
end

--- Ban: grava ban + identificadores numa transação e derruba. Exposto para a API/bridge futuramente.
local function ban(staffSrc, targetSrc, duration, reason)
    local targetAccount = accountIdOf(targetSrc)
    local ids = allIdentifiers(targetSrc)
    local hours = duration ~= 'perm' and duration or nil
    local banId

    local ok = DB.transaction(function(query)
        local res = query('INSERT INTO bans (account_id, reason, staff_account_id, expires_at) VALUES (?, ?, ?, IF(? = 0, NULL, NOW() + INTERVAL ? HOUR))',
            { targetAccount, reason, accountIdOf(staffSrc), hours or 0, hours or 0 })
        banId = res.insertId
        for _, id in ipairs(ids) do
            query('INSERT IGNORE INTO ban_identifiers (ban_id, identifier) VALUES (?, ?)', { banId, id })
        end
        return true
    end)
    if not ok then notify(staffSrc, 'Erro ao gravar o ban.', 'error') return end

    local info = { banId = banId, hours = hours or 'perm', reason = reason, identifiers = #ids }
    audit(staffSrc, 'ban', 'account:' .. tostring(targetAccount), nil, info)
    log('ban', { src = targetSrc, actor = actorOf(staffSrc), banId = banId, hours = hours or 'perm', reason = reason }, 'warn')
    DropPlayer(targetSrc, ('Você foi banido da SP Capital.\nMotivo: %s\nDuração: %s\nID do ban: #%d')
        :format(reason, hours and (hours .. ' hora(s)') or 'permanente', banId))
    notify(staffSrc, ('Ban #%d aplicado.'):format(banId), 'success')
    return banId
end

SPCAdmin.ban = ban -- usado pelos testes de integração

local function command(name, fn)
    RegisterCommand(name, function(src, args) fn(src, args or {}) end, false)
end

command('staff', function(src)
    if src == 0 or not allowed(src, 'players.read') then return end
    staffMode[src] = not staffMode[src] or nil
    Player(src).state:set('staffMode', staffMode[src] == true, true)
    log(staffMode[src] and 'staff_mode_on' or 'staff_mode_off', { src = src })
    notify(src, staffMode[src] and 'Modo staff ATIVADO.' or 'Modo staff desativado.', 'inform')
    if not staffMode[src] then TriggerClientEvent('spc_admin:client:setNoclip', src, false) end
end)

command('kick', function(src, args)
    if not allowed(src, 'players.kick') then return end
    local t = target(src, args[1]); if not t then return end
    local tp = core:GetPlayer(t)
    if tp and tp.staffRole and not core:Outranks(src, t) then return fail(src, 'outranked') end
    local reason, err = A.reason(args, 2); if not reason then return fail(src, err) end
    audit(src, 'kick', 'account:' .. tostring(accountIdOf(t)), nil, { reason = reason })
    log('kick', { src = t, actor = actorOf(src), reason = reason })
    DropPlayer(t, 'Você foi removido da cidade: ' .. reason)
end)

command('warn', function(src, args)
    if not allowed(src, 'warnings.write') then return end
    local t = target(src, args[1]); if not t then return end
    local points = A.parsePoints(args[2]); if not points then return fail(src, 'invalid_points') end
    local reason, err = A.reason(args, 3); if not reason then return fail(src, err) end
    local account = accountIdOf(t)
    DB.insert('INSERT INTO warnings (account_id, reason, points, staff_account_id, expires_at) VALUES (?, ?, ?, ?, NOW() + INTERVAL ? DAY)',
        { account, reason, points, accountIdOf(src), A.WarnDays })
    local total = DB.scalar('SELECT COALESCE(SUM(points), 0) FROM warnings WHERE account_id = ? AND expires_at > NOW()', { account })
    audit(src, 'warn', 'account:' .. tostring(account), nil, { points = points, reason = reason, total = total })
    log('warn', { src = t, actor = actorOf(src), points = points, total = total })
    notify(t, ('Você recebeu uma advertência (%d ponto(s)): %s'):format(points, reason), 'warning')
    notify(src, ('Advertência aplicada. Pontos ativos do jogador: %s (5 = ban de 7 dias).'):format(total), 'success')
end)

command('ban', function(src, args)
    local t = target(src, args[1]); if not t then return end
    local duration, err = A.parseDuration(args[2]); if not duration then return fail(src, err) end
    local ok, why = A.canBan(duration, core:HasPermission(src, 'bans.write'), core:HasPermission(src, 'bans.temp'))
    if not ok then log('permission_denied', { src = src, perm = 'bans' }, 'warn') return fail(src, why) end
    local tp = core:GetPlayer(t)
    if tp and tp.staffRole and not core:Outranks(src, t) then return fail(src, 'outranked') end
    local reason, rerr = A.reason(args, 3); if not reason then return fail(src, rerr) end
    ban(src, t, duration, reason)
end)

command('unban', function(src, args)
    if not allowed(src, 'bans.write') then return end
    local id = A.parseTarget(args[1]); if not id then return fail(src, 'not_found') end
    local reason, err = A.reason(args, 2); if not reason then return fail(src, err) end
    local changed = DB.update('UPDATE bans SET revoked_at = NOW() WHERE id = ? AND revoked_at IS NULL', { id })
    if changed ~= 1 then return fail(src, 'not_found') end
    audit(src, 'unban', 'ban:' .. id, nil, { reason = reason })
    log('unban', { actor = actorOf(src), banId = id, reason = reason })
    notify(src, ('Ban #%d revogado.'):format(id), 'success')
end)

local function teleport(src, coords)
    SetEntityCoords(GetPlayerPed(src), coords.x, coords.y, coords.z, false, false, false, false)
end

command('tp', function(src, args)
    if src == 0 or not allowed(src, 'players.teleport') or not inStaffMode(src) then return end
    local t = target(src, args[1]); if not t then return end
    teleport(src, GetEntityCoords(GetPlayerPed(t)))
    log('teleport_to', { src = src, target = t })
end)

command('bring', function(src, args)
    if src == 0 or not allowed(src, 'players.teleport') or not inStaffMode(src) then return end
    local t = target(src, args[1]); if not t then return end
    teleport(t, GetEntityCoords(GetPlayerPed(src)))
    audit(src, 'bring', 'account:' .. tostring(accountIdOf(t)))
    log('bring', { src = t, actor = actorOf(src) })
end)

lib.callback.register('spc_admin:tpm', function(src, coords)
    if not core:HasPermission(src, 'players.teleport') or not staffMode[src] then return false end
    if type(coords) ~= 'table' or type(coords.x) ~= 'number' or type(coords.y) ~= 'number' or type(coords.z) ~= 'number' then return false end
    teleport(src, coords)
    log('teleport_marker', { src = src })
    return true
end)

command('tpm', function(src)
    if src == 0 or not allowed(src, 'players.teleport') or not inStaffMode(src) then return end
    TriggerClientEvent('spc_admin:client:tpm', src)
end)

command('noclip', function(src)
    if src == 0 or not allowed(src, 'players.teleport') or not inStaffMode(src) then return end
    TriggerClientEvent('spc_admin:client:setNoclip', src, nil) -- nil = alternar
    log('noclip', { src = src })
end)

command('spec', function(src, args)
    if src == 0 or not allowed(src, 'players.spectate') or not inStaffMode(src) then return end
    if args[1] == nil then return TriggerClientEvent('spc_admin:client:spectate', src, nil) end
    local t = target(src, args[1]); if not t or t == src then return end
    log('spectate', { src = src, target = t })
    TriggerClientEvent('spc_admin:client:spectate', src, { id = t, coords = GetEntityCoords(GetPlayerPed(t)) })
end)

command('reviver', function(src, args)
    if not allowed(src, 'players.revive') then return end
    local t = target(src, args[1]); if not t then return end
    audit(src, 'revive', 'account:' .. tostring(accountIdOf(t)))
    log('revive', { src = t, actor = actorOf(src) })
    -- O sistema de hospital tratará este evento; até ele existir, o cliente ressuscita o ped.
    TriggerEvent('spc_admin:server:revive', t, src)
    TriggerClientEvent('spc_admin:client:revive', t)
end)

command('coords', function(src)
    if src == 0 or not allowed(src, 'players.read') then return end
    local c, h = GetEntityCoords(GetPlayerPed(src)), GetEntityHeading(GetPlayerPed(src))
    notify(src, ('vec4(%.2f, %.2f, %.2f, %.1f)'):format(c.x, c.y, c.z, h), 'inform')
end)

-- ===== v1.1: painel F5, congelar, curar, inventário, dar item/dinheiro, anúncio, report (spec §2, §4, §5) =====
MESSAGES.invalid_item = 'Item inválido.'
MESSAGES.forbidden_item = 'Dinheiro não se cria como item: use /dardinheiro (passa pelo banco).'
MESSAGES.invalid_qty = 'Quantidade inválida (1 a 1000).'
MESSAGES.invalid_money = 'Valor inválido (R$ 1 a R$ 1.000.000, sem centavos).'

local frozen = {}

command('congelar', function(src, args)
    if not allowed(src, 'players.freeze') then return end
    local t = target(src, args[1]); if not t then return end
    frozen[t] = not frozen[t] or nil
    FreezeEntityPosition(GetPlayerPed(t), frozen[t] == true)
    audit(src, frozen[t] and 'freeze' or 'unfreeze', 'account:' .. tostring(accountIdOf(t)))
    log(frozen[t] and 'freeze' or 'unfreeze', { src = t, actor = actorOf(src) })
    notify(t, frozen[t] and 'Você foi congelado pela staff.' or 'Você foi descongelado.', 'warning')
    notify(src, frozen[t] and 'Jogador congelado.' or 'Jogador descongelado.', 'success')
end)

command('curar', function(src, args)
    if not allowed(src, 'players.revive') then return end
    local t = target(src, args[1]); if not t then return end
    audit(src, 'heal', 'account:' .. tostring(accountIdOf(t)))
    log('heal', { src = t, actor = actorOf(src) })
    Player(t).state:set('injuries', nil, true)
    TriggerClientEvent('spc_admin:client:heal', t)
    notify(src, 'Jogador curado.', 'success')
end)

command('inventario', function(src, args)
    if src == 0 or not allowed(src, 'inventory.read') then return end
    local t = target(src, args[1]); if not t then return end
    audit(src, 'inventory_view', 'account:' .. tostring(accountIdOf(t)))
    log('inventory_view', { src = t, actor = actorOf(src) })
    exports.ox_inventory:forceOpenInventory(src, 'player', t)
end)

command('daritem', function(src, args)
    if not allowed(src, 'items.give') then return end
    local t = target(src, args[1]); if not t then return end
    local item, qty = A.parseItem(args[2], args[3]); if not item then return fail(src, qty) end
    local reason, err = A.reason(args, 4); if not reason then return fail(src, err) end
    if not exports.ox_inventory:Items(item) then return fail(src, 'invalid_item') end
    local ok = exports.ox_inventory:AddItem(t, item, qty)
    if not ok then return notify(src, 'Não coube no inventário do jogador.', 'error') end
    audit(src, 'give_item', 'account:' .. tostring(accountIdOf(t)), nil, { item = item, qty = qty, reason = reason })
    log('give_item', { src = t, actor = actorOf(src), item = item, qty = qty, reason = reason }, 'warn')
    notify(src, ('Entregue: %dx %s.'):format(qty, item), 'success')
end)

command('dardinheiro', function(src, args)
    if not allowed(src, 'economy.manage') then return end
    local t = target(src, args[1]); if not t then return end
    local cents = A.parseReais(args[2]); if not cents then return fail(src, 'invalid_money') end
    local reason, err = A.reason(args, 3); if not reason then return fail(src, err) end
    local ok, res = core:Pay(t, cents, 'MINT_STAFF', 'staff.give', { type = 'staff', id = tostring(accountIdOf(src)) })
    if not ok then return notify(src, 'Não foi possível: ' .. tostring(res), 'error') end
    audit(src, 'give_money', 'account:' .. tostring(accountIdOf(t)), nil, { cents = cents, reason = reason })
    log('give_money', { src = t, actor = actorOf(src), cents = cents, reason = reason }, 'warn')
    notify(src, ('Depositado R$ %d no banco do jogador.'):format(cents // 100), 'success')
    notify(t, ('A staff depositou R$ %d na sua conta.'):format(cents // 100), 'success')
end)

command('anuncio', function(src, args)
    if not allowed(src, 'server.announce') then return end
    local text = A.reportText(table.concat(args, ' ')); if not text then return fail(src, 'reason_required') end
    log('announce', { actor = actorOf(src), text = text })
    TriggerClientEvent('spc_admin:client:announce', -1, text)
end)

-- lista para o painel (só staff)
lib.callback.register('spc_admin:panel', function(src)
    if not core:HasPermission(src, 'players.read') then return nil end
    local list = {}
    for _, sid in ipairs(GetPlayers()) do
        local s = tonumber(sid)
        local p = core:GetPlayer(s)
        list[#list + 1] = { id = s, name = GetPlayerName(s), char = p and p.character and (p.character.firstName .. ' ' .. p.character.lastName) or nil,
            ping = GetPlayerPing(s), staff = staffMode[s] == true, frozen = frozen[s] == true, downed = Player(s).state.downed == true }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    local perms = {}
    for _, k in ipairs({ 'players.kick', 'players.spectate', 'players.teleport', 'players.revive', 'players.freeze', 'warnings.write',
        'bans.temp', 'bans.write', 'inventory.read', 'items.give', 'economy.manage', 'server.announce', 'tickets.handle' }) do
        perms[k] = core:HasPermission(src, k) or nil
    end
    return { players = list, staffMode = staffMode[src] == true, perms = perms }
end)

-- ===== /report =====
local reports, lastReport, nextReport = {}, {}, 0

local function staffHandlers()
    local out = {}
    for _, sid in ipairs(GetPlayers()) do
        local s = tonumber(sid)
        if core:HasPermission(s, 'tickets.handle') then out[#out + 1] = s end
    end
    return out
end

local function openReportOf(src)
    for id, r in pairs(reports) do if r.src == src then return id end end
end

command('report', function(src, args)
    if src == 0 then return end
    local text = A.reportText(table.concat(args, ' '))
    if not text then return notify(src, 'Escreva o que aconteceu (5 a 200 letras). Ex.: /report fui morto sem motivo', 'error') end
    if openReportOf(src) then return notify(src, 'Você já tem um report aberto. Aguarde a staff.', 'error') end
    local now = os.time()
    if not A.canReport(lastReport[src], now) then return notify(src, 'Aguarde 2 minutos entre reports.', 'error') end
    lastReport[src] = now
    nextReport = nextReport + 1
    local id = nextReport
    local p = core:GetPlayer(src)
    reports[id] = { id = id, src = src, name = GetPlayerName(src), char = p and p.character and (p.character.firstName .. ' ' .. p.character.lastName) or '?',
        text = text, at = os.date('%H:%M'), by = nil }
    log('report_created', { src = src, report = id, text = text })
    if GetResourceState('spc_bridge') == 'started' then
        pcall(function() exports.spc_bridge:Publish('report.created', { id = id, src = src, name = reports[id].name, char = reports[id].char, text = text }) end)
    end
    local staff = staffHandlers()
    for _, s in ipairs(staff) do
        TriggerClientEvent('ox_lib:notify', s, { title = ('Report #%d — ID %d'):format(id, src), description = text, type = 'warning', duration = 15000 })
    end
    notify(src, #staff > 0 and ('Report #%d enviado. %d staff online foram avisados.'):format(id, #staff)
        or ('Report #%d registrado. Nenhum staff online agora; abra um ticket no Discord se for urgente.'):format(id), 'success')
end)

lib.callback.register('spc_admin:reports', function(src)
    if not core:HasPermission(src, 'tickets.handle') then return nil end
    local list = {}
    for _, r in pairs(reports) do list[#list + 1] = r end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end)

lib.callback.register('spc_admin:reportAction', function(src, id, action)
    if not core:HasPermission(src, 'tickets.handle') then return false end
    local r = reports[tonumber(id) or 0]; if not r then return false end
    if action == 'take' then
        r.by = GetPlayerName(src)
        log('report_taken', { src = r.src, actor = actorOf(src), report = r.id })
        notify(r.src, ('Um staff (%s) está atendendo seu report #%d.'):format(r.by, r.id), 'success')
        if staffMode[src] and GetPlayerName(r.src) then teleport(src, GetEntityCoords(GetPlayerPed(r.src))) end
    elseif action == 'close' then
        reports[r.id] = nil
        log('report_closed', { src = r.src, actor = actorOf(src), report = r.id })
        if GetPlayerName(r.src) then notify(r.src, ('Seu report #%d foi encerrado.'):format(r.id), 'inform') end
    else
        return false
    end
    return true
end)

AddEventHandler('playerDropped', function()
    local src = source
    frozen[src], lastReport[src] = nil, nil
    local id = openReportOf(src)
    if id then reports[id].text = reports[id].text .. ' (saiu do jogo)' end
end)

-- para outros recursos gravarem no audit_log (este recurso é o dono da tabela)
exports('Audit', function(staffSrc, action, target, before, after) audit(staffSrc, action, target, before, after) end)

AddEventHandler('playerDropped', function() staffMode[source] = nil end)
