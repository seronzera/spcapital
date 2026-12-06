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
    inv:AddItem(src, item, count)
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
