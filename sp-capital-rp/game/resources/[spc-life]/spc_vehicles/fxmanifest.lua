-- spc_vehicles (parte básica): motor (Z), trancar (L), cinto (G), limitador (B), piscas (setas).
-- Spec: specs/vida-basica.md §2 e specs/veiculos.md. Chaves como item ficam para o final (decisão do dono).
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_vehicles'
version '0.2.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/vehicles_core.lua', 'shared/vehicles_data.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@spc_core/shared/util.lua', 'server/main.lua', 'server/owned.lua' }
client_scripts { 'client/main.lua', 'client/owned.lua' }
