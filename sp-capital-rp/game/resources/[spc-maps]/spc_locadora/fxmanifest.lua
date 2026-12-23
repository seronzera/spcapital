-- spc_locadora: prédio 3D da locadora do aeroporto. Spec: specs/locadora.md
fx_version 'cerulean'
game 'gta5'

name 'spc_locadora'
description 'Prédio da Locadora Capital no aeroporto (mapa gerado por tools/mapgen/locadora.py)'
author 'SP Capital RP'
version '1.6.2'

this_is_a_map 'yes'

-- Arquivos em stream/ são Gen9 (GTA V Enhanced). Regerar: ver tools/mapgen/README.md
data_file 'DLC_ITYP_REQUEST' 'stream/spc_locadora.ytyp'

shared_script 'shared/locadora_core.lua'
client_scripts {
    '@spc_rental/shared/config.lua',   -- carros e preços mostrados nas TVs (mesma fonte da tela de aluguel)
    'client/props_data.lua',           -- gerado por tools/mapgen/locadora.py
    'client/main.lua',
    'client/props_lock.lua',
    'client/screens.lua',
}
files { 'html/screen.html' }

dependencies {
    'ox_target',
    'spc_rental',
}
