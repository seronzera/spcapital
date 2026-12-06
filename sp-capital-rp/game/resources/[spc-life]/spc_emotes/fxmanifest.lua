-- spc_emotes — animações do próprio GTA: F3 (menu), /e nome, /emotes. Spec: specs/vida-basica.md §4
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_emotes'
version '1.0.0'
dependencies { 'ox_lib' }
shared_scripts { '@ox_lib/init.lua', 'shared/emotes_data.lua' }
client_script 'client/main.lua'
