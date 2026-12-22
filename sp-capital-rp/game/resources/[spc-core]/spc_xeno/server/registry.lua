-- Registro global das armas Xeno (tabela xeno_weapons). Spec: fort-zancudo-projeto-et.md §9
-- Máximo de 10 Pistolas Xeno comuns em circulação; só 3 Xeno do Líder por season, sem reposição.
-- Cada arma tem número de série no metadata do ox_inventory e um estado aqui:
--   with_npc (com um líder/alienígena) · with_player · on_ground · in_vehicle · in_stash · seized (cofre) · destroyed
local X = SPCX.Core
local R = X.Rules
local core = exports.spc_core
local bind = SPC.Util.bindNulls

SPCX.Registry = {}
local Reg = SPCX.Registry

local function db(fn, sql, p) return fn(bind(sql, p)) end
local function log(action, data, level)
    if GetResourceState('spc_logs') == 'started' then exports.spc_logs:Log('xeno', action, data, level) end
end
Reg.log = log

function Reg.season()
    local v = db(MySQL.scalar.await, "SELECT v FROM zancudo_state WHERE k = 'season'")
    return tonumber(v) or 1
end

function Reg.get(serial)
    return db(MySQL.single.await, 'SELECT serial, kind, season, state, character_id, leader_slot, location, UNIX_TIMESTAMP(state_since) AS since FROM xeno_weapons WHERE serial = ?', { serial })
end

--- Muda o estado de uma arma (sempre pelo servidor). Retorna true se a linha existia.
function Reg.setState(serial, state, characterId, location, leaderSlot)
    local n = db(MySQL.update.await,
        'UPDATE xeno_weapons SET state = ?, character_id = ?, location = ?, leader_slot = ?, state_since = NOW() WHERE serial = ?',
        { state, characterId, location, leaderSlot, serial })
    if (tonumber(n) or 0) > 0 then log('state', { serial = serial, state = state, character = characterId, location = location }) end
    return (tonumber(n) or 0) > 0
end

--- Comuns em circulação (tudo que não foi destruído nem está com NPC). Apreendidas contam (C1).
function Reg.commonCount(season)
    return tonumber(db(MySQL.scalar.await,
        "SELECT COUNT(*) FROM xeno_weapons WHERE season = ? AND kind = 'common' AND state NOT IN ('destroyed', 'with_npc')",
        { season or Reg.season() })) or 0
end

--- Xeno do Líder fora das mãos dos líderes (com jogadores, no chão, guardadas ou no cofre).
function Reg.leaderOutCount(season)
    return tonumber(db(MySQL.scalar.await,
        "SELECT COUNT(*) FROM xeno_weapons WHERE season = ? AND kind = 'leader' AND state <> 'with_npc'",
        { season or Reg.season() })) or 0
end

--- Garante as 3 Xeno do Líder da season (criadas uma vez só). Devolve { [slot] = serial } das que estão com líder.
function Reg.ensureLeaderWeapons(season)
    season = season or Reg.season()
    local have = tonumber(db(MySQL.scalar.await, "SELECT COUNT(*) FROM xeno_weapons WHERE season = ? AND kind = 'leader'", { season })) or 0
    for i = have + 1, R.LeaderCount do
        local serial = X.serial('leader', season * 100 + i)
        db(MySQL.update.await, "INSERT IGNORE INTO xeno_weapons (serial, kind, season, state, leader_slot, location) VALUES (?, 'leader', ?, 'with_npc', ?, 'throne')",
            { serial, season, i })
        log('leader_weapon_created', { serial = serial, slot = i, season = season })
    end
    local out = {}
    for _, r in ipairs(db(MySQL.query.await, "SELECT serial, leader_slot FROM xeno_weapons WHERE season = ? AND kind = 'leader' AND state = 'with_npc' AND leader_slot IS NOT NULL", { season }) or {}) do
        out[tonumber(r.leader_slot)] = r.serial
    end
    return out
end

--- Xeno do Líder que voltaram (deixaram de existir) e esperam um líder (E1).
function Reg.returnedLeaderSerials(season)
    local out = {}
    for _, r in ipairs(db(MySQL.query.await, "SELECT serial FROM xeno_weapons WHERE season = ? AND kind = 'leader' AND state = 'with_npc' AND leader_slot IS NULL ORDER BY serial", { season or Reg.season() }) or {}) do
        out[#out + 1] = r.serial
    end
    return out
end

function Reg.assignLeader(serial, slot) return Reg.setState(serial, 'with_npc', nil, 'throne', slot) end

local function nextCommonSerial(season)
    local n = tonumber(db(MySQL.scalar.await, "SELECT COUNT(*) FROM xeno_weapons WHERE season = ? AND kind = 'common'", { season })) or 0
    return X.serial('common', season * 1000 + n + 1)
end

--- Um alienígena morreu: a arma dele cai no chão UMA vez, se houver vaga (comum) ou se ele era líder armado.
--- Retorna serial e id do drop, ou nil.
function Reg.dropFromNpc(kind, coords, leaderSlot)
    local season = Reg.season()
    local serial
    if kind == 'leader' then
        serial = db(MySQL.scalar.await, "SELECT serial FROM xeno_weapons WHERE season = ? AND kind = 'leader' AND state = 'with_npc' AND leader_slot = ?", { season, leaderSlot })
        if not serial then return nil end
    else
        if not X.canDrop('common', { common = Reg.commonCount(season) }) then return nil end
        serial = nextCommonSerial(season)
        db(MySQL.update.await, "INSERT INTO xeno_weapons (serial, kind, season, state) VALUES (?, 'common', ?, 'on_ground')", { serial, season })
    end
    local item = X.Item[kind]
    local meta = { serial = serial, registered = 'Desconhecido', spcx = true }
    if kind == 'common' then meta.ammo = R.CommonAmmo end
    local dropId = exports.ox_inventory:CustomDrop(X.Weapons[item].label, { { item, 1, meta } }, vector3(coords.x, coords.y, coords.z))
    if not dropId then
        if kind == 'common' then db(MySQL.update.await, "DELETE FROM xeno_weapons WHERE serial = ?", { serial }) end
        return nil
    end
    Reg.setState(serial, 'on_ground', nil, tostring(dropId), nil)
    log('npc_drop', { serial = serial, kind = kind, drop = dropId }, 'warn')
    return serial, dropId
end

--- Apreensão pela polícia → cofre do Banco Central até o wipe (A5/C1). Não apaga do registro: continua ocupando vaga.
function Reg.markSeized(serial)
    local row = Reg.get(serial)
    if not row or row.state == 'destroyed' then return false end
    return Reg.setState(serial, 'seized', nil, 'central_bank_vault', nil)
end

--- Recuperada do cofre (assalto): passa a ser do jogador `src`.
function Reg.markRecovered(serial, src)
    local row = Reg.get(serial)
    if not row or row.state ~= 'seized' then return false end
    local p = core:GetPlayer(src)
    local c = p and p.character
    if not c then return false end
    return Reg.setState(serial, 'with_player', c.id, nil, nil)
end

--- Aplica o resultado de uma arma perdida (E1).
function Reg.applyOutcome(row, outcome)
    if outcome == 'return_leader' then
        Reg.setState(row.serial, 'with_npc', nil, 'returned', nil)
        log('leader_weapon_returned', { serial = row.serial }, 'warn')
    elseif outcome == 'destroyed' then
        Reg.setState(row.serial, 'destroyed', nil, nil, nil)
    elseif outcome == 'seized' then
        if row.state == 'on_ground' and tonumber(row.location) then
            pcall(function() exports.ox_inventory:RemoveItem(tonumber(row.location) or row.location, X.Item[row.kind], 1, { serial = row.serial }) end)
        end
        Reg.setState(row.serial, 'seized', nil, 'central_bank_vault', nil)
        log('abandoned_to_vault', { serial = row.serial, from = row.state }, 'warn')
    end
end

--- O item deixou de existir (staff apagou, personagem apagado, item destruído): comum some, a do líder volta ao trono (E1).
function Reg.onItemDestroyed(serial)
    local row = Reg.get(serial)
    if not row or row.state == 'destroyed' or row.state == 'with_npc' then return false end
    Reg.applyOutcome(row, row.kind == 'leader' and 'return_leader' or 'destroyed')
    log('item_destroyed', { serial = serial, kind = row.kind }, 'warn')
    return true
end

--- Wipe (fim da season, E2): nova season, as 3 do líder voltam aos tronos.
function Reg.wipe(newSeason)
    db(MySQL.update.await, "INSERT INTO zancudo_state (k, v) VALUES ('season', ?) ON DUPLICATE KEY UPDATE v = VALUES(v)", { tostring(newSeason) })
    log('wipe', { season = newSeason }, 'warn')
    return Reg.ensureLeaderWeapons(newSeason)
end
