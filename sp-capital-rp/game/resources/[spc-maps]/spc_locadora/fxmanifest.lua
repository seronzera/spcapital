fx_version 'cerulean'
game 'gta5'

name 'spc_locadora'
description 'Prédio da Locadora Capital no aeroporto (mapa gerado por tools/mapgen/locadora.py)'
author 'SP Capital RP'
version '1.0.0'

this_is_a_map 'yes'

-- Arquivos em stream/ são Gen9 (GTA V Enhanced). Regerar: ver tools/mapgen/README.md
data_file 'DLC_ITYP_REQUEST' 'stream/spc_locadora.ytyp'

shared_script 'shared/locadora_core.lua'
client_script 'client/main.lua'

dependencies {
    'ox_target',
}
