-- spc_xeno — Pistola Xeno (arma alienígena do Projeto ET): modelo próprio + raio azul que faz o alvo levitar.
-- Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §4
-- Modelo e texturas (stream/) são gerados por sp-capital-rp/tools/xeno-pistol/build.sh.
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_xeno'
version '0.1.0'

files { 'meta/weapons.meta', 'meta/weaponarchetypes.meta', 'meta/weaponanimations.meta' }
data_file 'WEAPONINFO_FILE' 'meta/weapons.meta'
data_file 'WEAPON_METADATA_FILE' 'meta/weaponarchetypes.meta'
data_file 'WEAPON_ANIMATIONS_FILE' 'meta/weaponanimations.meta'

shared_scripts { 'shared/xeno_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
