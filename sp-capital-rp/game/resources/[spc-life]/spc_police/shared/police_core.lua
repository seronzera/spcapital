-- Lógica pura da polícia (testada em tests/lua/test_police.lua). Spec: specs/policia-mdt.md §6
SPCPolice = {}
local P = SPCPolice

P.STATION = { x = 441.0, y = -982.0, z = 30.69 }
P.STATION_RADIUS = 40.0
P.PRISON = { yard = { x = 1680.0, y = 2513.0, z = 45.56 }, release = { x = 1846.0, y = 2585.8, z = 45.67, h = 270.0 }, radius = 250.0 }
P.CUFF_DIST, P.JAIL_DIST, P.VEHICLE_DIST = 2.0, 3.0, 5.0
P.FINE_MIN, P.FINE_MAX = 10000, 5000000
P.MAX_MONTHS = 120
P.STEP_PCT, P.MAX_STEP_PCT = 25, 50
-- preso entregue por militares (decisões D1/E3 do dono): sem policial jogador, prisão automática
P.AUTO_MONTHS = 15
P.SYSTEM_OFFICER = 'SISTEMA'   -- officer_cid de prisões sem policial jogador
P.CUSTODY_WAIT_S = 600

-- modificadores que o policial marca (os automáticos são primário e reincidência)
P.ATTENUANTS = { confession = 'Confissão', collaboration = 'Colaboração com a investigação', lawyer = 'Advogado com acordo homologado' }
P.AGGRAVANTS = { against_servant = 'Crime contra servidor em serviço', mask = 'Uso de máscara', safe_zone = 'Crime em zona segura' }

function P.isPolice(duty) return duty == 'pmc' or duty == 'pciv' or duty == 'prc' end

--- índice dos artigos { [101] = {...} }
function P.index(code)
    local idx = {}
    for _, a in ipairs(code.articles or {}) do idx[a.article] = a end
    return idx
end

--- Calcula a pena. arts = lista de números de artigo; mods = { confession=true, ..., primary=bool, recidivism=bool }
--- Retorna { months, fine, charges = {artigos válidos}, attPct, aggPct } ou nil, erro
function P.sentence(idx, arts, mods, maxMonths)
    mods = mods or {}
    local seen, charges, months, fixed, fine = {}, {}, 0, 0, 0
    for _, n in ipairs(arts or {}) do
        n = math.tointeger(tonumber(n))
        local a = n and idx[n]
        if a and not seen[n] then
            seen[n] = true
            charges[#charges + 1] = n
            if a.fixed then fixed = fixed + (a.months or 0) else months = months + (a.months or 0) end
            fine = fine + (a.fineCents or 0)
        end
    end
    if #charges == 0 then return nil, 'no_charges' end
    local att, agg = 0, 0
    for k in pairs(P.ATTENUANTS) do if mods[k] then att = att + P.STEP_PCT end end
    if mods.primary then att = att + P.STEP_PCT end
    for k in pairs(P.AGGRAVANTS) do if mods[k] then agg = agg + P.STEP_PCT end end
    if mods.recidivism then agg = agg + P.STEP_PCT end
    att, agg = math.min(att, P.MAX_STEP_PCT), math.min(agg, P.MAX_STEP_PCT)
    local adj = months * (100 - att + agg) // 100
    if months > 0 and adj < 1 then adj = 1 end
    adj = math.min(adj + fixed, maxMonths or P.MAX_MONTHS)
    table.sort(charges)
    return { months = adj, fine = fine, charges = charges, attPct = att, aggPct = agg, rawMonths = months + fixed }
end

--- o que fazer com um preso sob custódia: 'done' (já preso ou solto pela polícia) | 'auto' (15 meses) | 'wait'
function P.custodyStep(c, now, cops, st)
    if st.jailed then return 'done' end
    if not st.handcuffed then return 'done' end
    if cops == 0 or now >= c.deadline then return 'auto' end
    return 'wait'
end

--- multa avulsa: reais inteiros → centavos dentro do limite
function P.fineAmount(reais)
    local n = tonumber(reais)
    if not n or n ~= math.floor(n) then return nil end
    local c = math.tointeger(n) * 100
    if c < P.FINE_MIN or c > P.FINE_MAX then return nil end
    return c
end

local function d2(a, b) local dx, dy = a.x - b.x, a.y - b.y return dx * dx + dy * dy end
-- trabalho no presídio: cada tarefa (15 s) tira 1 min da pena, no máximo metade da pena original
P.WORK_SECS, P.WORK_MIN_OFF, P.WORK_MAX_PCT = 15, 1, 50
P.WORK_SPOTS = {
    { x = 1688.0, y = 2517.0, z = 45.56 }, { x = 1673.0, y = 2508.0, z = 45.56 }, { x = 1684.0, y = 2503.0, z = 45.56 },
    { x = 1676.0, y = 2522.0, z = 45.56 }, { x = 1692.0, y = 2509.0, z = 45.56 },
}
--- devolve novo restante e total já reduzido (ou nil se não pode mais reduzir)
function P.workReduce(left, original, reduced)
    reduced = reduced or 0
    local cap = (original or left) * P.WORK_MAX_PCT // 100
    if left <= 1 or reduced >= cap then return nil end
    local off = math.min(P.WORK_MIN_OFF, cap - reduced, left - 1)
    return left - off, reduced + off
end

function P.escaped(pos) return d2(pos, P.PRISON.yard) > P.PRISON.radius * P.PRISON.radius end
