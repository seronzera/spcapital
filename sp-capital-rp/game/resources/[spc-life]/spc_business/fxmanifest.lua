-- spc_business v1: empresas de jogador (licença, conta, cargos, ponto/folha, cobrança com imposto, estoque). Spec: specs/empresas.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_business'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_inventory', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/business_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
