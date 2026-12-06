local W = SPCWorld
local core = exports.spc_core

local clock = { base = W.START_MINUTE, at = os.time(), frozen = false }
local weather = 'CLOUDS'

local function publish()
    GlobalState.spc_clock = clock
    GlobalState.spc_weather = weather
end
publish()

local function log(action, data)
    pcall(function() exports.spc_logs:Log('world', action, data) end)
end

CreateThread(function()
    math.randomseed(os.time())
    while true do
        Wait(math.random(W.MIN_WEATHER_SECONDS, W.MAX_WEATHER_SECONDS) * 1000)
        weather = W.nextWeather(weather, math.random)
        publish()
    end
end)

local function staff(src)
    if src == 0 then return true end
    return core:HasPermission(src, 'server.manage')
end

local function tell(src, msg, kind)
    if src == 0 then print('[spc_world] ' .. msg) return end
    TriggerClientEvent('ox_lib:notify', src, { title = 'Mundo', description = msg, type = kind or 'inform' })
end

RegisterCommand('clima', function(src, args)
    if not staff(src) then return tell(src, 'Você não tem permissão para isso.', 'error') end
    local w = args[1] and args[1]:upper()
    if not w or not W.VALID[w] then
        local list = {}
        for k in pairs(W.VALID) do list[#list + 1] = k end
        table.sort(list)
        return tell(src, 'Use: /clima ' .. table.concat(list, ' | '), 'error')
    end
    weather = w; publish()
    log('weather_set', { src = src, weather = w })
    tell(src, 'Clima: ' .. w, 'success')
end, false)

RegisterCommand('hora', function(src, args)
    if not staff(src) then return tell(src, 'Você não tem permissão para isso.', 'error') end
    local m = W.parseTime(args[1], args[2])
    if not m then return tell(src, 'Use: /hora <0-23> [0-59]', 'error') end
    clock = { base = m, at = os.time(), frozen = clock.frozen }; publish()
    log('time_set', { src = src, minute = m })
    tell(src, ('Hora: %02d:%02d'):format(m // 60, m % 60), 'success')
end, false)

RegisterCommand('congelarhora', function(src)
    if not staff(src) then return tell(src, 'Você não tem permissão para isso.', 'error') end
    local now = W.minuteOfDay(clock, os.time())
    clock = { base = now, at = os.time(), frozen = not clock.frozen }; publish()
    log('time_freeze', { src = src, frozen = clock.frozen })
    tell(src, clock.frozen and 'Hora congelada.' or 'Hora voltou a andar.', 'success')
end, false)
