-- Lógica pura do DETRAN (testada em tests/lua/test_detran.lua). Sem gabarito aqui. Spec: detran-sistema.md §6
SPCDetran = {}
local D = SPCDetran

D.TOTEM = { x = 412.6, y = -1625.6, z = 29.29, h = 140.0 }
D.TOTEM_RADIUS = 6.0
D.CATEGORIES = {
    A = { label = 'A (motos)', fee = 300000, vehicle = 'faggio', vtype = 'bike' },
    B = { label = 'B (carros)', fee = 420000, vehicle = 'asea', vtype = 'automobile' },
}
D.RETRY_PCT = 25
D.THEORY_N, D.THEORY_PASS = 20, 14
D.THEORY_MIN_S, D.THEORY_MAX_S = 60, 20 * 60
D.THEORY_RETRY_S = 30 * 60
D.PRACTICAL_MAX_S = 10 * 60
D.SPEED_LIGHT, D.SPEED_GRAVE = 80.0, 120.0
D.MAX_LIGHT = 3
D.ROUTE_TOLERANCE = 50.0
D.ROUTE = {
    { x = 360.0, y = -1690.0, z = 29.3 }, { x = 220.0, y = -1630.0, z = 29.3 }, { x = 130.0, y = -1560.0, z = 29.3 },
    { x = 60.0, y = -1450.0, z = 29.3 }, { x = 170.0, y = -1390.0, z = 29.3 }, { x = 300.0, y = -1440.0, z = 29.3 },
    { x = 400.0, y = -1560.0, z = 29.3 }, { x = 405.0, y = -1650.0, z = 29.3 },
}

function D.retryFee(cat) local c = D.CATEGORIES[cat] return c and c.fee * D.RETRY_PCT // 100 end

--- n índices distintos de 1..total
function D.pick(n, total, rnd)
    local pool = {}
    for i = 1, total do pool[i] = i end
    for i = total, 2, -1 do local j = rnd(1, i); pool[i], pool[j] = pool[j], pool[i] end
    local out = {}
    for i = 1, math.min(n, total) do out[i] = pool[i] end
    return out
end

--- permutação de 1..n (ordem em que as alternativas aparecem)
function D.perm(n, rnd) return D.pick(n, n, rnd) end

--- corrige: session.items = { { qi, perm } }, bank = perguntas, answers[i] = posição escolhida (1..n) na ordem mostrada
function D.grade(bank, items, answers)
    local score = 0
    for i, it in ipairs(items) do
        local chosen = tonumber(type(answers) == 'table' and answers[i])
        local q = bank[it.qi]
        if chosen and q and it.perm[chosen] == q.a then score = score + 1 end
    end
    return score
end

function D.practicalPassed(faults)
    local light, grave = 0, 0
    for _, f in ipairs(faults or {}) do if f.grave then grave = grave + 1 else light = light + 1 end end
    return grave == 0 and light <= D.MAX_LIGHT, light, grave
end

--- falta por velocidade (km/h) ou nil
function D.speedFault(kmh)
    if kmh > D.SPEED_GRAVE then return { kind = 'speeding', grave = true } end
    if kmh > D.SPEED_LIGHT then return { kind = 'speeding', grave = false } end
end

function D.licenseNumber(rnd)
    local t = {}
    for i = 1, 11 do t[i] = tostring(rnd(i == 1 and 1 or 0, 9)) end
    return table.concat(t)
end

--- categorias que permitem um modelo (para a concessionária): motos exigem A, o resto B
function D.categoryFor(vtype) return vtype == 'bike' and 'A' or 'B' end
