-- Lógica pura de hora e clima (testada em tests/lua/test_world.lua).
SPCWorld = {}
local W = SPCWorld

W.SECONDS_PER_GAME_MINUTE = 2          -- dia de 48 min
W.START_MINUTE = 8 * 60
W.MIN_WEATHER_SECONDS, W.MAX_WEATHER_SECONDS = 20 * 60, 40 * 60

-- pesos do clima paulistano (sem neve)
W.WEIGHTS = {
    CLOUDS = 30, CLEARING = 15, CLEAR = 15, EXTRASUNNY = 5, RAIN = 8, FOGGY = 7, THUNDER = 3, OVERCAST = 7, SMOG = 10,
}
-- de onde não se pode ir direto (ex.: de sol forte para tempestade)
W.BLOCKED = {
    EXTRASUNNY = { THUNDER = true, RAIN = true }, CLEAR = { THUNDER = true },
    THUNDER = { EXTRASUNNY = true, CLEAR = true }, RAIN = { EXTRASUNNY = true },
}
W.VALID = {}
for k in pairs(W.WEIGHTS) do W.VALID[k] = true end

-- minuto do dia (0..1439) a partir do relógio publicado
function W.minuteOfDay(clock, now)
    if clock.frozen then return clock.base % 1440 end
    local elapsed = math.max(0, now - clock.at)
    return math.floor(clock.base + elapsed / W.SECONDS_PER_GAME_MINUTE) % 1440
end

-- sorteia o próximo clima; rnd(n) devolve inteiro 1..n
function W.nextWeather(current, rnd)
    local keys, total = {}, 0
    for k, w in pairs(W.WEIGHTS) do
        if not (W.BLOCKED[current] and W.BLOCKED[current][k]) then keys[#keys + 1] = k; total = total + w end
    end
    table.sort(keys)
    local pick = rnd(total)
    for _, k in ipairs(keys) do
        pick = pick - W.WEIGHTS[k]
        if pick <= 0 then return k end
    end
    return keys[#keys]
end

function W.parseTime(h, m)
    h, m = tonumber(h), tonumber(m or 0)
    if not h or not m or h < 0 or h > 23 or m < 0 or m > 59 or h % 1 ~= 0 or m % 1 ~= 0 then return nil end
    return h * 60 + m
end
