# Mapa dos recursos do jogo

> **Arquivo gerado** por `python sp-capital-rp/infra/scripts/gen-resource-map.py`. Não edite: rode o script depois de mudar o código.
> Explicação de cada sistema: `GUIA-COMPLETO.md` e `specs/`. Situação: `ESTADO-ATUAL.md`.

Como ler: **exports** são as funções que outros recursos chamam; **callbacks** e **eventos** são os pedidos que o jogador manda
e o servidor confere; **tabelas** são as do banco que o recurso cita; **usa** são os recursos chamados por exports.

## [spc-core]

### `spc_admin`

spc_admin — ferramentas de staff no jogo (permissões no servidor, tudo auditado) Spec: docs/sp-capital-rp/specs/spc_admin.md

- **Exports do servidor:** `Audit`
- **Comandos:** `/ajudastaff`, `/painel`
- **Teclas:** `F5`, `F7`
- **Callbacks:** `spc_admin:panel`, `spc_admin:reportAction`, `spc_admin:reports`, `spc_admin:tpm`
- **Tabelas:** `audit_log`, `ban_identifiers`, `bans`, `warnings`
- **Usa:** `ox_inventory`, `spc_bridge`, `spc_core`, `spc_logs`

### `spc_bank`

spc_bank — Banco Capital: agências, caixas, saque, depósito, PIX. Spec: docs/sp-capital-rp/specs/banco.md

- **Exports do servidor:** `Info`, `Pix`
- **Callbacks:** `spc_bank:deposit`, `spc_bank:info`, `spc_bank:pix`, `spc_bank:withdraw`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_logs`

### `spc_bridge`

spc_bridge — ponte Redis entre o servidor de jogo, a API, o bot e os workers Spec: docs/sp-capital-rp/specs/logs-e-bridge.md §2 Instalação: `npm ci --omit=dev` dentro desta pasta (gera node_modules usado pelo FXServer).


### `spc_core`

spc_core — contas, conexão, personagens, permissões e ledger Spec: docs/sp-capital-rp/specs/spc_core.md · docs/sp-capital-rp/specs/ledger.md

- **Exports do servidor:** `Charge`, `CreateAccount`, `Execute`, `GetAccountByPhone`, `GetBalance`, `GetBankAccountId`, `GetCreditedToday`, `GetDebitedToday`, `GetEntityState`, `GetGroups`, `GetPlayer`, `GetSourceByCitizenId`, `GetState`, `GetStatement`, `GetStates`, `HasPermission`, `Outranks`, `Pay`, `RegisterPermissionProvider`, `SetEntityState`, `SetGroup`, `SetState`, `Transfer`
- **Tabelas:** `accounts`, `ban_identifiers`, `bank_accounts`, `bans`, `characters`, `ledger_entries`, `ledger_tx`, `staff`
- **Usa:** `spc_bridge`, `spc_logs`

### `spc_economy`

spc_economy — Economia inteligente (preços, impostos, indicadores). Spec: docs/sp-capital-rp/specs/economia-inteligente.md

- **Exports do servidor:** `GetQuotes`, `GetTaxes`, `PayFromGovernment`, `Quote`, `Sell`
- **Comandos:** `/economia`, `/imposto`
- **Callbacks:** `spc_economy:panel`
- **Tabelas:** `bank_accounts`, `characters`, `economy_indicators`, `economy_prices`, `economy_products`, `economy_sales`, `economy_settings`, `ledger_entries`
- **Usa:** `ox_inventory`, `spc_core`, `spc_logs`

### `spc_hud`

spc_hud — HUD leve: só envia à NUI o que mudou. Spec: docs/sp-capital-rp/specs/hud.md


### `spc_loadscreen`

spc_loadscreen — tela de carregamento da cidade. Spec: docs/sp-capital-rp/specs/tela-de-carregamento.md


### `spc_logs`

spc_logs — logs de gameplay em lote, sem bloquear o tick e sem escrever no MariaDB Spec: docs/sp-capital-rp/specs/logs-e-bridge.md §1

- **Usa:** `spc_core`

### `spc_multichar`

spc_multichar — seleção e criação de personagem (NUI). Regras ficam no spc_core. Spec: docs/sp-capital-rp/specs/spc_multichar.md

- **Usa:** `spc_hud`

### `spc_needs`

spc_needs — fome, sede e estresse autoritativos no servidor. Spec: docs/sp-capital-rp/specs/necessidades.md

- **Exports do servidor:** `AddStress`, `Breath`, `GetDrunk`, `GetStatus`, `SetStatus`
- **Usa:** `spc_core`, `spc_logs`

### `spc_rental`

spc_rental — Locadora do aeroporto. Spec: docs/sp-capital-rp/specs/locadora.md

- **Callbacks:** `spc_rental:info`, `spc_rental:rent`, `spc_rental:return`
- **Tabelas:** `vehicle_rentals`
- **Usa:** `ox_target`, `spc_core`, `spc_logs`

### `spc_shops`

spc_shops — Lojas da cidade (preço dinâmico do spc_economy). Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9.5

- **Callbacks:** `spc_shops:buy`, `spc_shops:open`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_economy`

### `spc_xeno`

spc_xeno — Pistola Xeno (arma alienígena do Projeto ET): modelo próprio + raio azul que faz o alvo levitar. Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §4 Modelo e texturas (stream/) são gerados por sp-capital-rp/tools/xeno-pistol/build.sh.

- **Exports do cliente:** `IsXeno`, `Track`
- **Eventos do jogador:** `spc_xeno:server:beam`

### `spc_zancudo`

spc_zancudo — Fort Zancudo e o Projeto ET. Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md

- **Comandos:** `/zancudo`
- **Callbacks:** `spc_zancudo:deadSoldiers`
- **Tabelas:** `zancudo_captures`, `zancudo_clues`
- **Usa:** `ox_target`, `spc_core`, `spc_ems`, `spc_hud`, `spc_logs`, `spc_needs`, `spc_xeno`

## [spc-crime]

### `spc_crime`

spc_crime v1: erva (colher, processar, vender), roubo a loja, doleiro e alerta à polícia. Spec: specs/crime-v1.md

- **Exports do servidor:** `Dispatch`
- **Callbacks:** `spc_crime:buyLockpick`, `spc_crime:fenceInfo`, `spc_crime:harvestDone`, `spc_crime:harvestStart`, `spc_crime:launder`, `spc_crime:processDone`, `spc_crime:processStart`, `spc_crime:robDone`, `spc_crime:robPick`, `spc_crime:robStart`, `spc_crime:sell`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_logs`, `spc_needs`

## [spc-dev]

### `spc_autotest`

spc_autotest — FERRAMENTA DE DESENVOLVIMENTO: executa roteiros de teste no jogo de verdade, sem ninguém jogando. Só funciona com `set spc_autotest true`, com o jogador conectado deste mesmo PC (127.0.0.1). NUNCA instalar em servidor público: quem escreve na pasta fila/ executa código. Spec: docs/sp-capital-rp/specs/teste-automatico.md


### `spc_devcam`

spc_devcam — FERRAMENTA DE DESENVOLVIMENTO (só no servidor local). Passeia a câmera do jogo por pontos fixos do prédio da locadora e salva uma foto de cada um em shots/, para conferir o mapa com a luz real do GTA sem ninguém tirar print. Liga só com `set spc_devcam true`. NÃO subir em servidor público.

- **Comandos:** `/fotos_locadora`, `/pos`

## [spc-life]

### `spc_appearance`

spc_appearance — ponte com o editor do illenium-appearance: aplica a aparência salva ao entrar, abre o editor no primeiro spawn e salva no banco (characters.appearance). Spec: specs/vida-basica.md §7

- **Exports do servidor:** `SaveFor`
- **Callbacks:** `spc_appearance:needsCreation`, `spc_appearance:saveNew`
- **Tabelas:** `characters`
- **Usa:** `spc_core`, `spc_logs`

### `spc_business`

spc_business v1: empresas de jogador (licença, conta, cargos, ponto/folha, cobrança com imposto, estoque). Spec: specs/empresas.md

- **Exports do servidor:** `GetBusiness`, `GetDuty`
- **Comandos:** `/cobrar`, `/empresa`
- **Callbacks:** `spc_business:activate`, `spc_business:charge`, `spc_business:duty`, `spc_business:hire`, `spc_business:info`, `spc_business:move`, `spc_business:points`, `spc_business:setGrade`, `spc_business:setWage`, `spc_business:stash`
- **Tabelas:** `business_members`, `businesses`, `characters`
- **Usa:** `ox_inventory`, `spc_admin`, `spc_core`, `spc_logs`

### `spc_casino`

spc_casino v1: fichas (ledger), roleta, caça-níquel e vinte-e-um. Spec: specs/cassino.md

- **Callbacks:** `spc_casino:bjAction`, `spc_casino:bjStart`, `spc_casino:buy`, `spc_casino:info`, `spc_casino:roulette`, `spc_casino:sell`, `spc_casino:slot`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_logs`

### `spc_detran`

spc_detran v1: CNH A/B (prova teórica e prática), multas no totem. Spec: specs/detran-sistema.md §6

- **Exports do servidor:** `GetLicenses`, `GetOpenFines`, `HasLicense`
- **Callbacks:** `spc_detran:payFine`, `spc_detran:practicalStart`, `spc_detran:status`, `spc_detran:theoryStart`, `spc_detran:theorySubmit`
- **Eventos do jogador:** `spc_detran:checkpoint`, `spc_detran:fault`
- **Tabelas:** `driving_exams`, `fines`, `licenses`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_logs`

### `spc_documents`

spc_documents — carteira com RG (F9), mostrada para quem está perto. Spec: specs/vida-basica.md §5

- **Comandos:** `/documentos`
- **Teclas:** `F9`
- **Eventos do jogador:** `spc_documents:show`
- **Usa:** `spc_core`, `spc_detran`, `spc_logs`

### `spc_emotes`

spc_emotes — animações do próprio GTA: F3 (menu), /e nome, /emotes. Spec: specs/vida-basica.md §4

- **Exports do cliente:** `Cancel`, `OpenMenu`, `Play`
- **Comandos:** `/cancelaremote`, `/e`, `/emotes`, `/menuemotes`
- **Teclas:** `F3`, `Y`

### `spc_ems`

spc_ems — ferimentos, caído/respawn, SAMU e atendimento. Spec: specs/hospital-sistema.md §6

- **Exports do servidor:** `Down`
- **Exports do cliente:** `IsDown`
- **Comandos:** `/ferimentos`
- **Callbacks:** `spc_ems:injuriesOf`, `spc_ems:now`, `spc_ems:npcTreat`
- **Eventos do jogador:** `spc_ems:callSamu`, `spc_ems:down`, `spc_ems:respawn`, `spc_ems:revive`, `spc_ems:syncInjuries`
- **Tabelas:** `characters`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_logs`

### `spc_events`

spc_events v1: eventos da staff (anunciar, inscrever, trazer, premiar com limites). Spec: specs/eventos.md

- **Exports do servidor:** `IsJoined`
- **Comandos:** `/evento`, `/participar`, `/sairevento`
- **Callbacks:** `spc_events:current`
- **Usa:** `spc_admin`, `spc_core`, `spc_logs`

### `spc_fire`

spc_fire v1: incêndios com bombeiro em serviço, extintor no armário, bônus do Governo. Spec: specs/bombeiros.md

- **Exports do servidor:** `GetIncident`
- **Comandos:** `/incendio`
- **Callbacks:** `spc_fire:locker`, `spc_fire:state`
- **Eventos do jogador:** `spc_fire:out`
- **Usa:** `ox_inventory`, `spc_admin`, `spc_core`, `spc_crime`, `spc_economy`, `spc_logs`

### `spc_groups`

spc_groups: grupos de governo (polícia, hospital, bombeiros, DETRAN), serviço e salário. Spec: specs/grupos-servico.md

- **Exports do servidor:** `CountOnDuty`, `GetDuty`
- **Comandos:** `/servico`, `/setgrupo`
- **Eventos do jogador:** `spc_groups:toggleDuty`
- **Tabelas:** `character_groups`
- **Usa:** `ox_target`, `spc_admin`, `spc_core`, `spc_economy`, `spc_logs`

### `spc_housing`

spc_housing v1: apartamentos com instância, compra/aluguel, chaves, baú e campainha. Spec: specs/imoveis.md

- **Exports do servidor:** `GetInside`, `MyHomes`
- **Exports do cliente:** `OpenMenu`
- **Comandos:** `/casa`, `/imovel`
- **Callbacks:** `spc_housing:breach`, `spc_housing:buy`, `spc_housing:doors`, `spc_housing:enter`, `spc_housing:exit`, `spc_housing:giveKey`, `spc_housing:keys`, `spc_housing:list`, `spc_housing:renew`, `spc_housing:ring`, `spc_housing:sell`, `spc_housing:stash`, `spc_housing:takeKey`
- **Tabelas:** `characters`, `properties`, `property_keys`
- **Usa:** `ox_inventory`, `spc_admin`, `spc_core`, `spc_logs`

### `spc_interact`

spc_interact — mãos pra cima (X), apontar (B), agachar (Ctrl), cair (U), /me e /do. Spec: specs/vida-basica.md §3

- **Comandos:** `/agachar`, `/apontar`, `/cair`, `/do`, `/largar`, `/maos`, `/me`
- **Teclas:** `B`, `LCONTROL`, `U`, `X`
- **Callbacks:** `spc_interact:carry`, `spc_interact:fromTrunk`, `spc_interact:toTrunk`
- **Eventos do jogador:** `spc_interact:breakFree`, `spc_interact:drop`, `spc_interact:leaveTrunk`
- **Usa:** `ox_target`, `spc_core`, `spc_logs`

### `spc_jobs`

spc_jobs: Agência de Empregos e empregos livres (entregador, gari). Spec: docs/sp-capital-rp/specs/empregos.md

- **Callbacks:** `spc_jobs:info`, `spc_jobs:start`, `spc_jobs:stop`, `spc_jobs:task`, `spc_jobs:vehicle`
- **Tabelas:** `job_progress`
- **Usa:** `ox_target`, `spc_core`, `spc_logs`

### `spc_justice`

spc_justice v1: tribunal (fiança, alvará de soltura, carteira da OAB). Spec: specs/justica.md

- **Comandos:** `/fianca`, `/oab`, `/soltar`
- **Usa:** `ox_inventory`, `spc_core`, `spc_logs`, `spc_police`

### `spc_leisure`

spc_leisure v1: pesca (peixaria, vara, isca, venda com teto) e academia (condicionamento). Spec: specs/lazer-v1.md

- **Exports do cliente:** `useRod`
- **Comandos:** `/pescar`
- **Callbacks:** `spc_leisure:cast`, `spc_leisure:harvest`, `spc_leisure:lodgeBuy`, `spc_leisure:lodgeSell`, `spc_leisure:reel`, `spc_leisure:shopBuy`, `spc_leisure:shopSell`, `spc_leisure:trainDone`, `spc_leisure:trainStart`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_logs`, `spc_needs`

### `spc_mechanic`

spc_mechanic v1: kit de reparo, reparo/lavagem pela oficina (empresa) e autopeças. Spec: specs/mecanica.md

- **Exports do cliente:** `useKit`
- **Callbacks:** `spc_mechanic:buyParts`, `spc_mechanic:finish`, `spc_mechanic:isMechanic`, `spc_mechanic:start`
- **Usa:** `ox_inventory`, `ox_target`, `spc_business`, `spc_core`, `spc_logs`

### `spc_menu`

spc_menu — menu de interação (F1) e ajuda com teclas (F10). Spec: specs/vida-basica.md §6

- **Comandos:** `/ajuda`, `/menuinteracao`
- **Teclas:** `F1`, `F10`

### `spc_phone`

spc_phone: celular (contatos, mensagens, chamadas, PIX, garagem e consultas). Spec: specs/celular.md

- **Exports do cliente:** `Open`
- **Comandos:** `/celular`
- **Teclas:** `K`
- **Callbacks:** `spc_phone:ads`, `spc_phone:bank`, `spc_phone:call`, `spc_phone:conversations`, `spc_phone:deleteAd`, `spc_phone:deleteContact`, `spc_phone:docs`, `spc_phone:emergency`, `spc_phone:garage`, `spc_phone:open`, `spc_phone:pix`, `spc_phone:postAd`, `spc_phone:recents`, `spc_phone:saveContact`, `spc_phone:send`, `spc_phone:thread`
- **Eventos do jogador:** `pma-voice:setPlayerCall`, `spc_phone:answer`, `spc_phone:hangup`
- **Tabelas:** `characters`, `phone_ads`, `phone_calls`, `phone_contacts`, `phone_messages`
- **Usa:** `ox_inventory`, `pma-voice`, `spc_bank`, `spc_core`, `spc_detran`, `spc_logs`, `spc_vehicles`

### `spc_police`

spc_police v1: algemar, escoltar, revistar, multar, prender (Código Penal), presídio e MDT. Spec: specs/policia-mdt.md §6

- **Exports do servidor:** `Arrest`, `CountOnDuty`, `Deliver`, `GetJailMinutes`, `GetStation`, `IssueFine`, `Release`
- **Comandos:** `/mdt`
- **Callbacks:** `spc_police:articles`, `spc_police:breath`, `spc_police:fine`, `spc_police:jail`, `spc_police:jailWork`, `spc_police:jailWorkStart`, `spc_police:mdtPerson`, `spc_police:mdtPlate`
- **Eventos do jogador:** `spc_police:cuff`, `spc_police:escort`, `spc_police:search`, `spc_police:seat`
- **Tabelas:** `characters`, `criminal_records`, `fines`, `vehicles`
- **Usa:** `ox_inventory`, `ox_target`, `spc_core`, `spc_logs`, `spc_needs`

### `spc_race`

spc_race v1: corridas legais (treino contra o relógio, sala valendo prêmio, recordes, pistas da staff). Spec: specs/corrida.md

- **Comandos:** `/abandonar`, `/pista`
- **Callbacks:** `spc_race:join`, `spc_race:leaveLobby`, `spc_race:menu`, `spc_race:practice`, `spc_race:records`
- **Eventos do jogador:** `spc_race:cp`
- **Usa:** `ox_target`, `spc_admin`, `spc_core`, `spc_logs`

### `spc_spawn`

spc_spawn: escolher onde aparecer ao entrar (última posição, casa, rodoviária, aeroporto). Spec: specs/spc_multichar.md §spawn

- **Callbacks:** `spc_spawn:choose`, `spc_spawn:options`
- **Usa:** `spc_core`, `spc_housing`, `spc_logs`

### `spc_vehicles`

spc_vehicles (parte básica): motor (Z), trancar (L), cinto (G), limitador (B), piscas (setas). Spec: specs/vida-basica.md §2 e specs/veiculos.md. Chaves como item ficam para o final (decisão do dono).

- **Exports do servidor:** `MyVehicles`
- **Comandos:** `/cinto`, `/guinchar`, `/limitador`, `/motor`, `/pisca_alerta`, `/pisca_dir`, `/pisca_esq`, `/trancar`
- **Teclas:** `B`, `DOWN`, `G`, `L`, `LEFT`, `RIGHT`, `Z`
- **Callbacks:** `spc_vehicles:buy`, `spc_vehicles:impoundList`, `spc_vehicles:impoundTake`, `spc_vehicles:list`, `spc_vehicles:refuel`, `spc_vehicles:store`, `spc_vehicles:take`
- **Eventos do jogador:** `spc_vehicles:fuel`, `spc_vehicles:lock`
- **Tabelas:** `vehicles`
- **Usa:** `ox_target`, `spc_core`, `spc_detran`, `spc_logs`

### `spc_world`

spc_world — hora, clima de São Paulo e regras do mundo (sem polícia do GTA, trânsito). Spec: specs/vida-basica.md §1

- **Comandos:** `/clima`, `/congelarhora`, `/hora`
- **Usa:** `spc_core`, `spc_logs`

## [spc-maps]

### `spc_locadora`

spc_locadora: prédio 3D da locadora do aeroporto. Spec: specs/locadora.md

- **Usa:** `ox_target`
