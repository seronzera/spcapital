-- spc_shops — Lojas da cidade (preço dinâmico do spc_economy). Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9.5
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_shops'
version '1.0.0'
dependencies { 'spc_core', 'spc_economy', 'ox_lib', 'ox_target', 'ox_inventory' }
shared_scripts { '@ox_lib/init.lua', 'shared/config.lua' }
server_scripts { 'server/main.lua' }
client_scripts { 'client/main.lua' }
