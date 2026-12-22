-- spc_autotest — FERRAMENTA DE DESENVOLVIMENTO: executa roteiros de teste no jogo de verdade, sem ninguém jogando.
-- Só funciona com `set spc_autotest true`, com o jogador conectado deste mesmo PC (127.0.0.1).
-- NUNCA instalar em servidor público: quem escreve na pasta fila/ executa código. Spec: docs/sp-capital-rp/specs/teste-automatico.md
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_autotest'
version '1.0.0'

shared_script '@ox_lib/init.lua'
server_scripts { '@oxmysql/lib/MySQL.lua', 'server.lua' }
client_script 'client.lua'
