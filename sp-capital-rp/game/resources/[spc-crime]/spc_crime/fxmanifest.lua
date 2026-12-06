-- spc_crime v1: erva (colher, processar, vender), roubo a loja, doleiro e alerta à polícia. Spec: specs/crime-v1.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_crime'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'ox_inventory' }
shared_scripts { '@ox_lib/init.lua', 'shared/crime_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
