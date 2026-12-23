-- Integração do Projeto ET v2 (spc_zancudo + spc_xeno) sobre spc_core real e MariaDB real.
local results = { passed = 0, failed = 0, failures = {} }
local function it(name, fn)
    local ok, err = pcall(fn)
    if ok then results.passed = results.passed + 1
    else results.failed = results.failed + 1; table.insert(results.failures, name .. ': ' .. tostring(err)) end
end
local function eq(a, b, msg) if a ~= b then error((msg or '') .. ' esperado ' .. tostring(b) .. ', obtido ' .. tostring(a), 2) end end
local function truthy(v, msg) if not v then error(msg or 'esperado verdadeiro', 2) end end
local DB, Cfg, S, N = SPC.DB, SPCZ.Config, SPCZ.State, SPCZ.Npcs
local function at(p, dx, dy, dz) return vector3(p.x + (dx or 0), p.y + (dy or 0), p.z + (dz or 0)) end
local function lastClient(name, src)
    for i = #Fake.clientEvents, 1, -1 do
        local e = Fake.clientEvents[i]
        if e.name == name and (src == nil or e.src == src) then return e end
    end
end
local function skip(ms) Fake.now = Fake.now + ms end
local function tick(n) for _ = 1, (n or 1) do skip(1000); SPCZ.tick(1000) end end
local function hit(sender, ent, weapon, component)
    return Fake.fire('weaponDamageEvent', sender, { hitGlobalId = ent, weaponType = GetHashKey(weapon), hitComponent = component or 0 })
end
local function resetChases() for src in pairs(S.chases) do SPCZ.Surface.endChase(src, 'test') end; S.lastAlarmAt = nil end

-- ox_inventory, polícia e SAMU simulados
Fake.drops, Fake.dropN = {}, 0
Fake.setExport('ox_inventory', 'CustomDrop', function(prefix, items, coords)
    Fake.dropN = Fake.dropN + 1
    local id = 'drop-' .. Fake.dropN
    Fake.drops[id] = { prefix = prefix, items = items, coords = coords }
    return id
end)
Fake.setExport('ox_inventory', 'GetInventory', function(id) return Fake.drops[id] end)
Fake.setExport('ox_inventory', 'RemoveItem', function(id) Fake.drops[id] = nil; return true end)
Fake.setExport('ox_inventory', 'CanCarryItem', function() return true end)
Fake.setExport('ox_inventory', 'AddItem', function(src, item, n) return Fake.exportsTable.AddItem(src, item, n) end)
local delivered, downs, deliverResult = {}, {}, 'custody'
Fake.resourceStates.spc_police, Fake.resourceStates.spc_ems, Fake.resourceStates.spc_events = 'started', 'started', 'started'
Fake.setExport('spc_police', 'Deliver', function(src, data) delivered[#delivered + 1] = { src = src, data = data }; return deliverResult end)
Fake.setExport('spc_police', 'GetStation', function() return { x = 441.0, y = -982.0, z = 30.69 } end)
Fake.setExport('spc_ems', 'Down', function(src, why) downs[#downs + 1] = { src = src, why = why }; return true end)
local joined = {}
Fake.setExport('spc_events', 'IsJoined', function(src) return joined[src] == true end)

-- Personagem de teste
local function newPlayer(src, name)
    DB.update("INSERT INTO accounts (discord_id, whitelist_status) VALUES (?, 'approved')", { 'dz' .. src })
    Fake.identifiers[src] = { license = 'license:lz' .. src, discord = 'discord:dz' .. src }
    Fake.tokens[src] = {}
    Fake.emit('playerConnecting', src, 'J', nil, { defer = function() end, update = function() end, done = function() end })
    Fake.emit('playerJoining', src)
    local cid = Fake.callbacks['spc_core:characters:create'](src, { firstName = name, lastName = 'Moura', birthdate = '1988-08-08', gender = 'm' }).citizenid
    SPC.Limiter:clear(src .. ':')
    assert(Fake.callbacks['spc_core:characters:select'](src, cid).ok)
    return SPC.Players.get(src).character
end
local P = 70 -- 60–62 são da suíte da cidade (test_city.lua)
local char = newPlayer(P, 'Dante')
local acc = char.bankAccountId
local function bal() return DB.int(DB.scalar('SELECT balance FROM bank_accounts WHERE id = ?', { acc })) end
local function fund(cents) SPC.Ledger.pay(P, cents, 'MINT_EVENT', 'event.prize', nil, 'test') end
local function captureRow() return DB.single('SELECT id, status, night, captured_by, phase FROM zancudo_captures WHERE character_id = ? ORDER BY id DESC LIMIT 1', { char.id }) end
local insideBase = at(Cfg.Base, 0, 0, 0)

SPCZ.Leaders.load()

-- Pistas ----------------------------------------------------------------------
it('pista: longe recusa; perto registra uma vez; 3ª libera dica', function()
    Fake.coords[P] = vector3(0, 0, 0)
    eq(SPCZ.findClue(P, 'flyer_centro').error, 'too_far')
    eq(SPCZ.findClue(P, 'inexistente').error, 'invalid_clue')
    Fake.coords[P] = at(Cfg.Clues.flyer_centro.coords, 1)
    local r = SPCZ.findClue(P, 'flyer_centro'); truthy(r.ok); eq(r.found, 1); eq(r.total, 10)
    eq(SPCZ.findClue(P, 'flyer_centro').found, 1, 'não duplica')
    Fake.coords[P] = at(Cfg.Clues.flyer_litoral.coords); SPCZ.findClue(P, 'flyer_litoral')
    Fake.coords[P] = at(Cfg.Clues.lousa.coords)
    r = SPCZ.findClue(P, 'lousa'); eq(r.found, 3); truthy(r.hint and r.hint:find('hangares'))
end)

-- Visita ----------------------------------------------------------------------
it('visita: longe recusa; sem saldo recusa e não fica ativa', function()
    Fake.coords[P] = vector3(0, 0, 0)
    eq(SPCZ.Surface.buyVisit(P).error, 'too_far')
    Fake.coords[P] = at(Cfg.Visit.Desk, 1)
    if bal() > 0 then SPC.Ledger.charge(P, bal(), 'SINK_FEE', 'test.drain', nil, 'test') end
    eq(SPCZ.Surface.buyVisit(P).error, 'insufficient_funds')
    eq(S.visits[P], nil)
    eq(DB.scalar("SELECT status FROM zancudo_visits WHERE character_id = ? ORDER BY id DESC LIMIT 1", { char.id }), 'revoked')
end)

it('visita: R$ 1.000 pelo ledger (SINK_FEE), uma por vez', function()
    fund(20000000)
    local before = bal()
    local r = SPCZ.Surface.buyVisit(P)
    truthy(r.ok, r.error); eq(bal(), before - 100000)
    eq(DB.int(DB.scalar("SELECT COUNT(*) FROM ledger_entries WHERE reason = 'zancudo.visit' AND system_account = 'SINK_FEE'")), 1)
    eq(SPCZ.Surface.buyVisit(P).error, 'already')
    truthy(SPCZ.Surface.visitValid(P))
end)

it('visitante circula sem ser perseguido, mesmo colado num guarda', function()
    Fake.coords[P] = insideBase
    tick(1)
    local g = N.recs.patrol_1
    truthy(g.entity, 'guardas de rede nascem quando alguém está perto')
    Fake.coords[g.entity] = at(Cfg.Base, 1)
    tick(5)
    eq(S.warns[P], nil); eq(S.chases[P], nil)
end)

it('visita sobrevive a cair e voltar; sair da base encerra', function()
    S.visits[P] = nil
    Fake.emit('spc_core:server:characterLoaded', 0, P)
    truthy(S.visits[P] and S.visits[P].entered, 'recarregou a visita')
    Fake.coords[P] = vector3(0, 0, 0)
    tick(1)
    eq(S.visits[P], nil)
    eq(DB.scalar("SELECT status FROM zancudo_visits WHERE character_id = ? ORDER BY id DESC LIMIT 1", { char.id }), 'left')
end)

it('visita expira depois de 1 hora', function()
    Fake.coords[P] = at(Cfg.Visit.Desk, 1)
    SPC.Limiter:clear(P .. ':')
    truthy(SPCZ.Surface.buyVisit(P).ok)
    S.visits[P].expiresAt = os.time() - 1
    tick(1)
    eq(S.visits[P], nil)
    eq(DB.scalar("SELECT status FROM zancudo_visits WHERE character_id = ? ORDER BY id DESC LIMIT 1", { char.id }), 'expired')
end)

-- Invasão da superfície ----------------------------------------------------------
it('invasor visto: aviso de 10 s e depois perseguição do Exército (sem alienígenas)', function()
    Fake.coords[P] = insideBase
    tick(1)
    eq(S.warns[P], nil, 'ninguém viu ainda')
    Fake.coords[N.recs.patrol_1.entity] = at(Cfg.Base, 30)
    local r = SPCZ.Surface.seen(P, 'patrol_1'); truthy(r.ok, r.error)
    eq(lastClient('spc_zancudo:client:restricted', P).args[1], 'warn')
    tick(9); eq(S.chases[P], nil)
    tick(2)
    truthy(S.chases[P]); eq(S.chases[P].area, 'surface'); eq(S.chases[P].kind, 'intrusion')
    eq(#S.chases[P].entities, Cfg.Army.Squad + 4, 'pelotão + viatura + motorista + helicóptero + piloto')
end)

it('captura por proximidade sustentada → algemado → condução → Deliver com art. 606', function()
    local soldier = S.chases[P].entities[1]
    Fake.coords[soldier] = at(Fake.coords[P], 1)
    tick(4)
    eq(S.chases[P], nil); truthy(S.conducts[P])
    eq(exports.spc_core:GetState(P, 'handcuffed'), true)
    eq(SPCZ.S.getPending(char.id), 'intrusion', 'pendência salva no banco')
    local ev = lastClient('spc_zancudo:client:conduct', P).args[1]
    truthy(ev.vehicle and ev.driver)
    Fake.coords[P] = at(ev.station, 5)
    tick(1)
    eq(S.conducts[P], nil)
    eq(delivered[#delivered].data.articles[1], 606)
    eq(SPCZ.S.getPending(char.id), nil)
end)

it('condução não trava: tempo limite entrega mesmo sem chegar', function()
    exports.spc_core:SetState(P, 'handcuffed', false)
    resetChases()
    Fake.coords[P] = insideBase
    truthy(SPCZ.Surface.startArmyChase(P, 'intrusion'))
    SPCZ.Surface.captureByArmy(P, 'intrusion')
    local n = #delivered
    skip(Cfg.Army.ConductTimeoutMs); tick(1)
    eq(#delivered, n + 1)
end)

it('ferido (vida baixa, ainda vivo) na perseguição do Exército: capturado, não morre', function()
    exports.spc_core:SetState(P, 'handcuffed', false)
    resetChases()
    Fake.coords[P] = insideBase
    truthy(SPCZ.Surface.startArmyChase(P, 'intrusion'))
    Fake.health[P] = Cfg.Chase.CaptureHealth - 5
    tick(1)
    eq(S.chases[P], nil); truthy(S.conducts[P], 'em condução')
    Fake.health[P] = 200
    SPCZ.Surface.deliver(P)
    exports.spc_core:SetState(P, 'handcuffed', false)
end)

it('Deliver falhou: solto fora da base, sem algema', function()
    exports.spc_core:SetState(P, 'handcuffed', false)
    deliverResult = false
    Fake.coords[P] = insideBase
    SPCZ.Surface.startArmyChase(P, 'intrusion')
    SPCZ.Surface.captureByArmy(P, 'intrusion')
    SPCZ.Surface.deliver(P)
    eq(exports.spc_core:GetState(P, 'handcuffed'), false)
    eq(Fake.coords[P].x, Cfg.ReleasePoint.x)
    deliverResult = 'custody'
end)

it('saiu do jogo durante a condução: ao voltar, Deliver acontece', function()
    Fake.coords[P] = insideBase
    SPCZ.Surface.startArmyChase(P, 'intrusion')
    SPCZ.Surface.captureByArmy(P, 'intrusion')
    S.conducts[P] = nil -- simula a saída (a pendência fica no banco)
    local n = #delivered
    Fake.emit('spc_core:server:characterLoaded', 0, P)
    eq(#delivered, n + 1); eq(SPCZ.S.getPending(char.id), nil)
    exports.spc_core:SetState(P, 'handcuffed', false)
end)

it('visitante que agride soldado perde a visita e vai por desacato + agressão', function()
    Fake.coords[P] = at(Cfg.Visit.Desk, 1)
    SPC.Limiter:clear(P .. ':')
    truthy(SPCZ.Surface.buyVisit(P).ok)
    Fake.coords[P] = insideBase
    tick(1)
    local g = N.recs.gate_1
    eq(hit(P, g.entity, 'WEAPON_PISTOL', 0), false, 'soldado humano: dano normal do jogo')
    eq(S.visits[P], nil); eq(S.chases[P].kind, 'assault')
    SPCZ.Surface.captureByArmy(P, 'assault'); SPCZ.Surface.deliver(P)
    local a = delivered[#delivered].data.articles
    eq(a[1], 401); eq(a[2], 104)
    exports.spc_core:SetState(P, 'handcuffed', false)
end)

it('polícia, SAMU e bombeiro em serviço não são perseguidos', function()
    exports.spc_core:SetState(P, 'duty', 'ems')
    Fake.coords[P] = insideBase
    tick(1)
    Fake.coords[N.recs.patrol_1.entity] = at(Cfg.Base, 30)
    eq(SPCZ.Surface.seen(P, 'patrol_1').ignored, true)
    tick(15); eq(S.chases[P], nil)
    exports.spc_core:SetState(P, 'duty', nil)
end)

-- Sobrevoo ----------------------------------------------------------------------
it('sobrevoo: aviso, 20 s e caças; quem sai encerra', function()
    resetChases()
    local veh = Fake.putInVehicle(P, 'heli', Cfg.Base.x, Cfg.Base.y, 300.0)
    tick(1)
    eq(lastClient('spc_zancudo:client:airspace', P).args[1], 'warn')
    tick(19); eq(#(S.overflights[P].jets), 0)
    tick(1)
    eq(lastClient('spc_zancudo:client:airspace', P).args[1], 'engage')
    eq(#S.overflights[P].jets, Cfg.Overflight.Jets * 2, 'caça + piloto')
    Fake.coords[P] = vector3(0, 0, 300.0)
    tick(1)
    eq(S.overflights[P], nil); eq(lastClient('spc_zancudo:client:airspace', P).args[1], 'clear')
    Fake.playerVehicle[P] = nil
    DeleteEntity(veh)
end)

it('sobrevoo: em serviço é isento; pousado vale a regra do chão', function()
    exports.spc_core:SetState(P, 'duty', 'pmc')
    local veh = Fake.putInVehicle(P, 'heli', Cfg.Base.x, Cfg.Base.y, 300.0)
    tick(3); eq(S.overflights[P], nil)
    exports.spc_core:SetState(P, 'duty', nil)
    Fake.coords[P] = vector3(Cfg.Base.x, Cfg.Base.y, 33.0)
    Fake.coords[veh] = vector3(Cfg.Base.x, Cfg.Base.y, 33.0)
    tick(1); eq(S.overflights[P], nil)
    Fake.playerVehicle[P] = nil
end)

-- Subsolo ------------------------------------------------------------------------
it('escotilha: bloqueado algemado; perto leva ao subsolo e cria os NPCs de lá', function()
    Fake.coords[P] = at(Cfg.Hatch)
    exports.spc_core:SetState(P, 'handcuffed', true)
    eq(SPCZ.Under.enterHatch(P).error, 'blocked')
    exports.spc_core:SetState(P, 'handcuffed', false)
    truthy(SPCZ.Under.enterHatch(P).ok)
    eq(Fake.states[P].zancudoUnder, true)
    truthy(N.recs.guard_0.entity and N.recs.leader_1.entity)
    local mm = lastClient('spc_zancudo:client:minimap', P).args[1]
    truthy(type(mm) == 'table' and #mm > 20, 'minimapa com os NPCs do subsolo')
end)

it('avistado: o alienígena pega o rádio; morto antes, cancela', function()
    local g = N.recs.guard_0
    Fake.coords[P] = at(GetEntityCoords(g.entity), 5)
    local r = SPCZ.Under.spotted(P, 'guard_0'); truthy(r.ok, r.error)
    truthy(S.spotting[P])
    hit(P, g.entity, 'WEAPON_PISTOL', 20); hit(P, g.entity, 'WEAPON_PISTOL', 20)
    eq(g.alive, false, 'dois tiros na cabeça matam o comum')
end)

it('atirar num alienígena já é ser visto: perseguição 5 estrelas', function()
    Fake.coords[P] = at(Cfg.Underground.Arrival, -30) -- longe dos perseguidores (senão é capturado por proximidade)
    truthy(S.chases[P]); eq(S.chases[P].area, 'under')
    eq(N.recs.wander_0.target, P); eq(N.recs.wander_0.mode, 'attack')
    eq(N.recs.leader_1.target, nil, 'líderes só reagem na sala do trono')
end)

it('a arma do alienígena morto cai uma vez, registrada', function()
    local n = DB.int(DB.scalar("SELECT COUNT(*) FROM xeno_weapons WHERE kind = 'common' AND state = 'on_ground'"))
    eq(n, 1)
    local d = Fake.drops['drop-1']
    eq(d.items[1][1], 'WEAPON_XENOPISTOL'); eq(d.items[1][3].ammo, 30); truthy(d.items[1][3].serial)
    N.kill(N.recs.guard_0, P, 'again')
    eq(DB.int(DB.scalar("SELECT COUNT(*) FROM xeno_weapons WHERE kind = 'common'")), 1)
end)

it('resistência: comum aguenta 7 tiros no corpo, morre no 8º', function()
    local w = N.recs.wander_1
    for _ = 1, 7 do truthy(hit(P, w.entity, 'WEAPON_PISTOL', 3), 'dano do jogo cancelado') end
    eq(w.alive, true)
    hit(P, w.entity, 'WEAPON_PISTOL', 3)
    eq(w.alive, false)
end)

it('enquanto há perseguição, ninguém renasce', function()
    tick(2)
    eq(N.recs.guard_0.alive, false)
end)

it('tiro letal de Xeno no invasor perseguido vira captura (sala de interrogatório)', function()
    Fake.health[P] = 110
    SPCX.hitPlayer(P, SPCX.Core.profile('WEAPON_XENOPISTOL_ALIEN'), at(Fake.coords[P], 3))
    truthy(S.captures[P], 'capturado em vez de cair')
    eq(captureRow().captured_by, 'alien')
    eq(Fake.buckets[P], Cfg.Interrogation.BucketBase + P)
    local ev = lastClient('spc_zancudo:client:interrogation', P).args[1]
    eq(ev.interrogator, 'alien'); eq(ev.phase, 'scene'); eq(#ev.questions, Cfg.Interrogation.QuestionsPerNight)
    eq(lastClient('spc_xeno:client:hit', P).args[1].down, false)
    Fake.health[P] = 200
end)

it('instância da sala vem da tabela única do spc_core quando ela existe (D12)', function()
    eq(SPCZ.Interrogation.bucketOf(P), 400000 + P)
    local had = SPC.Buckets
    SPC.Buckets = { zancudo = function(src) return 400000 + src end }
    eq(SPCZ.Interrogation.bucketOf(P), 400000 + P)
    SPC.Buckets = { zancudo = function(src) return 123 + src end }
    eq(SPCZ.Interrogation.bucketOf(P), 123 + P, 'usa a tabela do spc_core')
    SPC.Buckets = had
end)

it('fim da perseguição: alienígenas renascem e o laboratório reabastece', function()
    S.lab.stock = 0
    tick(1)
    eq(N.recs.guard_0.alive, true); eq(S.lab.stock, Cfg.Lab.Stock)
end)

-- Interrogatório -----------------------------------------------------------------
it('noite: cena com perguntas e depois tortura; resgate sem saldo recusa', function()
    skip(Cfg.Interrogation.SceneMs); tick(1)
    eq(captureRow().phase, 'torture'); truthy(lastClient('spc_zancudo:client:torture', P))
    local b = bal()
    SPC.Ledger.charge(P, b, 'SINK_FEE', 'test.drain', nil, 'test')
    eq(SPCZ.Interrogation.payRansom(P).error, 'insufficient_funds')
end)

it('desconectar não escapa: volta na mesma noite, começando pela cena', function()
    skip(Cfg.NightMinutes * 60000); tick(1)
    eq(DB.int(captureRow().night), 2)
    S.captures[P] = nil; Fake.buckets[P] = 0
    Fake.emit('spc_core:server:characterLoaded', 0, P)
    eq(S.captures[P].night, 2); eq(lastClient('spc_zancudo:client:interrogation', P).args[1].fresh, false)
    eq(captureRow().phase, 'scene')
end)

it('3ª noite sem pagar: tela limpa, fora da base e caído pelo spc_ems', function()
    skip(Cfg.NightMinutes * 60000); tick(1)
    eq(S.captures[P].night, 3)
    skip(Cfg.NightMinutes * 60000); tick(1)
    eq(S.captures[P], nil); eq(captureRow().status, 'died')
    eq(lastClient('spc_zancudo:client:interrogationEnd', P).args[1], 'died')
    eq(Fake.buckets[P], 0); eq(Fake.coords[P].x, Cfg.ReleasePoint.x)
    eq(downs[#downs].src, P); eq(downs[#downs].why, 'zancudo')
end)

it('resgate pago solta na estrada pelo ledger', function()
    fund(15000000)
    SPCZ.Interrogation.start(P, 'army')
    eq(lastClient('spc_zancudo:client:interrogation', P).args[1].interrogator, 'human')
    local before = bal()
    truthy(SPCZ.Interrogation.payRansom(P).ok)
    eq(bal(), before - 10000000); eq(captureRow().status, 'paid')
end)

-- Posição de saída (spc_core:SetSavePosition): ninguém nasce preso num interior se o servidor cair ----------
local function savedX()
    exports.spc_core:SaveCharacterNow(P)
    return tonumber(DB.scalar("SELECT JSON_EXTRACT(position, '$.x') FROM characters WHERE id = ?", { char.id }))
end
local function near(a, b) return math.abs(a - b) < 0.05 end

it('posição de saída: no subsolo grava a escotilha; a escada grava a saída e limpa', function()
    resetChases()
    Fake.coords[P] = at(Cfg.Hatch); SPC.Limiter:clear(P .. ':')
    truthy(SPCZ.Under.enterHatch(P).ok)
    Fake.coords[P] = at(Cfg.Underground.Arrival)
    truthy(near(savedX(), Cfg.Underground.Exit.x), 'dentro do subsolo grava a saída')
    Fake.coords[P] = at(Cfg.Underground.Ladder)
    truthy(SPCZ.Under.exitLadder(P).ok)
    truthy(near(savedX(), Cfg.Underground.Exit.x), 'ao subir grava a saída')
    Fake.coords[P] = vector3(150.0, -1000.0, 29.0)
    truthy(near(savedX(), 150.0), 'depois de sair volta a gravar a posição real')
end)

it('posição de saída: na sala de interrogatório grava a estrada; ao sair limpa', function()
    fund(15000000)
    truthy(SPCZ.Interrogation.start(P, 'army').ok)
    truthy(near(savedX(), Cfg.ReleasePoint.x), 'na sala grava a estrada fora do portão')
    truthy(SPCZ.Interrogation.payRansom(P).ok)
    Fake.coords[P] = vector3(160.0, -1000.0, 29.0)
    truthy(near(savedX(), 160.0))
end)

it('saiu do subsolo sem a escada (hospital, staff): o laço tira a marca e a posição de saída', function()
    resetChases()
    Fake.coords[P] = at(Cfg.Hatch); SPC.Limiter:clear(P .. ':')
    truthy(SPCZ.Under.enterHatch(P).ok)
    Fake.coords[P] = vector3(300.0, -580.0, 43.0) -- acordou no hospital
    tick()
    eq(S.underground[P], nil); eq(Fake.states[P].zancudoUnder, false)
    truthy(near(savedX(), 300.0))
end)

-- Sala do trono, líderes e armas do líder ---------------------------------------------
it('sacar arma na sala do trono: todos atacam e os líderes atiram do trono', function()
    resetChases()
    Fake.coords[P] = at(Cfg.Hatch); SPC.Limiter:clear(P .. ':')
    truthy(SPCZ.Under.enterHatch(P).ok)
    Fake.coords[P] = at(SPCZ.ThroneRoom.center, 1)
    Fake.selectedWeapon[P] = GetHashKey('WEAPON_PISTOL')
    tick(1)
    truthy(S.chases[P] and S.chases[P].throne)
    eq(N.recs.leader_2.mode, 'throne'); eq(N.recs.bow_0.mode, 'attack')
    Fake.selectedWeapon[P] = nil
end)

it('líder: 5 na cabeça; a Xeno do Líder cai com o serial do trono', function()
    local l = N.recs.leader_1
    truthy(SPCZ.Leaders.armed(1))
    for _ = 1, 4 do hit(P, l.entity, 'WEAPON_PISTOL', 20) end
    eq(l.alive, true)
    hit(P, l.entity, 'WEAPON_PISTOL', 20)
    eq(l.alive, false); eq(SPCZ.Leaders.slots[1].status, 'dead'); eq(SPCZ.Leaders.armed(1), false)
    local row = DB.single("SELECT state, leader_slot FROM xeno_weapons WHERE kind = 'leader' AND serial LIKE 'XL-%' AND state = 'on_ground'")
    truthy(row, 'arma do líder no chão')
end)

it('Xeno do Líder na mão de jogador mata um líder com 1 tiro', function()
    local l = N.recs.leader_2
    hit(P, l.entity, 'WEAPON_XENOPISTOL_LEADER', 3)
    eq(l.alive, false)
end)

it('líder não renasce; depois da perseguição: funeral e nomeação, sem arma nova', function()
    resetChases()
    S.underground[P] = true
    tick(1)
    eq(SPCZ.Leaders.ceremony.phase, 'funeral')
    local slots = SPCZ.Leaders.ceremony.slots; eq(#slots, 2)
    eq(lastClient('spc_zancudo:client:ceremony', P).args[1].phase, 'funeral')
    skip(Cfg.Ceremony.FuneralMs); tick(1)
    eq(SPCZ.Leaders.ceremony.phase, 'appoint')
    skip(Cfg.Ceremony.AppointMs); tick(1)
    eq(SPCZ.Leaders.ceremony, nil)
    eq(SPCZ.Leaders.slots[1].status, 'alive'); eq(SPCZ.Leaders.slots[1].generation, 2)
    eq(SPCZ.Leaders.armed(1), false, 'as armas caídas continuam no chão: não existe 4ª')
    eq(DB.int(DB.scalar("SELECT COUNT(*) FROM xeno_weapons WHERE kind = 'leader'")), 3)
end)

it('arma de líder que deixou de existir volta ao trono (E1)', function()
    local row = DB.single("SELECT serial, location FROM xeno_weapons WHERE kind = 'leader' AND state = 'on_ground' ORDER BY serial LIMIT 1")
    Fake.drops[row.location] = nil -- o drop sumiu sem ninguém pegar
    SPCX.reconcile()
    tick(1)
    eq(DB.scalar('SELECT state FROM xeno_weapons WHERE serial = ?', { row.serial }), 'with_npc')
    truthy(SPCZ.Leaders.armed(1) or SPCZ.Leaders.armed(2), 'um líder novo recebeu a arma de volta')
end)

-- Laboratório --------------------------------------------------------------------
it('laboratório: 30 células por pega; visto pelos cientistas → rádio', function()
    resetChases()
    Fake.coords[P] = at(SPCZ.Lab.coords, 1)
    local r = SPCZ.Under.labGrab(P)
    truthy(r.ok, r.error); eq(r.amount, 30); eq(S.lab.stock, Cfg.Lab.Stock - 1)
    eq(Fake.inv[P]['ammo-plasma'], 30)
    truthy(S.spotting[P], 'furto visto')
    skip(Cfg.Spot.RadioMs); tick(1)
    truthy(S.chases[P])
end)

it('capturas bloqueadas: caído, preso, em evento, em outra instância', function()
    exports.spc_core:SetState(P, 'downed', true)
    local r = SPCZ.Under.capture(P, 'alien'); eq(r.error, 'downed'); eq(S.chases[P], nil)
    exports.spc_core:SetState(P, 'downed', nil)
    joined[P] = true
    S.chases[P] = { area = 'under', entities = {}, ufos = {}, startedAt = SPCZ.S.now(), heldMs = 0 }
    eq(SPCZ.Under.capture(P, 'alien').error, 'event')
    joined[P] = nil
end)

it('soldado de rede morto: funeral para todos e só volta no turno seguinte (10 min)', function()
    resetChases(); S.underground[P] = nil
    Fake.coords[P] = insideBase
    tick(1)
    local g = N.recs.gate_2
    Fake.entities[g.entity].health = 0
    tick(1)
    eq(g.alive, false); eq(lastClient('spc_zancudo:client:soldierDied', -1).args[1], 'gate_2')
    skip(Cfg.Funeral.RespawnMs - 5000); tick(1); eq(g.alive, false, 'ainda não')
    skip(5000); tick(1); eq(g.alive, true)
end)

it('ledger continua reconciliado', function()
    eq(#DB.query('SELECT tx_id FROM ledger_entries GROUP BY tx_id HAVING SUM(amount) <> 0'), 0)
end)

return results
