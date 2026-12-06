-- Testes de carros próprios e combustível (specs/veiculos.md §6)
dofile('game/resources/[spc-life]/spc_vehicles/shared/vehicles_core.lua')
dofile('game/resources/[spc-life]/spc_vehicles/shared/vehicles_data.lua')
local V, D = SPCVehicles, SPCVehicles.Data

describe('spc_vehicles v1', function()
    it('placa Mercosul e RENAVAM', function()
        local seed = 3
        local function rnd(a, b) seed = (seed * 1103515245 + 12345) % 2147483648; return a + seed % (b - a + 1) end
        for _ = 1, 200 do
            local p = V.newPlate(rnd)
            truthy(V.isMercosul(p), p)
            eq(#p, 7)
            local r = V.newRenavam(rnd)
            eq(#r, 11); truthy(r:match('^[1-9]%d+$'), r)
        end
        truthy(not V.isMercosul('LOC12345'))
    end)
    it('combustível só desce', function()
        eq(V.acceptFuel(50, 49.5), 49.5)
        eq(V.acceptFuel(50, 50), nil)
        eq(V.acceptFuel(50, 80), nil)
        eq(V.acceptFuel(50, -3), 0)
        eq(V.acceptFuel(nil, 10), nil)
        eq(V.acceptFuel(50, 'x'), nil)
        eq(V.acceptFuel(50, 0 / 0), nil)
    end)
    it('gasto cresce com rotação e é zero parado', function()
        eq(V.fuelUse(0, 1, 10), 0.0)
        truthy(V.fuelUse(1.0, 1, 10) > V.fuelUse(0.5, 1, 10))
        local perHour = V.fuelUse(0.5, 1.0, 3600)
        truthy(perHour > 50 and perHour < 120, 'tanque dura ~1 h em rotação média: ' .. perHour)
    end)
    it('abastecer cobra só o que cabe', function()
        local pts, cost = V.refuel(90, 50, D.FUEL_PRICE_PER_POINT)
        eq(pts, 10); eq(cost, 3250)
        eq(V.refuel(100, 10, 325), nil)
        eq(V.refuel(10, 0, 325), nil)
        eq(V.refuel(10, 2.5, 325), nil)
    end)
    it('posto mais perto e vaga livre', function()
        truthy(V.nearStation({ x = 265, y = -1260 }, D.STATIONS, D.STATION_RADIUS))
        eq(V.nearStation({ x = 0, y = 0 }, D.STATIONS, D.STATION_RADIUS), nil)
        local spots = D.GARAGES.praca.spots
        eq(V.freeSpot(spots, {}), spots[1])
        eq(V.freeSpot(spots, { spots[1] }), spots[2])
        local all = {}; for i, s in ipairs(spots) do all[i] = s end
        eq(V.freeSpot(spots, all), nil)
    end)
    it('catálogo: preços inteiros, modelos únicos, garagem padrão existe', function()
        local seen = {}
        for _, c in ipairs(D.CATALOG) do
            eq(math.type(c.price), 'integer', c.model); truthy(not seen[c.model], c.model); seen[c.model] = true
        end
        truthy(D.GARAGES[D.DEFAULT_GARAGE])
        eq(V.findModel(D.CATALOG, 'sultan').label, 'Karin Sultan')
        eq(math.type(D.TAKE_FEE), 'integer'); eq(math.type(D.IMPOUND.fee), 'integer')
    end)
end)
