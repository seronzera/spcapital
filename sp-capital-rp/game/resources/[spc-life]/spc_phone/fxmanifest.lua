-- spc_phone: celular (contatos, mensagens, chamadas, PIX, garagem e consultas). Spec: specs/celular.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_phone'
description 'SP Capital — celular (SPhone). Spec: docs/sp-capital-rp/specs/celular.md'
version '1.0.0'

dependencies { 'spc_core', 'ox_lib', 'ox_inventory', 'oxmysql', 'pma-voice' }

shared_scripts { '@ox_lib/init.lua', 'shared/phone_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }

ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js' }
