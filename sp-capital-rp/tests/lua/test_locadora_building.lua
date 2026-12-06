-- Prédio da Locadora: conversão local → mundo precisa bater com o gerador (tools/mapgen/locadora.py)
local L = dofile('game/resources/[spc-maps]/spc_locadora/shared/locadora_core.lua')
dofile('game/resources/[spc-core]/spc_rental/shared/config.lua')
local C = SPCRental.Config

local function near(a, b, tol) return math.abs(a - b) <= (tol or 0.02) end

describe('Prédio da locadora', function()
    it('origem fica no lugar do toldo antigo', function()
        local x, y, z = L.toWorld(0, 0, 0)
        truthy(near(x, -1004.43) and near(y, -2674.83) and near(z, 12.78))
    end)
    it('fundos (+Y) apontam para o heading 330 e a fachada para 150 (terminal)', function()
        truthy(near(L.heading(0, 1), 330.0, 0.01)); truthy(near(L.heading(0, -1), 150.0, 0.01))
        truthy(near(L.heading(1, 0), 240.0, 0.01))
    end)
    it('+X local aponta para o estacionamento (leste-sudeste)', function()
        local x, y = L.toWorld(10, 0, 0)
        truthy(near(x, -1004.43 + 8.66) and near(y, -2674.83 - 5.0))
    end)
    it('balcão da locadora fica atrás do balcão do prédio', function()
        local p = L.Points.clerk
        local x, y, z = L.toWorld(p[1], p[2], p[3] + 1.0)
        truthy(near(C.Counter.x, x) and near(C.Counter.y, y) and near(C.Counter.z, z), 'Counter fora do prédio')
        truthy(near(C.Counter.h, L.heading(0, -1), 0.5))
    end)
    it('vagas ficam no estacionamento à direita do prédio', function()
        local a = math.rad(30)   -- mundo → local (rotação inversa)
        for i, s in ipairs(C.Spots) do
            local dx, dy = s.x - L.Origin.x, s.y - L.Origin.y
            local lx = dx * math.cos(a) - dy * math.sin(a)
            truthy(lx > 20 and lx < 50, ('vaga %d fora do estacionamento (x local %.1f)'):format(i, lx))
        end
    end)
    it('vagas não se sobrepõem (carro cabe entre as faixas)', function()
        for i = 2, #C.Spots do
            local a, b = C.Spots[i - 1], C.Spots[i]
            local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
            truthy(d > 2 * C.SpotClearRadius * 0.7 and d > 3.0, ('vagas %d e %d a %.1f m'):format(i - 1, i, d))
        end
    end)
end)
