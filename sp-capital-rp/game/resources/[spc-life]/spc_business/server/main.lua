-- Servidor das empresas v1. Dinheiro só pelo ledger; folha sai da conta da empresa. Spec: specs/empresas.md
local B = SPCBusiness
local core = exports.spc_core
local inv = exports.ox_inventory
local NOBODY = { spc_nobody = 0 }
local biz = {}          -- id → { id, name, type, owner, account, x,y,z, status, wages = {[g]=c}, members = {cid=grade} }
local duty = {}         -- src → { id, paidAt, lastMove, lastPos }
local paidToday, today = {}, os.date('%Y-%m-%d')

local function log(action, data, level) pcall(function() exports.spc_logs:Log('business', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Empresa', description = msg, type = kind or 'inform' }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end
local function dist(src, b) return #(pos(src) - vector3(b.x, b.y, b.z)) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end
local function moneyErr(e) return e == 'insufficient_funds' and 'Saldo insuficiente.' or 'Operação não concluída.' end
local function ref(b) return { type = 'business', id = tostring(b.id) } end
local function setDuty(src, v) Player(src).state:set('bizDuty', v, true) end

local function decodeWages(j)
    local w = {}
    local ok, t = pcall(json.decode, j or '{}')
    for g = 0, 3 do w[g] = (ok and type(t) == 'table' and tonumber(t[tostring(g)])) or B.DEFAULT_WAGES[g] end
    return w
end
local function encodeWages(w) local t = {} for g = 0, 3 do t[tostring(g)] = w[g] end return json.encode(t) end

local function registerStash(b) inv:RegisterStash('spc_biz_' .. b.id, b.name, B.STASH_SLOTS, B.STASH_WEIGHT, nil, NOBODY) end

local function load()
    biz = {}
    for _, r in ipairs(MySQL.query.await("SELECT * FROM businesses WHERE status <> 'closed'") or {}) do
        biz[r.id] = { id = r.id, name = r.name, type = r.type, owner = r.owner_citizenid, account = r.account_id and tonumber(r.account_id),
            x = r.x, y = r.y, z = r.z, status = r.status, wages = decodeWages(r.wages), members = {} }
        registerStash(biz[r.id])
    end
    for _, m in ipairs(MySQL.query.await('SELECT business_id, citizenid, grade FROM business_members') or {}) do
        if biz[m.business_id] then biz[m.business_id].members[m.citizenid] = m.grade end
    end
end

local function points()
    local out = {}
    for id, b in pairs(biz) do out[#out + 1] = { id = id, name = b.name, x = b.x, y = b.y, z = b.z } end
    return out
end
local function push() TriggerClientEvent('spc_business:points', -1, points()) end
lib.callback.register('spc_business:points', function() return points() end)

--- membro perto do ponto. Retorna b, c, grade
local function member(src, id, radius)
    local c = char(src); local b = biz[tonumber(id) or 0]
    if not c or not b then return nil end
    local g = b.members[c.citizenid]
    if g == nil or dist(src, b) > (radius or B.POINT_RADIUS) then return nil end
    return b, c, g
end

local function ownedTypes(cid)
    local t = {}
    for _, b in pairs(biz) do if b.owner == cid then t[#t + 1] = b.type end end
    return t
end

local function names(cids)
    local out = {}
    if #cids == 0 then return out end
    for _, r in ipairs(MySQL.query.await(('SELECT citizenid, first_name, last_name FROM characters WHERE citizenid IN (%s)'):format(('?,'):rep(#cids):sub(1, -2)), cids) or {}) do
        out[r.citizenid] = r.first_name .. ' ' .. r.last_name
    end
    return out
end

-- ===== painel =====
lib.callback.register('spc_business:info', function(src, id)
    local c = char(src); local b = biz[tonumber(id) or 0]
    if not c or not b or dist(src, b) > B.POINT_RADIUS then return nil end
    local g = b.members[c.citizenid]
    local out = { id = b.id, name = b.name, type = b.type, typeLabel = B.TYPES[b.type] and B.TYPES[b.type].label or b.type,
        status = b.status, grade = g, onDuty = duty[src] ~= nil and duty[src].id == b.id }
    if b.status == 'pending' and b.owner == c.citizenid then out.license = B.TYPES[b.type].license end
    if g and g >= 2 and b.status == 'active' then
        out.balance = core:GetBalance(b.account) or 0
        out.wages = b.wages
        local cids = {}
        for k in pairs(b.members) do cids[#cids + 1] = k end
        local nm = names(cids)
        out.members = {}
        for _, k in ipairs(cids) do
            if k ~= c.citizenid then out.members[#out.members + 1] = { citizenid = k, name = nm[k] or k, grade = b.members[k] } end
        end
        table.sort(out.members, function(a, z) return a.grade > z.grade end)
        out.near = {}
        for _, sid in ipairs(GetPlayers()) do
            local s = tonumber(sid)
            if s ~= src and #(pos(s) - pos(src)) <= 5.0 then
                local o = char(s)
                if o and b.members[o.citizenid] == nil then out.near[#out.near + 1] = { src = s, name = o.firstName .. ' ' .. o.lastName } end
            end
        end
    end
    return out
end)

lib.callback.register('spc_business:activate', function(src, id)
    local c = char(src); local b = biz[tonumber(id) or 0]
    if not c or not b or b.status ~= 'pending' or b.owner ~= c.citizenid or dist(src, b) > B.POINT_RADIUS then return { ok = false } end
    if b.activating then return { ok = false } end
    b.activating = true
    local fee = B.TYPES[b.type].license
    -- a conta abre ANTES de cobrar: ninguém paga e fica sem empresa. Se o pagamento falhar, a conta vazia é reaproveitada
    local acc = b.account or core:CreateAccount('business', b.id, 'business')
    if not acc then
        b.activating = nil
        log('account_failed', { id = b.id }, 'error')
        return { ok = false, error = 'O banco não abriu a conta da empresa. Nada foi cobrado; tente de novo.' }
    end
    if not b.account then
        b.account = acc
        MySQL.update.await('UPDATE businesses SET account_id = ? WHERE id = ?', { acc, b.id })
    end
    local ok, err = core:Charge(src, fee, 'SINK_FEE', 'business.license', ref(b))
    b.activating = nil
    if not ok then return { ok = false, error = moneyErr(err) } end
    MySQL.update.await("UPDATE businesses SET status = 'active' WHERE id = ?", { b.id })
    b.status, b.account = 'active', acc
    log('activated', { src = src, id = b.id, fee = fee, account = acc })
    return { ok = true }
end)

-- ===== ponto =====
lib.callback.register('spc_business:duty', function(src, id)
    local b, c, g = member(src, id)
    if not b or b.status ~= 'active' then return { ok = false } end
    if duty[src] and duty[src].id == b.id then
        duty[src] = nil
        setDuty(src, false)
        log('duty_off', { src = src, id = b.id })
        return { ok = true, on = false }
    end
    duty[src] = { id = b.id, paidAt = os.time(), lastMove = os.time(), lastPos = pos(src) }
    setDuty(src, b.id)
    log('duty_on', { src = src, id = b.id, grade = g, citizenid = c.citizenid })
    return { ok = true, on = true, wage = B.paycheck(b.wages, g) * 2 }
end)

local function payOne(src, st, now)
    local b = biz[st.id]
    local c = char(src)
    if GetPlayerPed(src) == 0 or not b or not c or b.members[c.citizenid] == nil or b.status ~= 'active' then
        duty[src] = nil
        return
    end
    local p = pos(src)
    if #(p - st.lastPos) > 1.0 then st.lastMove, st.lastPos = now, p end
    -- longe da empresa conta como parado
    if #(p - vector3(b.x, b.y, b.z)) > B.WORK_RADIUS then st.lastMove = math.min(st.lastMove, now - B.AFK_S - 1) end
    if now - st.paidAt < B.PAY_INTERVAL_S then return end
    st.paidAt = now
    local ok, why = B.canPay(st.lastMove, now, paidToday[c.citizenid])
    local cents = B.paycheck(b.wages, b.members[c.citizenid])
    if not ok then
        if why == 'afk' then notify(src, 'Sem salário neste período: parado ou longe da empresa.', 'warning') end
        log('payroll_skipped', { src = src, id = b.id, reason = why })
        return
    end
    if cents <= 0 then return end
    local paid, res = core:Transfer(b.account, c.bankAccountId, cents, 'business.payroll', ref(b), 'system')
    if paid then
        paidToday[c.citizenid] = (paidToday[c.citizenid] or 0) + B.PAY_INTERVAL_S
        notify(src, ('Salário de %s: %s.'):format(b.name, brl(cents)), 'success')
        log('payroll', { src = src, id = b.id, cents = cents, txId = res and res.txId })
    else
        notify(src, ('%s está sem saldo: salário não pago.'):format(b.name), 'error')
        local ownerSrc = core:GetSourceByCitizenId(b.owner)
        if ownerSrc then notify(ownerSrc, ('Conta de %s sem saldo para a folha de %s %s.'):format(b.name, c.firstName, c.lastName), 'error') end
        log('payroll_failed', { src = src, id = b.id, cents = cents, err = tostring(res) }, 'warn')
    end
end

CreateThread(function()
    while true do
        Wait(60000)
        local now = os.time()
        local d = os.date('%Y-%m-%d')
        if d ~= today then today, paidToday = d, {} end
        for src, st in pairs(duty) do payOne(src, st, now) end
    end
end)

-- ===== cobrança =====
lib.callback.register('spc_business:charge', function(src, target, cents, desc)
    local st = duty[src]; local b = st and biz[st.id]
    local c = char(src)
    target = tonumber(target)
    if not b or not c or b.members[c.citizenid] == nil or not target or target == src then return { ok = false } end
    local ok, net, tax = B.split(cents)
    if not ok then return { ok = false, error = 'Valor entre R$ 1 e R$ 50.000.' } end
    if GetPlayerPed(target) == 0 or #(pos(target) - pos(src)) > B.CHARGE_RADIUS + 1.0 then return { ok = false, error = 'O cliente precisa estar perto.' } end
    local tc = char(target); if not tc then return { ok = false } end
    desc = tostring(desc or ''):gsub('[<>]', ''):sub(1, 60)
    local okAsk, yes = pcall(lib.callback.await, 'spc_business:askPay', target, b.name, cents, desc)
    if not okAsk or not yes then return { ok = false, error = 'O cliente recusou.' } end
    if #(pos(target) - pos(src)) > B.CHARGE_RADIUS + 3.0 then return { ok = false, error = 'O cliente se afastou.' } end
    local okTx, res = core:Execute({ legs = {
        { from = { id = tc.bankAccountId }, to = { id = b.account }, amount = net, reason = 'business.sale', ref = ref(b) },
        { from = { id = tc.bankAccountId }, to = { system = 'SINK_TAX' }, amount = tax, reason = 'business.tax', ref = ref(b) },
    } }, 'char:' .. tc.citizenid)
    if not okTx then
        notify(target, 'Pagamento recusado: ' .. moneyErr(res), 'error')
        return { ok = false, error = 'Pagamento do cliente falhou.' }
    end
    notify(target, ('Você pagou %s para %s.'):format(brl(cents), b.name), 'success')
    log('sale', { src = src, id = b.id, customer = tc.citizenid, cents = cents, tax = tax, desc = desc, txId = res and res.txId })
    return { ok = true, net = net, tax = tax }
end)

-- ===== estoque, equipe, dinheiro =====
lib.callback.register('spc_business:stash', function(src, id)
    local b, _, g = member(src, id)
    if not b or b.status ~= 'active' or not B.can(g, 'stash') then return false end
    inv:forceOpenInventory(src, 'stash', 'spc_biz_' .. b.id)
    return true
end)

lib.callback.register('spc_business:hire', function(src, id, target, grade)
    local b, c, g = member(src, id)
    target, grade = tonumber(target), math.tointeger(tonumber(grade) or -1)
    if not b or b.status ~= 'active' or not target or not grade or not B.canManage(g, nil, grade) then return { ok = false, error = 'Sem permissão.' } end
    if GetPlayerPed(target) == 0 or #(pos(target) - pos(src)) > 5.0 then return { ok = false } end
    local o = char(target); if not o or b.members[o.citizenid] ~= nil then return { ok = false } end
    local n = 0 for _ in pairs(b.members) do n = n + 1 end
    if n >= B.MAX_MEMBERS then return { ok = false, error = ('Máximo de %d membros.'):format(B.MAX_MEMBERS) } end
    MySQL.insert.await('INSERT INTO business_members (business_id, citizenid, grade) VALUES (?, ?, ?)', { b.id, o.citizenid, grade })
    b.members[o.citizenid] = grade
    notify(target, ('Você foi contratado(a) em %s como %s.'):format(b.name, B.GRADES[grade]), 'success')
    log('hire', { src = src, id = b.id, by = c.citizenid, citizenid = o.citizenid, grade = grade })
    return { ok = true }
end)

lib.callback.register('spc_business:setGrade', function(src, id, cid, grade)
    local b, c, g = member(src, id)
    if not b or type(cid) ~= 'string' or cid == c.citizenid then return { ok = false } end
    local cur = b.members[cid]
    if cur == nil then return { ok = false } end
    if grade == 'fire' then
        if not B.canManage(g, cur, nil) then return { ok = false, error = 'Sem permissão.' } end
        MySQL.update.await('DELETE FROM business_members WHERE business_id = ? AND citizenid = ?', { b.id, cid })
        b.members[cid] = nil
        local s = core:GetSourceByCitizenId(cid)
        if s then
            notify(s, ('Você foi desligado(a) de %s.'):format(b.name), 'error')
            if duty[s] and duty[s].id == b.id then duty[s] = nil setDuty(s, false) end
        end
        log('fire', { src = src, id = b.id, by = c.citizenid, citizenid = cid })
        return { ok = true }
    end
    grade = math.tointeger(tonumber(grade) or -1)
    if not grade or not B.can(g, 'promote') or not B.canManage(g, cur, grade) then return { ok = false, error = 'Sem permissão.' } end
    MySQL.update.await('UPDATE business_members SET grade = ? WHERE business_id = ? AND citizenid = ?', { grade, b.id, cid })
    b.members[cid] = grade
    log('grade', { src = src, id = b.id, citizenid = cid, grade = grade })
    return { ok = true }
end)

lib.callback.register('spc_business:setWage', function(src, id, grade, perHourReais)
    local b, _, g = member(src, id)
    grade = math.tointeger(tonumber(grade) or -1)
    local cents = math.tointeger(math.floor((tonumber(perHourReais) or -1) * 100))
    if not b or not B.can(g, 'wages') or not grade or grade < 0 or grade > 3 or not B.validWage(cents) then
        return { ok = false, error = ('Salário entre %s e %s por hora (ou 0).'):format(brl(B.WAGE_MIN), brl(B.WAGE_MAX)) }
    end
    b.wages[grade] = cents
    MySQL.update.await('UPDATE businesses SET wages = ? WHERE id = ?', { encodeWages(b.wages), b.id })
    log('wage', { src = src, id = b.id, grade = grade, cents = cents })
    return { ok = true }
end)

lib.callback.register('spc_business:move', function(src, id, dir, reais)
    local b, c, g = member(src, id)
    local cents = math.tointeger(math.floor((tonumber(reais) or 0) * 100))
    if not b or b.status ~= 'active' or not cents or cents < 100 then return { ok = false } end
    local ok, res
    if dir == 'deposit' and B.can(g, 'deposit') then
        ok, res = core:Transfer(c.bankAccountId, b.account, cents, 'business.deposit', ref(b), 'char:' .. c.citizenid)
    elseif dir == 'withdraw' and B.can(g, 'withdraw') then
        ok, res = core:Transfer(b.account, c.bankAccountId, cents, 'business.withdraw', ref(b), 'char:' .. c.citizenid)
    else
        return { ok = false, error = 'Sem permissão.' }
    end
    if not ok then return { ok = false, error = moneyErr(res) } end
    log(dir, { src = src, id = b.id, cents = cents, citizenid = c.citizenid, txId = res and res.txId })
    return { ok = true }
end)

-- ===== staff =====
local function typeList()
    local types = {}
    for k in pairs(B.TYPES) do types[#types + 1] = k end
    table.sort(types)
    return table.concat(types, ', ')
end

local function create(src, args)
    local typ, owner, name = args.a, tonumber(args.b), args.resto
    local oc = owner and char(owner)
    if not B.TYPES[typ] or not oc or not B.validName(name) then
        return notify(src, 'Use: /empresa criar <tipo> <id do dono> <nome>. Tipos: ' .. typeList(), 'error')
    end
    local ok, why = B.canOpen(ownedTypes(oc.citizenid), typ)
    if not ok then return notify(src, why == 'max' and 'Essa pessoa já tem 2 empresas.' or 'Essa pessoa já tem uma empresa desse tipo.', 'error') end
    local v = pos(src)
    local id = MySQL.insert.await('INSERT INTO businesses (name, type, owner_citizenid, x, y, z, wages) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { name, typ, oc.citizenid, v.x, v.y, v.z, encodeWages(B.DEFAULT_WAGES) })
    MySQL.insert.await('INSERT INTO business_members (business_id, citizenid, grade) VALUES (?, ?, ?)', { id, oc.citizenid, B.OWNER })
    biz[id] = { id = id, name = name, type = typ, owner = oc.citizenid, x = v.x, y = v.y, z = v.z, status = 'pending',
        wages = decodeWages(nil), members = { [oc.citizenid] = B.OWNER } }
    registerStash(biz[id])
    push()
    pcall(function() exports.spc_admin:Audit(src, 'business_create', oc.citizenid, nil, { id = id, type = typ, name = name }) end)
    log('create', { src = src, id = id, type = typ, name = name, owner = oc.citizenid })
    notify(src, ('Empresa #%d criada (pendente). O dono paga a licença no ponto.'):format(id), 'success')
    notify(owner, ('Sua empresa "%s" foi aprovada! Vá ao ponto (no mapa) e pague a licença de %s.'):format(name, brl(B.TYPES[typ].license)), 'success')
end

local function close(src, args)
    local id = tonumber(args.a); local b = id and biz[id]
    local reason = ((args.b or '') .. ' ' .. (args.resto or '')):gsub('^%s+', ''):gsub('%s+$', '')
    if not b or #reason < 3 then return notify(src, 'Use: /empresa fechar <id> <motivo>', 'error') end
    -- o saldo da empresa vai para a conta pessoal do dono (decisão do dono, 23/12), mesmo com ele offline
    local moved, txId = 0, nil
    local bal = b.account and core:GetBalance(b.account) or 0
    if bal > 0 then
        local ownerAcc = MySQL.scalar.await([[SELECT b.id FROM characters c JOIN bank_accounts b
            ON b.owner_type = 'character' AND b.owner_id = c.id AND b.kind = 'checking' WHERE c.citizenid = ?]], { b.owner })
        if not ownerAcc then return notify(src, 'Conta do dono não encontrada; a empresa não foi fechada.', 'error') end
        local okTx, res = core:Execute({ legs = { { from = { id = b.account }, to = { id = tonumber(ownerAcc) }, amount = bal,
            reason = 'business.close', ref = ref(b) } } }, 'staff:' .. tostring(src))
        if not okTx then return notify(src, 'Não deu para passar o saldo ao dono; a empresa não foi fechada.', 'error') end
        moved, txId = bal, res and res.txId
    end
    MySQL.update.await("UPDATE businesses SET status = 'closed' WHERE id = ?", { id })
    for s, st in pairs(duty) do if st.id == id then duty[s] = nil setDuty(s, false) end end
    biz[id] = nil
    push()
    pcall(function() exports.spc_admin:Audit(src, 'business_close', b.owner, { id = id, name = b.name }, { reason = reason }) end)
    log('close', { src = src, id = id, reason = reason, moved = moved, txId = txId }, 'warn')
    notify(src, ('Empresa #%d fechada. Saldo passado ao dono: %s.'):format(id, brl(moved)), 'success')
end

lib.addCommand('empresa', { help = 'Empresas: criar <tipo> <id do dono> <nome> | fechar <id> <motivo>', params = {
    { name = 'acao', type = 'string' }, { name = 'a', type = 'string', optional = true }, { name = 'b', type = 'string', optional = true },
    { name = 'resto', type = 'longString', optional = true } } },
function(src, args)
    if not core:HasPermission(src, 'orgs.manage') then return notify(src, 'Sem permissão.', 'error') end
    if args.acao == 'criar' then create(src, args)
    elseif args.acao == 'fechar' then close(src, args)
    else notify(src, 'Use: /empresa criar <tipo> <id do dono> <nome> | /empresa fechar <id> <motivo>', 'error') end
end)

AddEventHandler('playerDropped', function() duty[source] = nil end)

exports('GetDuty', function(src) return duty[src] and duty[src].id end)
-- dados públicos de uma empresa (para outros sistemas, ex.: oficina no spc_mechanic)
exports('GetBusiness', function(id)
    local b = biz[tonumber(id)]
    return b and { id = b.id, name = b.name, type = b.type, x = b.x, y = b.y, z = b.z, status = b.status } or nil
end)

CreateThread(function()
    load()
    push()
end)
