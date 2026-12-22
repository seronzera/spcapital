-- Armas da SP Capital mescladas às originais do ox_inventory.
-- O instalador renomeia o weapons.lua original para weapons_upstream.lua (uma única vez).
-- Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §4
local data = lib.load('data.weapons_upstream') or {}
data.Weapons = data.Weapons or {}
data.Ammo = data.Ammo or {}

-- Armas Xeno (Projeto ET, spc_xeno): só entram na cidade caindo de um alienígena morto, com número de série
-- registrado (máx. 10 comuns; 3 do Líder por season). Item sem registro não anda nem dispara.
-- Pistola Xeno: joga o alvo longe, 5 tiros derrubam. Munição: células de plasma do laboratório do subsolo.
data.Weapons['WEAPON_XENOPISTOL'] = {
    label = 'Pistola Xeno',
    weight = 1100,
    durability = 0.0,
    ammoname = 'ammo-plasma',
    description = 'Tecnologia não terrestre. Fabricada no subsolo de Fort Zancudo.',
}
-- Xeno do Líder: derruba com 1 tiro, munição infinita (sem ammoname, como o taser).
data.Weapons['WEAPON_XENOPISTOL_LEADER'] = {
    label = 'Pistola Xeno do Líder',
    weight = 1300,
    durability = 0.0,
    description = 'A arma de um dos três líderes. Ninguém sabe de onde vem a energia dela.',
}
data.Ammo['ammo-plasma'] = { label = 'Célula de plasma', weight = 40 }

return data
