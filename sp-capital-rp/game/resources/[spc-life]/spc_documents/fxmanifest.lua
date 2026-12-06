-- spc_documents — carteira com RG (F9), mostrada para quem está perto. Spec: specs/vida-basica.md §5
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_documents'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib' }
ui_page 'html/index.html'
files { 'html/index.html' }
shared_scripts { '@ox_lib/init.lua', 'shared/documents_core.lua' }
server_script 'server/main.lua'
client_script 'client/main.lua'
