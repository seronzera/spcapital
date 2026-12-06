-- spc_mechanic v1: kit de reparo, reparo/lavagem pela oficina (empresa) e autopeças. Spec: specs/mecanica.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_mechanic'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'ox_inventory', 'spc_business' }
shared_scripts { '@ox_lib/init.lua', 'shared/mechanic_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
