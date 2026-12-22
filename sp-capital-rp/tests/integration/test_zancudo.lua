-- Integração do Projeto ET (spc_zancudo) sobre spc_core real e MariaDB real.
local results = { passed = 0, failed = 0, failures = {} }
local function it(name, fn)
    local ok, err = pcall(fn)
    if ok then results.passed = results.passed + 1
    else results.failed = results.failed + 1; table.insert(results.failures, name .. ': ' .. tostring(err)) end
end
local function eq(a, b, msg) if a ~= b then error((msg or '') .. ' esperado ' .. tostring(b) .. ', obtido ' .. tostring(a), 2) end end
local function truthy(v, msg) if not v then error(msg or 'esperado verdadeiro', 2) end end
local DB, Cfg, S = SPC.DB, SPCZ.Config, SPCZ.State
local function at(p, dx) return { x = p.x + (dx or 0), y = p.y, z = p.z } end
local function lastClient(name, src)
    for i = #Fake.clientEvents, 1, -1 do
        local e = Fake.clientEvents[i]
        if e.name == name and (src == nil or e.src == src) then return e end
    end
end
local function skip(ms) Fake.now = Fake.now + ms end

DB.update("INSERT INTO accounts (discord_id, whitelist_status) VALUES ('d60','approved')")
Fake.identifiers[60] = { license = 'license:l60', discord = 'discord:d60' }
Fake.tokens[60] = {}
Fake.emit('playerConnecting', 60, 'J', nil, { defer = function() end, update = function() end, done = function() end })
Fake.emit('playerJoining', 60)
local cid = Fake.callbacks['spc_core:characters:create'](60, { firstName = 'Dante', lastName = 'Moura', birthdate = '1988-08-08', gender = 'm' }).citizenid
SPC.Limiter:clear('60:')
assert(Fake.callbacks['spc_core:characters:select'](60, cid).ok)
local charId = SPC.Players.get(60).character.id
local acc = SPC.Players.get(60).character.bankAccountId
local function bal() return DB.int(DB.scalar('SELECT balance FROM bank_accounts WHERE id = ?', { acc })) end
local function captureRow() return DB.single('SELECT id, status, night, captured_by FROM zancudo_captures WHERE character_id = ? ORDER BY id DESC LIMIT 1', { charId }) end

-- Pistas ---------------------------------------------------------------------
it('pista longe é recusada', function()
    Fake.coords[60] = { x = 0, y = 0, z = 0 }
    eq(SPCZ.findClue(60, 'flyer_centro').error, 'too_far')
    eq(SPCZ.findClue(60, 'inexistente').error, 'invalid_clue')
end)

it('pista perto é registrada uma vez e conta o total', function()
    Fake.coords[60] = at(Cfg.Clues.flyer_centro.coords, 1)
    local r = SPCZ.findClue(60, 'flyer_centro')
    truthy(r.ok); eq(r.found, 1); eq(r.total, 10); truthy(r.text:find('ALIENÍGENAS NO FORT ZANCUDO'))
    eq(SPCZ.findClue(60, 'flyer_centro').found, 1, 'não duplica')
end)

it('terceira pista libera a primeira dica', function()
    Fake.coords[60] = at(Cfg.Clues.flyer_litoral.coords); SPCZ.findClue(60, 'flyer_litoral')
    Fake.coords[60] = at(Cfg.Clues.lousa.coords)
    local r = SPCZ.findClue(60, 'lousa')
    eq(r.found, 3); truthy(r.hint and r.hint:find('hangares'), r.hint); truthy(r.text:find('PLANEJAMENTO PROS ETs'))
end)

-- Escotilha e avistamento -------------------------------------------------------------
it('escotilha: longe recusa; perto leva ao subsolo', function()
    Fake.coords[60] = { x = 0, y = 0, z = 0 }
    eq(SPCZ.enterHatch(60).error, 'too_far')
    Fake.coords[60] = at(Cfg.Hatch)
    truthy(SPCZ.enterHatch(60).ok)
    eq(Fake.states[60].zancudoUnder, true)
    eq(Fake.coords[60].x, Cfg.Underground.Arrival.x)
end)

it('avistado no subsolo: alarme para todos e perseguição para ele', function()
    local r = SPCZ.spotted(60)
    truthy(r.ok); eq(r.alarm, true); eq(r.chase, true)
    eq(lastClient('spc_zancudo:client:alarm', -1).args[1], Cfg.Alarm.SirenMs)
    eq(lastClient('spc_zancudo:client:chase', 60).args[1].underground, true)
    eq(Fake.states[60].zancudoChased, true)
    eq(SPCZ.spotted(60).error, 'busy')
end)

it('no subsolo não existe fuga por distância', function()
    SPCZ.checkChases(120000)
    truthy(S.chases[60], 'continua perseguido')
end)

it('captura exige perseguição e captor válido', function()
    eq(SPCZ.capture(60, 'policia').error, 'invalid_captor')
end)

it('capturado por alienígena: sala isolada, registro ativo no banco', function()
    truthy(SPCZ.capture(60, 'alien').ok)
    local row = captureRow()
    eq(row.status, 'active'); eq(row.captured_by, 'alien'); eq(DB.int(row.night), 1)
    eq(Fake.buckets[60], Cfg.Interrogation.BucketBase + 60)
    eq(Fake.coords[60].x, Cfg.Interrogation.Room.x)
    local ev = lastClient('spc_zancudo:client:interrogation', 60).args[1]
    eq(ev.by, 'alien'); eq(ev.fresh, true); eq(ev.session, 'drip'); eq(ev.ransom, 100000)
    eq(Fake.states[60].zancudoChased, false); eq(Fake.states[60].zancudoUnder, false)
    eq(SPCZ.capture(60, 'alien').error, 'not_chased', 'não captura de novo')
end)

it('resgate sem saldo é recusado e ele continua preso', function()
    eq(SPCZ.payRansom(60).error, 'insufficient_funds')
    truthy(S.captures[60]); eq(captureRow().status, 'active')
end)

it('pagar R$ 100.000 solta na estrada e sai do saldo pelo ledger', function()
    SPC.Ledger.pay(60, 12000000, 'MINT_EVENT', 'event.prize', nil, 'test')
    local before = bal()
    local r = SPCZ.payRansom(60)
    truthy(r.ok, r.error)
    eq(bal(), before - 10000000)
    eq(captureRow().status, 'paid'); eq(Fake.buckets[60], 0)
    eq(Fake.coords[60].x, Cfg.ReleasePoint.x)
    eq(DB.int(DB.scalar("SELECT COUNT(*) FROM ledger_entries WHERE reason = 'zancudo.ransom' AND system_account = 'SINK_FEE'")), 1)
    eq(SPCZ.payRansom(60).error, 'not_captured')
end)

-- Exército, 3 noites e morte -------------------------------------------------------------
it('perseguido na superfície e capturado pelo exército', function()
    skip(Cfg.Alarm.CooldownMs + 1)
    Fake.coords[60] = at(Cfg.Base, 50)
    truthy(SPCZ.spotted(60).chase)
    truthy(SPCZ.capture(60, 'army').ok)
    eq(captureRow().captured_by, 'army')
end)

it('desconectar não escapa: ao recarregar volta para a sala na mesma noite', function()
    skip(Cfg.NightMinutes * 60000 + 1); SPCZ.checkCaptures() -- vai para a noite 2
    eq(DB.int(captureRow().night), 2)
    S.captures[60] = nil; Fake.buckets[60] = 0           -- simula a saída
    Fake.emit('spc_core:server:characterLoaded', 0, 60) -- volta
    truthy(S.captures[60]); eq(S.captures[60].night, 2)
    eq(Fake.buckets[60], Cfg.Interrogation.BucketBase + 60)
    eq(lastClient('spc_zancudo:client:interrogation', 60).args[1].fresh, false)
end)

it('noite 3 sem pagar: morre (sem morte permanente) e acorda no hospital', function()
    skip(Cfg.NightMinutes * 60000 + 1); SPCZ.checkCaptures()
    eq(S.captures[60].night, 3); eq(lastClient('spc_zancudo:client:night', 60).args[1].session, 'drip')
    skip(Cfg.NightMinutes * 60000 + 1); SPCZ.checkCaptures()
    eq(S.captures[60], nil); eq(captureRow().status, 'died')
    truthy(lastClient('spc_zancudo:client:wakeHospital', 60))
    eq(Fake.coords[60].x, Cfg.HospitalPoint.x); eq(Fake.buckets[60], 0)
    eq(DB.scalar('SELECT ck_at FROM characters WHERE id = ?', { charId }), nil, 'não é morte permanente')
end)

-- Fuga ---------------------------------------------------------------------------------
it('fuga: 60 s seguidos a mais de 2,5 km da base', function()
    skip(Cfg.Alarm.CooldownMs + 1)
    Fake.coords[60] = at(Cfg.Base, 100)
    truthy(SPCZ.spotted(60).chase)
    Fake.coords[60] = at(Cfg.Base, 3000)
    SPCZ.checkChases(30000); truthy(S.chases[60], 'ainda não')
    SPCZ.checkChases(30000); eq(S.chases[60], nil, 'escapou')
    eq(lastClient('spc_zancudo:client:chaseEnd', 60).args[1], 'escaped')
end)

-- Funeral --------------------------------------------------------------------------------
it('morte de soldado: valida e anuncia funeral a todos', function()
    Fake.coords[60] = at(Cfg.Base, 20)
    eq(SPCZ.soldierKilled(60, 999).error, 'invalid_soldier')
    local r = SPCZ.soldierKilled(60, 3)
    truthy(r.ok); eq(r.funeral, true)
    local ev = lastClient('spc_zancudo:client:soldierDied', -1)
    eq(ev.args[1], 3); eq(ev.args[2], true)
    eq(SPCZ.soldierKilled(60, 4).error, 'rate_limited')
    skip(Cfg.Funeral.ReportCooldownMs + 1)
    eq(SPCZ.soldierKilled(60, 3).error, 'already_dead')
    skip(Cfg.Funeral.ReportCooldownMs + 1)
    eq(SPCZ.soldierKilled(60, 4).funeral, false, 'só 1 funeral a cada 5 min')
    Fake.coords[60] = { x = 0, y = 0, z = 0 }; skip(Cfg.Funeral.ReportCooldownMs + 1)
    eq(SPCZ.soldierKilled(60, 5).error, 'too_far')
end)

it('ledger continua reconciliado', function()
    eq(#DB.query('SELECT tx_id FROM ledger_entries GROUP BY tx_id HAVING SUM(amount) <> 0'), 0)
end)

return results
