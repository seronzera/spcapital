-- spc_spawn: escolher onde aparecer ao entrar (última posição, casa, rodoviária, aeroporto). Spec: specs/spc_multichar.md §spawn
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_spawn'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib' }
shared_scripts { '@ox_lib/init.lua', 'shared/spawn_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
