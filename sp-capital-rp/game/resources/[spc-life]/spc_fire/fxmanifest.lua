-- spc_fire v1: incêndios com bombeiro em serviço, extintor no armário, bônus do Governo. Spec: specs/bombeiros.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_fire'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_inventory', 'spc_economy' }
shared_scripts { '@ox_lib/init.lua', 'shared/fire_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
