-- Integração dos sistemas da cidade: dinheiro de empresas, imóveis, crime e cassino; prisão, custódia e caído.
local results = { passed = 0, failed = 0, failures = {} }
local function it(name, fn)
    local ok, err = pcall(fn)
    if ok then results.passed = results.passed + 1
    else results.failed = results.failed + 1; table.insert(results.failures, name .. ': ' .. tostring(err)) end
end
local function eq(a, b, msg) if a ~= b then error((msg or '') .. ' esperado ' .. tostring(b) .. ', obtido ' .. tostring(a), 2) end end
local function truthy(v, msg) if not v then error(tostring(msg or 'esperado verdadeiro'), 2) end return v end
local DB, X = SPC.DB, exports.spc_core
local function cb(name, ...) return Fake.callbacks[name](...) end
local function later(s) Fake.now = Fake.now + 5000; Fake.shift = Fake.shift + (s or 0) end

DB.update("INSERT INTO accounts (discord_id, whitelist_status) VALUES ('dcity60','approved'),('dcity61','approved'),('dcity62','approved')")
local function enter(src, first)
    Fake.identifiers[src] = { license = 'license:lcity' .. src, discord = 'discord:dcity' .. src }
    Fake.tokens[src] = {}
    Fake.emit('playerConnecting', src, 'J', nil, { defer = function() end, update = function() end, done = function() end })
    Fake.emit('playerJoining', src)
    local r = cb('spc_core:characters:create', src, { firstName = first, lastName = 'Lima', birthdate = '1990-05-05', gender = 'f' })
    assert(r.ok, r.error)
    SPC.Limiter:clear(src .. ':')
    assert(cb('spc_core:characters:select', src, r.citizenid).ok)
    return r.citizenid
end
local A, B, COP = 60, 61, 62
local cidA, cidB = enter(A, 'Ana'), enter(B, 'Beto')
enter(COP, 'Carla')
local function acc(src) return SPC.Players.get(src).character.bankAccountId end
local function bal(id) return DB.int(DB.scalar('SELECT balance FROM bank_accounts WHERE id = ?', { id })) end
local function give(src, cents) assert(X:Pay(src, cents, 'MINT_STAFF', 'test.grant', { type = 'test', id = '1' })) end
local function sys(account) return DB.int(DB.scalar('SELECT COALESCE(SUM(amount), 0) FROM ledger_entries WHERE system_account = ?', { account })) end
local function at(src, p) Fake.coords[src] = { x = p.x, y = p.y, z = p.z } end
local realPerm = Fake.exportsTable.HasPermission
local function asStaff(fn) Fake.exportsTable.HasPermission = function() return true end; local ok, e = pcall(fn); Fake.exportsTable.HasPermission = realPerm; if not ok then error(e, 0) end end

-- ===== CPF = ID da cidade =====
it('CPF mostrado é o ID da conta', function() eq(X:GetPlayer(A).character.cpf, tostring(X:GetPlayer(A).accountId)) end)

it('não cria personagem com outro já em jogo', function()
    SPC.Limiter:clear(A .. ':')
    eq(cb('spc_core:characters:create', A, { firstName = 'Outra', lastName = 'Lima', birthdate = '1990-05-05', gender = 'f' }).error, 'already_loaded')
end)

-- ===== partições do ledger =====
it('partições: cria as que faltam uma vez só e o dinheiro continua lá', function()
    local before = DB.int(DB.scalar('SELECT COUNT(*) FROM ledger_entries'))
    eq(SPC.Partitions.ensure(2027, 2), 2); eq(SPC.Partitions.ensure(2027, 2), 0)
    eq(DB.int(DB.scalar('SELECT COUNT(*) FROM ledger_entries')), before)
end)

-- ===== empresas =====
local bizId, bizAcc
it('empresa: sem saldo não cobra; a conta aberta é reaproveitada; paga e ativa', function()
    at(A, { x = 10, y = 10, z = 30 })
    asStaff(function() Fake.cmds.empresa(A, { acao = 'criar', a = 'restaurante', b = tostring(A), resto = 'Pastel da Ana' }) end)
    bizId = truthy(DB.int(DB.scalar('SELECT id FROM businesses WHERE owner_citizenid = ?', { cidA })))
    local b0 = bal(acc(A))
    eq(cb('spc_business:activate', A, bizId).ok, false); eq(bal(acc(A)), b0)
    bizAcc = truthy(DB.int(DB.scalar('SELECT account_id FROM businesses WHERE id = ?', { bizId })))
    give(A, 9000000)
    local r = cb('spc_business:activate', A, bizId); truthy(r.ok, r.error)
    eq(bal(acc(A)), b0 + 1000000)
    eq(DB.int(DB.scalar('SELECT account_id FROM businesses WHERE id = ?', { bizId })), bizAcc)
    eq(DB.int(DB.scalar("SELECT COUNT(*) FROM bank_accounts WHERE owner_type = 'business' AND owner_id = ?", { bizId })), 1)
    eq(cb('spc_business:activate', A, bizId).ok, false, 'não cobra duas vezes')
end)
it('empresa: venda separa o imposto; recusa e falta de saldo não mexem em nada', function()
    at(B, { x = 11, y = 10, z = 30 })
    truthy(cb('spc_business:duty', A, bizId).ok)
    Fake.answer['spc_business:askPay'] = false
    local b0 = bal(acc(B))
    eq(cb('spc_business:charge', A, B, 100000, 'pastel').ok, false); eq(bal(acc(B)), b0)
    Fake.answer['spc_business:askPay'] = true
    eq(cb('spc_business:charge', A, B, 5000000, 'caro').ok, false); eq(bal(acc(B)), b0); eq(bal(bizAcc), 0)
    local tax0 = sys('SINK_TAX')
    local r = cb('spc_business:charge', A, B, 100000, 'pastel'); truthy(r.ok, r.error)
    eq(bal(acc(B)), b0 - 100000); eq(bal(bizAcc), 94000); eq(sys('SINK_TAX') - tax0, 6000)
end)
it('empresa: folha sai da conta da empresa; sem saldo ninguém recebe', function()
    truthy(cb('spc_business:move', A, bizId, 'deposit', 5000).ok); eq(bal(bizAcc), 594000)
    truthy(cb('spc_business:hire', A, bizId, B, 1).ok)
    truthy(cb('spc_business:duty', B, bizId).ok)
    local b0, e0 = bal(acc(B)), bal(bizAcc)
    local function payday()
        Fake.coords[B].x = Fake.coords[B].x == 11 and 13 or 11
        Fake.shift = Fake.shift + 1801
        Fake.spin(Fake.bizPayroll, 1)
    end
    payday(); eq(bal(acc(B)) - b0, 175000); eq(e0 - bal(bizAcc), 175000)
    truthy(cb('spc_business:move', A, bizId, 'withdraw', bal(bizAcc) // 100).ok)
    local b1 = bal(acc(B)); payday(); eq(bal(acc(B)), b1); eq(bal(bizAcc), 0)
end)
it('empresa: funcionário não saca', function() eq(cb('spc_business:move', B, bizId, 'withdraw', 1).ok, false) end)
it('empresa: fechar pela staff passa o saldo inteiro ao dono', function()
    truthy(cb('spc_business:move', A, bizId, 'deposit', 300).ok)
    local a0, e0 = bal(acc(A)), bal(bizAcc)
    truthy(e0 > 0)
    asStaff(function() Fake.cmds.empresa(A, { acao = 'fechar', a = tostring(bizId), b = 'teste', resto = 'de fechamento' }) end)
    eq(bal(bizAcc), 0); eq(bal(acc(A)) - a0, e0)
    eq(DB.scalar('SELECT status FROM businesses WHERE id = ?', { bizId }), 'closed')
end)

-- ===== imóveis =====
local H = SPCHousing
it('imóvel: sem saldo a reserva é desfeita; compra, revenda a 60% e fica livre', function()
    at(A, { x = 50, y = 50, z = 30 })
    asStaff(function() Fake.cmds.imovel(A, { acao = 'criar', arg = 'low', rotulo = 'Teste' }) end)
    local id = truthy(DB.int(DB.scalar("SELECT id FROM properties WHERE label = 'Teste'")))
    local b0 = bal(acc(A))
    eq(cb('spc_housing:buy', A, id, 'owned').ok, false); eq(bal(acc(A)), b0)
    eq(DB.scalar('SELECT owner_citizenid FROM properties WHERE id = ?', { id }), nil)
    give(A, H.TIERS.low.price)
    local r = cb('spc_housing:buy', A, id, 'owned'); truthy(r.ok, r.error); eq(bal(acc(A)), b0)
    eq(DB.scalar('SELECT mode FROM properties WHERE id = ?', { id }), 'owned')
    at(B, { x = 50, y = 50, z = 30 }); eq(cb('spc_housing:buy', B, id, 'owned').ok, false, 'já tem dono')
    eq(cb('spc_housing:sell', B, id).ok, false, 'só o dono vende')
    truthy(cb('spc_housing:sell', A, id).ok); eq(bal(acc(A)), b0 + H.sellBack('low'))
    eq(cb('spc_housing:sell', A, id).ok, false, 'não vende duas vezes'); eq(bal(acc(A)), b0 + H.sellBack('low'))
end)
it('imóvel: aluguel cobra, renova e respeita 28 dias', function()
    local id = DB.int(DB.scalar("SELECT id FROM properties WHERE label = 'Teste'"))
    local b0 = bal(acc(A))
    local r = cb('spc_housing:buy', A, id, 'rented'); truthy(r.ok, r.error)
    for _ = 1, 3 do truthy(cb('spc_housing:renew', A, id).ok) end
    eq(cb('spc_housing:renew', A, id).ok, false)
    eq(b0 - bal(acc(A)), 4 * H.TIERS.low.rent)
end)

-- ===== crime =====
local C = SPCCrime
it('doleiro: 40% de taxa, teto diário, mochila e banco batem', function()
    at(B, C.FENCE); Fake.inv[B] = { dirty_money = 30000 }
    local b0, m0 = bal(acc(B)), sys('MINT_CRIME')
    eq(cb('spc_crime:launder', B, 999).ok, false)
    local r = cb('spc_crime:launder', B, 20000); truthy(r.ok, r.error)
    eq(Fake.inv[B].dirty_money, 10000); eq(bal(acc(B)) - b0, 1200000); eq(m0 - sys('MINT_CRIME'), 1200000)
    eq(cb('spc_crime:launder', B, 5001).ok, false, 'teto do dia'); eq(Fake.inv[B].dirty_money, 10000)
    eq(cb('spc_crime:launder', A, 1000).ok, false, 'longe do doleiro')
end)
it('grampo: dinheiro vivo sai pelo ledger', function()
    Fake.inv[B].money = 400
    local v0, s0 = sys('CASH_VAULT'), sys('SINK_SHOP')
    truthy(cb('spc_crime:buyLockpick', B).ok)
    eq(Fake.inv[B].money, 50); eq(Fake.inv[B].lockpick, 1); eq(v0 - sys('CASH_VAULT'), 35000); eq(sys('SINK_SHOP') - s0, 35000)
    eq(cb('spc_crime:buyLockpick', B).ok, false, 'sem dinheiro'); eq(Fake.inv[B].money, 50)
end)
it('roubo a loja: exige 2 policiais; paga só dinheiro sujo, uma vez', function()
    at(B, C.STORES[1])
    eq(cb('spc_crime:robStart', B).ok, false)
    X:SetState(COP, 'duty', 'pmc'); X:SetState(A, 'duty', 'pciv')
    local b0, d0 = bal(acc(B)), Fake.inv[B].dirty_money
    truthy(cb('spc_crime:robStart', B).ok); truthy(cb('spc_crime:robPick', B, true).ok)
    eq(cb('spc_crime:robDone', B).ok, false, 'rápido demais')
    X:SetState(A, 'duty', nil); X:SetState(COP, 'duty', nil)
    eq(Fake.inv[B].dirty_money, d0); eq(bal(acc(B)), b0)
end)

-- ===== cassino =====
local K = SPCCasino
it('cassino: compra e troca de fichas batem com o banco; teto diário', function()
    at(A, K.CASHIER); Fake.inv[A] = Fake.inv[A] or {}
    give(A, 10000000)
    local b0 = bal(acc(A))
    truthy(cb('spc_casino:buy', A, 1000).ok); eq(b0 - bal(acc(A)), 100000); eq(Fake.inv[A].casino_chip, 1000)
    eq(cb('spc_casino:buy', A, 49001).ok, false, 'passa de R$ 50 mil no dia')
    truthy(cb('spc_casino:sell', A, 400).ok); eq(bal(acc(A)), b0 - 60000); eq(Fake.inv[A].casino_chip, 600)
    eq(cb('spc_casino:sell', A, 601).ok, false); eq(bal(acc(A)), b0 - 60000)
end)
it('cassino: cada rodada muda as fichas exatamente por aposta e prêmio, sem tocar no banco', function()
    at(A, K.DEALER)
    local b0 = bal(acc(A))
    for _ = 1, 40 do
        local have = Fake.inv[A].casino_chip
        if have < 10 then break end
        later()
        local r = cb('spc_casino:roulette', A, { kind = 'red' }, 10); truthy(r.ok, r.error)
        eq(Fake.inv[A].casino_chip, have - 10 + r.prize)
    end
    eq(cb('spc_casino:roulette', A, { kind = 'red' }, -5).ok, false); eq(bal(acc(A)), b0)
end)

-- ===== eventos / caído =====
it('evento: IsJoined só para quem está inscrito num evento aberto', function()
    eq(exports.spc_events:IsJoined(B), false)
    asStaff(function() Fake.cmds.evento(A, { acao = 'criar' }, 'evento criar Festa') end)
    Fake.cmds.participar(B); eq(exports.spc_events:IsJoined(B), true); eq(exports.spc_events:IsJoined(A), false)
    asStaff(function() Fake.cmds.evento(A, { acao = 'encerrar' }) end)
    eq(exports.spc_events:IsJoined(B), false)
end)
it('caído: Down derruba uma vez e avisa o cliente; quem está caído não é preso', function()
    eq(exports.spc_ems:Down(999, 'x'), false)
    local n = #Fake.clientEvents
    eq(exports.spc_ems:Down(B, 'zancudo.death'), true); eq(X:GetState(B, 'downed'), true)
    local told = false
    for i = n + 1, #Fake.clientEvents do if Fake.clientEvents[i].name == 'spc_ems:forceDown' and Fake.clientEvents[i].src == B then told = true end end
    truthy(told); eq(exports.spc_ems:Down(B, 'x'), false)
    eq(exports.spc_police:Arrest(B, { articles = { 606 }, reason = 'x' }), false)
    Fake.emit('spc_admin:server:revive', 0, B); eq(X:GetState(B, 'downed'), false)
end)

-- ===== prisão externa e custódia =====
local function jailMin(cid) return DB.int(DB.scalar('SELECT jail_minutes FROM characters WHERE citizenid = ?', { cid })) end
local function lastRecord(cid) return DB.single('SELECT sentence_months, fine, officer_cid FROM criminal_records WHERE citizenid = ? ORDER BY id DESC LIMIT 1', { cid }) end
it('Arrest 606: 10 meses e R$ 10.000, sem atenuante de réu primário; não prende duas vezes', function()
    give(B, 5000000); Fake.buckets[B] = 40061
    local b0 = bal(acc(B))
    eq(exports.spc_police:Arrest(B, { articles = { 9999 }, reason = 'x' }), false, 'artigo inexistente')
    eq(exports.spc_police:Arrest(B, { articles = { 606 }, reason = 'Invasão do Fort Zancudo' }), true)
    eq(jailMin(cidB), 10); eq(b0 - bal(acc(B)), 1000000); eq(Fake.buckets[B], 0); eq(X:GetState(B, 'jailed'), true)
    eq(lastRecord(cidB).officer_cid, SPCPolice.SYSTEM_OFFICER)
    eq(exports.spc_police:Arrest(B, { articles = { 606 }, reason = 'x' }), false)
    truthy(exports.spc_police:Release(B)); eq(jailMin(cidB), 0)
end)
it('Deliver sem policial jogador: 15 meses na hora, para invasor e agressor', function()
    eq(exports.spc_police:Deliver(B, { articles = { 606 }, reason = 'Invasão' }), 'jailed'); eq(jailMin(cidB), 15)
    truthy(exports.spc_police:Release(B))
    eq(exports.spc_police:Deliver(B, { articles = { 401, 104 }, reason = 'Agrediu soldado' }), 'jailed'); eq(jailMin(cidB), 15)
    eq(DB.int(lastRecord(cidB).fine), 800000); truthy(exports.spc_police:Release(B))
end)
it('Deliver com policial: espera algemado na delegacia; ninguém atende em 10 min → 15 meses', function()
    X:SetState(COP, 'duty', 'pmc')
    eq(exports.spc_police:Deliver(B, { articles = { 606 }, reason = 'Invasão' }), 'custody')
    eq(X:GetState(B, 'handcuffed'), true); eq(Fake.coords[B].x, SPCPolice.STATION.x); eq(jailMin(cidB), 0)
    SPCPoliceCustodyTick(os.time()); eq(jailMin(cidB), 0)
    SPCPoliceCustodyTick(os.time() + 601); eq(jailMin(cidB), 15); eq(X:GetState(B, 'handcuffed'), false)
    truthy(exports.spc_police:Release(B))
end)
it('custódia: policial prende pelo menu e a prisão automática não repete', function()
    eq(exports.spc_police:Deliver(B, { articles = { 606 }, reason = 'Invasão' }), 'custody')
    at(COP, SPCPolice.STATION)
    local r = cb('spc_police:jail', COP, B, { '606' }, {}); truthy(r.ok, r.error); eq(r.months, 10)
    SPCPoliceCustodyTick(os.time() + 601); eq(jailMin(cidB), 10); truthy(exports.spc_police:Release(B))
end)
it('custódia: sair do jogo não escapa; ao voltar, 15 meses', function()
    eq(exports.spc_police:Deliver(B, { articles = { 606 }, reason = 'Invasão' }), 'custody')
    truthy(Fake.kvp['custody:' .. cidB])
    local n = #Fake.threads
    Fake.emit('spc_core:server:characterLoaded', 0, B, cidB)
    for i = n + 1, #Fake.threads do Fake.spin(Fake.threads[i], 1) end
    eq(jailMin(cidB), 15); eq(Fake.kvp['custody:' .. cidB], nil); truthy(exports.spc_police:Release(B))
    X:SetState(COP, 'duty', nil)
end)
it('multa sem placa grava certo no banco', function()
    truthy(exports.spc_police:IssueFine(B, 10000, 'Teste de multa'))
    eq(DB.scalar('SELECT reason FROM fines WHERE citizenid = ? ORDER BY id DESC LIMIT 1', { cidB }), 'Teste de multa')
end)

it('reconciliação zerada depois de tudo', function()
    eq(#DB.query([[SELECT b.id FROM bank_accounts b LEFT JOIN ledger_entries e ON e.account_id = b.id
        GROUP BY b.id, b.balance HAVING b.balance <> COALESCE(SUM(e.amount), 0)]]), 0)
    eq(#DB.query('SELECT tx_id FROM ledger_entries GROUP BY tx_id HAVING SUM(amount) <> 0'), 0)
end)
return results
