-- spc_xeno — Pistola Xeno e Xeno do Líder (armas alienígenas do Projeto ET): modelos próprios, raio azul,
-- dano calculado no servidor e registro global (10 comuns, 3 do Líder por season).
-- Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §4
-- Modelo e texturas (stream/) são gerados por sp-capital-rp/tools/xeno-pistol/build.sh.
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_xeno'
version '2.0.0'

files { 'meta/weapons.meta', 'meta/weaponarchetypes.meta', 'meta/weaponanimations.meta' }
data_file 'WEAPONINFO_FILE' 'meta/weapons.meta'
data_file 'WEAPON_METADATA_FILE' 'meta/weaponarchetypes.meta'
data_file 'WEAPON_ANIMATIONS_FILE' 'meta/weaponanimations.meta'

shared_scripts { 'shared/xeno_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@spc_core/shared/util.lua', 'server/registry.lua', 'server/main.lua' }
dependencies { 'spc_core', 'oxmysql', 'ox_inventory' }
client_scripts { 'client/main.lua' }
