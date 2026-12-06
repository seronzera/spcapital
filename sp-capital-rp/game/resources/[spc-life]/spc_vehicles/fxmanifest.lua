-- spc_vehicles (parte básica): motor (Z), trancar (L), cinto (G), limitador (B), piscas (setas).
-- Spec: specs/vida-basica.md §2 e specs/veiculos.md. Chaves como item ficam para o final (decisão do dono).
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_vehicles'
version '0.1.0'
dependencies { 'spc_core', 'ox_lib' }
shared_scripts { '@ox_lib/init.lua', 'shared/vehicles_core.lua' }
server_script 'server/main.lua'
client_script 'client/main.lua'
