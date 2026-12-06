-- spc_appearance — ponte com o editor do illenium-appearance: aplica a aparência salva ao entrar, abre o editor
-- no primeiro spawn e salva no banco (characters.appearance). Spec: specs/vida-basica.md §7
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_appearance'
version '1.1.0'
dependencies { 'spc_core', 'oxmysql', 'ox_lib', 'illenium-appearance' }
shared_scripts { '@ox_lib/init.lua', 'shared/appearance_core.lua', 'shared/creator_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua' }
client_script 'client/main.lua'
