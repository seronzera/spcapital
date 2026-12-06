-- Lógica pura do lazer v1: pesca e academia (sem natives). Spec: docs/sp-capital-rp/specs/lazer-v1.md
SPCLeisure = {}
local L = SPCLeisure

L.ROD_PRICE, L.BAIT_PACK_PRICE, L.BAIT_PACK = 60000, 5000, 10   -- centavos / unidades
L.WAIT_MIN, L.WAIT_MAX = 8, 20
L.ROD_BREAK_PCT = 1
L.SALE_DAY_MAX = 1500000                                        -- centavos

L.SHOPS = {
    { id = 'delperro', label = 'Peixaria do Píer', x = -1820.0, y = -1200.0, z = 13.0, h = 50.0 },
    { id = 'alamo', label = 'Peixaria do Alamo', x = 1310.0, y = 4230.0, z = 33.9, h = 170.0 },
}
L.SPOTS = {
    { id = 'delperro', label = 'Píer de Del Perro', water = 'sea', x = -1850.0, y = -1240.0, z = 8.6, r = 45.0 },
    { id = 'paleto', label = 'Píer de Paleto', water = 'sea', x = -275.0, y = 6635.0, z = 7.5, r = 45.0 },
    { id = 'alamo', label = 'Alamo Sea', water = 'fresh', x = 1330.0, y = 4225.0, z = 33.9, r = 70.0 },
}
L.FISH = {
    sea = {
        { item = 'fish_sardinha', w = 35 }, { item = 'fish_robalo', w = 25 }, { item = 'fish_garoupa', w = 15 },
        { item = 'fish_dourado', w = 10 }, { item = 'fish_boot', w = 15 },
    },
    fresh = {
        { item = 'fish_tilapia', w = 40 }, { item = 'fish_tucunare', w = 25 }, { item = 'fish_pintado', w = 15 },
        { item = 'fish_pirarucu', w = 3 }, { item = 'fish_boot', w = 17 },
    },
}
L.PRICES = {
    fish_sardinha = 4000, fish_robalo = 18000, fish_garoupa = 26000, fish_dourado = 32000,
    fish_tilapia = 5000, fish_tucunare = 15000, fish_pintado = 22000, fish_pirarucu = 65000, fish_boot = 0,
}

L.GYM = { x = -1202.0, y = -1566.0, z = 4.6, r = 25.0 }
L.WORKOUTS = {
    { id = 'chinup', label = 'Barra', scenario = 'PROP_HUMAN_MUSCLE_CHIN_UPS' },
    { id = 'pushup', label = 'Flexão', dict = 'amb@world_human_push_ups@male@base', clip = 'base' },
    { id = 'situp', label = 'Abdominal', dict = 'amb@world_human_sit_ups@male@base', clip = 'base' },
    { id = 'weights', label = 'Peso livre', scenario = 'WORLD_HUMAN_MUSCLE_FREE_WEIGHTS' },
}
L.WORKOUT_S, L.WORKOUT_STRESS = 20, -8
L.FIT_MAX, L.FIT_DAY_MAX, L.FIT_DECAY_AFTER_DAYS = 100, 10, 7

local function dist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0) - (b.z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
L.dist = dist

function L.spotAt(pos)
    for _, s in ipairs(L.SPOTS) do if dist(pos, s) <= s.r then return s end end
end
function L.inGym(pos) return dist(pos, L.GYM) <= L.GYM.r end
function L.shopNear(pos, r)
    for _, s in ipairs(L.SHOPS) do if dist(pos, s) <= (r or 4.0) then return s end end
end

--- sorteia um peixe pela tabela da água. rnd(a, b) inteiro
function L.rollFish(water, rnd)
    local t = L.FISH[water]; if not t then return nil end
    local total = 0
    for _, f in ipairs(t) do total = total + f.w end
    local x = rnd(1, total)
    for _, f in ipairs(t) do
        if x <= f.w then return f.item end
        x = x - f.w
    end
    return t[#t].item
end

function L.waitTime(rnd) return rnd(L.WAIT_MIN, L.WAIT_MAX) end

--- valor de venda (centavos) de uma lista { [item] = qtd }, respeitando o que ainda cabe no dia.
--- devolve vendidos { [item]=qtd }, total
function L.saleValue(counts, soldToday)
    local left = L.SALE_DAY_MAX - (soldToday or 0)
    local sold, total = {}, 0
    local names = {}
    for item in pairs(counts) do if L.PRICES[item] then names[#names + 1] = item end end
    table.sort(names, function(a, b) return L.PRICES[a] > L.PRICES[b] end)
    for _, item in ipairs(names) do
        local p = L.PRICES[item]
        local n = counts[item]
        if p > 0 then n = math.min(n, math.max(0, left - total) // p) end
        if n > 0 then sold[item] = n; total = total + n * p end
    end
    return sold, total
end

--- condicionamento após um treino. st = { fit, day, count, last } (day = 'AAAA-MM-DD', last = os.time)
function L.train(st, today, now)
    st = st or { fit = 0, count = 0 }
    if st.day ~= today then st.day, st.count = today, 0 end
    if st.count >= L.FIT_DAY_MAX then return st, false end
    st.count = st.count + 1
    st.fit = math.min(L.FIT_MAX, (st.fit or 0) + 1)
    st.last = now
    return st, true
end

--- perda por falta de treino: −1 por dia depois de 7 dias parado
function L.decay(st, now)
    if not st or not st.last then return st end
    local days = (now - st.last) // 86400
    if days > L.FIT_DECAY_AFTER_DAYS then
        st.fit = math.max(0, (st.fit or 0) - (days - L.FIT_DECAY_AFTER_DAYS))
        st.last = now - L.FIT_DECAY_AFTER_DAYS * 86400
    end
    return st
end
