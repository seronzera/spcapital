-- spc_loadscreen — tela de carregamento da cidade. Spec: docs/sp-capital-rp/specs/tela-de-carregamento.md
fx_version 'cerulean'
game 'gta5'
name 'spc_loadscreen'
version '1.0.0'

loadscreen 'html/index.html'
-- Quem fecha é o spc_multichar/spc_core (ShutdownLoadingScreenNui), para não haver tela preta no meio
loadscreen_manual_shutdown 'yes'
loadscreen_cursor 'no'

files { 'html/index.html', 'html/style.css', 'html/app.js' }
