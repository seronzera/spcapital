# Spec: `spc_zancudo` + `spc_xeno` — Fort Zancudo e o Projeto ET (v2)

**Status:** APROVADO · **Versão:** 2.1 (implementação: detalhes técnicos acrescentados, regras inalteradas) · **Dono do código:** Claude da nuvem (branch `nuvem/zancudo-completo`)
**Fonte das decisões:** `decisoes-dono-zancudo.md` (rodadas O, P, A–E, com as palavras do dono). Onde esta spec e aquele
arquivo divergirem, vale o arquivo de decisões. **Plano de execução:** `../PLANO-ZANCUDO.md`.
**Regra do dono:** nada simplificado, nada meia-boca. O que depende do jogo só é "pronto" depois de validado no jogo (§17).

---

## 1. Lore
O Exército mantém em Fort Zancudo um programa secreto: **criar "super alienígenas" que sirvam aos humanos**. Na
superfície, um quartel aberto a visitas pagas. No subsolo, escondido por uma escotilha, alienígenas são treinados por
humanos, fabricam armas e munição com tecnologia própria e são governados por **3 líderes** num trono. Quem descobre o
segredo é caçado, capturado e interrogado até pagar ou morrer.

## 2. Áreas e quem pode estar nelas
| Área | Quem entra livre | Visitante pagante | Sem visita |
|------|------------------|-------------------|------------|
| Superfície da base (área restrita) | Polícia (`pmc`/`pciv`/`prc`), SAMU (`ems`), bombeiro (`fire`) **em serviço** (`spc_core:GetState(src,'duty')`) | Circula livre por **1 h** ou até sair da área | Invasor: perseguido pelo exército se for visto (§5) |
| Espaço aéreo da base | Os mesmos em serviço | Não se aplica | Sobrevoo (§6) |
| Subsolo (pela escotilha) | **Ninguém** | **Também é invasor do subsolo** | Invasor do subsolo: perseguido por alienígenas e exército se for visto (§10) |

## 3. Visita paga (portão principal)
- NPC "Recepção do Exército" no portão (interação por ox_target ou tecla com aviso desenhado por natives).
- Cobra **R$ 1.000** pelo ledger: `Charge(src, 100000, 'SINK_FEE', 'zancudo.visit', {type='zancudo_visit', id})`.
- Vale **1 hora** ou até o jogador **sair da área da base** (o que vier primeiro). Fica salva por personagem no banco
  (`zancudo_visits`), então **sobrevive a cair e voltar**.
- Aviso ao pagar e ao expirar. Visitante que **ataca um soldado** é tratado no §5.3 (perde a visita).

## 4. Superfície viva
- **Treino físico** (flexões, abdominais, corrida parada, musculação) com instrutor; **pelotão marchando**; guardas;
  vigia na torre; **estande de tiro**; mecânicos no hangar; **2 caças em treino de pilotagem**.
- **Funeral de soldado:** soldado morto → cerimônia (caixão com bandeira, capelão, guarda de honra, continência,
  3 salvas). Soldado volta no turno seguinte (10 min).
- **NPCs decorativos são locais** de cada cliente (lista com índice estável); **NPCs que fazem segurança** (guardas e
  patrulhas que detectam/perseguem) **são de rede**, com estado no servidor.
- **Objetos visíveis** em todas as pistas: panfletos (papel colado), lousa, página, rádio, pegadas; e a **escotilha**
  (tampa metálica no chão, discreta).

## 5. Invasão da superfície (sem visita)
### 5.1 Detecção
Soldados de segurança com linha de visão até um jogador **sem visita e sem isenção** dentro da área restrita: aviso
("Área militar. Saia imediatamente."), **10 s** para sair; se ficar ou entrar mais fundo → alarme da superfície e perseguição.
### 5.2 Perseguição do exército (sem alienígenas)
Soldados a pé e em viaturas militares, helicóptero. **Não letal:** captura por vida baixa, imobilização (soldado colado
por 3 s) ou rendição (mãos para cima por 3 s). Fuga: 60 s seguidos a mais de 2,5 km, ou 8 min.
- **Implementação:** o servidor cria pelotão (4 soldados), viatura `crusader` com motorista e helicóptero `valkyrie` com
  piloto, todos de rede, com o papel no state bag `spcz`; o dono de rede de cada um aplica a tarefa (`client/netnpcs.lua`).
  Os soldados correm mirando, **sem atirar**. Vida baixa = vida do GTA ≤ 120 (ainda vivo). Rendição: segurar **X** por 3 s
  com um perseguidor a até 15 m (o servidor confere).
### 5.3 Captura → condução → prisão
1. Encerra a perseguição; o jogador é **algemado** (estado `handcuffed` pelo `spc_core:SetState`).
2. **Condução** por NPCs: viatura **ou** helicóptero (alterna), até a delegacia mais próxima (cena com o jogador no banco
   de trás; tela não fica presa: há tempo limite).
3. Na delegacia: **se houver policial jogador em serviço**, entrega a ele (export do `spc_police`) com os artigos;
   **se não houver**, prisão automática por **15 meses**.
4. Artigos: **invasão** = 606 "Invasão de área militar" (10 meses + R$ 10.000; 15 meses se automática);
   **visitante que agrediu soldado** = desacato (401) + agressão (104) (15 meses se automática).
5. Se o `Arrest` falhar por qualquer motivo, o jogador é **solto fora da base** com algemas retiradas — nunca fica no limbo.
- **Não há tortura** para quem só invadiu a superfície.

## 6. Sobrevoo
- Só conta quem **pilota** helicóptero ou avião **acima de 60 m** (abaixo disso a aeronave está pousada e vale a regra do chão).
- Aeronave sem isenção entrando no espaço aéreo da base: **som de alerta na aeronave** e legenda
  **"Você está sobrevoando uma área restrita. Saia imediatamente."**
- **20 s** para sair; depois **caças perseguem e lançam mísseis**. Queda/destruição → estado normal de caído (`spc_ems:Down`).
- Isentos: polícia, SAMU e bombeiro em serviço.

## 7. Escotilha e subsolo
- Escotilha com objeto visível, sem blip; interação a ≤ 1,5 m; o servidor valida e teleporta ao subsolo (interior do bunker).
- **Salas do subsolo:** treino (instrutor humano e alienígenas), **bilhar** (mesa, taco na mão, **bolas que se movem**),
  **fábrica de armas**, **laboratório de munição**, **sala do trono**, áreas de circulação (alienígenas vagando), escada de volta.
- **Minimapa (C2):** enquanto o jogador estiver no subsolo, ele vê **todos os NPCs do subsolo** (alienígenas e humanos) no
  minimapa; ao sair, para de ver. **Outros jogadores não aparecem.** Quem está fora não vê nada.

## 8. Sala do trono
- **3 alienígenas líderes** sentados em tronos, com **coroa e roupa de rei** (props anexados), e **vários alienígenas em
  reverência** (animação de ajoelhar/curvar).
- Se um jogador **sacar uma arma** na sala: alarme do subsolo + **todos os alienígenas** (inclusive os da reverência) partem
  para cima dele; os **3 líderes continuam sentados** e atacam do trono com a **Xeno do Líder**.

## 9. Armas
| | **Pistola Xeno** (comum) | **Pistola Xeno do Líder** |
|--|--------------------------|---------------------------|
| Quem carrega | Alienígenas comuns armados | Só os 3 líderes |
| Na mão do alienígena | Joga o alvo longe, ~1/5 da vida por tiro (5 tiros matam) | Mata em 2,5 tiros |
| Na mão do jogador | Igual (5 tiros matam, joga longe) | **Mata com 1 tiro**, inclusive com colete |
| Colete | Conta | Conta só na mão do líder alienígena |
| Munição | 30 células de plasma ao cair; mais só no **laboratório de munição** do subsolo | **Infinita** |
| Limite | **Máximo 10 na cidade** | **Só 3 na season inteira, sem reposição** |
| Visual | Modelo próprio (pistola alienígena azul) | Modelo próprio distinto (dourado/real, coroa no emissor) |
- O **dano é calculado no servidor** a partir do evento de dano do jogo (não confia em número do cliente). Morte = caído (`spc_ems`).
- **Arma cai no chão uma única vez** quando o alienígena/líder morre (drop criado pelo servidor), se houver vaga no limite.
- A arma é do jogador: pode vender, passar, perder ao morrer (B1). Abuso = anti-RP → ban (regulamento).
- **Registro global** (`xeno_weapons`) com número de série e estado: `com_npc`, `com_jogador`, `no_chao`, `em_veiculo`,
  `em_bau`, `apreendida`, `destruida`.
- **Apreensão (A5/C1):** polícia apreende → estado `apreendida` → cofre do Banco Central até o wipe (a apreensão e o
  assalto ao cofre são do Claude do PC; este recurso expõe `MarkSeized(serial)` e `MarkRecovered(serial, src)`).
- **Arma de líder perdida (E1):** se **deixou de existir** (item apagado sem destino: personagem apagado, drop sumiu sem
  ninguém pegar, destruída pela staff) → **volta para um líder vivo** (se não houver, espera a nomeação). Se **existe mas
  ficou largada** (no chão sem dono por **30 min**, ou em veículo/baú apreendido ou destruído) → **cofre** (como apreendida).
- **Wipe (E2):** fim da season; tudo volta ao zero; as 3 armas voltam para os líderes.

## 10. Alienígenas: resistência, alarme e perseguição no subsolo
- Resistência: **comum** morre com **2 tiros na cabeça** ou **~8 no corpo**; **líder** com **5 na cabeça** ou **~20 no corpo**.
- **Avistamento:** alienígena com linha de visão por 2 s pega o **rádio** (4 s); matar antes cancela. Rádio → **sirene nas
  duas bases** (superfície e subsolo) → **perseguição 5 estrelas**: alienígenas armados no subsolo; na superfície, exército,
  **caças** (rasantes e disparos não letais perto do alvo) e **várias naves com alienígenas** (cada nave com alienígenas
  visíveis, raio de abdução).
- **Laboratório de munição:** pegar células de plasma é furto; **se for visto, alarme**.
- **Renascimento (B3):** alienígenas comuns mortos só renascem quando **não houver nenhuma perseguição ativa** do subsolo.
- **Implementação:** detecção por linha de visão no cliente (2 s) e conferida no servidor (distância, área, isenção); sem
  aviso do cliente, ficar a ≤ 3 m de um alienígena por 2 s também conta. Caças da perseguição: rasantes a ~45 m e rajadas
  com **dano 0** no chão a 10–18 m do alvo. 3 naves (objetos de rede) com 2 alienígenas visíveis cada; o raio de abdução
  (luz verde) é desenhado por todos os clientes; a captura pela nave é decidida no servidor (5 s debaixo dela).

## 11. Líderes: morte, funeral e nomeação (A4)
- Líderes **não renascem**. Ao fim da perseguição, os alienígenas fazem o **funeral do(s) líder(es) morto(s)** (1, 2 ou 3,
  conforme quantos morreram) e, logo depois, a **cerimônia de nomeação** do(s) novo(s) líder(es).
- Novo líder só recebe arma se alguma das 3 voltou (E1); **nunca existe uma 4ª**.

## 12. Captura do invasor do subsolo
- **Não letal**: vida baixa, imobilização ou **abdução pela nave** (raio por 5 s).
- Captura por alienígena/nave → **sugado para a nave**; pelo exército → algemado e caminhão. Nos dois: **saco na cabeça**.
- Bloqueios: não captura quem está caído, algemado, preso, carregado/no porta-malas, em instância diferente de 0 ou em
  evento (`spc_events:IsJoined`). Em veículo: é tirado do veículo antes.

## 13. Interrogatório e tortura (C3, B4)
- **Individual** (cada um numa instância `SPC.Buckets.zancudo(source)` = `400000 + source`), mesmo que o grupo tenha sido pego junto.
- **3 noites de 4 minutos reais.** Em cada noite:
  1. **Cena visível (cutscene):** o jogador sentado e amarrado; o **interrogador** é **alienígena** se o captor foi alienígena,
     **humano** se foi o exército. Ele faz as perguntas genéricas **em legenda** ("Quem te mandou aqui?", "Como você
     descobriu?", "Para quem você trabalha?", "Quem é o seu líder?", "Qual era o plano?"). **O jogador não responde.**
  2. **Tortura:** tela **100% preta, só áudio**; legenda única **"(tortura)"**: braço e perna quebrando, socos, gota na
     testa, sala sem dormir, portas e correntes; gritos do personagem.
- **Resgate de R$ 100.000** a qualquer momento: aviso discreto por 10 s no início de cada noite; confirmação **segurando
  E por 2 s** com o valor na tela; tudo desenhado com **natives** (sem NUI no essencial). Paga pelo ledger
  (`SINK_FEE`, `zancudo.ransom`) → solto na estrada fora da base.
- **Sem pagar, ao fim da 3ª noite: morre** (não é morte permanente). Ordem: fechar a captura no banco → bucket 0 →
  coordenada fora da base → **limpar tela, áudio e controles** → `spc_ems:Down(src, 'zancudo')`. A limpeza não depende do Down.
- **Desconectar não escapa:** ao voltar, retoma na noite em que parou.
- **Áudio:** sons sintetizados tocados pela NUI; **plano B** sem NUI: gritos (`PlayPain`) e sons do jogo, e a tortura
  continua funcionando sem a NUI. A página avisa **"pronta"** (callback `ready`, repetido a cada 1 s até o Lua responder);
  antes disso nada é enviado à NUI e vale o plano B; sem aviso em 20 s, fica no plano B.

## 14. Segurança
- Servidor é a verdade: estados por `spc_core:GetState/SetState`, nunca lidos de state bag.
- Validações: escotilha/pistas por distância; avistamento só com o jogador registrado no subsolo (ou na área restrita para
  o exército); captor `alien` só no subsolo ou com nave ativa; morte de NPC só de NPC de rede vivo; dano das armas no servidor;
  drop de arma só pelo servidor e dentro dos limites; rate limit em todas as chamadas.
- Instâncias: interrogatório `SPC.Buckets.zancudo(source)` = `400000 + source` (tabela única do `spc_core`, `specs/spc_core.md` §8.1; sem a tabela, o recurso usa a mesma faixa).
- Posição de saída (`spc_core:SetSavePosition`, mesmo padrão do `spc_housing`): quem está num interior grava um ponto de fora,
  para não nascer preso lá dentro se o servidor cair antes do salvamento. Subsolo → `Underground.Exit` (ao lado da escotilha);
  sala de interrogatório → `ReleasePoint` (estrada; a captura ativa é retomada pelo banco no login). Ao sair (escada, resgate,
  morte) grava o destino na hora (`SaveCharacterNow`) e limpa. Quem sai do subsolo por outro caminho (hospital, staff) é
  detectado pelo laço (> `Underground.LeftRadius` = 200 m do interior) e tem a marca e a posição de saída limpas.

## 15. Dados (migrações)
- `0015_zancudo` (já existe): `zancudo_captures`, `zancudo_clues`.
- `0016_zancudo_v2`: `zancudo_visits` (personagem, fim, status), `xeno_weapons` (serial, tipo, estado, dono atual,
  inventário/posição, atualizado em), `zancudo_leaders` (slot 1–3, vivo/morto, serial da arma, nomeado em),
  `zancudo_state` (chave/valor: season, último alarme, etc.); `zancudo_captures.reason` (`subsolo`).

## 16. Interfaces com o Claude do PC
Usa: `spc_core:GetState/SetState/GetEntityState/SetEntityState/Charge`, `spc_events:IsJoined(src)`,
`spc_police:Deliver(src, {articles, reason})` → `'custody'` | `'jailed'` | `false` (falso = solto fora da base),
`spc_police:GetStation()`, `spc_ems:Down(src, 'zancudo')`.
Oferece: `spc_xeno:GetLeaderWeaponCount()`, `GetCommonWeaponCount()`, `MarkSeized(serial)`, `MarkRecovered(serial, src)`,
`OnItemDestroyed(serial)` (comum → destruída e libera vaga; do líder → volta ao trono), `GetWeapon(serial)`, `IsXeno(nome)`;
`spc_zancudo:OnLethalXeno(src)` (usado pela `spc_xeno`). Cliente: `spc_zancudo:KnownEntities()`.

### 16.1 Eventos de dano no FiveM Enhanced (teste do PC, 23/12)
- `gameEventTriggered` **não chega** aos scripts no Enhanced (bala, queda, veículo, NPC morto: nenhum evento), e
  `HasEntityBeenDamagedByWeapon`/`GetPedLastDamageBone` devolvem falso. Por isso **nenhum código do Zancudo/Xeno depende
  dele**: a indicação de perseguição some na morte por um laço próprio (vida ≤ 100, morto ou `downed`).
- Dano da Xeno num jogador é aplicado por script (`SetEntityHealth`). Antes, o cliente dispara o evento local
  `spc_ems:client:damageHint` `{ kind = 'bullet', source = 'xeno' }`, para a reserva do `spc_ems` (vida caindo → ferimento)
  contar como **ferimento de bala** (sangra), e não como pancada. Decisão: tiro de Xeno é ferimento.
- `weaponDamageEvent` (servidor) ainda **a conferir** no jogo; o dano da Xeno (`spc_xeno/server/main.lua`) e a resistência
  dos alienígenas (`spc_zancudo/server/npcs.lua`) dependem dele. Se não chegar, plano B (com spec própria antes do código):
  o **dono da entidade** do NPC do Projeto ET mede a queda de vida a cada 100 ms e reporta `{ netId, perdido, arma do
  atirador mais próximo mirando }`; o servidor valida (NPC vivo de rede, atirador a ≤ alcance da arma, com a arma na mão,
  limite de taxa) e aplica as regras de resistência; tiros de Xeno passam a ser reportados pelo atirador (mira +
  disparo + munição) e validados do mesmo jeito.

## 17. Validação no jogo e desempenho
Lista numerada por local (portão, área restrita, céu, hangar, torre, cada pista, escotilha, cada sala do subsolo, sala do
trono, delegacia, sala de interrogatório) para o dono andar com `/pos`; nada vira "pronto" sem esse teste.
Orçamento: cliente ≤ 0,15 ms perto da base e 0 longe; servidor ≤ 0,5 ms; entidades de rede só para segurança, perseguidores e líderes.
- **Como o orçamento é cumprido:** o cliente só processa entidades com o state bag `spcz` (lista mantida pelo
  `AddStateBagChangeHandler`, sem varrer todos os peds); laços dormem 1–1,5 s quando não há nada; objetos das pistas só
  existem a até 80 m (somem a 120 m); o subsolo só monta objetos para quem está dentro. No servidor, o laço da superfície
  pula jogadores a mais de 5 km da base sem visita, aviso ou sobrevoo pendente; os NPCs de rede só existem enquanto há
  jogador perto (superfície) ou dentro (subsolo).
- **Medição:** `resmon` no jogo, perto da base, no subsolo, durante perseguição e longe (feita pelo Claude do PC).
- **Roteiros de teste no jogo:** `../PLANO-ZANCUDO.md` (R3.1–R10.6 no servidor, T3.1–T10.6 e T8.x de tela).

## 18. Modelos e ferramentas
- `tools/xeno-pistol` → `w_pi_xeno` e `w_pi_xeno_leader` (Gen9, com esqueleto `gun_root`/`gun_muzzle`/empunhadura).
- `tools/zancudo-props` → `spc_z_throne`, `spc_z_crown`, `spc_z_cape`, `spc_z_flyer`, `spc_z_page`, `spc_z_chalkboard`,
  `spc_z_footprints` + `spc_zancudo_props.ytyp` (Gen9; trono e lousa com colisão; textos legíveis nas texturas).
- `tools/cwconvert` (CodeWalker): `ydr`, `ytd`, `ytyp` e `info` (relê o binário; `--gen9` para Enhanced).
- `tools/torture-audio` → sons do interrogatório. Todas as gerações são reproduzíveis.
