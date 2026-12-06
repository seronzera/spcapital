-- Lojas: confere loja, item e distância; o preço e o pagamento são do spc_economy.
-- Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9.4–9.5
local Cfg = SPCShops.Config
local core, economy = exports.spc_core, exports.spc_economy
local byId = {}
for _, s in ipairs(Cfg.Shops) do byId[s.id] = s end
local last = {}

local function shopFor(src, shopId)
    local shop = type(shopId) == 'string' and byId[shopId]
    if not shop then return nil, 'invalid_shop' end
    local c = GetEntityCoords(GetPlayerPed(src))
    if #(c - vector3(shop.x, shop.y, shop.z)) > Cfg.MaxDistance then return nil, 'too_far' end
    return shop
end

local function sells(shop, item)
    for _, i in ipairs(Cfg.Types[shop.type].items) do if i == item then return true end end
    return false
end

lib.callback.register('spc_shops:open', function(src, shopId)
    local p = core:GetPlayer(src)
    if not p or not p.character then return { ok = false, error = 'not_loaded' } end
    local shop, err = shopFor(src, shopId)
    if not shop then return { ok = false, error = err } end
    local items = economy:GetQuotes(Cfg.Types[shop.type].items)
    if #items == 0 then return { ok = false, error = 'unavailable' } end
    return {
        ok = true, label = Cfg.Types[shop.type].label, items = items,
        balance = core:GetBalance(p.character.bankAccountId) or 0,
        cash = exports.ox_inventory:GetItemCount(src, 'money') or 0,
    }
end)

lib.callback.register('spc_shops:buy', function(src, shopId, item, qty, method)
    local now = GetGameTimer()
    if last[src] and now - last[src] < Cfg.CooldownMs then return { ok = false, error = 'rate_limited' } end
    last[src] = now
    local shop, err = shopFor(src, shopId)
    if not shop then return { ok = false, error = err } end
    if not sells(shop, item) then return { ok = false, error = 'invalid_item' } end
    return economy:Sell(src, shop.id, item, qty, method)
end)

AddEventHandler('playerDropped', function() last[source] = nil end)
