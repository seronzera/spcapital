-- spc_detran v1: CNH A/B (prova teórica e prática), multas no totem. Spec: specs/detran-sistema.md §6
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_detran'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'ox_inventory', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/detran_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@spc_core/shared/util.lua', 'server/questions.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
