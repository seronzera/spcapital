-- spc_casino v1: fichas (ledger), roleta, caça-níquel e vinte-e-um. Spec: specs/cassino.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_casino'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'ox_inventory' }
shared_scripts { '@ox_lib/init.lua', 'shared/casino_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
