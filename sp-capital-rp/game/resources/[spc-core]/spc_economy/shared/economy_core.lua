-- Núcleo puro da economia: fatores de preço, imposto, estoque e índices. Sem banco, sem natives.
-- Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9
SPCEconomy = SPCEconomy or {}
local E = {}
SPCEconomy.Core = E

local function clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
local function round(v) return math.floor(v + 0.5) end
E.clamp, E.round = clamp, round

--- Estoque baixo encarece, estoque sobrando barateia.
function E.stockFactor(stock, target, cfg)
    if target <= 0 then return 1.0 end
    return clamp(1 + cfg.StockWeight * (1 - stock / target), cfg.StockMin, cfg.StockMax)
end

--- Vendendo mais que o normal encarece; menos, barateia.
function E.demandFactor(sales1h, normal, cfg)
    if normal <= 0 then return 1.0 end
    return clamp(1 + cfg.DemandWeight * (sales1h / normal - 1), cfg.DemandMin, cfg.DemandMax)
end

--- Preço-alvo sem imposto (centavos inteiros), entre piso e teto.
function E.targetPrice(p, stock, sales1h, cfg, event)
    local v = p.base * E.stockFactor(stock, p.target, cfg) * E.demandFactor(sales1h, p.normal, cfg) * (event or 1.0)
    return clamp(round(v), round(p.base * cfg.Floor), round(p.base * cfg.Ceiling))
end

--- Anda do preço atual em direção ao alvo, no máximo MaxMovePerHour proporcional a dt (segundos).
function E.stepPrice(price, target, dt, cfg)
    if price == target then return price end
    local maxDelta = math.max(1, math.floor(price * cfg.MaxMovePerHour * dt / 3600))
    if target > price then return math.min(target, price + maxDelta) end
    return math.max(target, price - maxDelta)
end

--- Imposto em centavos (arredondado).
function E.tax(net, pct)
    return round(net * pct / 100)
end

--- Orçamento de uma compra. method 'cash' arredonda o total para cima em reais inteiros
-- (a sobra vai para a parte sem imposto). Retorna { net, tax, total, cash (reais) }.
function E.quote(unitNet, pct, qty, method)
    local net = unitNet * qty
    local tax = E.tax(net, pct)
    local total = net + tax
    local cash
    if method == 'cash' then
        cash = (total + 99) // 100
        net = net + (cash * 100 - total)
        total = cash * 100
    end
    return { net = net, tax = tax, total = total, cash = cash }
end

--- Reposição do fornecedor NPC. carry guarda a fração entre ticks. Nunca passa do alvo.
-- Retorna novoEstoque, novoCarry.
function E.restock(stock, target, perHour, dt, carry)
    if stock >= target then return stock, 0 end
    local add = perHour * dt / 3600 + (carry or 0)
    local whole = math.floor(add + 1e-9)   -- evita 0,999… de ponto flutuante
    return math.min(target, stock + whole), math.max(0, add - whole)
end

--- Índice da Cesta Capital (base 100): preço final atual × peso ÷ preço final base com imposto padrão × peso.
-- prices[item] = preço sem imposto atual; taxes[cat] = % atual.
function E.basketIndex(products, prices, taxes, defaultTaxes)
    local now, base = 0, 0
    for item, p in pairs(products) do
        if p.basket then
            local cur = prices[item] or p.base
            now = now + p.basket * (cur + E.tax(cur, taxes[p.category] or 0))
            base = base + p.basket * (p.base + E.tax(p.base, defaultTaxes[p.category] or 0))
        end
    end
    if base == 0 then return 100.0 end
    return math.floor(now / base * 10000 + 0.5) / 100
end

--- Inflação em % entre dois índices (nil se não houver o anterior).
function E.inflation(nowIdx, pastIdx)
    if not pastIdx or pastIdx <= 0 then return nil end
    return math.floor((nowIdx / pastIdx - 1) * 10000 + 0.5) / 100
end

--- Valida mudança de ICMS. Retorna pct inteiro ou nil, erro.
function E.validTax(cfg, category, pct)
    if type(category) ~= 'string' or cfg.Taxes[category] == nil then return nil, 'invalid_category' end
    pct = tonumber(pct)
    if not pct or pct ~= math.floor(pct) then return nil, 'invalid_value' end
    pct = math.tointeger(pct)
    if pct < cfg.TaxMin or pct > cfg.TaxMax then return nil, 'out_of_range' end
    return pct
end

--- Valida um pedido de compra. Retorna qty inteiro ou nil, erro.
function E.validPurchase(cfg, item, qty, method)
    if type(item) ~= 'string' or not cfg.Products[item] then return nil, 'invalid_item' end
    if method ~= 'card' and method ~= 'cash' then return nil, 'invalid_method' end
    qty = math.tointeger(qty)
    if not qty or qty < 1 or qty > cfg.MaxQty then return nil, 'invalid_qty' end
    return qty
end

--- Tendência para mostrar na loja: 1 sobe, -1 desce, 0 estável (diferença >1% do preço).
function E.trend(price, target)
    if target > price * 1.01 then return 1 elseif target < price * 0.99 then return -1 end
    return 0
end

return E
