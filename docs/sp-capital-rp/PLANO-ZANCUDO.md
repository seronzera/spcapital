# Plano — Fort Zancudo v2 e Pistolas Xeno (Claude da nuvem)

**Branch:** `nuvem/zancudo-completo` → PR para `main` · **Dono das pastas:** `spc_zancudo`, `spc_xeno`, `tools/xeno-pistol`,
`tools/cwconvert`, `tools/torture-audio`, migração `0016`, testes do Zancudo/Xeno.
**Regras:** nada meia-boca; cada etapa só fecha com testes passando e a spec atualizada; o que depende do jogo entra na
lista de validação (etapa 11) e só é considerado pronto depois de conferido no jogo.
**Fonte das decisões:** `specs/decisoes-dono-zancudo.md` + `specs/fort-zancudo-projeto-et.md` §0.

## Etapas (em ordem)

| # | Etapa | Entrega | Depende de | Pronto quando |
|---|-------|---------|------------|---------------|
| 0 | Base | Branch atualizada com `main`; spec v2 final (todas as decisões C/D); migração **0016** (`zancudo_visits`, `xeno_weapons` com número de série/tipo/estado/dono, `zancudo_leaders`, `zancudo_state`) | — | Migrações 0001–0016 aplicam duas vezes; spec revisada |
| 1 | Simulador de testes | `fivem_fake.lua`: CreateThread/Wait em corrotina, exports separados por recurso, `vector3` com `#` e operadores, AddItem que falha por item, `GetResourceState` configurável, relógio controlável | 0 | Suítes antigas continuam verdes + teste do próprio fake |
| 2 | Robustez (7 pontos) | Bucket 40000+src; bloqueios por `spc_core:GetState` (downed, handcuffed, jailed, carriedBy, inTrunk), `GetPlayerRoutingBucket ~= 0`, `spc_events:IsJoined`; anti-abuso (alien só no subsolo, spotted validado, morte de NPC validada); limpeza de perseguição ao morrer/cair; módulo de UI com natives (texto, segurar E 2 s, legendas) sem NUI no essencial | 1; exports do PC (§Dependências) | Testes de integração de cada bloqueio e abuso |
| 3 | Superfície: visita e invasão | NPC do portão cobra R$ 1.000 (SINK_FEE `zancudo.visit`), 1 h ou até sair, persiste ao cair; polícia/SAMU/bombeiro em serviço livres; soldados detectam invasor na área restrita; perseguição só do exército | 2 | Integração: pagar, expirar, sair da área, cair e voltar, isenção, detecção |
| 4 | Condução e prisão | Captura pelo exército → algema → viatura ou helicóptero (alternando) → delegacia → entrega a policial jogador em serviço; sem nenhum: prisão automática (**15 meses**); invasão = art. 606; visitante que agride soldado = desacato + agressão; nunca fica no limbo | 3; `spc_police:Arrest`, art. 606 | Integração dos 3 caminhos (com policial, sem policial, falha do Arrest) |
| 5 | Sobrevoo | Alerta sonoro + legenda "Você está sobrevoando uma área restrita. Saia imediatamente."; 20 s; caças com mísseis; queda = caído (spc_ems); isentos em serviço | 2 | Integração do contador/isenção; validação no jogo |
| 6 | Superfície viva | Marcha, treino físico, estande, hangar, caças em treino; funeral de soldado revisado; **objetos visíveis** da escotilha, panfletos, lousa, página, rádio, pegadas; **bilhar com taco e bolas que se movem** (física) | 1 | Unitários das regras; lista de validação |
| 7 | Subsolo v2 | Layout: treino, bilhar, fábrica, **laboratório de munição**, **sala do trono** (3 líderes com coroa/roupa de rei, alienígenas em reverência); NPCs importantes **de rede** com estado no servidor (guardas, líderes); sacar arma na sala do trono → todos atacam, líderes ficam no trono; **minimapa só de NPCs do subsolo para quem está dentro**; renascer só quando não houver perseguição ativa; **várias naves com alienígenas** na perseguição de superfície | 2 | Integração do estado (vivo/morto/renascer) e do gatilho da sala do trono |
| 8 | Armas | **Xeno comum** (joga longe, 1/5 da vida, 30 tiros, máx. **10** na cidade) e **Xeno do Líder** (modelo próprio, 2,5 tiros na mão do líder, 1 tiro na mão de jogador, munição infinita, **3 por season, sem reposição**); dano calculado no servidor; resistência (comum 2 cabeça/~8 corpo; líder 5/~20); arma cai uma vez por morte; registro global com número de série; laboratório de munição (pegar visto = alarme); exports `GetLeaderWeaponCount`, `MarkSeized`, `MarkRecovered` | 7 | Integração: limites, drop único, apreensão, munição |
| 9 | Líderes | Morte de líder → funeral de líder (conforme quantos morreram) → nomeação de novo(s) líder(es) com cerimônia; novo líder só tem arma se houver vaga (nunca após as 3 da season) | 7, 8 | Integração das cerimônias e das vagas |
| 10 | Interrogatório v2 | Individual; por noite: **cena visível** com interrogador humano (captura do exército) ou alienígena (captura alienígena), perguntas genéricas em legenda, jogador calado → **tortura em tela preta, só áudio**, legenda única "(tortura)"; resgate segurando E (natives) o tempo todo; morte: encerrar → bucket 0 → coordenada → limpar tela/áudio/controles → `spc_ems:Down`; persiste ao desconectar; plano B de áudio sem NUI | 2; `spc_ems:Down` | Integração das noites, resgate, morte e retomada |
| 11 | Modelos 3D e Gen9 | `cwconvert --gen9`; Xeno comum e **Xeno do Líder** com esqueleto (`gun_root`, `gun_muzzle`, empunhadura), tamanho real, comparado com o `spc_locadora.ydr` Gen9 | — (pode correr em paralelo) | Binários relidos pelo CodeWalker em Gen9 + teste no jogo |
| 12 | Desempenho | Orçamento por recurso (cliente ≤ 0,15 ms perto da base, 0 longe; servidor ≤ 0,5 ms), limites de entidades de rede, perfil no jogo | 6–10 | Relatório de `resmon`/profiler do teste no jogo |
| 13 | Validação no jogo | Lista numerada por local (portão, área restrita, hangar, torre, escotilha, cada pista, subsolo por sala, delegacia, sala de interrogatório) para o dono andar com `/pos` e o PC repassar | 3–12 | Todos os itens OK ou corrigidos |
| 14 | Entrega | Spec final, texto para o ESTADO-ATUAL (o PC aplica), PR para `main` | 13 | PR aprovado pelo dono |

## Dependências do Claude do PC (em ordem de uso)
1. `exports.spc_events:IsJoined(src)` — etapa 2.
2. Chaves do `spc_core:GetState` para "em serviço" de polícia/SAMU/bombeiro (`duty` = nome do grupo) — etapa 3.
3. `exports.spc_police:Arrest(src, { articles, reason, months? })` + artigo **606** (10 meses, R$ 10.000) + forma de
   pedir **15 meses** quando não há policial; posição da delegacia e um export para **entregar o preso a um policial
   jogador** (ou avisar os em serviço) — etapa 4.
4. `exports.spc_ems:Down(src, motivo)` → true/false — etapas 5 e 10.
5. `spc_locadora.ydr` Gen9 e Gen8 para comparar — etapa 11.
6. Sessões de teste no jogo (dono anda, PC liga o servidor e repassa logs) — etapa 13.

## Lista de cobertura (pedido do dono)
Visita R$ 1.000/1 h (3) · livres em serviço (3, 5) · invasão 606 (4) · sobrevoo (5) · agressor conduzido (4) ·
escotilha/panfletos/pistas visíveis (6) · bilhar que se move (6) · marcha, treino, funeral de soldado (6) · sala do
trono e reverência (7) · funeral e nomeação de líderes (9) · dano e vida das armas (8) · arma que cai no chão (8) ·
10 comuns e 3 de líder (8) · laboratório de munição (7, 8) · minimapa só do subsolo (7) · renascer ao fim da
perseguição (7) · interrogatório em cena, individual, humano ou alienígena (10) · tortura, resgate e morte (10) ·
persistência ao desconectar (10) · Gen9 e arma na mão (11) · desempenho (12).

## Fica com o Claude do PC
Worker de partições do ledger (prazo 2027-03), atualização do GUIA-COMPLETO, assalto ao cofre do Banco Central
(investigação/mídia), backup de loot (última coisa do projeto).

## Roteiros de teste no jogo (para o `spc_autotest` do Claude do PC)

**Situação em 22/12:** o servidor dos passos 2–5 e 7–10 está pronto e passa nos testes puros (270) e de integração (108).
Os clientes ainda não foram reescritos. Por isso, os roteiros abaixo usam só o servidor: teleporte, callbacks `lib.callback`
e consultas ao banco. Os passos com tela (UI, cenas, NPCs atacando, minimapa, áudio) ganham roteiro quando o cliente de cada um ficar pronto.

Convenções:
- `P` = jogador de teste com personagem carregado e saldo conhecido.
- `cb(nome, ...)` = `lib.callback.await('spc_zancudo:' .. nome, false, ...)` no cliente.
- "state" é `exports.spc_core:GetState(src, k)`; "bag" é `Player(src).state[k]`.
- Coordenadas em `spc_zancudo/shared/config.lua`.

| # | Passo | Preparação | Ações | Resultado esperado |
|---|---|---|---|---|
| R3.1 | Visita sem saldo | P com R$ 0, teleporte para `Visit.Desk` (-1585.6, 2791.4, 16.9) | `cb('buyVisit')` | `{ok=false, error='insufficient_funds'}`; linha em `zancudo_visits` com `status='revoked'` |
| R3.2 | Visita paga | Dar R$ 2.000 pelo ledger; mesma posição | `cb('buyVisit')` e depois `cb('buyVisit')` de novo | 1ª: `ok=true`, saldo −R$ 1.000, 1 lançamento `zancudo.visit`/`SINK_FEE`; 2ª: `error='already'`; `zancudo_visits.status='active'` |
| R3.3 | Visitante livre | Com a visita ativa, teleporte para `Base` (-2160, 3100, 32.8) | Esperar 15 s perto de um guarda de rede (entity state `spcz.role='guard'`) | Nenhum evento `spc_zancudo:client:restricted`; bag `zancudoChased` falsa |
| R3.4 | Visita volta ao relogar | Visita ativa | Desconectar e entrar de novo | `zancudo_visits` continua `active`; dentro da base, sem aviso |
| R3.5 | Sair encerra | Visita ativa | Teleporte para (0, 0, 72) e esperar 2 s | `zancudo_visits.status='left'` |
| R3.6 | Invasor visto | Sem visita, teleporte para `Base`; anotar o id do NPC de rede mais próximo | `cb('seen', '<id>')`, esperar 11 s | Evento `restricted` 'warn'; após 10 s, bag `zancudoChased=true`; 4 soldados e 1 `crusader` com entity state `spcz.role='army'` |
| R3.7 | Isenção | `SetState(P,'duty','ems')`, dentro da base | `cb('seen', '<id>')` | Retorna `ignored=true`; sem perseguição |
| R4.1 | Captura e condução | Continuar de R3.6 | Ficar parado perto de um soldado (≤ 4 m) por 3 s | state `handcuffed=true`; `zancudo_state` com chave `arrest:<charId>`='intrusion'; evento `conduct` com viatura ou helicóptero (alternando a cada captura) |
| R4.2 | Entrega | Continuar | Esperar a chegada (ou 4 min) | `spc_police:Deliver` chamado com artigo 606; a chave `arrest:` é apagada; com policial em serviço → `custody`, sem policial → 15 meses |
| R4.3 | Deliver falhou | Parar o `spc_police` antes da captura | Repetir R3.6 e R4.1 | Sem algema; P na `ReleasePoint` (-1560, 2770, 17.8) |
| R4.4 | Cair na condução | Durante R4.1 | Desconectar antes de chegar, depois voltar | Ao carregar o personagem, o Deliver acontece e a chave `arrest:` some |
| R4.5 | Agressão do visitante | Visita ativa, dentro da base | Atirar num soldado de rede com pistola comum | Visita `revoked`; perseguição `kind='assault'`; na entrega, artigos 401 e 104 |
| R5.1 | Sobrevoo | P pilotando um helicóptero a 300 m sobre a `Base` | Ficar 21 s | Evento `airspace` 'warn' no 1º s; 'engage' aos 20 s com 2 `lazer` com piloto; sair da área → 'clear' e os caças somem |
| R5.2 | Sobrevoo isento | `duty='pmc'` | Repetir R5.1 | Nenhum evento `airspace` |
| R7.1 | Escotilha | Teleporte para `Hatch` (-2023.5, 3385.0, 31.2) | `cb('enterHatch')`; algemado antes: `cb('enterHatch')` | Algemado: `error='blocked'`; livre: P em `Underground.Arrival` (893, -3245, -98.27), bag `zancudoUnder=true`, evento `minimap` com mais de 20 netIds |
| R7.2 | Rádio | No subsolo, perto de `guard_0` | `cb('spotted','guard_0')`, esperar 6 s | `radioMs` retornado; entity state `spcz.radio=P`; ao fim, perseguição `area='under'` |
| R7.3 | Rádio cancelado | Igual a R7.2 | Matar `guard_0` antes do fim do rádio (2 tiros na cabeça) | Sem perseguição; a arma cai: 1 linha `xeno_weapons` `state='on_ground'` com serial `XC-…` |
| R7.4 | Sala do trono | No subsolo, sem perseguição | Teleporte para `ThroneRoom.center`, sacar qualquer arma | Em ≤ 1 s, todos os alienígenas com `spcz.mode='attack'` e os 3 líderes com `spcz.mode='throne'` |
| R7.5 | Laboratório | No subsolo, em `SPCZ.Lab.coords` | `cb('labGrab')` | +30 `ammo-plasma`; estoque 4→3; se um alienígena estiver a ≤ 12 m, começa o rádio |
| R7.6 | Renascer | Depois de matar alienígenas | Terminar a perseguição (`/zancudo parar P`) | Em ≤ 1 s, todos os mortos voltam vivos e o estoque do laboratório volta a 4 |
| R8.1 | Resistência | Alienígena comum parado | 7 tiros no tronco, depois o 8º | Vivo após 7 e morto no 8º; o dano do jogo é cancelado (a vida do ped não muda até a morte) |
| R8.2 | Tiro da Xeno | Dois jogadores, um com `WEAPON_XENOPISTOL` registrada | Atirar no outro | Evento `spc_xeno:client:hit` com `hp` −40 (1/5) e `push` |
| R8.3 | Xeno sem registro | Dar a arma pelo txAdmin (sem metadata `serial`) | Tentar equipar ou mover | Bloqueado pelo gancho; log `unregistered_blocked` (mover) ou `unregistered_use` (equipar) |
| R8.4 | Limite de 10 | `SELECT COUNT(*) FROM xeno_weapons WHERE kind='common' AND state NOT IN ('destroyed','with_npc')` = 10 | Matar mais um alienígena | Nenhum drop; contagem continua 10 |
| R9.1 | Líder | Na sala do trono, perseguição ativa | 5 tiros na cabeça do `leader_1` | Morre; `zancudo_leaders.status='dead'` (slot 1); arma `XL-…` no chão |
| R9.2 | Cerimônias | Continuar | Encerrar a perseguição e ficar no subsolo | Evento `ceremony` 'funeral' → 'appoint' → 'done'; `generation` +1; o novo líder fica sem arma enquanto a XL estiver no chão |
| R9.3 | Arma volta ao trono | Arma XL no chão | Apagar o drop (reinício do ox_inventory) e esperar 60 s | `xeno_weapons.state='with_npc'` e um líder vivo volta a ter `weapon_serial` |
| R10.1 | Captura | Perseguição no subsolo | Ficar parado colado num alienígena por 3 s | Bucket 40000+src; P em `Interrogation.Room`; `zancudo_captures` `active`, `captured_by='alien'`, `phase='scene'` |
| R10.2 | Tortura | Continuar | Esperar 45 s | `phase='torture'`; evento `torture` |
| R10.3 | Retomada | Continuar | Desconectar e voltar | Mesma noite, `phase='scene'`, evento `interrogation` com `fresh=false` |
| R10.4 | Resgate | Saldo ≥ R$ 100.000 | `cb('payRansom')` | Saldo −R$ 100.000 (`zancudo.ransom`/`SINK_FEE`); `status='paid'`; bucket 0; P na `ReleasePoint` |
| R10.5 | Morte | Capturado sem saldo | Avançar as 3 noites (12 min) | `status='died'`; evento `interrogationEnd` 'died'; bucket 0; `spc_ems:Down(P,'zancudo')` chamado |
| R10.6 | Bloqueios | P caído (`downed=true`) com perseguição ativa | Encostar num alienígena | Sem captura; a perseguição termina com o motivo `blocked_downed` |

### Roteiros de tela — passo 8 (cliente da `spc_xeno`, pronto em 22/12)

| # | Preparação | Ações | Resultado esperado (fotos) |
|---|---|---|---|
| T8.1 | `/giveweapon` não vale: pegue a Xeno comum de um alienígena morto (R7.3) | Equipar e mirar | Modelo `w_pi_xeno` na mão, sem flutuar nem atravessar; nome "Pistola Xeno" na roda de armas; pente de 30 |
| T8.2 | Igual, com a XL (R9.1) | Equipar, atirar 40 vezes | Modelo dourado com coroa; raio mais grosso, com núcleo dourado; munição não acaba |
| T8.3 | Dois jogadores a 15 m | Atirar com a comum | Quem leva o tiro fica com a vida −40 (colete absorve primeiro), aura azul e é jogado ~10 m para trás; o outro jogador vê o raio |
| T8.4 | Igual, com a XL | 1 tiro | O atingido cai (estado do spc_ems), sem empurrão |
| T8.5 | NPC comum da cidade | 1 tiro da comum | O NPC perde vida, ganha aura e é jogado longe |
| T8.6 | Alienígenas atirando (perseguição do subsolo) | Ficar na mira | Raio azul saindo da boca da arma do alienígena (osso `gun_muzzle`) |
