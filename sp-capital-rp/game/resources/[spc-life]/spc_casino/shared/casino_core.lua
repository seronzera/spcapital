-- Lógica pura do cassino v1 (sem natives). Spec: docs/sp-capital-rp/specs/cassino.md
SPCCasino = {}
local C = SPCCasino

C.CASHIER = { x = 925.0, y = 46.5, z = 81.1, h = 58.0 }
C.DEALER = { x = 922.6, y = 49.2, z = 81.1, h = 150.0 }
C.RADIUS = 6.0
C.BUY_DAY_MAX = 5000000          -- centavos
C.BET_MIN, C.BET_MAX = 10, 5000  -- fichas
C.ROUND_GAP_MS = 1500
C.BJ_TIMEOUT_S = 120

-- ===== roleta =====
C.RED = {}
for _, n in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do C.RED[n] = true end

--- aposta: { kind = 'red'|'black'|'even'|'odd'|'low'|'high'|'dozen'|'number', value = n }
--- devolve o prêmio total (aposta + lucro) para o número sorteado, ou 0
function C.roulettePayout(bet, amount, n)
    local k, v = bet.kind, tonumber(bet.value)
    if k == 'number' then return (v == n) and amount * 36 or 0 end
    if n == 0 then return 0 end
    local win = (k == 'red' and C.RED[n]) or (k == 'black' and not C.RED[n]) or (k == 'even' and n % 2 == 0)
        or (k == 'odd' and n % 2 == 1) or (k == 'low' and n <= 18) or (k == 'high' and n >= 19)
    if win then return amount * 2 end
    if k == 'dozen' and v and v >= 1 and v <= 3 and (n - 1) // 12 + 1 == v then return amount * 3 end
    return 0
end

function C.validRouletteBet(bet)
    if type(bet) ~= 'table' then return false end
    local k, v = bet.kind, tonumber(bet.value)
    if k == 'red' or k == 'black' or k == 'even' or k == 'odd' or k == 'low' or k == 'high' then return true end
    if k == 'dozen' then return v ~= nil and v >= 1 and v <= 3 and v % 1 == 0 end
    if k == 'number' then return v ~= nil and v >= 0 and v <= 36 and v % 1 == 0 end
    return false
end

-- ===== caça-níquel =====
C.SYMBOLS = { 'cherry', 'lemon', 'bell', 'star', 'seven' }
C.REEL = { cherry = 7, lemon = 6, bell = 4, star = 2, seven = 1 }   -- pesos por rolo (soma 20)
C.PAYTABLE = { seven = 150, star = 80, bell = 30, lemon = 9, cherry = 3 }  -- três iguais: multiplicador
C.CHERRY_TWO = 1                                                          -- duas cerejas em qualquer lugar

function C.spinReel(rnd)
    local x = rnd(1, 20)
    for _, s in ipairs(C.SYMBOLS) do
        if x <= C.REEL[s] then return s end
        x = x - C.REEL[s]
    end
    return 'cherry'
end

function C.slotPayout(reels, amount)
    local a, b, c = reels[1], reels[2], reels[3]
    if a == b and b == c then return amount * C.PAYTABLE[a] end
    local cherries = (a == 'cherry' and 1 or 0) + (b == 'cherry' and 1 or 0) + (c == 'cherry' and 1 or 0)
    if cherries >= 2 then return amount * C.CHERRY_TWO end
    return 0
end

--- retorno teórico exato do caça-níquel (para teste)
function C.slotRTP()
    local total, ret = 20 ^ 3, 0
    for _, a in ipairs(C.SYMBOLS) do for _, b in ipairs(C.SYMBOLS) do for _, c in ipairs(C.SYMBOLS) do
        local w = C.REEL[a] * C.REEL[b] * C.REEL[c]
        ret = ret + w * C.slotPayout({ a, b, c }, 1)
    end end end
    return ret / total
end

-- ===== vinte-e-um =====
--- baralho embaralhado: lista de valores 1..13 (1 = ás, 11-13 = figuras), 1 baralho
function C.deck(rnd)
    local d = {}
    for _ = 1, 4 do for v = 1, 13 do d[#d + 1] = v end end
    for i = #d, 2, -1 do local j = rnd(1, i) d[i], d[j] = d[j], d[i] end
    return d
end

function C.handValue(hand)
    local total, aces = 0, 0
    for _, v in ipairs(hand) do
        if v == 1 then aces = aces + 1 total = total + 11
        else total = total + math.min(v, 10) end
    end
    while total > 21 and aces > 0 do total = total - 10 aces = aces - 1 end
    return total
end

function C.isNatural(hand) return #hand == 2 and C.handValue(hand) == 21 end

--- banca compra até 17
function C.dealerPlay(hand, deck)
    while C.handValue(hand) < 17 do hand[#hand + 1] = table.remove(deck) end
    return hand
end

--- resultado final: devolve 'win'|'lose'|'push'|'natural' e o prêmio (aposta + lucro)
function C.bjSettle(player, dealer, amount)
    local p, d = C.handValue(player), C.handValue(dealer)
    if p > 21 then return 'lose', 0 end
    if C.isNatural(player) and not C.isNatural(dealer) then return 'natural', amount + amount * 3 // 2 end
    if C.isNatural(dealer) and not C.isNatural(player) then return 'lose', 0 end
    if d > 21 or p > d then return 'win', amount * 2 end
    if p == d then return 'push', amount end
    return 'lose', 0
end

function C.validBet(n)
    n = math.tointeger(tonumber(n) or -1)
    return n ~= nil and n >= C.BET_MIN and n <= C.BET_MAX, n
end
