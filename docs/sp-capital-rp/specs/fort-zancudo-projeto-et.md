# Spec: `spc_zancudo` — Fort Zancudo e o Projeto ET

**Status:** APROVADO · **Versão:** 1.0 · **Dono:** Lead Dev + Diretoria (lore) · **Fase:** F2 (conteúdo especial) · **Prioridade:** P1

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

## 4. Arma alienígena — Desintegrador Xeno XR-9
- Baseada no modelo de fuzil alienígena do jogo base (`WEAPON_RAYCARBINE`), com nome, descrição e munição próprios.
- Item `WEAPON_RAYCARBINE` com o rótulo "Desintegrador Xeno XR-9" e munição `ammo-plasma` ("Célula de plasma").
- **Arma de NPC**: usada pelos alienígenas e pela segurança da base. Não é vendida nem fabricável por jogadores.
  Só entra na cidade por evento da staff, decisão registrada pela diretoria por causa do balanceamento.
- Um modelo 3D exclusivo é trabalho de artista 3D (Fase 4, assets).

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

- **3 noites** de interrogatório. Cada noite dura `NightMinutes` (padrão 4 min reais), com o relógio do jogador
  forçado para noite. A cada noite, uma "sessão":
  - **gota na testa**: som de gota em intervalo, câmera fixa, tela pulsando;
  - **sala apertada sem dormir**: luz piscando e ruído; o estresse sobe e fome e sede caem mais rápido;
  - perguntas do interrogador em texto.
  - Tudo é representado por efeitos, som e texto, sem conteúdo gráfico.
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
- Nomes de animações (bilhar, continência), prop da nave e som da sirene: validar no FXServer.
- Escolher o objeto visível da escotilha e dos panfletos (hoje só existe a área de interação do `ox_target`).

## 11. Critérios de aceite
1. Perto da base os soldados treinam e os caças voam; longe, nada é criado.
2. Matar um soldado gera um funeral visível para todos por perto.
3. Achar pistas é registrado uma vez por personagem e libera as dicas.
4. Ser avistado dispara rádio, sirene e perseguição; matar o alienígena antes do rádio evita o alarme.
5. Captura leva ao interrogatório; desconectar não escapa; pagar R$ 100.000 libera; 3 noites sem pagar matam (sem morte permanente).
6. Testes unitários das regras e de integração dos fluxos do servidor contra o MariaDB.
