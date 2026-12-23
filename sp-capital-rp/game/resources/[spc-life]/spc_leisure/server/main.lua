-- Servidor do lazer v1: pesca e academia. O servidor confere lugar, tempo, itens e dinheiro. Spec: specs/lazer-v1.md
local L = SPCLeisure
local core = exports.spc_core
local inv = exports.ox_inventory
local fishing = {}   -- src → { ready, water }
local training = {}  -- src → { ready }

local function log(action, data, level) pcall(function() exports.spc_logs:Log('leisure', action, data, level) end) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function pos(src) local v = GetEntityCoords(GetPlayerPed(src)) return { x = v.x, y = v.y, z = v.z } end
local function moneyErr(e) return e == 'insufficient_funds' and 'Saldo insuficiente no banco.' or 'Pagamento não concluído.' end

-- ===== peixaria =====
lib.callback.register('spc_leisure:shopBuy', function(src, what, packs)
    local c = char(src); if not c or not L.shopNear(pos(src), 5.0) then return { ok = false } end
    local item, count, cost
    if what == 'rod' then item, count, cost = 'fishingrod', 1, L.ROD_PRICE
    elseif what == 'bait' then
        packs = math.tointeger(tonumber(packs) or 0)
        if not packs or packs < 1 or packs > 10 then return { ok = false } end
        item, count, cost = 'fishbait', packs * L.BAIT_PACK, packs * L.BAIT_PACK_PRICE
    else return { ok = false } end
    if not inv:CanCarryItem(src, item, count) then return { ok = false, error = 'Mochila cheia.' } end
    local ok, err = core:Charge(src, cost, 'SINK_SHOP', 'leisure.fish_shop', { type = 'item', id = item })
    if not ok then return { ok = false, error = moneyErr(err) } end
    if not inv:AddItem(src, item, count) then
        -- a mochila mudou entre a conferência e a entrega: o dinheiro volta
        core:Pay(src, cost, 'SINK_SHOP', 'leisure.refund', { type = 'tx', id = err and err.txId })
        return { ok = false, error = 'Mochila cheia. O dinheiro voltou.' }
    end
    log('shop_buy', { src = src, item = item, count = count, cost = cost })
    return { ok = true }
end)

lib.callback.register('spc_leisure:shopSell', function(src)
    local c = char(src); if not c or not L.shopNear(pos(src), 5.0) then return { ok = false } end
    local counts = {}
    for item in pairs(L.PRICES) do
        local n = inv:GetItemCount(src, item) or 0
        if n > 0 then counts[item] = n end
    end
    if not next(counts) then return { ok = false, error = 'Você não tem peixe.' } end
    local soldToday = core:GetCreditedToday(c.bankAccountId, 'leisure.fish_sale') or 0
    local sold, total = L.saleValue(counts, soldToday)
    if not next(sold) then return { ok = false, error = 'A peixaria já comprou o máximo de você hoje.' } end
    for item, n in pairs(sold) do
        if not inv:RemoveItem(src, item, n) then sold[item] = nil end
    end
    -- recalcula pelo que saiu de fato
    local paid = 0
    for item, n in pairs(sold) do paid = paid + L.PRICES[item] * n end
    if paid > 0 then
        local ok, err = core:Pay(src, paid, 'MINT_NPC_SALE', 'leisure.fish_sale', { type = 'character', id = c.citizenid })
        if not ok then
            for item, n in pairs(sold) do inv:AddItem(src, item, n) end
            return { ok = false, error = 'A peixaria não conseguiu pagar agora.' }
        end
    end
    log('fish_sale', { src = src, citizenid = c.citizenid, sold = sold, cents = paid })
    return { ok = true, cents = paid }
end)

-- ===== pesca =====
lib.callback.register('spc_leisure:cast', function(src)
    local c = char(src); if not c or fishing[src] then return { ok = false } end
    local spot = L.spotAt(pos(src))
    if not spot then return { ok = false, error = 'Aqui não dá peixe. Vá a um píer ou ao Alamo Sea.' } end
    if (inv:GetItemCount(src, 'fishingrod') or 0) < 1 then return { ok = false, error = 'Você precisa de uma vara.' } end
    if (inv:GetItemCount(src, 'fishbait') or 0) < 1 then return { ok = false, error = 'Sem isca.' } end
    local wait = L.waitTime(math.random)
    fishing[src] = { ready = os.time() + wait - 1, water = spot.water, spot = spot }
    return { ok = true, wait = wait }
end)

lib.callback.register('spc_leisure:reel', function(src, success)
    local f = fishing[src]; fishing[src] = nil
    if not f or os.time() < f.ready then return { ok = false } end
    if L.dist(pos(src), f.spot) > f.spot.r + 5.0 then return { ok = false } end
    if not inv:RemoveItem(src, 'fishbait', 1) then return { ok = false, error = 'Sem isca.' } end
    if success ~= true then return { ok = true, caught = false } end
    if math.random(1, 100) <= L.ROD_BREAK_PCT then
        inv:RemoveItem(src, 'fishingrod', 1)
        log('rod_broke', { src = src })
        return { ok = true, caught = false, broke = true }
    end
    local item = L.rollFish(f.water, math.random)
    if not inv:CanCarryItem(src, item, 1) then return { ok = true, caught = false, full = true } end
    inv:AddItem(src, item, 1)
    log('catch', { src = src, item = item, spot = f.spot.id })
    return { ok = true, caught = true, item = item }
end)

-- ===== academia =====
local function fitKey(cid) return 'fit:' .. cid end
local function getFit(cid)
    local ok, st = pcall(json.decode, GetResourceKvpString(fitKey(cid)) or '{}')
    st = (ok and type(st) == 'table') and st or {}
    st.fit = st.fit or 0
    return L.decay(st, os.time())
end
local function saveFit(cid, st) SetResourceKvp(fitKey(cid), json.encode(st)) end

lib.callback.register('spc_leisure:trainStart', function(src)
    local c = char(src); if not c or training[src] then return { ok = false } end
    if not L.inGym(pos(src)) then return { ok = false, error = 'Treine na academia (Muscle Beach).' } end
    local st = getFit(c.citizenid)
    if st.day == os.date('%Y-%m-%d') and (st.count or 0) >= L.FIT_DAY_MAX then
        return { ok = false, error = 'Chega por hoje: o corpo precisa descansar.' }
    end
    training[src] = { ready = os.time() + L.WORKOUT_S - 1, start = pos(src) }
    return { ok = true, secs = L.WORKOUT_S }
end)

lib.callback.register('spc_leisure:trainDone', function(src)
    local t = training[src]; training[src] = nil
    local c = char(src)
    if not t or not c or os.time() < t.ready or not L.inGym(pos(src)) or L.dist(pos(src), t.start) > 3.0 then return { ok = false } end
    local st, ok = L.train(getFit(c.citizenid), os.date('%Y-%m-%d'), os.time())
    if not ok then return { ok = false } end
    saveFit(c.citizenid, st)
    pcall(function() exports.spc_needs:AddStress(src, L.WORKOUT_STRESS, 'gym') end)
    TriggerClientEvent('spc_leisure:fitness', src, st.fit)
    log('train', { src = src, citizenid = c.citizenid, fit = st.fit })
    return { ok = true, fit = st.fit, left = L.FIT_DAY_MAX - st.count }
end)

AddEventHandler('spc_core:server:characterLoaded', function(src, citizenid)
    local st = getFit(citizenid)
    saveFit(citizenid, st)
    TriggerClientEvent('spc_leisure:fitness', src, st.fit)
end)

AddEventHandler('playerDropped', function()
    fishing[source], training[source] = nil, nil
end)

-- ===== caça (v1.1) =====
local lastHarvest = {}   -- src → os.time()

local function hasLicense(src)
    for _, it in ipairs(inv:Search(src, 'slots', 'hunting_license') or {}) do
        if L.licenseValid(it.metadata, os.time()) then return true end
    end
    return false
end

lib.callback.register('spc_leisure:lodgeBuy', function(src, what)
    local c = char(src); if not c or not L.nearLodge(pos(src)) then return { ok = false } end
    local item, count, cost, meta
    if what == 'license' then
        if hasLicense(src) then return { ok = false, error = 'Sua licença ainda vale.' } end
        local exp = os.time() + L.LICENSE_DAYS * 86400
        item, count, cost = 'hunting_license', 1, L.LICENSE_PRICE
        meta = { name = c.firstName .. ' ' .. c.lastName, expires = exp,
            description = ('Licença de caça de %s %s · vale até %s'):format(c.firstName, c.lastName, os.date('%d/%m/%Y', exp)) }
    else
        local s = L.HUNT_SHOP[what]; if not s then return { ok = false } end
        if s.license and not hasLicense(src) then return { ok = false, error = 'Precisa da licença de caça válida.' } end
        if s.count == 1 and s.item:sub(1, 7) == 'WEAPON_' and (inv:GetItemCount(src, s.item) or 0) > 0 then
            return { ok = false, error = 'Você já tem um.' }
        end
        item, count, cost = s.item, s.count, s.price
    end
    if not inv:CanCarryItem(src, item, count) then return { ok = false, error = 'Mochila cheia.' } end
    local ok, err = core:Charge(src, cost, 'SINK_SHOP', 'leisure.hunt_shop', { type = 'item', id = item })
    if not ok then return { ok = false, error = moneyErr(err) } end
    if not inv:AddItem(src, item, count, meta) then
        -- a mochila mudou entre a conferência e a entrega: o dinheiro volta
        core:Pay(src, cost, 'SINK_SHOP', 'leisure.refund', { type = 'tx', id = err and err.txId })
        return { ok = false, error = 'Mochila cheia. O dinheiro voltou.' }
    end
    log('hunt_buy', { src = src, citizenid = c.citizenid, item = item, count = count, cost = cost })
    return { ok = true }
end)

lib.callback.register('spc_leisure:lodgeSell', function(src)
    local c = char(src); if not c or not L.nearLodge(pos(src)) then return { ok = false } end
    local counts = {}
    for item in pairs(L.HUNT_PRICES) do
        local n = inv:GetItemCount(src, item) or 0
        if n > 0 then counts[item] = n end
    end
    if not next(counts) then return { ok = false, error = 'Você não tem carne nem couro.' } end
    local soldToday = core:GetCreditedToday(c.bankAccountId, 'leisure.hunt_sale') or 0
    local sold = L.saleValue(counts, soldToday, L.HUNT_PRICES, L.HUNT_SALE_DAY_MAX)
    if not next(sold) then return { ok = false, error = 'A loja já comprou o máximo de você hoje.' } end
    for item, n in pairs(sold) do if not inv:RemoveItem(src, item, n) then sold[item] = nil end end
    local paid = 0
    for item, n in pairs(sold) do paid = paid + L.HUNT_PRICES[item] * n end
    if paid > 0 then
        local ok = core:Pay(src, paid, 'MINT_NPC_SALE', 'leisure.hunt_sale', { type = 'character', id = c.citizenid })
        if not ok then
            for item, n in pairs(sold) do inv:AddItem(src, item, n) end
            return { ok = false, error = 'A loja não conseguiu pagar agora.' }
        end
    end
    log('hunt_sale', { src = src, citizenid = c.citizenid, sold = sold, cents = paid })
    return { ok = true, cents = paid }
end)

local MODEL_BY_HASH = {}
for name in pairs(L.ANIMALS) do MODEL_BY_HASH[joaat(name)] = name end

-- esfolar: o animal precisa existir na rede, estar morto, ter sido morto por quem esfola, na zona e perto
lib.callback.register('spc_leisure:harvest', function(src, netId)
    local c = char(src); if not c then return { ok = false } end
    if os.time() - (lastHarvest[src] or 0) < L.HARVEST_COOLDOWN_S then return { ok = false, error = 'Calma, termine o anterior.' } end
    local ent = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not ent or ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 1 then return { ok = false } end
    local model = MODEL_BY_HASH[GetEntityModel(ent)]
    if not model then return { ok = false } end
    local ped = GetPlayerPed(src)
    local ep = GetEntityCoords(ent)
    if not L.inHunt(ep) then return { ok = false, error = 'Fora da área de caça.' } end
    if #(GetEntityCoords(ped) - ep) > 4.0 then return { ok = false } end
    if GetEntityHealth(ent) > 0 then return { ok = false, error = 'O animal ainda está vivo.' } end
    if Entity(ent).state.harvested then return { ok = false } end
    if GetPedSourceOfDeath(ent) ~= ped then return { ok = false, error = 'Não foi você que abateu.' } end
    if (inv:GetItemCount(src, 'WEAPON_KNIFE') or 0) < 1 then return { ok = false, error = 'Precisa de uma faca.' } end
    local y = L.harvestYield(model)
    for item, n in pairs(y) do if not inv:CanCarryItem(src, item, n) then return { ok = false, error = 'Mochila cheia.' } end end
    Entity(ent).state:set('harvested', true, true)
    lastHarvest[src] = os.time()
    for item, n in pairs(y) do inv:AddItem(src, item, n) end
    DeleteEntity(ent)
    log('harvest', { src = src, citizenid = c.citizenid, animal = model })
    return { ok = true, label = L.ANIMALS[model].label }
end)

AddEventHandler('playerDropped', function() lastHarvest[source] = nil end)
