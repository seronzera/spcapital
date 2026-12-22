-- spc_zancudo — Fort Zancudo e o Projeto ET. Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_zancudo'
version '2.0.0'
dependencies { 'spc_core', 'oxmysql', 'ox_lib', 'ox_target', 'ox_inventory', 'spc_xeno' }
shared_scripts { '@ox_lib/init.lua', 'shared/config.lua', 'shared/npcs.lua', 'shared/net_npcs.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@spc_core/shared/util.lua', 'shared/zancudo_core.lua', 'server/main.lua', 'server/npcs.lua',
    'server/leaders.lua', 'server/interrogation.lua', 'server/surface.lua', 'server/underground.lua', 'server/loops.lua' }
ui_page 'html/index.html'
-- Objetos próprios (tools/zancudo-props): trono, coroa, capa, panfleto, página, lousa e pegadas
data_file 'DLC_ITYP_REQUEST' 'stream/spc_zancudo_props.ytyp'
files { 'html/index.html', 'html/app.js', 'html/sounds/*.ogg' }
client_scripts { 'shared/zancudo_core.lua', 'client/util.lua', 'client/netnpcs.lua', 'client/ambient.lua', 'client/surface.lua',
    'client/underground.lua', 'client/clues.lua', 'client/chase.lua', 'client/interrogation.lua' }
