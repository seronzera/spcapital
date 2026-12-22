-- spc_housing v1: apartamentos com instância, compra/aluguel, chaves, baú e campainha. Spec: specs/imoveis.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_housing'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'ox_inventory', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/housing_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@spc_core/shared/util.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
