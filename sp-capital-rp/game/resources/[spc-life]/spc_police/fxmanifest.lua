-- spc_police v1: algemar, escoltar, revistar, multar, prender (Código Penal), presídio e MDT. Spec: specs/policia-mdt.md §6
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_police'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'ox_inventory', 'oxmysql', 'spc_groups' }
shared_scripts { '@ox_lib/init.lua', 'shared/police_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@spc_core/shared/util.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
files { 'data/penal-code.json' }
