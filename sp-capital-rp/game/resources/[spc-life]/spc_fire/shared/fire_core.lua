-- Lógica pura dos bombeiros v1 (sem natives). Spec: docs/sp-capital-rp/specs/bombeiros.md
SPCFire = {}
local F = SPCFire

F.INTERVAL_MIN, F.INTERVAL_MAX = 25 * 60, 45 * 60
F.DURATION_S = 20 * 60
F.SHOW_RADIUS = 300.0
F.OUT_RADIUS = 15.0
F.BONUS_BASE, F.BONUS_PER = 150000, 30000   -- centavos
F.LOCKER_RADIUS = 6.0

-- lugares possíveis (coordenadas de rua; o cliente ajusta a altura ao chão)
F.PLACES = {
    { label = 'Lixeira pegando fogo — Strawberry', x = 240.0, y = -1400.0, z = 29.5 },
    { label = 'Carro em chamas — Mirror Park', x = 1130.0, y = -650.0, z = 56.8 },
    { label = 'Mato queimando — Vinewood Hills', x = 750.0, y = 1200.0, z = 330.0 },
    { label = 'Galpão — Porto', x = 860.0, y = -2350.0, z = 30.3 },
    { label = 'Lixeira — Little Seoul', x = -660.0, y = -880.0, z = 24.5 },
    { label = 'Mato — Sandy Shores', x = 1650.0, y = 3700.0, z = 34.4 },
    { label = 'Carro em chamas — Del Perro', x = -1450.0, y = -620.0, z = 30.8 },
    { label = 'Galpão — Paleto Bay', x = 110.0, y = 6620.0, z = 31.8 },
}

function F.nextDelay(rnd) return rnd(F.INTERVAL_MIN, F.INTERVAL_MAX) end

--- focos ao redor do centro: n entre 3 e 6, até 8 m. rndf() em [0,1)
function F.makePoints(place, rnd, rndf)
    local n = rnd(3, 6)
    local pts = {}
    for i = 1, n do
        local a = rndf() * 2 * math.pi
        local d = 1.5 + rndf() * 6.5
        pts[i] = { x = place.x + math.cos(a) * d, y = place.y + math.sin(a) * d, z = place.z, out = false }
    end
    return pts
end

function F.allOut(pts)
    for _, p in ipairs(pts) do if not p.out then return false end end
    return true
end

--- bônus de cada bombeiro: counts = { [src] = focos apagados }
function F.bonuses(counts)
    local out = {}
    for src, n in pairs(counts) do
        if n > 0 then out[src] = F.BONUS_BASE + F.BONUS_PER * n end
    end
    return out
end

function F.canStart(firefighters, active) return firefighters > 0 and not active end
