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
