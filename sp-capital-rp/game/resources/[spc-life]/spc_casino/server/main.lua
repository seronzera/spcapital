-- Servidor do cassino v1: fichas pelo ledger e sorteio só aqui. Spec: specs/cassino.md
local C = SPCCasino
local core = exports.spc_core
local inv = exports.ox_inventory
local lastRound, bj = {}, {}   -- src → GetGameTimer(); src → { bet, player, dealer, deck, at }

local function log(action, data) pcall(function() exports.spc_logs:Log('casino', action, data) end) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function near(src, p) return #(GetEntityCoords(GetPlayerPed(src)) - vector3(p.x, p.y, p.z)) <= C.RADIUS end
local function moneyErr(e) return e == 'insufficient_funds' and 'Saldo insuficiente no banco.' or 'Operação não concluída.' end
local function chips(src) return inv:GetItemCount(src, 'casino_chip') or 0 end

-- ===== caixa =====
lib.callback.register('spc_casino:info', function(src)
    local c = char(src); if not c or not near(src, C.CASHIER) then return nil end
    local bought = core:GetDebitedToday(c.bankAccountId, 'casino.chips_buy') or 0
    return { chips = chips(src), left = math.max(0, C.BUY_DAY_MAX - bought) // 100 }
end)

lib.callback.register('spc_casino:buy', function(src, n)
    local c = char(src); if not c or not near(src, C.CASHIER) then return { ok = false } end
    n = math.tointeger(tonumber(n) or 0)
    if not n or n < C.BET_MIN or n > C.BUY_DAY_MAX // 100 then return { ok = false, error = 'Quantidade inválida.' } end
    local bought = core:GetDebitedToday(c.bankAccountId, 'casino.chips_buy') or 0
    if bought + n * 100 > C.BUY_DAY_MAX then return { ok = false, error = 'Limite diário de compra de fichas atingido.' } end
    if not inv:CanCarryItem(src, 'casino_chip', n) then return { ok = false, error = 'Mochila cheia.' } end
    local ok, err = core:Charge(src, n * 100, 'SINK_SHOP', 'casino.chips_buy', { type = 'character', id = c.citizenid })
    if not ok then return { ok = false, error = moneyErr(err) } end
    if not inv:AddItem(src, 'casino_chip', n) then
        -- a mochila mudou entre a conferência e a entrega: o dinheiro volta
        core:Pay(src, n * 100, 'SINK_SHOP', 'casino.refund', { type = 'tx', id = err and err.txId })
        return { ok = false, error = 'Mochila cheia. O dinheiro voltou.' }
    end
    log('buy', { src = src, citizenid = c.citizenid, chips = n })
    return { ok = true }
end)

lib.callback.register('spc_casino:sell', function(src, n)
    local c = char(src); if not c or not near(src, C.CASHIER) or bj[src] then return { ok = false } end
    n = math.tointeger(tonumber(n) or 0)
    if not n or n < 1 or n > chips(src) then return { ok = false, error = 'Quantidade inválida.' } end
    if not inv:RemoveItem(src, 'casino_chip', n) then return { ok = false } end
    local ok = core:Pay(src, n * 100, 'MINT_NPC_SALE', 'casino.chips_sell', { type = 'character', id = c.citizenid })
    if not ok then inv:AddItem(src, 'casino_chip', n) return { ok = false, error = 'O caixa não conseguiu pagar agora.' } end
    log('sell', { src = src, citizenid = c.citizenid, chips = n })
    return { ok = true }
end)

-- ===== rodada: tira a aposta antes do sorteio =====
local function takeBet(src, amount)
    if not char(src) or not near(src, C.DEALER) then return false end
    local now = GetGameTimer()
    if lastRound[src] and now - lastRound[src] < C.ROUND_GAP_MS then return false, 'Calma, uma rodada por vez.' end
    local ok, n = C.validBet(amount)
    if not ok then return false, ('Aposta de %d a %d fichas.'):format(C.BET_MIN, C.BET_MAX) end
    if chips(src) < n then return false, 'Fichas insuficientes.' end
    if not inv:RemoveItem(src, 'casino_chip', n) then return false end
    lastRound[src] = now
    return true, n
end

-- prêmio em fichas: com a mochila cheia, as fichas caem no chão aos pés do jogador (nunca se perdem)
local function pay(src, amount)
    if amount <= 0 then return end
    if not inv:AddItem(src, 'casino_chip', amount) then
        inv:CustomDrop('Fichas', { { 'casino_chip', amount } }, GetEntityCoords(GetPlayerPed(src)), nil, nil, GetPlayerRoutingBucket(src))
        TriggerClientEvent('ox_lib:notify', src, { description = 'Mochila cheia: suas fichas estão no chão.', type = 'inform' })
        log('chips_dropped', { src = src, amount = amount })
    end
end

lib.callback.register('spc_casino:roulette', function(src, bet, amount)
    if bj[src] then return { ok = false, error = 'Termine o vinte-e-um primeiro.' } end
    if not C.validRouletteBet(bet) then return { ok = false, error = 'Aposta inválida.' } end
    local ok, n = takeBet(src, amount)
    if not ok then return { ok = false, error = n } end
    local result = math.random(0, 36)
    local prize = C.roulettePayout(bet, n, result)
    pay(src, prize)
    log('round', { src = src, game = 'roulette', bet = n, kind = bet.kind, value = bet.value, result = result, prize = prize })
    return { ok = true, result = result, red = C.RED[result] == true, prize = prize }
end)

lib.callback.register('spc_casino:slot', function(src, amount)
    if bj[src] then return { ok = false, error = 'Termine o vinte-e-um primeiro.' } end
    local ok, n = takeBet(src, amount)
    if not ok then return { ok = false, error = n } end
    local reels = { C.spinReel(math.random), C.spinReel(math.random), C.spinReel(math.random) }
    local prize = C.slotPayout(reels, n)
    pay(src, prize)
    log('round', { src = src, game = 'slot', bet = n, reels = table.concat(reels, ','), prize = prize })
    return { ok = true, reels = reels, prize = prize }
end)

local function bjView(g, reveal)
    return { player = g.player, playerValue = C.handValue(g.player),
        dealer = reveal and g.dealer or { g.dealer[1] }, dealerValue = reveal and C.handValue(g.dealer) or nil }
end

local function bjFinish(src, g)
    bj[src] = nil
    C.dealerPlay(g.dealer, g.deck)
    local outcome, prize = C.bjSettle(g.player, g.dealer, g.bet)
    pay(src, prize)
    log('round', { src = src, game = 'blackjack', bet = g.bet, player = C.handValue(g.player), dealer = C.handValue(g.dealer), outcome = outcome, prize = prize })
    local v = bjView(g, true)
    v.ok, v.done, v.outcome, v.prize = true, true, outcome, prize
    return v
end

lib.callback.register('spc_casino:bjStart', function(src, amount)
    if bj[src] then return { ok = false, error = 'Você já está numa mão.' } end
    local ok, n = takeBet(src, amount)
    if not ok then return { ok = false, error = n } end
    local deck = C.deck(math.random)
    local g = { bet = n, deck = deck, player = { table.remove(deck), table.remove(deck) }, dealer = { table.remove(deck), table.remove(deck) }, at = os.time() }
    bj[src] = g
    if C.isNatural(g.player) or C.isNatural(g.dealer) then return bjFinish(src, g) end
    local v = bjView(g, false)
    v.ok = true
    return v
end)

lib.callback.register('spc_casino:bjAction', function(src, action)
    local g = bj[src]
    if not g or not near(src, C.DEALER) then return { ok = false } end
    if os.time() - g.at > C.BJ_TIMEOUT_S then bj[src] = nil return { ok = false, error = 'A mão expirou.' } end
    if action == 'hit' then
        g.player[#g.player + 1] = table.remove(g.deck)
        if C.handValue(g.player) >= 21 then return bjFinish(src, g) end
        local v = bjView(g, false)
        v.ok = true
        return v
    elseif action == 'stand' then
        return bjFinish(src, g)
    end
    return { ok = false }
end)

-- mãos abandonadas: a aposta fica com a casa
CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()
        for src, g in pairs(bj) do
            if now - g.at > C.BJ_TIMEOUT_S then bj[src] = nil log('round', { src = src, game = 'blackjack', bet = g.bet, outcome = 'timeout', prize = 0 }) end
        end
    end
end)

AddEventHandler('playerDropped', function() lastRound[source], bj[source] = nil, nil end)
