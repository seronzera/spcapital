-- Lógica pura do crime v1 (sem natives). Spec: docs/sp-capital-rp/specs/crime-v1.md
SPCCrime = {}
local C = SPCCrime

C.FIELD = { x = 2224.0, y = 5577.0, z = 53.8, r = 35.0 }          -- plantação (Grapeseed)
C.LAB = { x = 1391.9, y = 3605.5, z = 38.9, r = 6.0 }              -- galpão (Sandy Shores)
C.FENCE = { x = 153.0, y = -3077.0, z = 7.0, h = 270.0, r = 4.0 }  -- doleiro (Porto)

C.HARVEST_MAX_HOUR = 40
C.PROCESS_IN, C.PROCESS_OUT = 4, 1
C.SALE_MIN, C.SALE_MAX = 9000, 14000          -- centavos por trouxinha
C.SALE_REFUSE_PCT, C.SALE_ALERT_PCT = 20, 12
C.SALE_COOLDOWN_S = 15
C.SAFE_RADIUS = 120.0

C.ROB_COPS = 2
C.ROB_STORE_CD_S, C.ROB_PLAYER_CD_S = 20 * 60, 10 * 60
C.ROB_MIN, C.ROB_MAX = 1200, 2400               -- reais
C.ROB_TIME_S, C.ROB_MOVE_MAX = 25, 3.0
C.LOCKPICK_BREAK_PCT = 50

C.LAUNDER_MIN, C.LAUNDER_DAY_MAX = 1000, 25000  -- reais
C.LAUNDER_FEE_PCT, C.LAUNDER_ALERT_PCT = 40, 10
C.LOCKPICK_PRICE = 350                          -- reais em espécie

C.SAFE_ZONES = {
    { x = 441.0, y = -982.0, z = 30.7 },      -- delegacia
    { x = 308.3, y = -595.3, z = 43.3 },      -- hospital central
    { x = 1838.9, y = 3673.6, z = 34.3 },     -- posto Sandy
    { x = -254.9, y = 6330.0, z = 32.4 },     -- posto Paleto
    { x = 412.6, y = -1625.6, z = 29.3 },     -- DETRAN
    { x = -265.0, y = -963.6, z = 31.2 },     -- Agência de empregos
}

C.STORES = {
    { id = 'innocence', label = '24 Horas Innocence', x = 25.7, y = -1347.3, z = 29.5 },
    { id = 'grove', label = 'Mercadinho Grove', x = -47.5, y = -1757.5, z = 29.4 },
    { id = 'seoul', label = 'Mercadinho Little Seoul', x = -707.5, y = -914.2, z = 19.2 },
    { id = 'clinton', label = '24 Horas Clinton', x = 373.9, y = 325.9, z = 103.6 },
    { id = 'mirror_liquor', label = 'Adega Mirror Park', x = 1135.8, y = -982.3, z = 46.4 },
    { id = 'vespucci_liquor', label = 'Adega Vespucci', x = -1222.9, y = -906.9, z = 12.3 },
    { id = 'mirror', label = 'Mercadinho Mirror Park', x = 1163.4, y = -323.8, z = 69.2 },
    { id = 'sandy', label = '24 Horas Sandy Shores', x = 1961.5, y = 3740.7, z = 32.3 },
    { id = 'paleto', label = '24 Horas Paleto', x = 1729.2, y = 6414.1, z = 35.0 },
    { id = 'chumash', label = '24 Horas Chumash', x = -3241.9, y = 1001.5, z = 12.8 },
}

local function dist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0) - (b.z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
C.dist = dist

function C.inSafeZone(pos)
    for _, z in ipairs(C.SAFE_ZONES) do if dist(pos, z) <= C.SAFE_RADIUS then return true end end
    return false
end

function C.nearestStore(pos, maxd)
    local best, bd = nil, maxd or 20.0
    for _, s in ipairs(C.STORES) do
        local d = dist(pos, s)
        if d <= bd then best, bd = s, d end
    end
    return best
end

--- rnd(a, b) inteiro como math.random
function C.harvestAmount(rnd, doneThisHour)
    local left = C.HARVEST_MAX_HOUR - (doneThisHour or 0)
    if left <= 0 then return 0 end
    return math.min(left, rnd(1, 3))
end

function C.processable(leaves) return leaves // C.PROCESS_IN end

--- resultado de uma venda: { refused = bool, count, cents, alert = bool }
function C.sale(rnd, have)
    if have < 1 then return { refused = true, count = 0, cents = 0, alert = false } end
    if rnd(1, 100) <= C.SALE_REFUSE_PCT then return { refused = true, count = 0, cents = 0, alert = false } end
    local n = math.min(have, rnd(1, 3))
    local cents = 0
    for _ = 1, n do cents = cents + rnd(C.SALE_MIN // 100, C.SALE_MAX // 100) * 100 end
    return { refused = false, count = n, cents = cents, alert = rnd(1, 100) <= C.SALE_ALERT_PCT }
end

--- pode roubar? lastStore/lastPlayer = os.time() do último roubo (ou nil)
function C.canRob(now, cops, lastStore, lastPlayer)
    if cops < C.ROB_COPS then return false, 'cops' end
    if lastStore and now - lastStore < C.ROB_STORE_CD_S then return false, 'store_cd', C.ROB_STORE_CD_S - (now - lastStore) end
    if lastPlayer and now - lastPlayer < C.ROB_PLAYER_CD_S then return false, 'player_cd', C.ROB_PLAYER_CD_S - (now - lastPlayer) end
    return true
end

function C.robPayout(rnd) return rnd(C.ROB_MIN, C.ROB_MAX) end

--- lavagem em reais: devolve ok, net, fee | false, erro
function C.launder(amount, usedToday)
    amount = math.floor(tonumber(amount) or 0)
    if amount < C.LAUNDER_MIN then return false, 'min' end
    if (usedToday or 0) + amount > C.LAUNDER_DAY_MAX then return false, 'day_max', C.LAUNDER_DAY_MAX - (usedToday or 0) end
    local fee = math.ceil(amount * C.LAUNDER_FEE_PCT / 100)
    return true, amount - fee, fee
end

--- posição aproximada (denúncia): desloca até r metros
function C.approx(pos, r, rndf)
    local a = rndf() * 2 * math.pi
    local d = rndf() * r
    return { x = pos.x + math.cos(a) * d, y = pos.y + math.sin(a) * d, z = pos.z }
end


