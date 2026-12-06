-- spc_rental — Locadora do aeroporto. Spec: docs/sp-capital-rp/specs/locadora.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_rental'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/config.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'shared/rental_core.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js' }
