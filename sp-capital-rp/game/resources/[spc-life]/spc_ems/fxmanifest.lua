-- spc_ems — ferimentos, caído/respawn, SAMU e atendimento. Spec: specs/hospital-sistema.md §6
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_ems'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_inventory', 'ox_target', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/ems_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua' }
client_scripts { 'client/injuries.lua', 'client/downed.lua', 'client/target.lua' }
