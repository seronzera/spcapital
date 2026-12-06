-- spc_world — hora, clima de São Paulo e regras do mundo (sem polícia do GTA, trânsito). Spec: specs/vida-basica.md §1
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_world'
version '1.0.0'
dependencies { 'spc_core' }
shared_script 'shared/world_core.lua'
server_script 'server/main.lua'
client_script 'client/main.lua'
