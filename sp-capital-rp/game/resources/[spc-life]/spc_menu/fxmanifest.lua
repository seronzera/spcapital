-- spc_menu — menu de interação (F1) e ajuda com teclas (F10). Spec: specs/vida-basica.md §6
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_menu'
version '1.0.0'
dependencies { 'ox_lib' }
shared_script '@ox_lib/init.lua'
client_script 'client/main.lua'
