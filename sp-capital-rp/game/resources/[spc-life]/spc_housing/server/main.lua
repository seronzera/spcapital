-- Servidor dos imóveis v1. Spec: specs/imoveis.md
local H = SPCHousing
local core = exports.spc_core
local inv = exports.ox_inventory
local props = {}      -- id → { id, label, tier, x,y,z,h, owner, mode, rentedUntil, keys = {cid=true} }
local inside = {}     -- src → propertyId
local NOBODY = { spc_nobody = 0 } -- grupo inexistente: o baú só abre pelo servidor (forceOpenInventory)

local function log(action, data, level) pcall(function() exports.spc_logs:Log('housing', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Imóvel', description = msg, type = kind or 'inform' }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end
local function atDoor(src, p) return #(pos(src) - vector3(p.x, p.y, p.z)) <= H.DOOR_RADIUS + 1.0 end
local function moneyErr(e) return e == 'insufficient_funds' and 'Saldo insuficiente no banco.' or 'Pagamento não concluído.' end
local function ts(dt) -- DATETIME do oxmysql (ms) → os.time
    if not dt then return nil end
    return type(dt) == 'number' and math.floor(dt / 1000) or nil
end

local function registerStash(p)
    local t = H.TIERS[p.tier]
    inv:RegisterStash(H.stashId(p.id), p.label, t.slots, t.weight, nil, NOBODY)
end

local function load()
    props = {}
    for _, r in ipairs(MySQL.query.await('SELECT * FROM properties') or {}) do
        local p = { id = r.id, label = r.label, tier = r.tier, x = r.x, y = r.y, z = r.z, h = r.h,
            owner = r.owner_citizenid, mode = r.mode, rentedUntil = ts(r.rented_until), keys = {} }
        props[p.id] = p
        registerStash(p)
    end
    for _, k in ipairs(MySQL.query.await('SELECT property_id, citizenid FROM property_keys') or {}) do
        if props[k.property_id] then props[k.property_id].keys[k.citizenid] = true end
    end
end

-- portas para o cliente (só posição e rótulo)
local function doors()
    local out = {}
    for id, p in pairs(props) do out[#out + 1] = { id = id, x = p.x, y = p.y, z = p.z } end
    return out
end
local function pushDoors(target) TriggerClientEvent('spc_housing:doors', target or -1, doors()) end

lib.callback.register('spc_housing:doors', function() return doors() end)

local function ownedCount(cid)
    local n = 0
    for _, p in pairs(props) do if p.owner == cid then n = n + 1 end end
    return n
end

-- ===== porta =====
lib.callback.register('spc_housing:list', function(src)
    local c = char(src); if not c then return {} end
    local here = pos(src)
    local now, out = os.time(), {}
    for id, p in pairs(props) do
        if #(here - vector3(p.x, p.y, p.z)) <= H.DOOR_RADIUS + 1.0 then
            local t = H.TIERS[p.tier]
            out[#out + 1] = { id = id, label = p.label, tier = p.tier, tierLabel = t.label, price = t.price, rent = t.rent,
                status = H.status(p, c.citizenid, now), mode = p.mode, rentedUntil = p.rentedUntil,
                canEnter = H.canEnter(p, c.citizenid, p.keys, now), sellBack = H.sellBack(p.tier) }
        end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end)

local function enter(src, p)
    local e = H.TIERS[p.tier].entry
    inside[src] = p.id
    local c = char(src)
    if c then SetResourceKvp('inside:' .. c.citizenid, tostring(p.id)) end
    -- se o servidor cair com a pessoa aqui dentro, ela volta na porta (não no interior)
    exports.spc_core:SetSavePosition(src, { x = p.x, y = p.y, z = p.z, h = p.h or 0.0 })
    SetPlayerRoutingBucket(src, H.bucket(p.id))
    SetEntityCoords(GetPlayerPed(src), e.x, e.y, e.z, false, false, false, false)
    SetEntityHeading(GetPlayerPed(src), e.h)
    TriggerClientEvent('spc_housing:entered', src, { id = p.id, label = p.label, tier = p.tier, owner = c and p.owner == c.citizenid })
end

local function leave(src)
    local id = inside[src]; inside[src] = nil
    local p = id and props[id]
    local c = char(src)
    if c then DeleteResourceKvp('inside:' .. c.citizenid) end
    -- o baú (aberto lá dentro) não pode continuar aberto do lado de fora (achado no teste de 23/12)
    TriggerClientEvent('ox_inventory:closeInventory', src)
    exports.spc_core:SetSavePosition(src, nil)
    SetPlayerRoutingBucket(src, 0)
    -- imóvel removido com a pessoa dentro: sai no saguão do aeroporto em vez de ficar presa no interior
    local out = p or { x = -1037.74, y = -2738.04, z = 20.17 }
    SetEntityCoords(GetPlayerPed(src), out.x, out.y, out.z, false, false, false, false)
    TriggerClientEvent('spc_housing:left', src)
end

lib.callback.register('spc_housing:enter', function(src, id)
    local c = char(src); local p = props[tonumber(id) or 0]
    if not c or not p or inside[src] or not atDoor(src, p) then return { ok = false } end
    if not H.canEnter(p, c.citizenid, p.keys, os.time()) then return { ok = false, error = 'Você não tem a chave.' } end
    enter(src, p)
    return { ok = true }
end)

lib.callback.register('spc_housing:buy', function(src, id, mode)
    local c = char(src); local p = props[tonumber(id) or 0]
    if not c or not p or not atDoor(src, p) then return { ok = false } end
    if mode ~= 'owned' and mode ~= 'rented' then return { ok = false } end
    if p.owner then return { ok = false, error = 'Esse imóvel não está livre.' } end
    if ownedCount(c.citizenid) >= H.MAX_OWNED then return { ok = false, error = ('Máximo de %d imóveis por pessoa.'):format(H.MAX_OWNED) } end
    local t = H.TIERS[p.tier]
    local cost = mode == 'owned' and t.price or t.rent
    local untilTs = mode == 'rented' and H.renew(os.time(), nil) or nil
    -- reserva antes de cobrar (dois compradores ao mesmo tempo)
    local changed = MySQL.update.await(SPC.Util.bindNulls('UPDATE properties SET owner_citizenid = ?, mode = ?, rented_until = ? WHERE id = ? AND owner_citizenid IS NULL',
        { c.citizenid, mode, untilTs and os.date('%Y-%m-%d %H:%M:%S', untilTs) or nil, p.id }))   -- compra não tem vencimento (nil)
    if changed ~= 1 then return { ok = false, error = 'Esse imóvel não está livre.' } end
    local ok, err = core:Charge(src, cost, mode == 'owned' and 'SINK_SHOP' or 'SINK_RENT', mode == 'owned' and 'housing.buy' or 'housing.rent',
        { type = 'property', id = tostring(p.id) })
    if not ok then
        MySQL.update.await('UPDATE properties SET owner_citizenid = NULL, mode = NULL, rented_until = NULL WHERE id = ?', { p.id })
        return { ok = false, error = moneyErr(err) }
    end
    p.owner, p.mode, p.rentedUntil, p.keys = c.citizenid, mode, untilTs, {}
    MySQL.update('DELETE FROM property_keys WHERE property_id = ?', { p.id })
    log(mode == 'owned' and 'buy' or 'rent', { src = src, citizenid = c.citizenid, id = p.id, amount = cost })
    return { ok = true }
end)

lib.callback.register('spc_housing:renew', function(src, id)
    local c = char(src); local p = props[tonumber(id) or 0]
    if not c or not p or p.owner ~= c.citizenid or p.mode ~= 'rented' or not atDoor(src, p) then return { ok = false } end
    local new = H.renew(os.time(), p.rentedUntil)
    if not new then return { ok = false, error = 'Já está pago por 28 dias à frente.' } end
    local cost = H.TIERS[p.tier].rent
    local ok, err = core:Charge(src, cost, 'SINK_RENT', 'housing.rent', { type = 'property', id = tostring(p.id) })
    if not ok then return { ok = false, error = moneyErr(err) } end
    p.rentedUntil = new
    MySQL.update.await('UPDATE properties SET rented_until = ? WHERE id = ?', { os.date('%Y-%m-%d %H:%M:%S', new), p.id })
    log('renew', { src = src, id = p.id, amount = cost, until_ts = new })
    return { ok = true, untilTs = new }
end)

local function stashEmpty(id)
    local items = inv:GetInventoryItems(H.stashId(id))
    return not items or next(items) == nil
end

lib.callback.register('spc_housing:sell', function(src, id)
    local c = char(src); local p = props[tonumber(id) or 0]
    if not c or not p or p.owner ~= c.citizenid or p.mode ~= 'owned' or not atDoor(src, p) then return { ok = false } end
    if not stashEmpty(p.id) then return { ok = false, error = 'Esvazie o baú antes de vender.' } end
    for _, pid in pairs(inside) do if pid == p.id then return { ok = false, error = 'Tem gente dentro do imóvel.' } end end
    local changed = MySQL.update.await('UPDATE properties SET owner_citizenid = NULL, mode = NULL, rented_until = NULL WHERE id = ? AND owner_citizenid = ?', { p.id, c.citizenid })
    if changed ~= 1 then return { ok = false } end
    MySQL.update.await('DELETE FROM property_keys WHERE property_id = ?', { p.id })
    p.owner, p.mode, p.rentedUntil, p.keys = nil, nil, nil, {}
    local value = H.sellBack(p.tier)
    if not core:Pay(src, value, 'MINT_NPC_SALE', 'housing.sell', { type = 'property', id = tostring(p.id) }) then
        -- sem pagamento não há venda: o imóvel volta para o dono (as chaves precisam ser dadas de novo)
        MySQL.update.await("UPDATE properties SET owner_citizenid = ?, mode = 'owned' WHERE id = ? AND owner_citizenid IS NULL", { c.citizenid, p.id })
        p.owner, p.mode = c.citizenid, 'owned'
        log('sell_failed', { src = src, citizenid = c.citizenid, id = p.id }, 'error')
        return { ok = false, error = 'Pagamento não concluído. O imóvel continua seu.' }
    end
    log('sell', { src = src, citizenid = c.citizenid, id = p.id, amount = value })
    return { ok = true, value = value }
end)

-- ===== campainha =====
local ringing = {}
lib.callback.register('spc_housing:ring', function(src, id)
    local c = char(src); local p = props[tonumber(id) or 0]
    if not c or not p or not p.owner or not atDoor(src, p) or inside[src] then return { ok = false } end
    if ringing[src] and os.time() - ringing[src] < 20 then return { ok = false, error = 'Espere um pouco antes de tocar de novo.' } end
    ringing[src] = os.time()
    local name = c.firstName .. ' ' .. c.lastName
    local people = {}
    for s, pid in pairs(inside) do if pid == p.id then people[#people + 1] = s end end
    if #people == 0 then return { ok = false, error = 'Ninguém atendeu.' } end
    local answered = false
    local pending = #people
    for _, s in ipairs(people) do
        CreateThread(function()
            local ok, yes = pcall(lib.callback.await, 'spc_housing:askEntry', s, name)
            pending = pending - 1
            if ok and yes and not answered and inside[s] == p.id and atDoor(src, p) and not inside[src] then
                answered = true
                enter(src, p)
                log('ring_in', { src = src, by = s, id = p.id })
            end
        end)
    end
    local deadline = GetGameTimer() + 17000
    while not answered and pending > 0 and GetGameTimer() < deadline do Wait(200) end
    if answered then return { ok = true, entered = true } end
    return { ok = false, error = 'Ninguém abriu a porta.' }
end)

-- ===== arrombamento (polícia) =====
lib.callback.register('spc_housing:breach', function(src, id)
    local c = char(src); local p = props[tonumber(id) or 0]
    if not c or not p or not p.owner or not atDoor(src, p) or inside[src] then return { ok = false } end
    local duty = core:GetState(src, 'duty')
    local grade = (core:GetGroups(src) or {})[duty]
    if (duty ~= 'pmc' and duty ~= 'pciv') or (tonumber(grade) or 0) < 2 then return { ok = false, error = 'Só polícia em serviço (cargo 2+).' } end
    log('breach', { src = src, citizenid = c.citizenid, name = c.firstName .. ' ' .. c.lastName, id = p.id }, 'warn')
    for s, pid in pairs(inside) do if pid == p.id then notify(s, 'A porta foi arrombada!', 'error') end end
    enter(src, p)
    return { ok = true }
end)

-- ===== dentro =====
lib.callback.register('spc_housing:exit', function(src)
    if not inside[src] then return false end
    local p = props[inside[src]]
    if not p then leave(src) return true end
    local e = H.TIERS[p.tier].entry
    if #(pos(src) - vector3(e.x, e.y, e.z)) > 3.0 then return false end
    leave(src)
    return true
end)

lib.callback.register('spc_housing:stash', function(src)
    local id = inside[src]
    if not id or GetPlayerRoutingBucket(src) ~= H.bucket(id) then return false end
    inv:forceOpenInventory(src, 'stash', H.stashId(id))
    return true
end)

lib.callback.register('spc_housing:keys', function(src)
    local c = char(src); local id = inside[src]; local p = id and props[id]
    if not c or not p or p.owner ~= c.citizenid then return nil end
    local list = {}
    if next(p.keys) then
        local cids = {}
        for k in pairs(p.keys) do cids[#cids + 1] = k end
        for _, r in ipairs(MySQL.query.await(('SELECT citizenid, first_name, last_name FROM characters WHERE citizenid IN (%s)'):format(('?,'):rep(#cids):sub(1, -2)), cids) or {}) do
            list[#list + 1] = { citizenid = r.citizenid, name = r.first_name .. ' ' .. r.last_name }
        end
    end
    -- quem está perto (na mesma instância) para receber chave
    local near = {}
    local here = pos(src)
    for s, pid in pairs(inside) do
        if s ~= src and pid == id and #(pos(s) - here) <= 5.0 then
            local o = char(s)
            if o and not p.keys[o.citizenid] then near[#near + 1] = { src = s, name = o.firstName .. ' ' .. o.lastName } end
        end
    end
    return { keys = list, near = near, max = H.MAX_KEYS }
end)

lib.callback.register('spc_housing:giveKey', function(src, target)
    local c = char(src); local id = inside[src]; local p = id and props[id]
    target = tonumber(target)
    if not c or not p or p.owner ~= c.citizenid or not target or inside[target] ~= id then return { ok = false } end
    if #(pos(target) - pos(src)) > 5.0 then return { ok = false } end
    local n = 0 for _ in pairs(p.keys) do n = n + 1 end
    if n >= H.MAX_KEYS then return { ok = false, error = ('Máximo de %d chaves.'):format(H.MAX_KEYS) } end
    local o = char(target); if not o or o.citizenid == c.citizenid then return { ok = false } end
    MySQL.insert.await('INSERT IGNORE INTO property_keys (property_id, citizenid) VALUES (?, ?)', { id, o.citizenid })
    p.keys[o.citizenid] = true
    notify(target, ('Você recebeu a chave de %s.'):format(p.label), 'success')
    log('key_give', { src = src, id = id, to = o.citizenid })
    return { ok = true }
end)

lib.callback.register('spc_housing:takeKey', function(src, cid)
    local c = char(src); local id = inside[src]; local p = id and props[id]
    if not c or not p or p.owner ~= c.citizenid or type(cid) ~= 'string' or not p.keys[cid] then return { ok = false } end
    MySQL.update.await('DELETE FROM property_keys WHERE property_id = ? AND citizenid = ?', { id, cid })
    p.keys[cid] = nil
    log('key_take', { src = src, id = id, from = cid })
    return { ok = true }
end)

-- ===== staff =====
lib.addCommand('imovel', { help = 'Imóveis: criar <low|medium> [rótulo] | remover <id>', params = {
    { name = 'acao', type = 'string' }, { name = 'arg', optional = true }, { name = 'rotulo', type = 'longString', optional = true } } },
function(src, args)
    if not core:HasPermission(src, 'properties.manage') then return notify(src, 'Sem permissão.', 'error') end
    if args.acao == 'criar' then
        if not H.validTier(args.arg) then return notify(src, 'Use: /imovel criar low|medium [rótulo]', 'error') end
        local v = pos(src)
        local label = (args.rotulo and #args.rotulo > 0) and args.rotulo:sub(1, 64) or ('Imóvel ' .. os.time() % 100000)
        local id = MySQL.insert.await('INSERT INTO properties (label, tier, x, y, z, h) VALUES (?, ?, ?, ?, ?, ?)',
            { label, args.arg, v.x, v.y, v.z, GetEntityHeading(GetPlayerPed(src)) })
        props[id] = { id = id, label = label, tier = args.arg, x = v.x, y = v.y, z = v.z, h = GetEntityHeading(GetPlayerPed(src)), keys = {} }
        registerStash(props[id])
        pushDoors()
        pcall(function() exports.spc_admin:Audit(src, 'property_create', nil, nil, { id = id, tier = args.arg, label = label }) end)
        log('create', { src = src, id = id, tier = args.arg, label = label })
        notify(src, ('Imóvel #%d criado aqui.'):format(id), 'success')
    elseif args.acao == 'remover' then
        local id = tonumber(args.arg); local p = id and props[id]
        if not p then return notify(src, 'Imóvel não encontrado.', 'error') end
        if p.owner or not stashEmpty(id) then return notify(src, 'Só dá para remover imóvel livre e com baú vazio.', 'error') end
        MySQL.update.await('DELETE FROM properties WHERE id = ?', { id })
        props[id] = nil
        pushDoors()
        log('remove', { src = src, id = id })
        notify(src, ('Imóvel #%d removido.'):format(id), 'success')
    else
        notify(src, 'Use: /imovel criar low|medium [rótulo] ou /imovel remover [id]', 'error')
    end
end)

-- ===== aluguel vencido e saída do jogo =====
CreateThread(function()
    Wait(5000)
    while true do
        local now = os.time()
        for id, p in pairs(props) do
            if H.shouldReclaim(p, now) then
                local who = p.owner
                MySQL.update.await('UPDATE properties SET owner_citizenid = NULL, mode = NULL, rented_until = NULL WHERE id = ?', { id })
                MySQL.update.await('DELETE FROM property_keys WHERE property_id = ?', { id })
                inv:ClearInventory(H.stashId(id))
                p.owner, p.mode, p.rentedUntil, p.keys = nil, nil, nil, {}
                log('reclaim', { id = id, citizenid = who })
            end
        end
        Wait(10 * 60 * 1000)
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    inside[src], ringing[src] = nil, nil
end)

-- quem saiu do jogo dentro de um imóvel volta na porta
AddEventHandler('spc_core:server:characterLoaded', function(src, citizenid)
    local key = 'inside:' .. tostring(citizenid)
    local id = tonumber(GetResourceKvpString(key) or '')
    if not id then return end
    DeleteResourceKvp(key)
    local p = props[id]; if not p then return end
    SetTimeout(4000, function()
        if GetPlayerPing(src) > 0 and not inside[src] then
            SetPlayerRoutingBucket(src, 0)
            SetEntityCoords(GetPlayerPed(src), p.x, p.y, p.z, false, false, false, false)
            -- grava a porta já (não espera o próximo salvamento de 5 min): a marca acima já foi apagada
            exports.spc_core:SetSavePosition(src, { x = p.x, y = p.y, z = p.z, h = p.h or 0.0 })
            exports.spc_core:SaveCharacterNow(src)
            exports.spc_core:SetSavePosition(src, nil)
        end
    end)
end)

exports('GetInside', function(src) return inside[src] end)

--- imóveis em que o personagem pode entrar (dono ou chave, contrato válido) — usado na escolha de onde nascer
exports('MyHomes', function(src)
    local c = char(src); if not c then return {} end
    local out, now = {}, os.time()
    for id, p in pairs(props) do
        if H.canEnter(p, c.citizenid, p.keys, now) then out[#out + 1] = { id = id, label = p.label, x = p.x, y = p.y, z = p.z, h = p.h } end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end)

CreateThread(function()
    load()
    pushDoors()
end)
