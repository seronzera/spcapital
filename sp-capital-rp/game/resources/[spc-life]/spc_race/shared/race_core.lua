-- Lógica pura das corridas legais v1 (sem natives). Spec: docs/sp-capital-rp/specs/corrida.md
SPCRace = {}
local R = SPCRace

R.CLUB = { x = -1029.9, y = -2741.6, z = 20.17, h = 65.0 }   -- ao lado da escada rolante do aeroporto, fora do ponto de chegada (visto no jogo em 23/12)
R.CLUB_RADIUS = 4.0
R.PRACTICE_FEE, R.ENTRY_FEE = 10000, 50000       -- centavos
R.LOBBY_S, R.MAX_PLAYERS, R.MIN_PLAYERS = 60, 8, 2
R.COUNTDOWN_MS = 5000
R.CP_RADIUS = 30.0
R.MAX_SPEED = 120.0                              -- m/s
R.AFTER_FIRST_S, R.MAX_RACE_S = 90, 600
R.MODELS = { 'veto2', 'sultan' }
R.RANKING_MAX = 10

R.DEFAULT_TRACKS = {
    aeroporto = { label = 'Aeroporto', laps = 2,
        start = { x = -1265.0, y = -2985.0, z = 13.9, h = 330.0 },
        cps = {
            { x = -1160.0, y = -2800.0, z = 13.9 }, { x = -1000.0, y = -2900.0, z = 13.9 },
            { x = -1100.0, y = -3080.0, z = 13.9 }, { x = -1300.0, y = -3050.0, z = 13.9 },
        } },
}

function R.validTrack(t)
    if type(t) ~= 'table' or type(t.start) ~= 'table' or type(t.cps) ~= 'table' then return false end
    local laps = tonumber(t.laps)
    return laps ~= nil and laps >= 1 and laps <= 5 and #t.cps >= 3 and #t.cps <= 30
end

--- total de pontos a passar (o último ponto da última volta é a chegada)
function R.total(t) return #t.cps * t.laps end

--- índice do ponto (na lista da pista) para o progresso p (0 = nenhum passado)
function R.target(t, p) return (p % #t.cps) + 1 end

function R.plausible(dist, dtMs)
    if dtMs <= 0 then return false end
    return dist / (dtMs / 1000) <= R.MAX_SPEED
end

--- posição no grid: 2 colunas (3 m de cada lado), 6 m entre filas, para trás da largada
function R.gridSlot(start, i)
    local row, col = (i - 1) // 2, (i - 1) % 2
    local h = math.rad(start.h or 0)
    local fx, fy = -math.sin(h), math.cos(h)      -- frente (convenção do GTA)
    local rx, ry = fy, -fx                         -- direita
    local side = col == 0 and -3.0 or 3.0
    local back = 6.0 * row + 4.0
    return { x = start.x - fx * back + rx * side, y = start.y - fy * back + ry * side, z = start.z, h = start.h or 0 }
end

--- prêmio por colocação, em centavos (lista indexada pela posição)
function R.prizes(pot, n)
    if n < 2 then return {} end
    if n == 2 then return { pot * 70 // 100 } end
    return { pot * 50 // 100, pot * 25 // 100, pot * 10 // 100 }
end

function R.fmt(ms)
    ms = math.floor(ms)
    return ('%d:%02d.%03d'):format(ms // 60000, (ms // 1000) % 60, ms % 1000)
end

--- ranking: { {cid, name, ms} } — 1 linha por personagem, ordenado, até RANKING_MAX. Retorna lista, posição (ou nil)
function R.addRanking(list, cid, name, ms)
    local out, found = {}, false
    for _, e in ipairs(list or {}) do
        if e.cid == cid then
            found = true
            if ms < e.ms then out[#out + 1] = { cid = cid, name = name, ms = ms } else out[#out + 1] = e end
        else out[#out + 1] = e end
    end
    if not found then out[#out + 1] = { cid = cid, name = name, ms = ms } end
    table.sort(out, function(a, b) return a.ms < b.ms end)
    while #out > R.RANKING_MAX do out[#out] = nil end
    for i, e in ipairs(out) do if e.cid == cid and e.ms == ms then return out, i end end
    return out, nil
end

function R.slug(s)
    s = tostring(s or ''):lower():gsub('[^%w]', '')
    return #s >= 2 and #s <= 20 and s or nil
end
