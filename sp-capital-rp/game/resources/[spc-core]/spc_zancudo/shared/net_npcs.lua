-- NPCs de REDE do Projeto ET: todos os jogadores veem o mesmo NPC, e a vida/morte é decidida pelo servidor.
-- Os decorativos (treino, marcha, funeral) continuam locais em shared/npcs.lua.
-- id estável = chave do registro no servidor. Coordenadas aproximadas: conferir no jogo (spec §17).
SPCZ = SPCZ or {}
local function v(x, y, z, h) return { x = x, y = y, z = z, h = h or 0.0 } end
local ALIEN, MARINE, MARINE2 = 's_m_m_movalien_01', 's_m_y_marine_01', 's_m_y_marine_03'
local list = {}
local function add(t) list[#list + 1] = t end

-- Superfície: segurança que detecta invasores (com fuzil; a captura é não letal)
add({ id = 'gate_1', area = 'surface', model = MARINE, coords = v(-1588.5, 2797.5, 17.0, 230.0), role = 'guard', weapon = 'WEAPON_CARBINERIFLE' })
add({ id = 'gate_2', area = 'surface', model = MARINE2, coords = v(-1592.0, 2792.5, 17.0, 230.0), role = 'guard', weapon = 'WEAPON_CARBINERIFLE' })
add({ id = 'tower', area = 'surface', model = MARINE, coords = v(-2357.0, 3247.0, 92.9, 180.0), role = 'lookout', weapon = 'WEAPON_CARBINERIFLE' })
local patrol = { v(-2100.0, 3000.0, 32.8), v(-2450.0, 3100.0, 32.8), v(-2300.0, 3350.0, 32.8), v(-1950.0, 3250.0, 32.8) }
for i = 1, 4 do
    add({ id = 'patrol_' .. i, area = 'surface', model = i % 2 == 0 and MARINE2 or MARINE, coords = patrol[i], role = 'patrol',
        weapon = 'WEAPON_CARBINERIFLE', route = patrol, start = i })
end

-- Subsolo (interior do bunker). u = chegada.
local u = v(893.0, -3245.0, -98.27)
local function at(dx, dy, h) return v(u.x + dx, u.y + dy, u.z, h) end
add({ id = 'instructor', area = 'under', model = 's_m_m_marine_01', coords = at(12.0, 6.0, 90.0), role = 'instructor', scenario = 'WORLD_HUMAN_CLIPBOARD', human = true })
for i = 0, 5 do
    add({ id = 'train_' .. i, area = 'under', model = ALIEN, coords = at(8.0 + (i % 3) * 2.0, 3.0 + (i // 3) * 2.5, 270.0), role = 'training',
        scenario = ({ 'WORLD_HUMAN_PUSH_UPS', 'WORLD_HUMAN_SIT_UPS', 'WORLD_HUMAN_JOG_STANDING' })[(i % 3) + 1] })
end
add({ id = 'pool_0', area = 'under', model = ALIEN, coords = at(20.0, -6.0, 0.0), role = 'pool', slot = 0 })
add({ id = 'pool_1', area = 'under', model = ALIEN, coords = at(22.5, -3.5, 180.0), role = 'pool', slot = 1 })
for i = 0, 2 do
    add({ id = 'craft_' .. i, area = 'under', model = ALIEN, coords = at(30.0 + i * 2.5, 10.0, 0.0), role = 'crafting',
        scenario = i == 1 and 'WORLD_HUMAN_HAMMERING' or 'WORLD_HUMAN_WELDING' })
end
for i = 0, 3 do
    add({ id = 'wander_' .. i, area = 'under', model = ALIEN, coords = at(15.0 + i * 3.0, -12.0, 0.0), role = 'wander', weapon = 'common' })
end
add({ id = 'guard_0', area = 'under', model = ALIEN, coords = at(4.0, 2.0, 90.0), role = 'guard', weapon = 'common' })
add({ id = 'guard_1', area = 'under', model = ALIEN, coords = at(4.0, -2.0, 90.0), role = 'guard', weapon = 'common' })
-- Laboratório de munição: 2 cientistas e 1 vigia armado
add({ id = 'lab_0', area = 'under', model = ALIEN, coords = at(38.0, -8.0, 90.0), role = 'lab', scenario = 'PROP_HUMAN_BUM_BIN' })
add({ id = 'lab_1', area = 'under', model = ALIEN, coords = at(40.0, -10.5, 0.0), role = 'lab', scenario = 'WORLD_HUMAN_CLIPBOARD' })
add({ id = 'lab_guard', area = 'under', model = ALIEN, coords = at(36.0, -11.5, 45.0), role = 'guard', weapon = 'common' })
-- Sala do trono: 3 líderes sentados e alienígenas em reverência
local throne = at(46.0, 4.0, 270.0)
SPCZ.ThroneRoom = { center = throne, radius = 9.0 }
for slot = 1, 3 do
    add({ id = 'leader_' .. slot, area = 'under', model = ALIEN, coords = v(throne.x + 3.0, throne.y + (slot - 2) * 2.4, throne.z, 90.0),
        role = 'leader', slot = slot, weapon = 'leader' })
end
for i = 0, 7 do
    add({ id = 'bow_' .. i, area = 'under', model = ALIEN, coords = v(throne.x - 2.0 - (i // 4) * 1.6, throne.y - 3.0 + (i % 4) * 2.0, throne.z, 270.0),
        role = 'bow', weapon = (i % 2 == 0) and 'common' or nil })
end

SPCZ.NetNpcs = list
SPCZ.NetNpcById = {}
for _, n in ipairs(list) do SPCZ.NetNpcById[n.id] = n end

-- Objetos do subsolo e da sala do trono (props próprios gerados por tools/zancudo-props)
SPCZ.ThroneProps = {
    throne = 'spc_z_throne', crown = 'spc_z_crown', cape = 'spc_z_cape',
}
SPCZ.Lab = { coords = at(39.0, -9.0, 0.0), props = { 'ch_prop_ch_chemset_01a', 'bkr_prop_meth_table01a', 'p_chem_vial_02b_s' } }
