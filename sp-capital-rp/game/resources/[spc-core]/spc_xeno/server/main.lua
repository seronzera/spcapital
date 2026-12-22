-- Servidor das armas Xeno: raio (visual), dano calculado aqui, inventário e registro. Spec: fort-zancudo-projeto-et.md §9
local X = SPCX.Core
local Cfg, R = X.Config, X.Rules
local Reg = SPCX.Registry
local core = exports.spc_core
local log = Reg.log
local history, lastBeam = {}, {}

local byHash = {}
for name, p in pairs(X.Weapons) do byHash[GetHashKey(name)] = { name = name, kind = p.kind, holder = p.holder } end
SPCX.byHash = byHash

---------------------------------------------------------------------------
-- Raio: retransmite para quem está perto (só visual)
---------------------------------------------------------------------------
RegisterNetEvent('spc_xeno:server:beam', function(from, to, kind)
    local src = source
    kind = kind == 'leader' and 'leader' or 'common'
    local sender = GetEntityCoords(GetPlayerPed(src))
    local ok
    ok, history[src] = X.allowShot(history[src] or {}, GetGameTimer(), Cfg)
    if not ok or not X.validBeam(sender, from, to, Cfg) then return end
    lastBeam[src] = { from = from, to = to, t = GetGameTimer() }
    for _, id in ipairs(GetPlayers()) do
        local p = tonumber(id)
        if p ~= src and X.distance(GetEntityCoords(GetPlayerPed(p)), from) <= Cfg.RelayRadius then
            TriggerClientEvent('spc_xeno:client:beam', p, from, to, kind)
        end
    end
end)

---------------------------------------------------------------------------
-- Dano: o cliente que acertou só informa; a vida é calculada aqui (X.playerDamage)
---------------------------------------------------------------------------
local function shooterPos(sender, targetPos)
    local b = lastBeam[sender]
    if b and GetGameTimer() - b.t < 1500 and X.distance(b.to, targetPos) < 6.0 then return b.from end
    return GetEntityCoords(GetPlayerPed(sender))
end

--- Aplica um acerto de Xeno num jogador. Usado pelo evento de dano e pelos testes.
function SPCX.hitPlayer(victim, p, from)
    local ped = GetPlayerPed(victim)
    local hp = math.max(0, (GetEntityHealth(ped) or 200) - 100)
    local armor = GetPedArmour(ped) or 0
    local newHp, newArmor, down = X.playerDamage(p, hp, armor)
    -- Invasor do subsolo em perseguição não morre: é capturado (spec §12)
    if down and GetResourceState('spc_zancudo') == 'started' then
        local ok, captured = pcall(function() return exports.spc_zancudo:OnLethalXeno(victim) end)
        if ok and captured then down, newHp = false, math.max(newHp, 10) end
    end
    local pos = GetEntityCoords(ped)
    TriggerClientEvent('spc_xeno:client:hit', victim, {
        hp = newHp, armor = newArmor, down = down, kind = p.kind,
        push = X.knockback(p, from or pos, pos),
    })
    return newHp, newArmor, down
end

AddEventHandler('weaponDamageEvent', function(sender, data)
    local p = byHash[data.weaponType]
    if not p then return end
    local target = NetworkGetEntityFromNetworkId(data.hitGlobalId or 0)
    if not target or target == 0 or not DoesEntityExist(target) then return end
    if core:GetEntityState(target, 'spcz') then return end -- NPC do Projeto ET: o spc_zancudo decide
    CancelEvent()
    local pos = GetEntityCoords(target)
    if IsPedAPlayer(target) then
        SPCX.hitPlayer(NetworkGetEntityOwner(target), p, shooterPos(sender, pos))
    else
        local owner = NetworkGetEntityOwner(target)
        if owner and owner > 0 then
            TriggerClientEvent('spc_xeno:client:hitPed', owner, data.hitGlobalId, p.kind, p.holder, shooterPos(sender, pos))
        end
    end
end)

---------------------------------------------------------------------------
-- Inventário: toda movimentação de Xeno atualiza o registro; Xeno sem registro não anda nem dispara
---------------------------------------------------------------------------
local ITEMS = { [X.Item.common] = true, [X.Item.leader] = true }

local function characterOf(src)
    local pl = core:GetPlayer(tonumber(src))
    return pl and pl.character and pl.character.id
end

--- Para onde a arma foi. Retorna estado, personagem e local.
function SPCX.destination(toType, toInventory)
    if toType == 'player' then return 'with_player', characterOf(toInventory), nil end
    if toType == 'drop' or toType == 'newdrop' then return 'on_ground', nil, toType == 'drop' and tostring(toInventory) or nil end
    if toType == 'trunk' or toType == 'glovebox' then
        local plate = tostring(toInventory):gsub('^trunk', ''):gsub('^glove', ''):gsub('^box', '')
        return 'in_vehicle', nil, plate
    end
    return 'in_stash', nil, tostring(toInventory)
end

function SPCX.onSwap(payload)
    local slot = payload.fromSlot
    local serial = type(slot) == 'table' and slot.metadata and slot.metadata.serial
    if not serial or not Reg.get(serial) then
        log('unregistered_blocked', { src = payload.source, item = type(slot) == 'table' and slot.name or nil }, 'warn')
        return false
    end
    if payload.fromInventory == payload.toInventory then return true end
    local state, charId, location = SPCX.destination(payload.toType, payload.toInventory)
    Reg.setState(serial, state, charId, location, nil)
    return true
end

function SPCX.onUse(payload)
    local item = payload.item
    local serial = type(item) == 'table' and item.metadata and item.metadata.serial
    if serial and Reg.get(serial) then return true end
    log('unregistered_use', { src = payload.source }, 'warn')
    return false
end

local function registerHooks()
    local inv = exports.ox_inventory
    inv:registerHook('swapItems', SPCX.onSwap, { itemFilter = ITEMS })
    inv:registerHook('usingItem', SPCX.onUse, { itemFilter = ITEMS })
end
AddEventHandler('onServerResourceStart', function(res) if res == 'ox_inventory' then registerHooks() end end)
if GetResourceState('ox_inventory') == 'started' then registerHooks() end

---------------------------------------------------------------------------
-- Conferência das armas perdidas (E1), no início e a cada minuto
---------------------------------------------------------------------------
local function inventoryExists(id)
    local ok, inv = pcall(function() return exports.ox_inventory:GetInventory(id, false) end)
    return ok and inv ~= nil
end

function SPCX.context(row)
    local ctx = {}
    if row.state == 'on_ground' then
        if row.location then ctx.exists = inventoryExists(tonumber(row.location) or row.location) end
    elseif row.state == 'in_vehicle' then
        local v = MySQL.single.await('SELECT state FROM vehicles WHERE plate = ?', { row.location })
        if v then ctx.exists, ctx.vehicleState = true, v.state
        else ctx.exists = inventoryExists('trunk' .. row.location) or inventoryExists('glove' .. row.location) end
    elseif row.state == 'with_player' and row.character_id then
        local c = MySQL.single.await('SELECT account_id, deleted_at FROM characters WHERE id = ?', { row.character_id })
        ctx.exists = c ~= nil and c.deleted_at == nil
        if c then
            ctx.banned = (tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM bans WHERE account_id = ? AND revoked_at IS NULL AND expires_at IS NULL', { c.account_id })) or 0) > 0
        end
    end
    return ctx
end

function SPCX.reconcile()
    local rows = MySQL.query.await(
        "SELECT serial, kind, state, character_id, location, UNIX_TIMESTAMP(state_since) AS since FROM xeno_weapons WHERE season = ? AND state IN ('on_ground', 'in_vehicle', 'in_stash', 'with_player')",
        { Reg.season() }) or {}
    local nowSec = os.time()
    local changed = 0
    for _, row in ipairs(rows) do
        row.stateSinceSec = tonumber(row.since) or nowSec
        local outcome = X.lostOutcome(row, nowSec, SPCX.context(row))
        if outcome then Reg.applyOutcome(row, outcome); changed = changed + 1 end
    end
    return changed
end

CreateThread(function()
    Wait(5000)
    Reg.ensureLeaderWeapons()
    while true do
        SPCX.reconcile()
        Wait(60 * 1000)
    end
end)

---------------------------------------------------------------------------
-- Exports (Claude do PC: apreensão e cofre; spc_zancudo: líderes e drops)
---------------------------------------------------------------------------
exports('GetLeaderWeaponCount', function() return Reg.leaderOutCount() end)
exports('GetCommonWeaponCount', function() return Reg.commonCount() end)
exports('MarkSeized', Reg.markSeized)
exports('MarkRecovered', Reg.markRecovered)
exports('GetWeapon', Reg.get)
exports('EnsureLeaderWeapons', Reg.ensureLeaderWeapons)
exports('ReturnedLeaderSerials', Reg.returnedLeaderSerials)
exports('AssignLeader', Reg.assignLeader)
exports('DropFromNpc', Reg.dropFromNpc)
exports('Wipe', Reg.wipe)
exports('OnItemDestroyed', Reg.onItemDestroyed)
exports('IsXeno', function(name) return X.Weapons[name] ~= nil end)

AddEventHandler('playerDropped', function() history[source], lastBeam[source] = nil, nil end)
