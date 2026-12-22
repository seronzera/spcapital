-- Armas da SP Capital mescladas às originais do ox_inventory.
-- O instalador renomeia o weapons.lua original para weapons_upstream.lua (uma única vez).
-- Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §4
local data = lib.load('data.weapons_upstream') or {}
data.Weapons = data.Weapons or {}
data.Ammo = data.Ammo or {}

-- Pistola Xeno: arma dos alienígenas do Projeto ET (modelo próprio em spc_xeno/stream; raio azul que faz levitar).
-- Arma de NPC: não é vendida nem fabricável por jogadores; só entra na cidade por evento da staff.
data.Weapons['WEAPON_XENOPISTOL'] = {
    label = 'Pistola Xeno',
    weight = 1100,
    durability = 0.04,
    ammoname = 'ammo-plasma',
    description = 'Tecnologia não terrestre. Fabricada no subsolo de Fort Zancudo.',
}
data.Ammo['ammo-plasma'] = { label = 'Célula de plasma', weight = 40 }

return data
