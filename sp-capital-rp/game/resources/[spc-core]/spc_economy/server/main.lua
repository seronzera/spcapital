-- Economia inteligente (E1): preços dinâmicos, estoque da cidade, ICMS, venda das lojas e indicadores.
-- Toda decisão aqui; lojas (spc_shops) só chamam os exports. Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9
local E, Cfg = SPCEconomy.Core, SPCEconomy.Config
local core = exports.spc_core
local inv = exports.ox_inventory

local state = {}      -- [item] = { price, stock, carry, target }
local taxes = {}      -- [categoria] = %
local sales = {}      -- [item] = { {t=os.time(), qty}, ... } da última hora
local lastSale = {}   -- [src] = GetGameTimer()
local govAccountId
local ready = false

local function log(action, data, level)
    if GetResourceState('spc_logs') == 'started' then exports.spc_logs:Log('economy', action, data, level) end
end

local function notify(src, text, kind)
    TriggerClientEvent('ox_lib:notify', src, { title = 'Economia', description = text, type = kind or 'inform' })
end

local function sales1h(item, now)
    local list, total, keep = sales[item] or {}, 0, {}
    for _, s in ipairs(list) do
        if now - s.t < 3600 then total = total + s.qty; keep[#keep + 1] = s end
    end
    sales[item] = keep
    return total
end

local function recalcTarget(item, now)
    local p, s = Cfg.Products[item], state[item]
    s.target = E.targetPrice(p, s.stock, sales1h(item, now), Cfg)
end

--- Preço por unidade de um produto agora. Retorna { item, label, net, tax, pct, final, stock, trend } ou nil.
local function quote(item)
    local p, s = Cfg.Products[item], state[item]
    if not p or not s then return nil end
    local pct = taxes[p.category] or 0
    local t = E.tax(s.price, pct)
    return { item = item, label = p.label, net = s.price, tax = t, pct = pct, final = s.price + t,
        stock = s.stock, trend = E.trend(s.price, s.target or s.price), category = p.category }
end

------------------------------------------------------------------------ carga
local function load()
    govAccountId = MySQL.scalar.await('SELECT id FROM bank_accounts WHERE number = ?', { Cfg.GovernmentAccount })
    if not govAccountId then log('no_government_account', {}, 'error') end

    for cat, pct in pairs(Cfg.Taxes) do taxes[cat] = pct end
    for _, r in ipairs(MySQL.query.await("SELECT k, v FROM economy_settings WHERE k LIKE 'icms.%'") or {}) do
        local cat = r.k:sub(6)
        local pct = E.validTax(Cfg, cat, r.v)
        if pct then taxes[cat] = pct end
    end

    local rows = {}
    for _, r in ipairs(MySQL.query.await('SELECT item, price_net, stock FROM economy_products') or {}) do rows[r.item] = r end
    for item, p in pairs(Cfg.Products) do
        local r = rows[item]
        if r then
            state[item] = { price = math.tointeger(r.price_net) or p.base, stock = math.tointeger(r.stock) or p.target, carry = 0 }
        else
            state[item] = { price = p.base, stock = p.target, carry = 0 }
            MySQL.insert.await('INSERT INTO economy_products (item, price_net, stock) VALUES (?, ?, ?)', { item, p.base, p.target })
        end
        sales[item] = {}
    end

    local now = os.time()
    for _, r in ipairs(MySQL.query.await([[SELECT item, qty, UNIX_TIMESTAMP(created_at) AS t FROM economy_sales
        WHERE created_at > NOW() - INTERVAL 1 HOUR]]) or {}) do
        if sales[r.item] then table.insert(sales[r.item], { t = math.tointeger(r.t) or now, qty = math.tointeger(r.qty) or 0 }) end
    end
    for item in pairs(state) do recalcTarget(item, now) end
    ready = true
    log('loaded', { products = #MySQL.query.await('SELECT item FROM economy_products'), gov = govAccountId })
end

------------------------------------------------------------------------ relógio
local function persist()
    for item, s in pairs(state) do
        MySQL.update('UPDATE economy_products SET price_net = ?, stock = ? WHERE item = ?', { s.price, s.stock, item })
    end
end

local function indicators()
    local prices = {}
    for item, s in pairs(state) do prices[item] = s.price end
    local idx = E.basketIndex(Cfg.Products, prices, taxes, Cfg.Taxes)
    local past = MySQL.scalar.await([[SELECT basket_index FROM economy_indicators
        WHERE created_at <= NOW() - INTERVAL 24 HOUR ORDER BY created_at DESC LIMIT 1]])
    local treasury = govAccountId and (core:GetBalance(govAccountId) or 0) or 0
    local flows = MySQL.single.await([[SELECT
        COALESCE(SUM(CASE WHEN system_account LIKE 'MINT\_%' THEN -amount END), 0) AS mint,
        COALESCE(SUM(CASE WHEN system_account LIKE 'SINK\_%' THEN amount END), 0) AS sink
        FROM ledger_entries WHERE system_account IS NOT NULL AND created_at > NOW() - INTERVAL 24 HOUR]]) or {}
    local m2 = MySQL.single.await([[SELECT COUNT(*) AS n, COALESCE(SUM(b.balance), 0) AS total
        FROM characters c JOIN bank_accounts b ON b.owner_type = 'character' AND b.owner_id = c.id AND b.kind = 'checking'
        WHERE c.deleted_at IS NULL AND c.last_played_at > NOW() - INTERVAL ? DAY]], { Cfg.ActiveDays }) or {}
    local n = math.tointeger(tonumber(m2.n)) or 0
    return {
        basketIndex = idx,
        inflation24h = E.inflation(idx, tonumber(past)),
        treasury = treasury,
        mint24h = math.tointeger(tonumber(flows.mint)) or 0,
        sink24h = math.tointeger(tonumber(flows.sink)) or 0,
        activePlayers = n,
        m2PerPlayer = n > 0 and (math.tointeger(tonumber(m2.total)) or 0) // n or 0,
    }
end

local function snapshot()
    for item, s in pairs(state) do
        MySQL.insert('INSERT INTO economy_prices (item, price_net, stock) VALUES (?, ?, ?)', { item, s.price, s.stock })
    end
    MySQL.update('DELETE FROM economy_prices WHERE created_at < NOW() - INTERVAL ? DAY', { Cfg.PriceHistoryDays })
    local i = indicators()
    MySQL.insert([[INSERT INTO economy_indicators (basket_index, inflation_24h, m2_per_player, treasury, mint_24h, sink_24h, active_players)
        VALUES (?, ?, ?, ?, ?, ?, ?)]], { i.basketIndex, i.inflation24h, i.m2PerPlayer, i.treasury, i.mint24h, i.sink24h, i.activePlayers })
    log('snapshot', i)
end

CreateThread(function()
    load()
    local lastTick, lastSnap = os.time(), os.time()
    local lastSnapDb = MySQL.scalar.await('SELECT UNIX_TIMESTAMP(MAX(created_at)) FROM economy_indicators')
    if not lastSnapDb then snapshot() else lastSnap = math.tointeger(tonumber(lastSnapDb)) or lastSnap end
    while true do
        Wait(Cfg.TickSeconds * 1000)
        local now = os.time()
        local dt = now - lastTick
        lastTick = now
        for item, s in pairs(state) do
            local p = Cfg.Products[item]
            s.stock, s.carry = E.restock(s.stock, p.target, p.restock, dt, s.carry)
            recalcTarget(item, now)
            s.price = E.stepPrice(s.price, s.target, dt, Cfg)
        end
        persist()
        if now - lastSnap >= Cfg.SnapshotSeconds then
            lastSnap = now
            snapshot()
        end
    end
end)

------------------------------------------------------------------------ venda
local function legsTo(from, q, ref)
    local legs = { { from = from, to = { system = 'SINK_SHOP' }, amount = q.net, reason = 'shop.purchase', ref = ref } }
    if q.tax > 0 then
        legs[2] = { from = from, to = { id = govAccountId }, amount = q.tax, reason = 'tax.icms', ref = ref }
    end
    return legs
end

local function reverse(legs, txId)
    local out = {}
    for i, l in ipairs(legs) do
        out[i] = { from = l.to, to = l.from, amount = l.amount, reason = 'shop.refund', ref = { type = 'tx', id = txId } }
    end
    return out
end

--- Vende `qty` de `item` ao jogador. A loja (spc_shops) já conferiu distância e se a loja vende o item.
-- method: 'card' | 'cash'. Retorna { ok, item, qty, total, tax, method } ou { ok=false, error }.
local function sell(src, shopId, item, qty, method)
    if not ready or not govAccountId then return { ok = false, error = 'unavailable' } end
    local p = core:GetPlayer(src)
    if not p or not p.character then return { ok = false, error = 'not_loaded' } end
    local now = GetGameTimer()
    if lastSale[src] and now - lastSale[src] < Cfg.SaleCooldownMs then return { ok = false, error = 'rate_limited' } end
    lastSale[src] = now

    local n, err = E.validPurchase(Cfg, item, qty, method)
    if not n then return { ok = false, error = err } end
    qty = n
    local s = state[item]
    if s.stock < qty then return { ok = false, error = 'out_of_stock', stock = s.stock } end
    if not inv:CanCarryItem(src, item, qty) then return { ok = false, error = 'inventory_full' } end

    local pr = Cfg.Products[item]
    local pct = taxes[pr.category] or 0
    local unit = s.price
    local q = E.quote(unit, pct, qty, method)
    local ref = { type = 'shop', id = tostring(shopId) }
    local actor = 'char:' .. p.character.citizenid

    s.stock = s.stock - qty   -- reserva antes de esperar o banco
    local legs
    if method == 'cash' then
        if (inv:GetItemCount(src, 'money') or 0) < q.cash or not inv:RemoveItem(src, 'money', q.cash) then
            s.stock = s.stock + qty
            return { ok = false, error = 'not_enough_cash' }
        end
        legs = legsTo({ system = 'CASH_VAULT' }, q, ref)
    else
        legs = legsTo({ id = p.character.bankAccountId }, q, ref)
    end

    local ok, res = core:Execute({ legs = legs }, actor)
    if not ok then
        s.stock = s.stock + qty
        if method == 'cash' then inv:AddItem(src, 'money', q.cash) end
        return { ok = false, error = res }
    end

    if not inv:AddItem(src, item, qty) then
        -- não coube: estorno completo
        local back, err = core:Execute({ legs = reverse(legs, res.txId) }, 'system')
        if not back then log('refund_failed', { src = src, txId = res.txId, err = err }, 'error') end
        if method == 'cash' then inv:AddItem(src, 'money', q.cash) end
        s.stock = s.stock + qty
        log('delivery_failed', { src = src, item = item, qty = qty, txId = res.txId }, 'warn')
        return { ok = false, error = 'inventory_full' }
    end

    table.insert(sales[item], { t = os.time(), qty = qty })
    recalcTarget(item, os.time())
    MySQL.insert([[INSERT INTO economy_sales (item, qty, shop, character_id, unit_price, tax, total, method, ledger_tx)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)]], { item, qty, tostring(shopId), p.character.id, unit, q.tax, q.total, method, res.txId })
    log('sale', { src = src, citizenid = p.character.citizenid, shop = shopId, item = item, qty = qty,
        total = q.total, tax = q.tax, method = method, txId = res.txId })
    return { ok = true, item = item, qty = qty, total = q.total, tax = q.tax, method = method }
end

--- Salário de servidor público (spec grupos-servico.md §3 · 05-economia.md: "Mint só se o cofre estiver abaixo do piso").
--- Retorna ok, resultado, fonte ('gov' | 'mint').
exports('PayFromGovernment', function(src, cents, reason, ref)
    local p = core:GetPlayer(src)
    if not p or not p.character or math.type(cents) ~= 'integer' or cents <= 0 then return false, 'invalid', nil end
    local floor = Cfg.GovernmentFloor or 10000000
    local bal = govAccountId and core:GetBalance(govAccountId) or 0
    if govAccountId and bal - cents >= floor then
        local ok, res = core:Execute({ legs = { { from = { id = govAccountId }, to = { id = p.character.bankAccountId }, amount = cents,
            reason = reason, ref = ref } } }, 'system')
        if ok then return true, res, 'gov' end
    end
    log('gov_below_floor', { balance = bal, floor = floor, cents = cents, reason = reason }, 'warn')
    local ok, res = core:Pay(src, cents, 'MINT_SALARY', reason, ref)
    return ok, res, 'mint'
end)

exports('Quote', function(item) return quote(item) end)
exports('GetQuotes', function(items)
    local out = {}
    for i, item in ipairs(items or {}) do out[i] = quote(item) end
    return out
end)
exports('Sell', function(src, shopId, item, qty, method) return sell(src, shopId, item, qty, method) end)
exports('GetTaxes', function() local t = {}; for k, v in pairs(taxes) do t[k] = v end; return t end)

AddEventHandler('playerDropped', function() lastSale[source] = nil end)
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and ready then persist() end
end)

------------------------------------------------------------------------ staff
local CATEGORY_ALIASES = { ['eletrônico'] = 'eletronico', ['combustível'] = 'combustivel', alimentos = 'alimento',
    ['eletrônicos'] = 'eletronico', eletronicos = 'eletronico' }

lib.callback.register('spc_economy:panel', function(src)
    if not core:HasPermission(src, 'economy.read') then return { ok = false, error = 'forbidden' } end
    if not ready then return { ok = false, error = 'unavailable' } end
    local products = {}
    for item in pairs(Cfg.Products) do
        local q = quote(item)
        q.target = state[item].target
        q.base = Cfg.Products[item].base
        q.stockTarget = Cfg.Products[item].target
        q.sales1h = sales1h(item, os.time())
        products[#products + 1] = q
    end
    table.sort(products, function(a, b) return a.label < b.label end)
    local t = {}
    for cat, pct in pairs(taxes) do t[#t + 1] = { category = cat, label = Cfg.CategoryLabels[cat] or cat, pct = pct } end
    table.sort(t, function(a, b) return a.label < b.label end)
    return { ok = true, indicators = indicators(), taxes = t, products = products }
end)

RegisterCommand('economia', function(src)
    if src == 0 then
        local i = indicators()
        print(('[economia] cesta %.2f | inflação 24h %s | cofre %d | emissão %d | destruição %d | ativos %d')
            :format(i.basketIndex, tostring(i.inflation24h), i.treasury, i.mint24h, i.sink24h, i.activePlayers))
        return
    end
    if not core:HasPermission(src, 'economy.read') then return notify(src, 'Sem permissão.', 'error') end
    TriggerClientEvent('spc_economy:client:openPanel', src)
end, false)

RegisterCommand('imposto', function(src, args)
    if src ~= 0 and not core:HasPermission(src, 'economy.manage') then return notify(src, 'Sem permissão.', 'error') end
    local cat = args[1] and args[1]:lower()
    cat = CATEGORY_ALIASES[cat] or cat
    local pct, err = E.validTax(Cfg, cat, args[2])
    if not pct then
        local msg = ({ invalid_category = 'Categoria inválida. Use: alimento, geral, eletronico, combustivel.',
            invalid_value = 'Use um número inteiro. Ex.: /imposto alimento 7',
            out_of_range = ('O ICMS deve ficar entre %d%% e %d%%.'):format(Cfg.TaxMin, Cfg.TaxMax) })[err]
        if src == 0 then print(msg) else notify(src, msg, 'error') end
        return
    end
    local old = taxes[cat]
    local who = 'console'
    if src ~= 0 then
        local p = core:GetPlayer(src)
        who = p and p.character and ('char:' .. p.character.citizenid) or ('src:' .. src)
    end
    taxes[cat] = pct
    MySQL.insert.await([[INSERT INTO economy_settings (k, v, updated_by) VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE v = VALUES(v), updated_by = VALUES(updated_by)]], { 'icms.' .. cat, tostring(pct), who })
    log('tax_changed', { category = cat, from = old, to = pct, by = who }, 'warn')
    local msg = ('ICMS de %s: %d%% → %d%%.'):format(Cfg.CategoryLabels[cat] or cat, old or 0, pct)
    if src == 0 then print(msg) else notify(src, msg, 'success') end
end, false)
