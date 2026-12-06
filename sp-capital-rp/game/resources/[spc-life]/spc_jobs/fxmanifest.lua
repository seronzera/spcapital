-- spc_jobs: Agência de Empregos e empregos livres (entregador, gari). Spec: docs/sp-capital-rp/specs/empregos.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_jobs'
version '1.0.0'
dependencies { 'spc_core', 'ox_lib', 'ox_target', 'oxmysql' }
shared_scripts { '@ox_lib/init.lua', 'shared/jobs_core.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua' }
client_scripts { 'client/main.lua' }
