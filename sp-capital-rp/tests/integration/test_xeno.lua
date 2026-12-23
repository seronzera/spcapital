-- Integração das armas Xeno (spc_xeno): registro, inventário, dano no servidor, limites e cofre.
local results = { passed = 0, failed = 0, failures = {} }
local function it(name, fn)
    local ok, err = pcall(fn)
    if ok then results.passed = results.passed + 1
    else results.failed = results.failed + 1; table.insert(results.failures, name .. ': ' .. tostring(err)) end
end
local function eq(a, b, msg) if a ~= b then error((msg or '') .. ' esperado ' .. tostring(b) .. ', obtido ' .. tostring(a), 2) end end
local function truthy(v, msg) if not v then error(msg or 'esperado verdadeiro', 2) end end
local DB, Reg, X = SPC.DB, SPCX.Registry, SPCX.Core
local function lastClient(name, src)
    for i = #Fake.clientEvents, 1, -1 do
        local e = Fake.clientEvents[i]
        if e.name == name and (src == nil or e.src == src) then return e end
    end
end
local function stateOf(serial) return DB.scalar('SELECT state FROM xeno_weapons WHERE serial = ?', { serial }) end
local P = 70 -- 60–62 são da suíte da cidade (test_city.lua)
local charId = SPC.Players.get(P).character.id

it('dano em jogador: comum tira 1/5 e joga longe; colete absorve', function()
    Fake.health[P], Fake.armour[P] = 200, 0
    SPCX.hitPlayer(P, X.profile('WEAPON_XENOPISTOL'), vector3(0, 0, 0))
    local ev = lastClient('spc_xeno:client:hit', P).args[1]
    eq(ev.hp, 80); eq(ev.down, false); truthy(ev.push and ev.push.z > 0)
    Fake.armour[P] = 50
    SPCX.hitPlayer(P, X.profile('WEAPON_XENOPISTOL'), vector3(0, 0, 0))
    ev = lastClient('spc_xeno:client:hit', P).args[1]
    eq(ev.hp, 100); eq(ev.armor, 30)
    Fake.armour[P] = 0
end)

it('evento de dano do jogo com Xeno é cancelado e recalculado no servidor', function()
    Fake.health[P] = 200
    local canceled = Fake.fire('weaponDamageEvent', 61, { hitGlobalId = P, weaponType = GetHashKey('WEAPON_XENOPISTOL_LEADER') })
    truthy(canceled)
    local ev = lastClient('spc_xeno:client:hit', P).args[1]
    eq(ev.down, true, 'Xeno do Líder na mão de jogador: 1 tiro'); eq(ev.push, nil)
    eq(Fake.fire('weaponDamageEvent', 61, { hitGlobalId = P, weaponType = GetHashKey('WEAPON_PISTOL') }), false, 'arma comum não é com a Xeno')
end)

it('máximo de 10 Pistolas Xeno comuns em circulação (apreendidas contam)', function()
    local n = Reg.commonCount()
    local made = {}
    for i = n + 1, 10 do made[#made + 1] = Reg.dropFromNpc('common', vector3(1, 2, 3)) end
    for _, s in ipairs(made) do truthy(s) end
    eq(Reg.commonCount(), 10)
    eq(Reg.dropFromNpc('common', vector3(1, 2, 3)), nil, 'a 11ª não cai')
    truthy(Reg.markSeized(made[1])); eq(stateOf(made[1]), 'seized')
    eq(Reg.dropFromNpc('common', vector3(1, 2, 3)), nil, 'apreendida continua ocupando vaga')
end)

it('inventário: pegar do chão, guardar no carro e passar para outro jogador atualiza o registro', function()
    local serial = DB.scalar("SELECT serial FROM xeno_weapons WHERE kind = 'common' AND state = 'on_ground' LIMIT 1")
    local slot = { name = 'WEAPON_XENOPISTOL', metadata = { serial = serial } }
    truthy(SPCX.onSwap({ source = P, fromSlot = slot, fromInventory = 'drop-1', fromType = 'drop', toInventory = P, toType = 'player' }))
    eq(stateOf(serial), 'with_player'); eq(DB.int(DB.scalar('SELECT character_id FROM xeno_weapons WHERE serial = ?', { serial })), charId)
    truthy(SPCX.onSwap({ source = P, fromSlot = slot, fromInventory = P, fromType = 'player', toInventory = 'trunkABC1D23', toType = 'trunk' }))
    eq(stateOf(serial), 'in_vehicle'); eq(DB.scalar('SELECT location FROM xeno_weapons WHERE serial = ?', { serial }), 'ABC1D23')
end)

it('Xeno sem registro (dada pela staff ou clonada) não anda nem dispara', function()
    eq(SPCX.onSwap({ source = P, fromSlot = { name = 'WEAPON_XENOPISTOL', metadata = {} }, toType = 'player', toInventory = P }), false)
    eq(SPCX.onSwap({ source = P, fromSlot = { name = 'WEAPON_XENOPISTOL', metadata = { serial = 'XC-99999' } }, toType = 'player', toInventory = P }), false)
    eq(SPCX.onUse({ source = P, item = { metadata = { serial = 'falsa' } } }), false)
end)

it('arma em carro apreendido vai para o cofre; carro que sumiu sem dono: comum destruída', function()
    local serial = DB.scalar("SELECT serial FROM xeno_weapons WHERE state = 'in_vehicle' LIMIT 1")
    DB.update("INSERT INTO vehicles (owner_type, owner_id, model, plate, state) VALUES ('character', ?, 'sultan', 'ABC1D23', 'impound')", { charId })
    SPCX.reconcile()
    eq(stateOf(serial), 'seized')
    local s2 = DB.scalar("SELECT serial FROM xeno_weapons WHERE kind = 'common' AND state = 'on_ground' LIMIT 1")
    SPCX.onSwap({ source = P, fromSlot = { metadata = { serial = s2 } }, toType = 'trunk', toInventory = 'trunkZZZ9Z99' })
    SPCX.reconcile()
    eq(stateOf(s2), 'destroyed', 'deixou de existir: libera a vaga')
end)

it('apreensão e recuperação do cofre (exports para o Claude do PC)', function()
    local serial = DB.scalar("SELECT serial FROM xeno_weapons WHERE state = 'seized' LIMIT 1")
    eq(exports.spc_xeno:MarkRecovered(serial, P), true); eq(stateOf(serial), 'with_player')
    eq(exports.spc_xeno:MarkRecovered(serial, P), false, 'só sai do cofre o que está no cofre')
    eq(exports.spc_xeno:MarkSeized(serial), true)
    truthy(exports.spc_xeno:GetCommonWeaponCount() >= 1)
    truthy(exports.spc_xeno:GetLeaderWeaponCount() >= 0)
end)

it('dono banido para sempre: a arma vai para o cofre', function()
    local serial = DB.scalar("SELECT serial FROM xeno_weapons WHERE kind = 'common' AND state = 'on_ground' LIMIT 1")
    SPCX.onSwap({ source = P, fromSlot = { metadata = { serial = serial } }, toType = 'player', toInventory = P })
    local accountId = DB.scalar('SELECT account_id FROM characters WHERE id = ?', { charId })
    DB.update("INSERT INTO bans (account_id, reason) VALUES (?, 'abuso')", { accountId })
    SPCX.reconcile()
    eq(stateOf(serial), 'seized')
    DB.update('UPDATE bans SET revoked_at = NOW() WHERE account_id = ?', { accountId })
end)

it('item apagado: comum vira destruída (libera vaga); a do líder volta ao trono', function()
    local c = DB.scalar("SELECT serial FROM xeno_weapons WHERE kind = 'common' AND state NOT IN ('destroyed','with_npc') LIMIT 1")
    local before = Reg.commonCount()
    eq(exports.spc_xeno:OnItemDestroyed(c), true); eq(stateOf(c), 'destroyed'); eq(Reg.commonCount(), before - 1)
    eq(exports.spc_xeno:OnItemDestroyed(c), false, 'não aplica duas vezes')
    local l = DB.scalar("SELECT serial FROM xeno_weapons WHERE kind = 'leader' ORDER BY serial LIMIT 1")
    DB.update("UPDATE xeno_weapons SET state = 'with_player' WHERE serial = ?", { l })
    eq(exports.spc_xeno:OnItemDestroyed(l), true); eq(stateOf(l), 'with_npc')
end)

it('wipe: nova season, as 3 do líder voltam aos tronos', function()
    local thrones = Reg.wipe(2)
    eq(Reg.season(), 2)
    eq(thrones[1], X.serial('leader', 201)); eq(thrones[3], X.serial('leader', 203))
    eq(Reg.commonCount(2), 0)
    eq(DB.int(DB.scalar("SELECT COUNT(*) FROM xeno_weapons WHERE season = 2 AND kind = 'leader' AND state = 'with_npc'")), 3)
end)

return results
