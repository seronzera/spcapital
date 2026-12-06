-- spc_events v1: eventos da staff (anunciar, inscrever, trazer, premiar com limites). Spec: specs/eventos.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_events'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib' }
shared_scripts { '@ox_lib/init.lua', 'shared/events_core.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
