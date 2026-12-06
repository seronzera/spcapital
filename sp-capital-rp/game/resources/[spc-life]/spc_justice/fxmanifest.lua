-- spc_justice v1: tribunal (fiança, alvará de soltura, carteira da OAB). Spec: specs/justica.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_justice'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_inventory', 'spc_police' }
shared_scripts { '@ox_lib/init.lua', 'shared/justice_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
