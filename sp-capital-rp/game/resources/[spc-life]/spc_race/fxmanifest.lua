-- spc_race v1: corridas legais (treino contra o relógio, sala valendo prêmio, recordes, pistas da staff). Spec: specs/corrida.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_race'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target' }
shared_scripts { '@ox_lib/init.lua', 'shared/race_core.lua' }
server_scripts { '@spc_core/shared/util.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
