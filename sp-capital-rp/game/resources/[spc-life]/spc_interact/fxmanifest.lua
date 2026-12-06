-- spc_interact — mãos pra cima (X), apontar (B), agachar (Ctrl), cair (U), /me e /do. Spec: specs/vida-basica.md §3
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_interact'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target' }
shared_scripts { '@ox_lib/init.lua', 'shared/interact_core.lua' }
server_script 'server/main.lua'
client_script 'client/main.lua'
