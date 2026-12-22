local X = dofile('game/resources/[spc-core]/spc_xeno/shared/xeno_core.lua')
local C = X.Config

describe('Xeno', function()
    local p = function(x, y, z) return { x = x, y = y, z = z } end
    it('raio válido: origem perto do atirador e dentro do alcance', function()
        truthy(X.validBeam(p(0, 0, 0), p(1, 0, 1), p(60, 0, 1), C))
        truthy(not X.validBeam(p(0, 0, 0), p(500, 0, 0), p(510, 0, 0), C), 'origem longe do atirador')
        truthy(not X.validBeam(p(0, 0, 0), p(0, 0, 0), p(200, 0, 0), C), 'além do alcance')
        truthy(not X.validBeam(p(0, 0, 0), 'x', p(1, 0, 0), C), 'tipo inválido')
    end)
    it('levitação sobe até a altura e depois flutua', function()
        eq(X.liftVelocity(10.0, 10.0, 0, C), C.LiftSpeed)
        truthy(math.abs(X.liftVelocity(12.6, 10.0, 500, C)) <= C.HoverSpeed)
    end)
    it('pulsos de dano a cada 500 ms', function()
        eq(X.ticksDue(400, 0, C), 0); eq(X.ticksDue(1000, 0, C), 2); eq(X.ticksDue(1600, 2, C), 1)
    end)
    it('no máximo 3 disparos por segundo', function()
        local h, ok = {}
        for i = 1, 3 do ok, h = X.allowShot(h, i * 10, C); truthy(ok) end
        ok, h = X.allowShot(h, 50, C); truthy(not ok)
        ok = X.allowShot(h, 1100, C); truthy(ok, 'janela andou')
    end)
end)
