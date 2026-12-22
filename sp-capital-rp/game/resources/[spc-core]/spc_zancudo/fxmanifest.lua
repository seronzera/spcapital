-- spc_zancudo — Fort Zancudo e o Projeto ET. Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_zancudo'
version '0.1.0'
dependencies { 'spc_core', 'oxmysql', 'ox_lib', 'ox_target' }
shared_scripts { '@ox_lib/init.lua', 'shared/config.lua', 'shared/npcs.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@spc_core/shared/util.lua', 'shared/zancudo_core.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/index.html', 'html/app.js', 'html/sounds/*.ogg' }
client_scripts { 'shared/zancudo_core.lua', 'client/util.lua', 'client/ambient.lua', 'client/underground.lua', 'client/clues.lua', 'client/chase.lua', 'client/interrogation.lua' }
