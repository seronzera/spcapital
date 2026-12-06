-- spc_devcam — FERRAMENTA DE DESENVOLVIMENTO (só no servidor local).
-- Passeia a câmera do jogo por pontos fixos do prédio da locadora e salva uma foto de cada um em shots/,
-- para conferir o mapa com a luz real do GTA sem ninguém tirar print. Liga só com `set spc_devcam true`.
-- NÃO subir em servidor público.
fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'spc_devcam'
version '1.0.0'

ui_page 'html/index.html'
files { 'html/index.html' }

shared_script '@spc_locadora/shared/locadora_core.lua'
client_script 'client.lua'
server_script 'server.lua'

dependency 'spc_locadora'
