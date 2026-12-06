# Spec: Locadora de veículos do aeroporto (`spc_rental`)

**Status:** APROVADO (dono, 2026-12-06) · **Versão:** 1.5 (prédio próprio) · **Fase:** F2 · **Prioridade:** P0
**Pedido do dono (2026-12-06):** locadora na frente do aeroporto; o jogador escolhe o carro e por quanto tempo;
carro melhor e mais tempo = mais caro; carros de nível baixo e médio; o dinheiro inicial dá para qualquer das 3 opções.

## 1. Objetivo
Dar ao jogador novo um jeito de se locomover nas primeiras horas, antes de ter carro próprio, e criar o primeiro
dreno de dinheiro do dia a dia (o dinheiro do aluguel some da economia — conta `SINK_RENT`).

## 2. Onde
- **Prédio próprio da Locadora Capital** (recurso `spc_locadora`), no lugar do toldo que ficava na parte de baixo,
  logo à frente de onde o jogador nasce. A fachada aponta para o terminal (ver §9).
- Balcão no salão do térreo, com atendente NPC e blip "Locadora Capital".
- 6 vagas de retirada no estacionamento à direita do prédio, **em cima das vagas pintadas do jogo** (posição e
  direção de cada faixa lidas do mapa; v1.3). Coordenadas em `config.lua` (testadas contra o prédio e entre si
  em `tests/lua/test_locadora_building.lua`).

## 3. Carros (modelos do próprio GTA — marcas fictícias)
| Opção | Modelo | Nível | Como se sente |
|-------|--------|-------|---------------|
| Econômico | `asea` (sedã velho) | baixo | o "piorzinho": lento, freia mal |
| Conforto | `premier` (sedã) | médio | ok para a cidade |
| Executivo | `tailgater` (sedã esportivo) | médio+ | visivelmente mais rápido e firme |

A tela mostra barras de velocidade, aceleração e freio de cada um, para a diferença ficar clara.

## 4. Preço (em centavos no código)
Preço = valor por hora do carro × horas × desconto do pacote.

| Carro | 1 h | 2 h (−10%) | 4 h (−20%) |
|-------|-----|------------|------------|
| Econômico (R$ 150/h) | R$ 150 | R$ 270 | R$ 480 |
| Conforto (R$ 250/h) | R$ 250 | R$ 450 | R$ 800 |
| Executivo (R$ 400/h) | R$ 400 | R$ 720 | R$ 1.280 |

- O personagem começa com R$ 5.000 no banco: dá para qualquer combinação.
- Horas são **reais** e o tempo corre mesmo se o jogador sair do carro.
- Pagamento: **débito na conta** (`exports.spc_core:Charge(src, valor, 'SINK_RENT', 'rental.payment', ref)`).
  Saldo insuficiente → aviso, nada é cobrado.

## 5. Regras
1. **Um aluguel por personagem** por vez.
2. O cliente só manda **qual carro e qual pacote** (índices). Preço, modelo, vaga e placa são decididos no servidor.
3. O servidor confere se o jogador está a até 5 m do balcão (posição do ped no servidor, OneSync).
4. O carro nasce **no servidor** numa vaga livre, com tanque cheio e placa `LOC` + 5 dígitos, e o locatário
   já entra no banco do motorista. Até existir o sistema de chaves (`specs/veiculos.md`), o carro fica destrancado.
   Se o carro não puder ser criado, o valor é devolvido na hora (`rental.refund`).
5. Avisos: faltando 10 min e 2 min.
6. **Fim do tempo:** o carro some assim que estiver vazio. Se tiver gente dentro, aviso para devolver e
   o carro some quando esvaziar (no máximo 5 min depois: aí ele é recolhido mesmo com gente dentro).
7. **Devolver antes:** no balcão, "Devolver" → carro some. Sem reembolso (v1).
8. Carro destruído, jogador desconectou ou trocou de personagem → aluguel termina e o carro some.
9. Não exige CNH na v1. Quando o DETRAN existir: exigir CNH B.
10. Tudo logado (`spc_logs`): alugou, devolveu, expirou, destruído.

## 6. Dados
Tabela `vehicle_rentals` (migração `0005`): `id`, `character_id`, `model`, `plate`, `hours`, `price` (centavos),
`ledger_tx`, `started_at`, `ends_at`, `ended_at`, `end_reason` (`returned`, `expired`, `destroyed`, `dropped`).
Ao iniciar o servidor, aluguéis sem `ended_at` são fechados com `dropped` (o carro não existe mais).

## 7. Tela (NUI)
3 cartões lado a lado (categoria, nome, frase, barras, preço por hora), seletor 1 h / 2 h / 4 h, total em destaque,
saldo da conta e botão "Alugar". Visual da SP Capital (amarelo `#ffcc33`). Fecha com Esc.

## 8. Critérios de aceite
1. Com R$ 5.000, consigo alugar qualquer carro por qualquer pacote; o valor sai do extrato com motivo `rental.payment`.
2. Não consigo alugar dois carros ao mesmo tempo nem alugar longe do balcão.
3. O Executivo é claramente melhor que o Econômico ao dirigir.
4. O carro some quando o tempo acaba (estando vazio) e quando devolvo no balcão.
5. Mandar um preço falso pelo cliente não muda nada (o cliente não manda preço).

## 9. Prédio (`spc_locadora`, v1.1 — pedido do dono 2026-12-06)
Gerado por código (`tools/mapgen/locadora.py`, Blender + Sollumz), sem nenhum arquivo copiado. Marca fictícia.
- **Lugar:** toldo `ap1_03_towr69` do aeroporto (o cliente esconde o modelo). Os 12 pilares do toldo continuam
  com colisão no jogo, então viram colunas revestidas dentro do térreo; o teto do térreo fica abaixo da cobertura antiga.
- **Passarela + "pontinha":** passarela coberta sai da praça de cima (onde se nasce), passa sobre a rua e chega ao
  terraço do 1º andar. Marquise em ponta sobre o terraço, com mastro e bandeira. Escadarias dos dois lados descem
  da passarela até a calçada, na frente da entrada do térreo.
- **Térreo:** salão com pódio de carro em exposição (carro local girando), balcão de atendimento com parede de
  destaque, área de espera, totem e TVs; contratos 1 e 2; sanitários masc./fem.; vistoria e chaves (porta para o
  estacionamento); copa; depósito; elevador.
- **1º andar:** terraço, lounge com café, diretoria, sala de reunião, sanitários, sala VIP, descanso dos
  funcionários, arquivo; elevador.
- **Elevador:** teleporte com fade entre os andares (ox_target). É só visual/local, não mexe em regra de jogo.
- **Letreiros:** "LOCADORA CAPITAL" no telhado, na faixa da fachada e nas laterais; totem "Retirada de veículos"
  no estacionamento.
- **Limite conhecido (v1):** é um prédio "de fora" (sem MLO): a luz e a chuva do lado de fora valem lá dentro.
  Converter em MLO fica para depois, se incomodar.
- **v1.2 (teste do dono, 2026-12-06):** o cliente também esconde objetos do jogo que atravessavam a passarela —
  o poste `prop_streetlight_03` e a placa `prop_sign_road_05a` embaixo dela, e as heras `ap1_01_b_ivy03` /
  `ap1_01_b_ivy08_noshadb` na beira da praça de cima (lista em `shared/locadora_core.lua`, posições lidas dos ymaps).
  Portas "piscando": batentes agora são 1,5 cm mais grossos que a parede, e o gerador roda `fix_zfight`
  (`tools/mapgen/lib.py`), que acha faces no mesmo plano e sobrepostas e afasta a menor 6 mm (744 faces corrigidas).
- **v1.3 (2º teste do dono, 2026-12-06):** móveis, portas, monitores e TVs agora são **props do próprio GTA**
  (entidades no ymap, com colisão e física do jogo — dá para sentar/esbarrar, não se atravessa mais). Catálogo com
  as caixas de cada prop em `tools/mapgen/gta_props.py`; 16 portas de verdade (`apa_p_mp_door_04`) em todos os vãos,
  com vão de 2,22 m; porta dupla na saída lateral para o estacionamento. Cadeiras em volta das mesas viradas para a
  mesa. Começo da passarela passa **por cima** da floreira do jogo (rampa → trecho plano a z 6,97 → rampa até o
  terraço), com guarda-corpos acompanhando a rampa e pórtico "BEM-VINDO". Guarda-corpo do meio das escadas trocado
  por divisória branca. Escoras em "A" retiradas (cruzavam a passarela). Carpete cinza quente no lugar do azul.
- **v1.4 (conferência automática, 2026-12-06):** `tools/mapgen/verify_locadora.py` monta o prédio + props do GTA +
  o aeroporto (modelos e colisão `.ybn` do próprio jogo, lidos localmente) e acusa: passagem bloqueada, buraco/degrau
  no piso, móvel dentro da parede, flutuando ou um dentro do outro, quadro/TV em cima de janela, porta que não abre,
  vaga ocupada. Também tira fotos de 23 pontos. **Rodar depois de todo `locadora.py`, antes de mandar ao jogo.**
  Correções que ela achou: montante de vidro no meio das portas de entrada (térreo e 1º andar); balcão dividido em
  duas metades com passagem de 2,4 m para o corredor (atendente na metade oeste, `Points.clerk` = (-2,7; -4,6));
  dobradiças 3 cm para dentro e vãos de 1,18 m (portas abriam contra o batente); prateleiras viradas para a parede;
  quadros/TV/quadro branco que estavam em cima de janelas; cerca-viva do jogo (`ap1_03_hedge_cut_02`,
  `ap1_03_nuhedges08`, sem colisão) colada nas portas laterais agora escondida; floreira e banco externos
  realinhados; base da escada até a calçada com um degrau.
- **v1.5 (3º teste do dono, 2026-12-06):** tudo branco — porcelanato branco polido (`spec.sps`, com brilho) em
  todos os pisos internos, paredes, forro, colunas, balcões e armários brancos (fim das texturas listradas).
  **Vidro das salas espelhado por fora** (contratos, sanitários, vistoria, copa, depósito, diretoria, reunião, VIP,
  descanso, arquivo): de dentro se vê tudo, de fora só reflexo; fachadas da entrada (térreo e 1º) e lounge
  continuam transparentes dos dois lados. **Objetos presos:** `client/props_lock.lua` congela no lugar todos os
  props do GTA do prédio (lista gerada em `client/props_data.lua`), sem dano nem quebra; portas continuam abrindo.
  **Telas animadas:** TVs, totem e cardápio do café mostram `html/screen.html` (DUI, ciclo de 10 s: marca → 3 carros
  com categoria, preço/hora e barras → "Alugue no balcão"); carros e preços vêm do `spc_rental/shared/config.lua`.
  Plantas e floreiras trocadas por plantas de vaso do GTA; banheiros com bancada branca, cubas de apoio, espelho
  grande com moldura e LED, saboneteiras, papel-toalha, lixeira e **portas nas cabines**; guarda-corpo de vidro nos
  patamares das escadas; máquina de café numa parede livre do lounge; tirados a barra solta do pódio e o
  porta-folhetos. Cadeiras do café viradas para a mesa. Conferências novas no `verify_locadora.py`: assento virado
  para a mesa e beirada alta sem proteção. O GTA não tem mictório: o masculino do térreo ganhou 3 **mictórios feitos no gerador** (louça curva e lisa com
  bacia aberta, válvula cromada, divisórias), mais papel-toalha e lixeira perto da pia. O gerador agora aceita peças
  lisas (`Builder.add_smooth`: vértices compartilhados + sombreamento suave, montadas com chanfro/booleana do Blender).
- **v1.6 (acabamento, 2026-12-06):** quinas arredondadas (`rbox`: chanfro redondo com faces planas separadas) nos
  balcões de atendimento e do café, colunas, totem, TVs, bancadas da copa e do banheiro, divisórias das cabines e
  dos mictórios e pilares externos; rodapé grafite de 8 cm em todas as faces internas das paredes; texturas das
  peças lisas projetadas pela direção de cada face.
- **v1.6.1 (2026-12-06, conferido com fotos do jogo):** as texturas das telas (`spc_locadora_tvscreen/_totem/_menu`)
  saem num `spc_locadora.ytd` próprio e o modelo aponta para esse dicionário — sem isso o `AddReplaceTexture` não
  achava as telas e a animação (DUI) não aparecia. Espelho do banheiro com textura cinza-azulada escura (o GTA não
  reflete de verdade fora de interior MLO; a clara aparecia como quadro branco).
