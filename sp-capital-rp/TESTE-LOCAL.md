# Teste local (Windows) — registro

Seguindo `docs/sp-capital-rp/ESTADO-ATUAL.md` §6. Data: 2026-12-05.

## Ambiente
- Windows 11 Pro; Git 2.56; Node.js **24.19.0** (doc pede 22 LTS — `spc_bridge` roda no Node embutido do FXServer, o do PC só fez o `npm ci`).
- MariaDB **11.4.14** e Redis **7.4-alpine** via Docker Desktop 29.8.2 (`infra/docker-compose.dev.yml`),
  em `127.0.0.1:3306` (root/`dev`, banco `spcapital`) e `127.0.0.1:6379`.
  - O `redis-server` instalado via winget no PC não abre (falta DLL, código -1073741515) — não usado.

## ⚠ Plataforma: FiveM for GTAV Enhanced
O alvo é o **GTA V Enhanced** (cliente "FiveM for GTAV Enhanced"). Jogadores do Legacy **não** entram em servidor Enhanced e vice-versa.
O primeiro boot (abaixo) foi no FXServer Legacy 38435; depois migrado para o servidor Enhanced:
- Servidor: **cfx-server_win_x64 build 182** (docs.fivem.net/docs/server-download → "FiveM for GTAV Enhanced" → Windows),
  executável `cfx-server.exe` (.NET 10 embutido). Requer Visual C++ 2017+ x64 (já instalado: 14.51).
- `server.cfg`: removidos `sv_enforceGameBuild 3258` (Enhanced usa a build mais recente), `set onesync on` (sempre ligado)
  e `sv_protectServerEntities` (não implementado no Enhanced; usar `sv_entityLockdown`).
- Voz: `voice_internal` (novo sistema, substitui Mumble) + `setr sv_mumble true` para o pma-voice funcionar.
  **Risco:** `sv_mumble` permite canais de voz controlados pelo cliente (qualquer um escuta qualquer canal) e só 1 voice target
  (rádio do pma-voice pode falhar). **Pendência de produção:** voz própria com a API de servidor (`CreateVoiceChannel` etc.).
- Boot Enhanced OK: 16 recursos, voz interna iniciada, oxmysql, Redis, ox_inventory (228 itens).
- Outras mudanças do Enhanced a considerar: NUI com `nui_callback_strict_mode` ligado por padrão (testar multichar/HUD/inventário);
  state bags só disparam se a entidade existir; IDs de jogador são reutilizados após desconexão; Asset Escrow ainda não existe
  (scripts pagos com escrow não carregam); `ScheduleResourceTick` obsoleto (aviso de algum recurso de terceiros).

## Pastas (fora do git)
- `C:\SPCapital\server\artifacts-enhanced` — servidor Enhanced build 182 (**em uso**).
- `C:\SPCapital\server\artifacts` — FXServer Legacy 38435 (só o primeiro boot; pode apagar).
- `C:\SPCapital\server\data` — `server.cfg`, `secrets.cfg`, `resources\[deps]` e `resources\[spc-core]` (cópia do repo).
- `C:\SPCapital\server\iniciar.cmd` — sobe Docker + servidor Enhanced.
- `C:\SPCapital\server\branding` — banner (1865×200) e ícone (512×512) do Portal Cfx (fonte em HTML).

## Versões das dependências (resolve a pendência 5)
| Recurso | Versão | Origem |
|---------|--------|--------|
| oxmysql | v2.14.4 | github.com/overextended/oxmysql |
| ox_lib | v3.43.0 | github.com/overextended/ox (repo `ox_lib` foi renomeado para `ox`) |
| cfxlua-require | v1.0.2 | vem dentro do zip do ox_lib; **obrigatório** (`ox_lib` depende de `require`) |
| ox_inventory | v2.48.2 | github.com/overextended/ox_inventory |
| ox_target | v1.18.1 | github.com/overextended/ox_target |
| pma-voice | v6.6.2 (código-fonte da tag) | github.com/AvarianKnight/pma-voice |

Os forks `CommunityOx/*` foram arquivados em 2026-04-28 — não usar.

## Progresso (§6)
- [x] 1. Pré-requisitos (Docker no lugar de MariaDB/Redis nativos)
- [x] 2. Migrações 0001–0003 aplicadas com `infra/scripts/migrate.sh` (`MYSQL="docker exec -i infra-mariadb-1 mariadb -uroot -pdev"`)
- [x] 3. FXServer + dependências baixados e extraídos (zips com `tar -xf`: `Expand-Archive` falha com `[deps]` no caminho)
- [x] 4. Sobreposição do ox_inventory (`install-overlays.sh`)
- [x] 5. `[spc-core]` copiado; `npm ci --omit=dev` em `spc_bridge` (redis 4.7.0)
- [x] 6. `server.cfg` (do example, `sv_maxclients 8`, `ensure cfxlua-require` antes do `ox_lib`) + `secrets.cfg`
- [x] **Primeiro boot OK**: licença autenticada, 14 recursos iniciados, oxmysql conectado, ponte conectada ao Redis, ox_inventory com 228 itens
- [ ] 7. Conectar em `localhost:30120`, aprovar conta e dar `owner`
- [ ] 8. Testes funcionais (personagem, HUD, inventário, comer/beber, banco, `/staff`, `/coords`, `/noclip`)

## Erros, avisos e correções
1. **`ox_lib` 3.43 exige o recurso `require`** → adicionado `ensure cfxlua-require` antes do `ox_lib` (falta no `server.cfg.example`).
2. **ox_lib: 4 convars inseguras** → adicionadas ao `server.cfg` e ao `server.cfg.example`:
   `sv_stateBagStrictMode true`, `sv_protectServerEntities true`, `sv_enableNetworkedSounds false`,
   `sv_enableNetworkedScriptEntityStates false`. ⚠ Verificar em jogo se pma-voice/HUD continuam ok com o strict mode.
3. Aviso `'onesync' is an internal ConVar and cannot be changed` — inofensivo (OneSync já vem ligado nesta build);
   a linha `set onesync on` pode sair do example.
4. Aviso `ExperimentalWarning: SQLite` do Node embutido — inofensivo.
6. **ox_lib sem permissão para `add_ace`** (comandos de admin do ox_inventory) → adicionado ao `server.cfg` e example:
   `add_ace resource.ox_lib command.add_ace|remove_ace|add_principal|remove_principal allow`.
7. **ox_lib × Enhanced:** a checagem de convars quebra com `SyntaxError: "FilterAll" is not valid JSON`
   (no Enhanced `sv_filterRequestControl` volta como nome, não número). Só afeta o aviso de segurança; registrar no ox_lib.
8. "Server list query returned an error" — a lista pública não alcança o IP (porta 30120 não liberada no roteador). Irrelevante para `localhost`.
9. Nome, descrição, tags, banner e ícone agora são configurados no **Portal Cfx**, não no `server.cfg`.
   O portal não aceita hífen no nome.

## Tela de carregamento (2026-12-06)
- Recurso `spc_loadscreen` copiado para `server/data/resources/[spc-core]/` e `ensure spc_loadscreen` adicionado
  (depois do `spc_multichar`) no `server.cfg` e no `server.cfg.example`. Servidor reiniciado: `Started resource spc_loadscreen`.
- Prévia renderizada no Chrome headless: `server/branding/tela-carregamento-preview.png`.
- ⏳ Falta testar no jogo: conectar em `localhost:30120`, ver a barra chegar a 100% e a tela sumir quando a escolha de personagem abrir.

## TAB, HUD e banco não funcionavam no jogo (2026-12-06)
Log do cliente: `%APPDATA%\FiveM for GTAV Enhanced\logs\fivem-for-gtav-enhanced.log-*.log` (o F8 mostra o mesmo).
1. **ox_lib 3.43 × cliente Enhanced:** `@ox_lib/init.lua:243: attempt to call a nil value (global 'GetEntitiesInRadius')`.
   O native não existe no cliente do Enhanced e o ox_lib o chama sem checar → **todos** os recursos com ox_lib
   quebravam no cliente (spc_core, ox_inventory, ox_target, spc_bank, spc_admin, spc_multichar).
   Correção: `infra/scripts/patch-ox-lib.sh <caminho do ox_lib>` (usa o substituto em Lua do próprio ox_lib). Aplicado.
   `No such export addModel in resource ox_target` e `module 'Ox.Game.Player' not found` eram consequência.
2. **pma-voice × `sv_stateBagStrictMode true`:** `StateBags can't be modified from the client` — a voz não inicializa.
   Dono decidiu (2026-12-06): `sv_stateBagStrictMode false` **temporário** — religar antes de abrir ao público.
3. `Failed to fetch NUI callback uiLoaded` — consequência do item 1 (o script que responde ao NUI tinha quebrado).

## Segunda rodada (2026-12-06): TAB ok; faltavam imagens; voz; HUD
- TAB passou a abrir depois do patch do ox_lib.
- `Unable to find file web/images/sandwich.png / id_card.png` → desenhadas 10 imagens próprias (SVG → PNG) para os
  itens da SP Capital; ficam em `game/overlays/ox_inventory/web/images/` (vão junto com a sobreposição).
- Voz: o aviso pede **`setr`** (replicado ao cliente), não `set` → trocado para `setr sv_stateBagStrictMode false`.
- HUD: passa a aparecer também quando o `spc_hud` reinicia com o personagem já em jogo.
- Atenção: o dono testou num cliente aberto antes de um reinício do servidor — sempre reconectar após reiniciar.

## Teste do fluxo de jogador comum (2026-12-06)
A pedido do dono: conta 1 voltou para `whitelist_status='pending'` e o cargo Cidadão foi removido no Discord.
O personagem e o cargo de staff (`owner`) foram mantidos. Como dono do servidor do Discord, ele continua vendo
todos os canais (o dono ignora permissões) — os canais escondidos após aprovação só valem para membros comuns.
Para voltar: `/liberar 1` no Discord (ou `UPDATE accounts SET whitelist_status='approved' WHERE id=1`).

## Locadora (`spc_rental`) instalada (2026-12-06)
- Migração `0005_vehicle_rentals` aplicada; `ensure spc_rental` depois do `spc_loadscreen`; recurso sobe sem erro.
- Testes Lua rodados com wasmoon (sem Lua instalado no Windows): 68 passando.
- ⏳ Em jogo: conferir posição do balcão e das vagas (estimadas perto do spawn do aeroporto) — ajustar com `/coords`.

## Prédio da Locadora Capital (`spc_locadora`) (2026-12-06)
- Ferramentas instaladas (com OK do dono): Blender 5.2.5 LTS portátil + Sollumz 2.9.1 (+ szio, PyMateria,
  licença aceita pelo dono) em `C:\SPCapital\tools\` — fora do git.
- Terreno medido nos arquivos do próprio jogo: o toldo `ap1_03_towr69` tem 52 × 16 m e fica alinhado com o spawn
  (o jogador nasce olhando para ele). A colisão do toldo (12 pilares e a cobertura a ~4,5–6,5 m) continua no jogo,
  então o prédio foi desenhado em volta: pilares viram colunas, teto do térreo a 4,3 m.
- Prédio gerado por `tools/mapgen/locadora.py`: 2 andares, 14 salas, passarela da praça até o terraço, marquise
  em ponta com mastro, escadarias dos dois lados, 50 luzes, letreiros. Exporta ydr/ybn/ytyp/ymap Gen9; os arquivos
  foram relidos sem erro. Prévias em `C:\SPCapital\tools\locadora_out\previews\`.
- Balcão do `spc_rental` mudou para dentro do prédio e as vagas para o estacionamento à direita.
- `ensure spc_locadora` depois do `spc_rental`; servidor reiniciado, recurso sobe sem erro. Testes Lua: 73 passando.
- ⏳ Em jogo (dono): ver se o prédio aparece, se dá para andar na passarela/escadas sem cair ou travar, se o toldo
  antigo sumiu, se o atendente está atrás do balcão, se o carro alugado nasce no estacionamento e o elevador.

## Economia inteligente E1 (`spc_economy` + `spc_shops`) (2026-12-06)
- Migração `0006_economy` aplicada (5 tabelas). Permissão nova `economy.manage` (head/dev/owner).
- Lojas padrão do `ox_inventory` desligadas pela sobreposição `data/shops.lua` (cobravam fora do ledger); o original
  ficou guardado fora do git. `ensure spc_economy` e `ensure spc_shops` depois do `spc_locadora`.
- Servidor reiniciado: os dois recursos sobem sem erro; 11 produtos gravados com preço base e estoque alvo;
  primeira foto de indicadores: cesta 100,00, cofre R$ 0, 1 personagem ativo com R$ 5.000 em conta.
- Testes Lua: 89 passando.
- ⏳ Em jogo (dono): ir a uma conveniência 24 h (ícone verde no mapa), falar com o atendente, comprar 1 água no cartão
  e 1 em dinheiro; conferir se o item chega, se o saldo cai e se `/economia` mostra o cofre com o ICMS.
  Testar `/imposto alimento 10`. Se o atendente estiver fora do lugar, usar `/coords` e me passar a posição.

## Prédio da locadora — correções do teste do dono (2026-12-06)
- Dono viu: portas piscando/faixas estranhas, um "farol" atravessando a passagem e uma "grama" no "BEM-VINDO".
- Achado nos arquivos do jogo: o "farol" é o poste `prop_streetlight_03` embaixo da passarela (mais a placa
  `prop_sign_road_05a` ao lado); a "grama" são duas heras (`ap1_01_b_ivy03`, `ap1_01_b_ivy08_noshadb`) pendentes na
  beira da praça de cima. As quatro agora são escondidas pelo `spc_locadora`.
- Piscando = duas superfícies no mesmo plano. Gerador ganhou `fix_zfight`: 744 faces afastadas (aço, metal,
  madeira dos batentes, LEDs, reboco). Batentes mais grossos que a parede.
- Prédio regerado, copiado e servidor reiniciado; `spc_locadora` sobe sem erro.
- ⏳ Em jogo (dono): reconectar e olhar as portas, a passarela e o começo dela na praça.

## Prédio da locadora — 2º teste do dono: móveis do GTA, portas, passarela (2026-12-06)
- Dono viu: buraco no começo da passarela, guarda-corpo cruzando a escada, escora no meio da passagem, móveis que
  dá para atravessar, visual "quadrado", monitor que é só desenho, falta de portas, carros nascendo tortos.
- Móveis feitos à mão trocados por 201 props do próprio GTA (cadeiras, mesas, sofás, monitores reais, TVs, plantas,
  armários, geladeira, bebedouro, vasos, tapetes, luminárias) + 16 portas. Planta conferida em imagem.
- Passarela: sobe por cima da floreira (sem buraco); escada com divisória; escoras removidas.
- Vagas do `spc_rental`: 6 vagas em cima das faixas pintadas do estacionamento, com a direção de cada faixa.
- Prédio regerado e copiado; servidor reiniciado, `spc_locadora` e `spc_rental` sobem sem erro. Testes Lua: 90 passando.
- ⏳ Em jogo (dono): reconectar; ver se os móveis aparecem e têm colisão, se as portas abrem empurrando, o começo da
  passarela, a escada, e alugar um carro para ver se ele nasce dentro da vaga.

## Prédio da locadora — conferência automática antes do jogo (2026-12-06)
- Dono pediu para não chegar mais erro no jogo. Criado `tools/mapgen/verify_locadora.py` (Blender): junta prédio,
  props do GTA e o aeroporto com a colisão real do jogo e confere caminhos, pisos, móveis, portas, janelas e vagas,
  e tira 23 fotos (`C:\SPCapital	ools\locadora_outerificacao\`).
- 1ª rodada: 69 avisos (≈20 erros reais + falsos alarmes da própria ferramenta, que foram corrigidos nela).
  Erros reais corrigidos: poste de vidro no meio da porta de entrada (2 andares), balcão fechando o caminho para o
  corredor, portas sem conseguir abrir, prateleiras viradas, pneus um dentro do outro, cerca-viva do jogo na frente
  das portas laterais, floreira no giro da porta, banco afundado, tapetes sob o pilar, quadros e TVs em cima de janelas.
- Última rodada: **0 problemas**; fotos conferidas. Atendente do aluguel mudou para a metade oeste do balcão
  (`Counter` no `spc_rental` atualizado). Servidor reiniciado; recursos sobem sem erro. Testes Lua: 90 passando.
- ⏳ Em jogo (dono): reconectar e andar pelo prédio; alugar um carro (balcão da esquerda).

## Prédio da locadora — v1.5, pedidos do 3º teste do dono (2026-12-06)
- Plano: `docs/sp-capital-rp/plano-locadora-v1.5.md` (11 itens, todos feitos).
- Cadeiras do café viradas para a mesa (+ conferência nova "assento virado para a mesa": 36 assentos ok).
- Objetos presos: `client/props_lock.lua` congela os 200 props do prédio (posições em `client/props_data.lua`,
  gerado); portas continuam abrindo.
- Telas: TVs, totem e cardápio com animação de 10 s (`html/screen.html`, DUI) com os carros/preços do `spc_rental`.
  Foto do carro vem de `docs.fivem.net/vehicles/<modelo>.webp`; sem internet aparece um desenho de sedã.
- Plantas e floreiras novas (plantas de vaso do GTA); vidro nos patamares das escadas (+ conferência "beirada sem
  proteção"); banheiro com bancada, cubas, espelho com LED, saboneteira, papel-toalha, lixeira e portas nas cabines.
- Tudo branco, piso porcelanato brilhante, sem texturas listradas; vidro das salas espelhado por fora.
- Máquina de café numa parede livre do lounge; barra solta do pódio e porta-folhetos removidos.
- Verificador: **0 problemas**; fotos conferidas. Servidor reiniciado, recursos sobem sem erro. Testes Lua: 90 passando.
- ⏳ Em jogo (dono): empurrar móveis (não podem mexer), olhar as TVs/totem, os vidros por fora e por dentro,
  banheiros e o brilho do piso.
- Depois (pedido do dono): 3 mictórios feitos no gerador, curvos e lisos (não são mais caixas), com válvula cromada e
  divisórias, no masculino do térreo; papel-toalha e lixeira no masculino. Verificador: 0 problemas; fotos
  `mictorio.png` e `pia_masc.png` conferidas. Servidor reiniciado.

## Prédio da locadora — v1.6 acabamento (2026-12-06)
- Quinas arredondadas em balcões, colunas, totem, TVs, bancadas e divisórias; rodapé grafite nas paredes internas.
- Verificador: 0 problemas; fotos conferidas. Prédio publicado e servidor reiniciado (recursos sobem sem erro).
- ⏳ Em jogo (dono): olhar balcão, colunas e banheiros.

## Fotos automáticas do jogo (`spc_devcam`, ferramenta de desenvolvimento) (2026-12-06)
- Recurso próprio em `game/resources/[spc-dev]/spc_devcam` (nada baixado): a câmera passeia por 28 pontos do prédio
  (interior, vidros vistos de fora, fachada, passarela, escadas, estacionamento), às 13 h com sol, e grava uma foto de
  cada em `shots/<ponto>.jpg` no servidor. Imagem capturada pela tela do jogo (textura do CEF), enviada ao servidor por
  evento latente e salva com `SaveResourceFile`.
- Como disparar: no jogo `/fotos_locadora [hora] [ponto]`, ou escrevendo `13` (ou `22 salao`) em
  `server/data/resources/[spc-dev]/spc_devcam/shots/pedido.txt` — o Claude faz isso sozinho com alguém conectado.
  Ao terminar, `shots/pronto.txt` diz quantas fotos saíram. O personagem fica invisível e parado e volta ao lugar.
- Só liga com `set spc_devcam true` (já no `server.cfg` local). **Tirar antes de abrir o servidor ao público.**
- ❌ Captura pelo CEF sai **toda preta** no GTA V Enhanced com DLSS ligado (limitação conhecida do FiveM).
- ✅ Modo `janela` (funciona com DLSS): o Windows tira a foto da janela do jogo. Escrever `13 janela` no `pedido.txt`
  e rodar `python tools/devcam_janela.py <pasta shots>` (as fotos saem na mesma pasta); o cliente avisa em `shots/agora.txt` qual
  ponto está na tela. Teste de 2026-12-06: 28 fotos boas (1600×900) em `tools/locadora_out/jogo/`.
  O modo janela só vale depois de reiniciar o servidor com a versão nova do `spc_devcam`.
- Achados das fotos no jogo: vidro espelhado funciona (de fora é opaco, de dentro dá para ver a rua); mictórios,
  pias, plantas e móveis no lugar. A conferir: telas (TV/totem) mostram só a imagem padrão, não o conteúdo animado;
  espelho do banheiro aparece branco liso; ponto `copa` da câmera fica dentro de um objeto azul.
- Correções (v1.6.1): telas num `spc_locadora.ytd` próprio (para a animação aparecer), espelho escuro, câmera da
  copa saiu de dentro do galão de água. Conferido no jogo (2026-12-06): ✅ copa, ✅ espelho, ✅ TV do balcão, totem e cardápio do café
  animados (precisou também esperar `IsDuiAvailable` antes de criar a textura da DUI).
- `devcam_janela.py`: existem duas janelas do mesmo tamanho ("FiveM for GTAV Enhanced", preta, e "Grand Theft Auto V");
  o script prefere a do GTA. A janela do jogo não pode estar minimizada (pode ficar atrás de outras). No Git Bash, passar
  a pasta como `C:/...` (com `/c/...` e colchetes no caminho o Python não acha a pasta).
- `spc_devcam` aceita `reiniciar spc_xxx` no `pedido.txt`, mas só funciona se o dono liberar no `server.cfg` local:
  `add_ace resource.spc_devcam command.restart allow` (não liberado ainda; sem isso, mudança no prédio = reiniciar o servidor).

## Vida básica (2026-12-06) — ⏳ testar no jogo
Recursos novos em `game/resources/[spc-life]` (já no `server.cfg` local e no ar desde 09:42). Servidor sobe sem erro;
**falta testar no jogo**. Checklist:
- [ ] Alugar carro na locadora → entra e **o motor liga sozinho**; **Z** desliga/liga.
- [ ] **L** fora do carro alugado tranca (pisca + buzina curta); outro jogador não consegue trancar.
- [ ] **G** cinto; batida forte sem cinto joga pelo para-brisa; com cinto não. **F** com cinto primeiro solta o cinto.
- [ ] **B** no carro: limitador; **B** a pé: apontar. **← → ↓** piscas (outro jogador vê).
- [ ] **X** mãos pra cima · **Ctrl** agachar · **U** cair · **Y** cancela emote.
- [ ] **F3** menu de emotes (categorias + busca), `/e acenar`, `/e sentar`, `/emotes`.
- [ ] **F9** documento aparece no canto direito; quem está perto também vê.
- [ ] **F1** menu de interação; **F10** ajuda.
- [ ] `/me pega a carteira` aparece sobre a cabeça (roxo), `/do` (amarelo).
- [ ] Hora andando (1 min = 2 s) e clima mudando; nada de estrela de procurado; sem viatura NPC.
- [ ] Rádio no **Caps Lock** (`setr voice_defaultRadio CAPITAL`), alcance da voz no **F11**.
- [ ] Personagem sem visual (ex.: Romario) abre o **editor de aparência** ao entrar; salvar; sair e voltar mantém o visual.
- [ ] HUD: barra de **estamina** (correr gasta), **oxigênio** debaixo d'água, **CINTO** e **MOTOR** no carro.

## Hospital v1 (`spc_ems`) (2026-12-06) — ⏳ testar no jogo
Servidor sobe com `spc_ems` sem erro; 114 testes Lua passando. Obs.: o Docker Desktop estava fechado (banco fora do ar);
abri de novo e liguei `infra-mariadb-1` e `infra-redis-1`. **Se o PC reiniciar, abra o Docker Desktop antes do servidor.**

Para testar (spec `hospital-sistema.md` §6):
- [ ] Levar tiro/soco/queda → `/ferimentos` mostra a parte do corpo; perna = manca e não corre; braço = mira treme.
- [ ] Ferimento de tiro/corte sangra (perde vida aos poucos); **atadura** para o sangramento; **tala** tira mancar/tremer;
      **analgésico** tira os efeitos por 10 min; **kit** cura tudo.
- [ ] Morrer → fica caído (não morre de verdade), texto na tela com o tempo. **G** chama o SAMU.
- [ ] Sem médico online: após 3 min, segurar **E** → acorda no hospital mais perto, perde dinheiro sujo/grampo e
      espécie acima de R$ 1.000, paga R$ 4.000.
- [ ] Médico (grupo `ems`) com kit: alvo caído → ox_target **Reanimar** (cobra R$ 3.000, médico ganha R$ 1.200).
- [ ] Recepção do Pillbox: NPC **Dr. Plantão** cura por R$ 800 (só sem médico online).
- [ ] Sair do jogo caído e voltar → continua caído. `/reviver` do staff levanta.

## Celular v1 (`spc_phone`) (2026-12-06) — ⏳ testar no jogo
Migração `0007_phone` aplicada; servidor sobe com `spc_phone` sem erro; 121 testes Lua passando.
Precisa do item `phone` (kit inicial). Para testar com 2 pessoas (spec `celular.md`):
- [ ] **K** abre/fecha (Esc fecha). Sem o item `phone`: "Você não tem um celular".
- [ ] Contatos: criar, editar, apagar. "Meu número" mostra o seu.
- [ ] Ligar para o outro: toca, aviso "aperte K para atender"; atender junta a voz; desligar solta. 30 s sem atender = "Não atendeu".
- [ ] Zap: mandar mensagem (chega na hora); mandar para quem saiu do jogo e ver depois. Contador de não lidas.
- [ ] Banco: saldo, extrato, PIX para o número do outro.
- [ ] Emergência 192 sem médico: "Ninguém disponível… Dr. Plantão". Com alguém no grupo: aviso + ponto no mapa.
- [ ] Desapega: anunciar cobra R$ 50; apagar o próprio anúncio. GPS marca o destino.
- [ ] F1 → Celular e F10 mostra a tecla K.

## Painel da staff v1.1 (`spc_admin`) (2026-12-06) — ⏳ testar no jogo
Servidor sobe sem erro; 125 testes Lua passando. Permissões novas: `players.freeze` (mod), `server.announce` (admin),
`items.give` (head). Para testar (spec `spc_admin.md` §2, §4, §5):
- [ ] **F5** abre o painel (sem staff: nada acontece). Modo staff liga/desliga; aparece **STAFF** em vermelho sobre a cabeça.
- [ ] Na lista, escolher um jogador: ir até/trazer (precisa modo staff), espectar, reviver, curar, congelar, ver inventário.
- [ ] Dar item (`bandage`), tentar `money` (deve recusar), dar dinheiro (cai no banco; aparece no extrato).
- [ ] Advertir/kick/ban pedem motivo; ban pede confirmação.
- [ ] **F7** (ou `/report texto`): staff recebe aviso; em F5 → Reports: Atender (leva até o jogador) e Fechar.
- [ ] Anúncio para a cidade aparece para todos.

## Veículos v1 (`spc_vehicles` 0.2) (2026-12-06) — ⏳ testar no jogo
Migração `0008_vehicles_owned` aplicada; servidor sobe sem erro; 131 testes Lua passando.
**As vagas das garagens/pátio foram escolhidas de memória: confira se o carro nasce no lugar certo** (se nascer
dentro de parede, me mande `/coords` de um lugar bom). Para testar (spec `veiculos.md` §6):
- [ ] Capital Motors (ícone de carro, perto da Praça/Strawberry): falar com o vendedor (Alt) → escolher carro e cor → paga pelo banco.
- [ ] Garagem da Praça (ícone P): **Retirar** (R$ 50) → carro nasce numa vaga, liga com Z, tranca com L.
- [ ] Clicar Retirar duas vezes rápido: só sai 1 carro.
- [ ] Dirigir: barra de combustível desce; ≤ 10 % avisa; 0 % motor morre e não liga.
- [ ] Posto (ícone de bomba): desligar motor, Alt na bomba → Abastecer → escolhe %, paga, enche.
- [ ] **Guardar** na garagem (perto do atendente) e retirar de novo: combustível e dano voltam iguais.
- [ ] Staff: `/guinchar` perto do carro → vai para o pátio; liberar no Pátio do DETRAN (R$ 500).
- [ ] Carro alugado também gasta combustível.

## Empregos v1 (`spc_jobs`) (2026-12-06) — ⏳ testar no jogo
Migração `0009_jobs` aplicada; servidor sobe sem erro; 137 testes Lua passando. Para testar (spec `empregos.md`):
- [ ] Agência de Empregos (ícone de maleta, Prefeitura): Alt na atendente → escolher Entregador → "Pedir veículo de trabalho" (moto aparece na rua ao lado).
- [ ] Seguir o GPS, descer da moto no marcador amarelo, **E** → entrega → dinheiro no banco e próximo destino.
- [ ] Tentar entregar 2 vezes em menos de 40 s: recusa "Rápido demais".
- [ ] Gari: caminhão de lixo; com o caminhão perto, **E** no ponto recolhe.
- [ ] "Sair do emprego" some com o veículo. Nível aparece no menu e sobe a cada 20 tarefas.
- [ ] Conferir se algum destino cai em lugar impossível (me mande a área que aparece no blip).

## Grupos, serviço e salário (`spc_groups`) (2026-12-06) — ⏳ testar no jogo
Migração `0010_groups` aplicada; servidor sobe sem erro; 142 testes Lua passando.
**Atenção:** a conta do Governo está com R$ 0 (só recebe ICMS das lojas). Pela regra do `05-economia.md`, abaixo do
piso (R$ 100.000) o salário de servidor é criado (mint) com alerta no log. Decisão sua depois: dar um orçamento inicial ao Governo?
- [ ] `/setgrupo <seu id> ems 3` (precisa ser head/owner) → aviso "Médico em Hospital / SAMU". Sair e voltar: continua médico.
- [ ] Na recepção do Pillbox: Alt → "Entrar/sair de serviço" (ou `/servico`). Longe do posto: recusa.
- [ ] 15 min em serviço andando: salário no banco. Parado 10 min: "Sem salário… AFK".
- [ ] Médico em serviço: Reanimar aparece; fora de serviço: não aparece. 192 do celular só chama quem está em serviço.
- [ ] `/setgrupo <id> ems -1` demite.

## Polícia v1 (`spc_police`) (2026-12-06) — ⏳ testar no jogo (2 pessoas)
Migração `0011_police` aplicada; servidor sobe sem erro; 151 testes Lua passando (inclui o cálculo de pena).
Antes: `/setgrupo <id> pmc 2` e `/servico` no Batalhão (Mission Row). Para testar (spec `policia-mdt.md` §6):
- [ ] Alt no outro jogador: Algemar (ele não corre/atira/entra no carro), Escoltar (vai grudado), Colocar no veículo, e Alt no carro → Tirar preso.
- [ ] Revistar (algemado) abre o inventário dele. Multar R$ 500 com motivo: cobra do banco (ou fica em aberto).
- [ ] No Batalhão, Prender: escolher artigos e marcar atenuantes → vai para o presídio, contador na tela; tentar fugir volta.
- [ ] Sair e voltar preso: continua a pena. Ao zerar, solto no portão.
- [ ] `/mdt`: buscar pessoa pelo nome (multas, ficha, veículos) e veículo pela placa.
- [ ] Algemado não abre celular (K) nem emotes.

## DETRAN v1 (`spc_detran`) (2026-12-06) — ⏳ testar no jogo
- Totem com atendente no pátio do DETRAN (blip "DETRAN"). **Conferir se o atendente está no chão certo** (coordenada de memória: 412.6, -1625.6).
- Tirar CNH B: cobra R$ 4.200, 20 perguntas (menos de 1 min = reprova). Passou → no totem aparece "Prova prática".
- Prática: o carro aparece na rua perto do totem, você fica sozinho (instância). Siga os 8 pontos amarelos. Acima de 80 km/h = falta leve, acima de 120 = reprova na hora; batida e sem cinto (G) = falta leve; 3 faltas = reprova.
  **Conferir se os 8 pontos da rota caem em ruas** (escolhidos de memória; o cliente puxa para a rua mais próxima).
- Aprovado: item **CNH** no inventário. Sem CNH a concessionária recusa a compra (moto pede A, carro pede B).
- Multas da polícia aparecem em "Multas em aberto" e podem ser pagas no totem.
- Staff: para testar rápido, `/dardinheiro` antes.

## Crime v1 (`spc_crime`) (2026-12-06) — ⏳ testar no jogo
Coordenadas escolhidas de memória — **conferir se caem no lugar certo**: plantação (2224, 5577, Grapeseed), galpão
(1391.9, 3605.5, Sandy Shores), doleiro (153, -3077, Porto) e os 10 mercadinhos.
- Plantação: chegue perto, aperte **E** → folhas (máx. 40/h). Galpão: **E** → 4 folhas viram 1 trouxinha.
- Venda: mire num NPC na rua com trouxinha no inventário → "Oferecer erva". Às vezes recusa; às vezes a polícia recebe denúncia.
- Roubo a loja: precisa de **grampo** (doleiro vende por R$ 350 em espécie) e **2 policiais em serviço**. Mire no caixa →
  "Arrombar caixa" → minigame → 25 s parado. A polícia em serviço recebe "COPOM 10-31" e um blip.
  Para testar sozinho: dá para ver a recusa "Movimento fraco de polícia".
- Doleiro: "Lavar dinheiro" (mín. R$ 1.000, taxa 40%, teto R$ 25.000/dia) cai no banco.
- Usar a trouxinha: tira estresse e dá tontura por 30 s.
- **Mudança no hospital:** a espécie perdida no respawn agora só vai para o log (o ledger recusava o lançamento antigo).

## Imóveis v1 (`spc_housing`) (2026-12-06) — ⏳ testar no jogo
- 8 imóveis de exemplo com porta escolhida de memória — **conferir**: Integrity Way (-47.3, -585.9), Del Perro Heights
  (-1447.1, -537.8) e "Motel Rosa" (313.3, -225.8). Se alguma porta estiver errada: vá até a porta certa e use
  `/imovel criar medium Nome do apto` (ou `low`); depois `/imovel remover <id>` no errado.
- Na porta: **E** → lista de unidades → Comprar / Alugar 7 dias / Entrar / Campainha. Dentro: **/casa** (ou F1 → Imóvel) → Baú, Chaves, Sair.
- **Conferir se o interior aparece** (apartamento simples em 266, -1007, -101; médio em 346.5, -1012.6, -99.2) e se você
  não cai no vazio. Se cair, me avise: troco as coordenadas.
- Teste com 2 pessoas: dar chave, campainha (aparece "Deixar Fulano entrar?"), e dois apartamentos da mesma porta não se veem.
- Sair do jogo dentro do imóvel → ao voltar, aparece na porta.

## Empresas v1 (`spc_business`) (2026-12-06) — ⏳ testar no jogo
- Staff (head): vá ao local e use `/empresa criar bar <id do dono> Bar do Teste` → aparece o ponto (blip verde) "pendente".
- Dono no ponto (**E**): "Pagar licença" (bar = R$ 60.000) → empresa aberta com conta `0003-…`.
- Painel: Bater ponto, Cobrar cliente (ou `/cobrar`), Estoque, Saldo, Depositar/Sacar, Salários por hora, Equipe (contratar quem está a 5 m).
- Teste com 2 pessoas: contratar, cobrar (o cliente vê "Pagar R$ X?", 6% vão de imposto), folha de 30 min (precisa saldo na
  empresa — deposite antes). Sem saldo: aviso para os dois.
- `/empresa fechar <id> <motivo>` fecha (o saldo fica na conta).

## Lazer v1 (`spc_leisure`) (2026-12-06) — ⏳ testar no jogo
Coordenadas de memória — **conferir**: Peixaria do Píer (-1820, -1200), Peixaria do Alamo (1310, 4230), áreas de pesca
(píer de Del Perro -1850,-1240; píer de Paleto -275,6635; Alamo Sea 1330,4225) e academia (Muscle Beach -1202,-1566).
- Peixaria (mire no vendedor): comprar vara e isca, vender peixes (teto R$ 15.000/dia).
- Pescar: na ponta do píer, **use a vara** no inventário (ou `/pescar`) → espera → minigame → peixe.
- Academia: chegue na Muscle Beach, **E** → escolha o treino → 20 s. Condicionamento sobe 1 por treino (10 por dia).

## Bebida, embriaguez, bafômetro e CNH no F9 (2026-12-06) — ⏳ testar no jogo
- Conveniência agora vende **cerveja** e **cachaça**. Beba 2–3: o andar fica torto, a câmera balança; passa sozinho (−4/min).
- Polícia em serviço: mire na pessoa → **Bafômetro** → mostra mg/L e se é infração ou crime.
- F9: o cartão agora mostra a **CNH** (categorias e número) ou "Não habilitado".

## Carregar no ombro e porta-malas (2026-12-06) — ⏳ testar no jogo (2 pessoas)
- Mire na pessoa → **Carregar no ombro** (acordada precisa aceitar; caída/algemada vai direto). `/largar` solta; quem é carregado aperta **X** para se soltar.
- Carregando: mire na traseira de um carro destrancado → **Colocar no porta-malas**. Quem está dentro aperta **E** para sair (não sai algemado nem com o carro trancado). Fora: **Tirar do porta-malas**.
- Conferir se a pessoa fica bem posicionada no ombro e dentro do porta-malas (ajusto os números se ficar estranho).

## Celular: apps Garagem e CNH/multas (2026-12-06) — ⏳ testar no jogo
- **Garagem**: lista seus veículos e onde estão; tocar marca no GPS. **CNH e multas**: mostra sua habilitação e multas em aberto.

## Onde aparecer ao entrar (`spc_spawn`) (2026-12-06) — ⏳ testar no jogo
- Ao entrar com um personagem antigo, aparece o menu: Onde parei / Casa (se tiver) / Rodoviária / Aeroporto.
  **Conferir a Rodoviária** (436, -646, coordenada de memória).

## Trabalho no presídio (2026-12-06) — ⏳ testar no jogo
- Preso: aparece um marcador amarelo no pátio; **E** varre 15 s e tira 1 min da pena (até metade). Conferir se os 5 pontos caem dentro do pátio.

## Cassino v1 (`spc_casino`) (2026-12-06) — ⏳ testar no jogo
- Na porta do cassino em Vinewood (925, 46 — **conferir**): **Caixa** (comprar/trocar fichas pelo banco) e **Mesas de jogo**
  (roleta, caça-níquel, vinte-e-um). Fichas são item; trocar de volta cai no banco.

## Bombeiros v1 (`spc_fire`) (2026-12-06) — ⏳ testar no jogo
- Entre em serviço como bombeiro (grupo `fire`). No quartel (199.8, -1643.8 — **conferir**) aperte **E** no armário → ganha **extintor**.
- Para não esperar 25–45 min: staff digita **/incendio** → aparecem focos de fogo ao seu lado.
- Apague cada foco com o extintor e fique perto (≤ 13 m) uns 3 s. Ao apagar todos: bônus no banco (R$ 1.500 + R$ 300 por foco).
- Conferir: o fogo aparece igual para outra pessoa perto? Os focos não reacendem depois de apagados? Os 8 lugares da lista caem em rua (coordenadas de memória).

## Corridas legais v1 (`spc_race`) (2026-12-06) — ⏳ testar no jogo
- **Clube de Corrida** no estacionamento do aeroporto (-1037, -2737 — **conferir**; blip de bandeira). Mire no NPC → escolha a pista.
- **Treino** (R$ 100): você vai para uma dimensão sem trânsito, num kart (ou Sultan se o kart não existir), 5 s de contagem, siga os pontos amarelos.
- **Sala valendo** (precisa 2 pessoas): ambos entram na sala; em 60 s larga e cobra R$ 500 de cada. 1º leva 70% (com 2 pilotos).
- A pista padrão "Aeroporto" usa coordenadas de memória — se ficar ruim, crie uma nova:
  `/pista nova Centro 2` (na largada, olhando para frente) → ande e use `/pista ponto` em cada curva → `/pista salvar`. `/pista remover aeroporto` tira a padrão.
- `/abandonar` sai da corrida. Conferir: o carro trava na contagem e solta depois? O tempo e o recorde aparecem?

## Caça (`spc_leisure` v1.1) (2026-12-06) — ⏳ testar no jogo
- **Loja de Caça** perto de Paleto (-679, 5834 — **conferir**; blip de pata). Compre a licença (R$ 2.000), o mosquete, munição e a faca.
- Vá a pé para a área marcada no mapa (círculo verde). Aparecem até 4 animais por perto. Abata com o mosquete.
- Mire no animal morto → **Esfolar** (6 s, precisa da faca) → carne + couro. Venda tudo na loja (até R$ 15.000/dia).
- Conferir: os animais aparecem e andam? Esfolar funciona (o servidor confere quem matou)? O puma ataca?

## Eventos da staff (`spc_events`) (2026-12-06) — ⏳ testar no jogo
- Staff (admin+): vá ao local e digite `/evento criar Festa na praia` → todos recebem aviso e um blip.
- Jogador: `/participar`. Staff: `/evento lista` (mostra id e nome), `/evento trazer` (leva os inscritos), `/evento premiar <id> 1500` (R$ 1.500 no banco).
- Limites: R$ 10.000 por jogador e R$ 50.000 por evento. `/evento encerrar` fecha e mostra o resumo.

## Justiça v1 (`spc_justice`) (2026-12-06) — ⏳ testar no jogo (2 pessoas)
- Staff: `/grupo` para colocar alguém em `court` grau 3 (Juiz). Ele vai à Prefeitura (-545, -204 — **conferir**) e dá `/servico`.
- Prenda alguém pela polícia. Juiz: `/fianca <id> 2000` → o preso vê a janela, aceita e paga do banco → sai do presídio.
- `/soltar <id> erro na abordagem` solta na hora. `/oab <id>` (perto) entrega a carteira da OAB.

## Mecânica v1 (`spc_mechanic`) (2026-12-06) — ⏳ testar no jogo
- Bata o carro até o motor fumaçar. A pé, perto dele, use o **Kit de reparo** do inventário (compre na conveniência) → 15 s → anda de novo.
- Oficina: staff cria uma empresa tipo `oficina` (`/empresa criar oficina <id> Oficina do Zé`) no lugar da oficina; o dono paga a licença.
  Funcionário em serviço compra **peças** na Autopeças (Burton, -347, -133 — **conferir**), mira no carro → **Reparo completo** ou **Lavar**.
- Cobrança do cliente: pelo menu da empresa (já existia).

## Editor de visual travado (2026-12-06) — achado no teste
- Personagem novo: o editor (illenium-appearance) abriu a câmera, mas a tela não apareceu. O F8 mostrou `nui-core: Attempted
  to use non-OSR paint rendering.` em loop — problema de desenho do NUI no FiveM Enhanced, não de script.
- **Corrigido:** personagem novo agora usa um **criador próprio desenhado pelo jogo (sem NUI)** — funciona em qualquer PC.
  Painel à esquerda: ↑↓ escolhe, ←→ muda, A/D gira, Q/E rosto/corpo, ENTER 2x em "Pronto" salva.
- Testar: criar um personagem novo e montar o visual; sair e voltar mantém o visual.

## Locadora: manobrista e parede invisível (2026-12-06) — achado no teste
- O "maninho de jaqueta vermelha" parado na calçada da locadora era o **manobrista da Garagem do Aeroporto**. Mudou
  para perto das vagas da garagem (-977.5, -2711.2 — **conferir**), olhando para elas.
- **Parede invisível** ao lado da locadora (indo para a janela): ainda sem causa. Ferramenta nova: `/pos` (F8 ou chat)
  mostra a posição e grava no log do servidor — encostar na parede e usar `/pos` para o Claude achar o que bloqueia.

## Teste automático, rodada 1 da etapa 2 (2026-12-23) — Claude testou sozinho no jogo
Feito com o `spc_autotest` no servidor de teste (`data-teste`, banco `spcapital_teste`). O dono não precisou fazer nada.
- ✅ Entrar sem o Discord aberto: aparece "Abra o Discord (aplicativo) antes do FiveM" (antes era um erro sem sentido).
- ✅ Personagem novo, kit inicial, água/lanche, RG (F9 e `/documentos`) com CPF = ID, menus F1/F3, inventário em português, celular.
- ✅ **Achado e corrigido:** o organizador das corridas (NPC de macacão) ficava **em cima** de quem chega pelo aeroporto.
  Agora fica ao lado da escada rolante (-1029.9, -2741.6), a 8,6 m da chegada. Tem teste.
- ✅ Hospital: aviso falso de "caído" com vida cheia é recusado; morrer de verdade derruba; **algemado não acorda no hospital**
  (fica esperando o SAMU); sem algemas, o respawn leva ao Pillbox.
- ✅ Banco: PIX/saldo "pelo celular" sem o aparelho é recusado.
- O script de ligar o teste agora abre o Docker (banco de dados) e o Discord sozinho.

## Correções da revisão da nuvem (2026-12-23)
A outra sessão do Claude leu o código e achou 23 defeitos (`ROTEIROS-ETAPA-2.md`). 21 corrigidos; 2 são decisões do dono.
- Dinheiro: concessionária, multa, corrida, lojas (mecânica, pesca, caça, cassino) devolvem o valor se a entrega falhar.
  Fichas do cassino e dinheiro de roubo com a mochila cheia **caem no chão**, não somem.
- Pátio (`/guinchar`) grava certo. Bombeiro só apaga foco com o extintor na mão.
- Instâncias (imóvel, DETRAN, corrida, Zancudo) com faixas separadas: não se misturam mais com muitos jogadores.
- Celular, documento e locadora não perdem mensagens logo depois de ligar.
- Textos do GTA sem `·` e `—` (viravam quadrado): presídio, GPS dos empregos, placar da corrida.

## Rodada 2 da etapa 2: celular, banco e telas (2026-12-23) — Claude testou sozinho
- ✅ Celular abre (K); os 10 apps abrem. Contato salvo, mensagem no Zap gravada, GPS marca o destino, 190 sem policial
  responde "Ninguém disponível agora", ligação para quem está offline diz "Fora de área ou desligado".
- ✅ PIX pelo celular: R$ 25 e R$ 10 saíram do Romario e chegaram na Marina.
- ✅ Agência: saque e depósito; caixa eletrônico: saque; depósito longe da agência é recusado.
- **Corrigido:** extrato mostrava códigos ("2026-12-23T17:31:16Z ems.respawn"); agora "23/12 14:31 · Atendimento no hospital".
- **Corrigido:** depois do PIX a tela dizia "Banco indisponível" (a trava de tempo do banco valia até para só ver o saldo).
- **Corrigido:** o celular tinha tamanho fixo; agora acompanha a tela (menor em 720p, maior em 4K). Locadora não passa da tela.
  Medido: celular inteiro em 1280x720, 1366x768, 1920x1080 e 3840x2160; locadora e escolha de personagem cabem
  em 720p e ficam maiores em 2K/4K (zoom 1,5x e 2x).
- Fica para a rodada 5 (precisa de 2 pessoas): atender ligação, conversa nos dois lados, anúncio do Desapega visto por outro.

## Rodada 3 da etapa 2: carros (2026-12-23) — Claude testou sozinho
- ✅ Locadora: alugar pelo painel, já alugando, motor (Z), trancar (L), devolver, sem saldo, 2 h; avisos de 10 e 2 min;
  fim do tempo recolhe o carro; sair do jogo encerra (`dropped`); carro explodido encerra (`destroyed`).
- ✅ Concessionária: sem CNH recusa; compra com placa e RENAVAM; dois cliques ao mesmo tempo = uma compra só.
- ✅ Garagem: retirar (R$ 50) com cor, placa, chave e combustível; lotada recusa sem cobrar; guardar grava
  combustível, motor e lataria; servidor reiniciado devolve os carros da rua sem duplicar; app Garagem mostra onde estão.
- ✅ Combustível: o jogador não consegue aumentar sozinho; posto recusa motor ligado e tanque cheio; cobra R$ 3,25 por %.
- ✅ Guincho da staff (recusa com gente dentro) e pátio (R$ 500).
- ✅ Mecânica: peça (R$ 400), kit (só abaixo de 600, recusa se afastar ou terminar antes), reparo completo e lavagem
  só para funcionário em serviço na oficina.
- ✅ Cinto: sem cinto é ejetado numa parada a 126 km/h; com cinto fica. Limitador e piscas (esq., dir., alerta) funcionam.
- **Corrigido:** carro alugado explodido não encerrava o aluguel (vida 0; o motor fica perto de -2500, não -4000).
- **Corrigido:** concessionária oca por dentro (o interior do GTA não era carregado) — quem entrava caía no vazio.
- **Corrigido:** conserto grátis — tirar o carro e guardar sem dirigir apagava o dano (o servidor só vê o dano depois
  que um cliente o aplica). Agora o dono do carro aplica ao aparecer e o servidor mantém o dano salvo até lá.
- **Corrigido:** `/empresa criar|fechar`, `/evento premiar`, `/imovel remover` e `/fianca` recusavam números
  (o ox_lib não aceita número em parâmetro do tipo texto). Teste novo impede que volte.
- **Corrigido:** as 2 vagas da Garagem do Aeroporto eram as vagas 5 e 6 da locadora; agora a garagem usa a fileira de
  cima (6 vagas medidas por foto aérea). Teste novo garante vagas a ≥ 3 m umas das outras.
- **Corrigido:** câmera começava de frente para o carro alugado; placa com espaço sobrando na mensagem do guincho.
- Teste automático: teleporte agora em etapas de 300 m (pular a cidade de uma vez pesava na placa de vídeo); nunca
  teleportar em cima de NPC (o manobrista da garagem derrubou o personagem).
- **Pendente antes de abrir ao público:** com `sv_stateBagStrictMode true`, o que o jogador grava sozinho para de
  funcionar: piscas (`pisca`), cinto (`cinto`), mãos para cima (`handsUp`) e telas da locadora (`spc_telas`).
  Precisa passar pelo servidor antes de religar a proteção.
- Fica para a rodada 5 (2 pessoas): ver os piscas de outro jogador.

## Rodada 4 da etapa 2: trabalho, empresas, imóveis e lojas (2026-12-23) — Claude testou sozinho
- ✅ Agência: entregador (moto de trabalho com chave; segundo veículo recusado; entrega montado recusada; "Rápido
  demais"); gari (caminhão longe recusa); XP e nível 2 com 200 XP; parar e sair do jogo recolhem o veículo.
- ✅ Empresa: criada e com licença paga (rodada 3); depositar R$ 1.000 e sacar R$ 500; salário fora da faixa recusado;
  `/empresa fechar` fecha, devolve o saldo ao dono e tira os funcionários de serviço.
- ✅ Imóveis: alugar (7 dias), comprar, terceiro imóvel recusado ("Máximo de 2"); entrar (instância própria), baú,
  campainha sem ninguém ("Ninguém atendeu"), renovar; vender com baú cheio recusa e vazio paga 60%; sair do jogo dentro
  volta na porta; aluguel vencido há mais de 3 dias volta a ficar livre, sem chaves e com o baú vazio.
- ✅ Lojas: cartão (ICMS para o Governo), dinheiro vivo (arredonda para cima), dinheiro insuficiente, mochila cheia (nada
  cobrado), item que a loja não vende, estoque esgotado, duas compras em menos de 1,5 s; `/imposto` e `/economia`.
- **Corrigido:** os empregos nunca pagavam — o motivo `job.delivery.task` tinha dois pontos e o ledger só aceita um
  (`invalid_reason`). Agora é `job.<emprego>`, com teste que valida o motivo de cada emprego no ledger.
- **Corrigido:** o baú da casa continuava aberto do lado de fora depois de sair.
- **Corrigido:** quem estava dentro de um imóvel tinha o interior gravado como posição. Se o servidor caísse antes do
  próximo salvamento (5 min), a pessoa nascia presa no interior, sem "Sair". Agora, enquanto está dentro, a posição
  gravada é a porta (`SetSavePosition` no `spc_core`). Testado derrubando o servidor com o personagem dentro de casa.
- Fica para a rodada 5 (2 pessoas): contratar/demitir/promover, salário pago a outro, tocar a campainha com gente dentro,
  dar e tirar chave, arrombamento pela polícia.
