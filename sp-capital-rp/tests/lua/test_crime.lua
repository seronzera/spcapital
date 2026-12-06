-- Testes do crime v1 (specs/crime-v1.md)
dofile('game/resources/[spc-crime]/spc_crime/shared/crime_core.lua')
local C = SPCCrime

describe('spc_crime', function()

local function seq(list) local i = 0 return function() i = i + 1 return list[i] end end

    it('zonas seguras', function()
    truthy(C.inSafeZone({ x = 450, y = -980, z = 30 }))
    truthy(not C.inSafeZone({ x = 2224, y = 5577, z = 53 }))
end)

    it('loja mais próxima dentro do raio', function()
    eq(C.nearestStore({ x = 26, y = -1345, z = 29.5 }).id, 'innocence')
    eq(C.nearestStore({ x = 0, y = 0, z = 0 }), nil)
end)

    it('ids de loja únicos', function()
    local seen = {}
    for _, s in ipairs(C.STORES) do truthy(not seen[s.id], s.id) seen[s.id] = true end
end)

    it('colheita respeita o teto por hora', function()
    local r = function(a, b) return b end
    eq(C.harvestAmount(r, 0), 3)
    eq(C.harvestAmount(r, 39), 1)
    eq(C.harvestAmount(r, 40), 0)
end)

    it('processamento 4 → 1', function()
    eq(C.processable(9), 2)
    eq(C.processable(3), 0)
end)

    it('venda recusada, normal e com denúncia', function()
    local s = C.sale(function() return 10 end, 5)      -- 10 <= 20 → recusa
    truthy(s.refused)
    local vals = seq({ 50, 2, 100, 120, 5 })           -- não recusa, 2 unidades, R$100 + R$120, alerta (5 <= 12)
    s = C.sale(function() return vals() end, 5)
    truthy(not s.refused); eq(s.count, 2); eq(s.cents, 22000); truthy(s.alert)
    s = C.sale(function() return 50 end, 0)
    truthy(s.refused)
end)

    it('venda não passa do que o jogador tem', function()
    local vals = seq({ 50, 3, 90, 99 })
    local s = C.sale(function() return vals() end, 1)
    eq(s.count, 1); eq(s.cents, 9000)
end)

    it('roubo exige polícia e respeita recargas', function()
    local ok, why = C.canRob(1000, 1, nil, nil); truthy(not ok); eq(why, 'cops')
    ok, why = C.canRob(1000, 2, 1000 - 60, nil); truthy(not ok); eq(why, 'store_cd')
    ok, why = C.canRob(5000, 2, 1000, 5000 - 30); truthy(not ok); eq(why, 'player_cd')
    ok = C.canRob(5000, 3, 1000, 1000); truthy(ok)
end)

    it('lavagem mínimo, teto diário e taxa de 40%', function()
    local ok, err = C.launder(500, 0); truthy(not ok); eq(err, 'min')
    ok, err = C.launder(10000, 20000); truthy(not ok); eq(err, 'day_max')
    local net, fee
    ok, net, fee = C.launder(10000, 0); truthy(ok); eq(net, 6000); eq(fee, 4000)
    ok, net, fee = C.launder(1001, 0); eq(net + fee, 1001); eq(fee, 401)
end)

    it('posição aproximada fica dentro do raio', function()
    local p = C.approx({ x = 0, y = 0, z = 0 }, 40, function() return 0.999 end)
    truthy(C.dist(p, { x = 0, y = 0, z = 0 }) <= 40.0001)
end)
end)
