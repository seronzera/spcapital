-- NPCs ambientes do Projeto ET. A ordem (índice) é a identidade do NPC: todos os clientes geram a mesma lista,
-- e o servidor anuncia mortes pelo índice (spec §2). Coordenadas aproximadas — conferir no staging.
SPCZ = SPCZ or {}
local function v(x, y, z, h) return { x = x, y = y, z = z, h = h or 0.0 } end

local SOLDIER = 's_m_y_marine_01'
local SOLDIER2 = 's_m_y_marine_03'
local OFFICER = 's_m_m_marine_01'
local PILOT = 's_m_y_pilot_01'
local ALIEN = 's_m_m_movalien_01'

-- Área de treino físico: 2 fileiras de 4 + instrutor
local pt = v(-2370.0, 3245.0, 32.8)
local soldiers = {}
local function add(list, t) list[#list + 1] = t end

for i = 0, 7 do
    local scen = ({ 'WORLD_HUMAN_PUSH_UPS', 'WORLD_HUMAN_SIT_UPS', 'WORLD_HUMAN_JOG_STANDING', 'WORLD_HUMAN_MUSCLE_FREE_WEIGHTS' })[(i % 4) + 1]
    add(soldiers, { model = i % 2 == 0 and SOLDIER or SOLDIER2, coords = v(pt.x + (i % 4) * 2.2, pt.y + (i // 4) * 2.5, pt.z, 240.0), scenario = scen, role = 'pt' })
end
add(soldiers, { model = OFFICER, coords = v(pt.x + 3.3, pt.y - 4.0, pt.z, 60.0), scenario = 'WORLD_HUMAN_CLIPBOARD', role = 'instructor' })
-- Guardas do portão e vigia
add(soldiers, { model = SOLDIER, coords = v(-1588.5, 2797.5, 17.0, 230.0), scenario = 'WORLD_HUMAN_GUARD_STAND', role = 'guard', weapon = 'WEAPON_CARBINERIFLE' })
add(soldiers, { model = SOLDIER2, coords = v(-1592.0, 2792.5, 17.0, 230.0), scenario = 'WORLD_HUMAN_GUARD_STAND', role = 'guard', weapon = 'WEAPON_CARBINERIFLE' })
add(soldiers, { model = SOLDIER, coords = v(-2357.0, 3247.0, 92.9, 180.0), scenario = 'WORLD_HUMAN_BINOCULARS', role = 'lookout' })
-- Pelotão marchando (4) — segue os pontos de MarchRoute em fila
for i = 0, 3 do add(soldiers, { model = SOLDIER, coords = v(-2300.0 - i * 1.8, 3200.0, 32.8, 240.0), role = 'march', slot = i }) end
-- Estande de tiro (3)
for i = 0, 2 do add(soldiers, { model = SOLDIER2, coords = v(-2275.0 + i * 3.0, 3290.0, 32.8, 330.0), role = 'range', weapon = 'WEAPON_CARBINERIFLE', target = v(-2290.0 + i * 3.0, 3320.0, 33.5) }) end
-- Mecânicos do hangar (2)
add(soldiers, { model = 's_m_y_armymech_01', coords = v(-1828.0, 2970.0, 32.8, 60.0), scenario = 'WORLD_HUMAN_WELDING', role = 'mechanic' })
add(soldiers, { model = 's_m_y_armymech_01', coords = v(-1832.0, 2966.0, 32.8, 60.0), scenario = 'WORLD_HUMAN_VEHICLE_MECHANIC', role = 'mechanic' })

SPCZ.Soldiers = soldiers
SPCZ.MarchRoute = { v(-2300.0, 3200.0, 32.8), v(-2250.0, 3150.0, 32.8), v(-2200.0, 3200.0, 32.8), v(-2250.0, 3250.0, 32.8) }

-- Caças em treino de pilotagem: circuito sobre a base
SPCZ.Jets = {
    { model = 'lazer', pilot = PILOT, start = v(-2400.0, 2900.0, 450.0, 60.0) },
    { model = 'lazer', pilot = PILOT, start = v(-1900.0, 3300.0, 500.0, 240.0) },
}
SPCZ.JetRoute = { v(-2600.0, 2900.0, 450.0), v(-1700.0, 2700.0, 480.0), v(-1600.0, 3400.0, 500.0), v(-2500.0, 3500.0, 470.0) }

-- Funeral: caixão, capelão e formação (posições relativas ao ponto do funeral na config)
SPCZ.FuneralLayout = {
    coffin = { model = 'prop_coffin_02b', offset = v(0.0, 3.0, 0.0) },
    chaplain = { model = 's_m_m_highsec_01', offset = v(0.0, 5.0, 0.0, 180.0) },
    honorGuard = { { -3.0, 0.0 }, { -1.8, 0.0 }, { -0.6, 0.0 }, { 0.6, 0.0 }, { 1.8, 0.0 }, { 3.0, 0.0 } },
}

-- Subsolo: alienígenas e instrutor humano (relativos ao ponto de chegada do bunker)
local u = v(893.0, -3245.0, -98.27)
local aliens = {}
add(aliens, { model = OFFICER, coords = v(u.x + 12.0, u.y + 6.0, u.z, 90.0), scenario = 'WORLD_HUMAN_CLIPBOARD', role = 'instructor' })
for i = 0, 5 do
    local scen = ({ 'WORLD_HUMAN_PUSH_UPS', 'WORLD_HUMAN_SIT_UPS', 'WORLD_HUMAN_JOG_STANDING' })[(i % 3) + 1]
    add(aliens, { model = ALIEN, coords = v(u.x + 8.0 + (i % 3) * 2.0, u.y + 3.0 + (i // 3) * 2.5, u.z, 270.0), scenario = scen, role = 'training' })
end
-- Bilhar (2 jogadores alternando a tacada)
add(aliens, { model = ALIEN, coords = v(u.x + 20.0, u.y - 6.0, u.z, 0.0), role = 'pool', slot = 0 })
add(aliens, { model = ALIEN, coords = v(u.x + 22.5, u.y - 3.5, u.z, 180.0), role = 'pool', slot = 1 })
-- Fábrica de armas (3)
for i = 0, 2 do add(aliens, { model = ALIEN, coords = v(u.x + 30.0 + i * 2.5, u.y + 10.0, u.z, 0.0), scenario = i == 1 and 'WORLD_HUMAN_HAMMERING' or 'WORLD_HUMAN_WELDING', role = 'crafting' }) end
-- Vagando (4) e guardas armados (2)
for i = 0, 3 do add(aliens, { model = ALIEN, coords = v(u.x + 15.0 + i * 3.0, u.y - 12.0, u.z, 0.0), role = 'wander', weapon = 'WEAPON_RAYCARBINE' }) end
add(aliens, { model = ALIEN, coords = v(u.x + 4.0, u.y + 2.0, u.z, 90.0), scenario = 'WORLD_HUMAN_GUARD_STAND', role = 'guard', weapon = 'WEAPON_RAYCARBINE' })
add(aliens, { model = ALIEN, coords = v(u.x + 4.0, u.y - 2.0, u.z, 90.0), scenario = 'WORLD_HUMAN_GUARD_STAND', role = 'guard', weapon = 'WEAPON_RAYCARBINE' })

SPCZ.Aliens = aliens
SPCZ.PoolTable = { model = 'prop_pooltable_02', coords = v(u.x + 21.2, u.y - 4.8, u.z) }
SPCZ.WeaponBench = { model = 'gr_prop_gr_bench_04b', coords = v(u.x + 32.5, u.y + 11.5, u.z) }
SPCZ.Ufo = { model = 'p_spinning_anus_s', height = 60.0 }
