# Spec: `spc_zancudo` — Fort Zancudo e o Projeto ET

**Status:** EM REVISÃO · **Versão:** 2.0 (decisões do dono de 2026-12-22) · **Dono:** Lead Dev + Diretoria (lore) · **Fase:** F2 (conteúdo especial) · **Prioridade:** P1


## 0. Decisões do dono (v2.0) — prevalecem sobre o resto deste documento

### 0.1 Entrada na base (superfície)
- **Visita paga:** NPC no portão principal cobra **R$ 1.000** (ledger, `SINK_FEE`, motivo `zancudo.visit`) e libera circular pela base por **1 hora** ou até
  sair da área da base (o que vier primeiro). Depois, precisa pagar de novo.
- **Invasão sem visita:** soldados da superfície que avistarem o invasor (dentro da área restrita) o **perseguem**
  (só exército, **sem alienígenas**). Capturado nessa perseguição → **cadeia de 10 meses (10 min) + multa de R$ 10.000**
  por invasão, aplicadas por `exports.spc_police:Arrest(src, { articles = {606}, reason })` (artigo 606 "Invasão de
  área militar": 10 meses, R$ 10.000, sem atenuantes; não chamar `IssueFine` junto). **Não há tortura** nesse caso.
- **Tortura/interrogatório (§7)** só para quem invadiu o **subsolo** (descobriu o segredo dos alienígenas).

### 0.2 Sala do trono (subsolo)
- Sala com **3 alienígenas LÍDERES** em tronos (coroa e roupa de rei) e vários alienígenas em **reverência**.
- Se o jogador **sacar uma arma** na sala: **todos os alienígenas** partem para cima dele (e o alarme dispara).
  Os 3 líderes **ficam sentados no trono** e atacam de lá com a arma dos líderes.
- Estratégia esperada: atrair os alienígenas para fora e voltar para enfrentar os líderes.

### 0.3 Armas alienígenas
| Arma | Na mão do alienígena | Na mão do jogador |
|------|----------------------|-------------------|
| **Pistola Xeno** (alienígenas comuns) | Joga o alvo longe e tira ~1/5 da vida (5 tiros matam) | Igual (5 tiros matam) |
| **Pistola Xeno do Líder** (só os 3 líderes) | Mata em 2,5 tiros | **Mata com 1 tiro** (a arma mais forte da cidade) |
- O jogador **pode pegar as duas** ao matar o dono: a arma cai no chão.
- **Sem limite de uso.** Usar para matar sem motivo de RP é anti-RP → ban (regulamento). Para reparar abusos, existe o
  sistema de recuperação de loot no painel de admin (spec própria, em debate entre as sessões).

### 0.4 Resistência dos alienígenas
| Alvo | Na cabeça | No corpo |
|------|-----------|----------|
| Alienígena comum | 2 tiros | ~8 tiros |
| Líder | 5 tiros | ~20 tiros |

### 0.5 Mantido
- Aviso discreto do resgate por 10 s a cada noite (desenhado com natives, segurar E por 2 s para confirmar).
- 3 noites de 4 minutos reais. Resgate R$ 100.000.

### 0.6 Fim das simplificações (compromisso v2)
Escotilha e panfletos com objeto visível; bilhar com taco e bolas que se movem; várias naves com alienígenas;
caças com ataques de rasante não letais; soldados com fuzis (captura por vida baixa continua sem matar);
interrogatório sem NUI no essencial (natives) e áudio com plano B; Pistola Xeno com esqueleto, tamanho real e Gen9;
os 7 pontos de robustez combinados com o Claude do PC (bucket 40000, morte via `spc_ems:Down`, bloqueios por
`spc_core:GetState`, anti-abuso, limpeza da perseguição, natives, Gen9).

## 1. Lore
O Exército mantém em Fort Zancudo um programa secreto: **criar "super alienígenas" que sirvam aos humanos**.
Na superfície, a base é um quartel comum, com treino físico, pilotagem de caças e funerais militares.
No subsolo, numa instalação escondida, alienígenas são treinados por instrutores humanos e fabricam
armas com tecnologia própria. Pistas espalhadas pela cidade e pela base levam os jogadores até a escotilha.

## 2. Superfície (NPCs ambientes)
| Atividade | Implementação |
|-----------|---------------|
| Treino físico: flexões, abdominais, corrida parada, musculação; instrutor com prancheta | Cenários `WORLD_HUMAN_PUSH_UPS`, `WORLD_HUMAN_SIT_UPS`, `WORLD_HUMAN_JOG_STANDING`, `WORLD_HUMAN_MUSCLE_FREE_WEIGHTS`, `WORLD_HUMAN_CLIPBOARD` |
| Pelotão marchando em circuito | Sequência de `TaskGoStraightToCoord` em fila, em loop |
| Guardas no portão e torre; vigia com binóculo | `WORLD_HUMAN_GUARD_STAND`, `WORLD_HUMAN_BINOCULARS` |
| Estande de tiro | Soldados mirando alvos (`TaskAimGunAtCoord`) |
| Mecânicos no hangar | `WORLD_HUMAN_WELDING`, `WORLD_HUMAN_VEHICLE_MECHANIC` |
| **Treino de pilotagem**: 2 caças fazendo circuito sobre a base | Lazer com piloto NPC, `TaskPlaneMission` em pontos de circuito |
| **Funeral**: se um soldado morre, a tropa faz cerimônia | Ver §2.1 |

**Desempenho:** NPCs ambientes são **locais de cada cliente** (não sincronizados). Só nascem a ≤ 450 m da base
e somem a > 550 m. Todos os clientes geram os mesmos soldados (lista fixa na config, com índice), então o servidor
consegue anunciar "o soldado #7 morreu" e cada cliente reproduz o mesmo efeito. Orçamento: ≤ 0,15 ms perto da base, 0 longe.

### 2.1 Funeral
- O cliente que matou um soldado informa o índice → o servidor valida (jogador a ≤ 600 m da base, limite de 1 aviso
  a cada 10 s) e anuncia a morte a todos os clientes próximos.
- Cada cliente remove o soldado e inicia a cerimônia: caixão com bandeira, 6 soldados em formação, capelão,
  continência, **3 salvas de tiros para o alto**, cerca de 2 minutos. Depois, o soldado volta no "próximo turno" (10 min).
- Cooldown: no máximo 1 funeral a cada 5 min. Mortes durante um funeral entram na fila.

## 3. Escotilha e subsolo
- **Escotilha** escondida num ponto discreto da base (sem blip e sem marcador), com interação `ox_target` a ≤ 1,5 m.
  O servidor valida a distância e teleporta o jogador para a instalação subterrânea, que usa o interior do *bunker*
  do jogo base (IPL do bunker carregado no cliente). Uma escada interna leva de volta à escotilha.
- **Alienígenas** (modelo `s_m_m_movalien_01`):
  - treinando com instrutor humano: flexões, abdominais, corrida e continência;
  - **jogando bilhar**: mesa e taco, alternando tacadas;
  - **fabricando armas** nas bancadas: soldagem e martelo, com o Desintegrador Xeno na mesa;
  - **vagando** pela instalação (`TaskWanderInArea`);
  - **guardas** armados com o Desintegrador Xeno.
- Os NPCs do subsolo só existem para quem está lá dentro.

## 4. Arma alienígena: Pistola Xeno (v1.1)
![Pistola Xeno](../assets/pistola-xeno-34.png)

- **Modelo 3D próprio, gerado por código** (`sp-capital-rp/tools/xeno-pistol/`). Formato de pistola com estética
  alienígena: corpo orgânico segmentado de grafite azulado, crista dorsal, empunhadura com sulcos, **"olho" de energia azul**,
  veias azuis brilhantes nas laterais, anel emissor e **coroa de 3 garras** na boca, com pontas que brilham.
  - O gerador cria a malha e as texturas; o CodeWalker.Core (`tools/cwconvert`) produz os binários do GTA
    `w_pi_xeno.ydr` e `w_pi_xeno.ytd`.
  - Partes azuis usam o shader `emissivestrong` (brilham no escuro); o corpo usa `spec` (metal com reflexo).
  - `build.sh` refaz tudo e é reprodutível (mesma saída byte a byte).
- **Arma add-on** `WEAPON_XENOPISTOL` (recurso `spc_xeno`): `weapons.meta`, `weaponarchetypes.meta`, `weaponanimations.meta`
  (animações de pistola em 3ª e 1ª pessoa). Nome exibido: "Pistola Xeno". Munição no inventário: `ammo-plasma`.
- **Disparo:** em vez da bala comum, um **raio azul** (núcleo claro + brilho azul, efeitos alienígenas do jogo base
  `scr_rcbarry1`: carga, impacto). Quem leva o tiro **levita** (sobe ~2,6 m, flutua envolto numa **aura azul**) por
  2,5 s e **sofre dano**: 16 do tiro, mais 3 a cada 0,5 s flutuando e a queda. Acertos seguidos renovam a levitação.
  - O raio é retransmitido pelo servidor (validado: origem perto do atirador, alcance de 80 m, até 3 disparos por segundo)
    para quem estiver a até 200 m.
- **Uso:** arma dos alienígenas (guardas, vagantes, perseguidores) e da bancada da fábrica. Não é vendida nem fabricável
  por jogadores; só entra na cidade por evento da staff.
- **Validar no staging:** orientação e posição na mão (o modelo usa +X para o cano e a origem na empunhadura), som
  (`AUDIO_ITEM_STUNGUN`), força da levitação em ragdoll.

## 5. Pistas (caça aos jogadores)
| Pista | Onde | Texto (resumo) |
|-------|------|----------------|
| 6 panfletos | Postes e muros pela cidade | "ALIENÍGENAS NO FORT ZANCUDO" (variações) |
| Lousa | Sala de briefing na base | "PLANEJAMENTO PROS ETs": fases do programa |
| Página rasgada | Hangar | Lista de "recrutas" com códigos estranhos |
| Transmissão de rádio | Torre de controle | "...unidade X... escotilha... setor 4..." |
| Pegadas estranhas | Perto da escotilha | Marcas com 3 dedos |

- Interação via `ox_target`; o servidor valida a distância até a pista e grava a descoberta por personagem.
- Conforme o número de pistas achadas, o jogador recebe **dicas progressivas** sobre a escotilha (3 níveis).
  As pistas não são obrigatórias: a escotilha pode ser achada explorando.

## 6. Alarme e perseguição
1. **Avistamento:** um alienígena com linha de visão até o jogador a ≤ 25 m por 2 s **pega o rádio**.
   A animação dura 4 s. **Se o alienígena morrer antes de terminar, não há alarme.**
2. **Alarme:** o rádio avisa as **duas seguranças**, superfície e subsolo. Toca a **sirene** da base nos dois lugares
   por 90 s, para todos que estiverem perto. Cooldown global do alarme: 5 min.
3. **Perseguição (5 estrelas):** o jogador recebe 5 estrelas visuais (*fake wanted level*, sem acionar a polícia NPC
   do GTA). Perseguidores:
   - **no subsolo:** 4 alienígenas armados;
   - **na superfície:** 2 veículos militares com soldados, **2 caças** e **1 nave alienígena** sobrevoando.
   - Os perseguidores são entidades de rede criadas pelo cliente do perseguido, para que todos vejam.
     O servidor limita a **3 perseguições simultâneas** na cidade.
4. **Fuga:** ficar a mais de 2,5 km da base por 60 s seguidos, ou sobreviver 8 min. O servidor confere a posição.
5. **Captura (não letal):** os perseguidores não matam.
   - Se a vida do jogador cair abaixo do limite durante a perseguição, ele é **capturado** em vez de morrer.
   - Se a nave ficar 5 s sobre o jogador, ele é **abduzido** pelo raio.

## 7. Captura e interrogatório
| Capturado por | Transporte |
|---------------|------------|
| Alienígena / nave | Raio de luz suga o jogador para a nave → tela branca → **saco na cabeça** (tela preta, respiração) |
| Exército | Algemado → saco na cabeça → som de caminhão |

O destino é o mesmo: **sala de interrogatório**, numa instância (*routing bucket*) exclusiva.

- **3 noites** de interrogatório. Cada noite dura `NightMinutes` (padrão 4 min reais), com o relógio forçado para noite.
- **Tela 100% preta o tempo todo. Só áudio.** A única legenda é **"(tortura)"**, durante os atos.
  - **Transporte:** zumbido do raio da nave ou motor do caminhão, com a respiração abafada sob o saco.
  - **Ambiente da noite:** "gota" (zumbido baixo, gotas caindo, coração) ou "sala" (zumbido alto, portas de metal batendo
    e correntes, sem deixar dormir).
  - **Atos a cada 35–55 s:** porta abrindo e correntes; **braço quebrando** (estalo + grito); **perna quebrando**
    (dois estalos pesados + gritos); **socos** (baques + gemidos); depois respiração ofegante.
  - Sons **sintetizados por código** (`tools/torture-audio`, sem gravações de terceiros). Os gritos são as vozes de dor do
    próprio personagem (`PlayPain`).
  - O aviso "[E] pagar R$ 100.000 para ser solto" aparece discreto por 10 s no início de cada noite. A tecla E funciona
    a qualquer momento.
- **Resgate:** a qualquer momento, o jogador pode **pagar R$ 100.000** (saldo bancário, via ledger:
  `SINK_FEE`, motivo `zancudo.ransom`) para ser liberado. É solto na estrada fora da base, sem lembrar do que viu
  (regra de esquecimento).
- **Sem pagamento, depois de 3 noites:** "você não resistiu". O personagem **morre**: integração com o `spc_ems`
  quando ele existir; até lá, acorda no Hospital Central com pouca vida. **Não é morte permanente.**
- **Persistência:** captura ativa e noite atual ficam no banco (`zancudo_captures`). Quem desconecta volta para a sala
  na noite em que parou (a noite recomeça). Não dá para fugir saindo do jogo.

## 8. Regras e segurança
- Todo evento do cliente é validado: distância (pistas, escotilha), estar no subsolo ou perto da base
  (avistamento), perseguição ativa (captura), posição real (fuga). Cada um tem rate limit.
- Pagamento só pelo ledger, conferido no servidor. Nada de dinheiro decidido pelo cliente.
- Logs `zancudo.*`: pista, entrada, alarme, captura, resgate, morte, fuga.
- A staff pode encerrar uma captura (`/zancudo soltar <id>`, permissão `players.revive`).

## 9. Banco de dados (migração 0004)
- `zancudo_captures (id, character_id, captured_by ENUM('alien','army'), night TINYINT, status ENUM('active','paid','died','released','escaped_staff'), created_at, ended_at)`
- `zancudo_clues (character_id, clue_id, found_at)`, PK `(character_id, clue_id)`

## 10. Pendências de validação no staging
- Coordenadas da base, escotilha, pistas, sala de interrogatório e interior do bunker vêm de referências do mapa
  e **precisam ser conferidas no jogo** com `/coords`.
- Nomes de animações (bilhar, continência), prop da nave, som da sirene e IDs de grito (`PlayPain`): validar no FXServer.
- Escolher o objeto visível da escotilha e dos panfletos (hoje só existe a área de interação do `ox_target`).

## 11. Critérios de aceite
1. Perto da base os soldados treinam e os caças voam; longe, nada é criado.
2. Matar um soldado gera um funeral visível para todos por perto.
3. Achar pistas é registrado uma vez por personagem e libera as dicas.
4. Ser avistado dispara rádio, sirene e perseguição; matar o alienígena antes do rádio evita o alarme.
5. Captura leva ao interrogatório; desconectar não escapa; pagar R$ 100.000 libera; 3 noites sem pagar matam (sem morte permanente).
6. Testes unitários das regras e de integração dos fluxos do servidor contra o MariaDB.
