-- spc_economy — Economia inteligente (preços, impostos, indicadores). Spec: docs/sp-capital-rp/specs/economia-inteligente.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_economy'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_inventory', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/config.lua', 'shared/economy_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
