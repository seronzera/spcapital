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
