-- Lógica pura de veículos (testada em tests/lua/test_vehicles.lua).
SPCVehicles = {}
local V = SPCVehicles

V.LOCK_DISTANCE = 10.0
V.EJECT_MIN_SPEED = 60 / 3.6        -- m/s: só ejeta acima de 60 km/h
V.EJECT_MIN_DROP = 45 / 3.6         -- m/s perdidos de um quadro para o outro (batida)

-- keys: tabela { [citizenid] = true } do statebag; nil = carro sem dono (NPC/staff) → comportamento do GTA
function V.hasAccess(keys, citizenid)
    if keys == nil then return true end
    if type(keys) ~= 'table' or not citizenid then return false end
    return keys[citizenid] == true
end

function V.isOwned(keys) return type(keys) == 'table' end

function V.shouldEject(prevSpeed, speed, belted)
    if belted then return false end
    return prevSpeed >= V.EJECT_MIN_SPEED and (prevSpeed - speed) >= V.EJECT_MIN_DROP
end

-- 0 = apagado, 1 = esquerda, 2 = direita, 3 = alerta; apertar o mesmo de novo desliga
function V.toggleIndicator(current, wanted)
    if current == wanted then return 0 end
    return wanted
end

-- ===== v1: carros próprios, combustível (spec veiculos.md §6) =====
local LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
local function letter(rand) local i = rand(1, 26) return LETTERS:sub(i, i) end

--- Placa Mercosul ABC1D23
function V.newPlate(rand)
    return letter(rand) .. letter(rand) .. letter(rand) .. rand(0, 9) .. letter(rand) .. rand(0, 9) .. rand(0, 9)
end
function V.isMercosul(p) return type(p) == 'string' and p:match('^%u%u%u%d%u%d%d$') ~= nil end

function V.newRenavam(rand)
    local t = {}
    for i = 1, 11 do t[i] = tostring(rand(i == 1 and 1 or 0, 9)) end
    return table.concat(t)
end

--- gasto de combustível (pontos de %) em dt segundos
function V.fuelUse(rpm, classMult, dt)
    rpm = math.max(0.0, math.min(1.0, rpm or 0))
    return 0.07 * (rpm ^ 1.5) * (classMult or 1.0) * dt
end

--- o servidor só aceita combustível que desce
function V.acceptFuel(current, reported)
    reported = tonumber(reported)
    if not reported or reported ~= reported then return nil end
    if current == nil then return nil end
    if reported >= current then return nil end
    return math.max(0, reported)
end

--- quanto custa colocar `points` % (inteiro) e quanto cabe
function V.refuel(current, points, pricePerPoint)
    points = math.tointeger(tonumber(points) or 0)
    if not points or points < 1 then return nil end
    local room = math.floor(100 - (current or 0))
    if room < 1 then return nil end
    points = math.min(points, room)
    return points, points * pricePerPoint
end

local function d2(a, b) local dx, dy = a.x - b.x, a.y - b.y return dx * dx + dy * dy end

function V.nearStation(pos, stations, radius)
    for _, s in ipairs(stations) do if d2(pos, s) <= radius * radius then return s end end
    return nil
end

--- primeira vaga sem veículo a menos de 3 m (occupied = lista de posições)
function V.freeSpot(spots, occupied)
    for _, s in ipairs(spots) do
        local free = true
        for _, o in ipairs(occupied) do if d2(s, o) < 9.0 and math.abs((o.z or s.z) - s.z) < 3.0 then free = false break end end
        if free then return s end
    end
    return nil
end

function V.findModel(catalog, model)
    for _, c in ipairs(catalog) do if c.model == model then return c end end
end
