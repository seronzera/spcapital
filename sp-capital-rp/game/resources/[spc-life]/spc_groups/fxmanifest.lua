-- spc_groups: grupos de governo (polícia, hospital, bombeiros, DETRAN), serviço e salário. Spec: specs/grupos-servico.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_groups'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'oxmysql', 'spc_economy' }
shared_scripts { '@ox_lib/init.lua', 'shared/groups_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
