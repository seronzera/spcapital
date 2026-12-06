-- spc_leisure v1: pesca (peixaria, vara, isca, venda com teto) e academia (condicionamento). Spec: specs/lazer-v1.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_leisure'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'ox_inventory' }
shared_scripts { '@ox_lib/init.lua', 'shared/leisure_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
