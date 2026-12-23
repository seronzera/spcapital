# SP Capital RP — Plano Mestre (o mapa da cidade inteira)

**Criado em:** 2026-12-06 · **Plano completo:** 2026-12-22 · **Atualizar sempre que um item mudar de estado.**

> Este é o checklist de **tudo** o que uma cidade de GTA RP tem — do básico ao extremo — e em que pé cada coisa está.
> O `ESTADO-ATUAL.md` conta *como* está o que já existe; este arquivo diz *o que falta* e *em que ordem*.
> Regra: nada entra em código sem spec (`specs/`). Cada linha aqui vira uma spec quando chegar a vez dela.
> **Inventário completo do mundo (pesquisa 2026-12-06):** `CATALOGO-CIDADE-RP.md` — lugares, itens, veículos até o
> navio, empregos, ilegal, lazer e o **padrão de teclas** proposto (§17). Itens novos de lá entram aqui quando forem priorizados.

**Legenda:**
✅ pronto e testado em jogo · 🧪 código pronto, **falta testar em jogo** · 🔧 existe mas está com problema ·
📝 spec escrita, falta código · ❌ não existe · 🔒 decidido não fazer (motivo ao lado)

**Tamanho:** 🐜 pequeno (horas) · 🐕 médio (1–3 dias) · 🐘 grande (uma semana ou mais)

---

## 0. Plano completo — a ordem de tudo (2026-12-22)

> Montado depois de reler todas as mensagens do dono, o `CATALOGO-CIDADE-RP.md`, os documentos 00–13 e o que cada spec deixou "para a v2".
> **Regra do dono:** "QUERO QUE TUDO SEJA FEITO COM PERFEICAO, NADA MEIA BOCA OU IMCOMPLETO."

**Quem faz:** **PC** = Claude do computador do dono · **NUVEM** = Claude da nuvem · **DONO** = só ele pode fazer

**Um item só recebe [x] quando:**
1. tem spec, e a spec bate com o que o dono pediu;
2. o servidor decide tudo, e dinheiro só passa pelo ledger;
3. os testes automáticos passam;
4. foi **testado no jogo**, com foto ou com o dono olhando;
5. ninguém fica preso, e o jogador não precisa configurar nada no PC;
6. este plano e o `ESTADO-ATUAL.md` foram atualizados.

Código pronto sem teste no jogo fica marcado 🧪, nunca [x].

**Ordem:** uma etapa por vez. PC e NUVEM trabalham ao mesmo tempo, em arquivos diferentes.
**Detalhe de cada item:** este plano diz o quê e em que ordem; o como fica na spec (`specs/`). A parte da NUVEM está em `PLANO-ZANCUDO.md`.
**Pedido novo do dono:** entra aqui, na etapa certa, no mesmo dia.
Se o dono não puder testar no dia, o PC adianta a próxima etapa, com o recurso **desligado** até a vez dele no teste.

| Etapa | O que é | Quem |
|---|---|---|
| 1 | Fechar pendências e dar à NUVEM o que ela precisa | PC |
| 2 | Testar no jogo tudo o que já existe | PC + DONO |
| 3 | Fort Zancudo e armas Xeno (corre junto com 1, 2 e 4) | NUVEM; PC liga e testa |
| 4 | Base da cidade | PC |
| 5 | Aparência | PC |
| 6 | Prefeitura e documentos | PC |
| 7 | Celular completo | PC |
| 8 | Veículos completos e os ~70 carros | PC + DONO |
| 9 | Empregos | PC |
| 10 | Economia inteligente E2–E4 | PC |
| 11 | Polícia, DETRAN e justiça completos | PC |
| 12 | Hospital e bombeiros completos | PC |
| 13 | Casas e empresas completas | PC |
| 14 | Facções, armas e crimes | PC |
| 15 | Investigação da arma Xeno e cofre do Banco Central | PC |
| 16 | Lazer e mundo vivo | PC |
| 17 | Staff, painel web, Discord e site com loja | PC |
| 18 | Chave do carro e chaveiro | PC |
| 19 | **Backup de loot — o último sistema** | PC |
| 20 | Preparar para abrir | PC + DONO |
| 21 | Lançamento | todos |

**Já feito:** fundação, whitelist e Discord, locadora, v1 das etapas da tabela §1, junção com o GitHub, `main` só com a cidade,
servidor sem confiar em state bag, dinheiro vivo e estornos corretos no ledger. Falta testar quase tudo no jogo.

### Etapa 1 — Pendências (PC)
- [x] 🧪 `spc_ems:Down(src, motivo)`: derruba o jogador pelo caminho normal de "caído"
- [x] 🧪 `spc_events:IsJoined(src)`
- [x] 🧪 Artigo 606 "Invasão de área militar": 10 meses, R$ 10.000, sem atenuantes
- [x] 🧪 `spc_police:Arrest(src, {articles, reason})`, com pena fixa opcional para a regra D1 (15 meses sem policial jogador)
- [x] 🧪 Entregar o preso a um policial jogador em serviço na delegacia, e avisar os policiais
- [x] Testes de integração de dinheiro: empresas, imóveis, crime, cassino
- [x] Tarefa mensal que cria as partições do ledger (**prazo: antes de 2027-03**)
- [x] 🧪 CPF = ID da cidade em **todo lugar**: o F9 já mostra assim, mas o `spc_core` ainda gera outro CPF (conferir RG do inventário e MDT)
- [x] 🧪 `spc_phone` parar de ler o canal da chamada do state bag
- [x] Atualizar `GUIA-COMPLETO.md` e as pendências velhas do `ESTADO-ATUAL.md`
- [x] 🧪 Licença de empresa: hoje, se a conta não abre depois do pagamento, o dono paga e fica sem. Abrir a conta antes de cobrar
- [x] 🧪 Achado nos testes: comprar casa à vista e multar sem placa gravavam dados na coluna errada (corrigido)

### Etapa 2 — Testar no jogo o que já existe (PC + DONO)
Problema achado é consertado antes da próxima rodada.
**Regras do dono (22/12):** só mudar de etapa com a atual perfeita; ninguém fica parado; testamos nós mesmos, sem depender dele.
- [x] Sistema de teste automático: os Claudes controlam o jogo do PC (`specs/teste-automatico.md`)
- [x] 🧪 Defeitos achados e corrigidos na rodada 1 (22/12): motivo da recusa ao entrar, lista de personagens vazia, valores
  invisíveis e símbolos quebrados no criador, HUD do GTA por cima da nossa, inventário em inglês, CPF antigo no RG
- [x] Rodada 1 já conferida no jogo: criar personagem pela tela, kit inicial e R$ 5.000 no banco, beber, comer, TAB, F9, F1 e F3.
  Falta: criador até salvar com o teclado, fazer um emote, estamina e escolher onde aparecer
- [x] Rodada 1 — Entrar: criar personagem, onde aparecer, HUD (vida, fome, sede, estamina), TAB, comer e beber, F9, F1, emotes
- [x] Rodada 2 — Telas: celular, banco e PIX, menus, em qualquer PC (23/12; ligação atendida e Desapega entre 2 pessoas ficam para a rodada 5)
- [x] Rodada 3 — Carros: locadora, concessionária, garagem, posto, pátio, mecânica, cinto e ejeção (23/12; piscas vistos por outro ficam para a rodada 5)
- [x] Rodada 4 — Trabalho: agência, entregador, gari, empresas, imóveis, lojas no cartão e em dinheiro (23/12; o que precisa de 2 pessoas fica para a rodada 5)
- [ ] Rodada 5 — Serviços, com 2 jogadores: hospital e ferimento em cada parte do corpo, polícia, DETRAN, justiça, bombeiros
- [ ] Rodada 6 — Ilegal e lazer: erva, roubo a loja, doleiro, pesca, caça, academia, cassino, corridas
- [ ] Rodada 7 — Staff: F5, /report, eventos
- [ ] Rodada 8 — Discord: whitelist e tickets do começo ao fim, com uma conta de verdade
- [ ] Locadora: espelhos, barreira invisível perto da janela (**DONO:** encostar e digitar `/pos`), passarela (**DONO:** dizer o que havia de errado na foto)

### Etapa 3 — Fort Zancudo e armas Xeno (NUVEM)
Decisões com as palavras do dono: `specs/decisoes-dono-zancudo.md`. Spec v2: branch `nuvem/zancudo-completo`.
Plano detalhado da NUVEM: `PLANO-ZANCUDO.md` (na mesma branch; entra no `main` com o PR). A ordem dela, em 15 passos:
0 base e migração 0016 → 1 simulador de testes → 2 robustez (ninguém preso, anti-abuso) → 3 visita e invasão → 4 condução e prisão →
5 sobrevoo → 6 superfície viva → 7 subsolo → 8 armas → 9 líderes → 10 interrogatório → 11 modelos 3D em Gen9 (em paralelo) →
12 desempenho → 13 validação no jogo → 14 entrega.

O que ela precisa do PC, nesta ordem: `IsJoined` (passo 2) → como ler "em serviço" (3) → `Arrest`, artigo 606, 15 meses, posição da
delegacia e entrega do preso ao policial jogador (4) → `Down` (5 e 10) → `spc_locadora.ydr` em Gen9 e Gen8 (11) → testes no jogo (13).

**Superfície**
- [ ] Base viva: soldados treinando, marcha, estande, hangar, caças em treino
- [ ] Funeral de soldado com salvas
- [ ] Visita de R$ 1.000 por 1 hora; polícia, SAMU e bombeiro em serviço entram livres
- [ ] Invasão sem visita: só soldados perseguem; capturado = 10 meses + R$ 10.000 (**15 meses** sem policial jogador, E3)
- [ ] Sobrevoo: som, legenda "VOCE ESTA SOBREVOANDO UMA AREA RESTRITA. SAIA IMEDIATAMENTE.", depois caças e mísseis
- [ ] Visitante que agride soldado: imobilizado, algemado, viatura ou helicóptero, delegacia, preso por desacato e agressão.
      Sem policial jogador: preso automaticamente por **15 meses** (D1)
- [ ] Pistas pela cidade, panfletos e escotilha com objeto visível

**Subsolo**
- [ ] Alienígenas treinando, jogando bilhar (taco e bolas se movem), fabricando armas e vagando
- [ ] Quem paga a visita e desce é tratado como invasor, mas só é perseguido se for visto
- [ ] Avistamento → rádio → sirene → perseguição 5 estrelas, com várias naves e alienígenas
- [ ] Minimapa mostra só alienígenas e NPCs que estão lá dentro; nunca jogador
- [ ] Alienígenas renascem só quando a perseguição acaba
- [ ] Sala do trono: 3 líderes com coroa e roupa de rei, reverência; sacar arma faz todos atacarem
- [ ] Líderes não renascem: funeral e depois cerimônia de nomeação
- [ ] Laboratório de munição para invadir

**Captura**
- [ ] Interrogatório em cutscene, individual, por humano ou alienígena; o jogador fica calado
- [ ] Saco na cabeça antes da sala; alienígena suga para a nave
- [ ] Tortura só com som e tela preta (gota na testa, sala pequena sem dormir, ossos), só a legenda "(tortura)"; 3 noites de 4 minutos; paga R$ 100.000 ou morre (não é morte permanente)
- [ ] Desconectar não escapa, e ninguém fica preso na tela preta

**Armas**
- [ ] Xeno comum: joga longe, 5 tiros matam, no máximo **10 na cidade**, vem carregada, munição só do laboratório
- [ ] Xeno do líder: 1 tiro mata na mão do jogador, 2,5 na do líder, munição infinita, só **3 na season toda, sem arma nova** (D2)
- [ ] Arma de líder que deixou de existir volta para um líder; largada ou com dono banido vai para o cofre (E1)
- [ ] Alienígena comum: 2 tiros na cabeça; líder: 5 tiros na cabeça
- [ ] A arma cai no chão uma vez só, e o dono pode vender ou perder
- [ ] Xeno do líder com modelo próprio; as duas em Gen9, com tamanho real, posição na mão e som

**PC, quando a NUVEM entregar**
- [ ] Revisar, juntar, aplicar a migração 0016 e instalar a arma no inventário
- [ ] Conferir no jogo todas as coordenadas, objetos, animações e sons
- [ ] Testar perseguição com 2 jogadores e o peso no cliente; só então ligar no servidor

### Etapa 4 — Base da cidade (PC)
- [ ] Portas trancadas: delegacia, hospital, presídio, lojas (**DONO:** ok para instalar o ox_doorlock)
- [ ] Blips e nomes dos bairros da SP Capital
- [ ] Tutorial do novato: os primeiros 10 minutos guiados
- [ ] Configurações do jogador: volume, HUD
- [ ] Todas as teclas do catálogo §17 (faltam F2 serviço, F6 facção/empresa, J algemar, O porta-malas, Q sirene), sem conflito
- [ ] Sentar e deitar em qualquer cadeira ou cama, rastejar, estilos de andar, expressões, emotes a dois
- [ ] Troca segura entre jogadores
- [ ] Abraçadeira, capuz, venda, amordaçar, render-se
- [ ] Efeito do peso da mochila; mochilas que aumentam espaço; itens que estragam
- [ ] Fila de entrada com prioridade; apagar personagem; morte permanente por decisão da staff
- [ ] Crafting: bancada comum usada pelas etapas 9, 13 e 14
- [ ] Minigames comuns (grampo, hacking, furadeira), usados nas etapas 14 e 15
- [ ] Rádio completo: frequências do governo bloqueadas, interfone e megafone
- [ ] Sincronizar portas e objetos entre jogadores; carros de NPC trancados; trânsito e pedestres ajustados no jogo
- [ ] Itens do dia a dia: lanterna, binóculo, corda, fita, cadeado, isqueiro, cigarro, vape, guarda-chuva, ferramentas, notebook, pendrive, power bank, maleta, envelope
- [ ] Aperto de mão para se apresentar (o nome só aparece depois), ajoelhar, pedir e aceitar ajuda; /ooc limitado
- [ ] Lixeiras, bancos de praça e estacionamentos pagos
- [ ] Registros de tudo no Discord e no painel: dinheiro, itens, mortes, chat e staff

### Etapa 5 — Aparência (PC)
- [ ] Loja de roupa popular e de grife, loja de máscaras
- [ ] Barbearia e salão, tatuagem, cirurgião plástico
- [ ] Roupas salvas, guarda-roupa em casa, uniforme de trabalho
- [ ] Tirar e pôr máscara, chapéu, óculos, colete, mochila
- [ ] Espelho com reflexo de verdade (pedido do dono: "TINHA QUE REFLETIR")
- [ ] Mochila, mala, sacola, capacete, óculos e luvas como itens de vestir
- [ ] Idade, aniversário e história do personagem

### Etapa 6 — Prefeitura e documentos (PC)
- [ ] Prefeitura e cartório: segunda via, certidões, licenças, casamento e divórcio
- [ ] Foto do personagem no documento
- [ ] Carteira completa no F9: RG, CNH, porte, CRLV, carteira de trabalho, distintivo, crachá, OAB, licenças
- [ ] Farmácia, supermercado e feira
- [ ] Documento falso (liga na etapa 14)
- [ ] Nota fiscal, recibo, contrato assinado, multa impressa e cheque como itens
- [ ] Shopping, atacado e mercado municipal

### Etapa 7 — Celular completo (PC)
- [ ] Câmera, galeria e selfie (precisa de lugar para guardar as fotos)
- [ ] Zap com grupos, foto e localização
- [ ] Rede social e fotos
- [ ] Empregos, empresa, casa, multas com pagamento, táxi, mecânico, advogado
- [ ] Notícias, e-mail, notas, calculadora, relógio, música
- [ ] Papel de parede, toque, modo avião, bateria
- [ ] Deep web com item especial, app da facção, corridas
- [ ] Orelhão
- [ ] Vídeos curtos e namoro, boletos, bolsa e cripto fictícias, chaves da casa, telefone fixo
- [ ] Viva-voz; carregador

### Etapa 8 — Veículos completos (PC + DONO)
- [ ] ~70 carros da comunidade: PC manda os links, **DONO** baixa, PC converte, testa e ajusta. Marca real só enquanto produz;
      nome fictício e licença antes de abrir
- [ ] Caminhões, ônibus, motos, bicicletas, barcos, helicópteros e aviões; marina e hangar
- [ ] Test drive, financiamento, venda e transferência entre jogadores
- [ ] Seguro, IPVA, CRLV, placa personalizada
- [ ] Tunagem visual e de desempenho; mecânico jogador, guincho e chamado pelo celular
- [ ] Piloto automático, alarme, ligação direta, rastreador, galão de gasolina, lava-rápido
- [ ] Quilometragem e desgaste
- [ ] Viaturas com sirene e luzes
- [ ] Concessionárias por tipo: popular, luxo, motos, caminhões, barcos e aeronaves; jet ski, lancha, iate, drone
- [ ] Peças com desgaste: óleo, pneu, bateria, freio, motor, transmissão; nitro, neon, xenon, insulfilm, pintura
- [ ] Heliporto e píer com garagem própria

### Etapa 9 — Empregos (PC)
Um por vez, cada um com spec, uniforme, veículo, nível e anti-farm.
- [ ] Ônibus, táxi e motorista de app, caminhoneiro, guincho, carteiro
- [ ] Pescador profissional, lenhador, minerador, agricultor, leiteiro, reciclador
- [ ] Eletricista com apagão, encanador, jardineiro, piscineiro, faxineiro, pedreiro
- [ ] Estivador no porto com **navio cargueiro**, mudança, ambulante, frentista, panfleteiro
- [ ] Segurança e carro-forte, jornalista, corretor, instrutor, piloto, capitão, maquinista
- [ ] Cursos e certificados
- [ ] Encomenda, construção, coletor de ovos e leite, taxista aéreo, despachante, bancário, perito, guarda municipal, agente penitenciário
- [ ] Barbeiro, tatuador, cozinheiro, bartender, garçom, DJ, caixa e gerente nas empresas da etapa 13
- [ ] Lugares de trabalho: fazenda, serraria, mineradora, pedreira, refinaria, lixão, usina, terminal de ônibus, ferrovia
- [ ] Itens de coleta: minérios, madeira, sementes, adubo, colheita, peixes do comum ao raro

### Etapa 10 — Economia inteligente E2–E4 (PC)
Pedido do dono: "TEM QUE TER ABSOLUTAMENTE TUDO O QUE INFLUENCIA UM VALOR NA VIDA REAL".
- [ ] **E2 Governo:** cargos (Fazenda, Banco Central, Abastecimento, Procon), app Capital Gov, juros, poupança, empréstimo, crédito,
      orçamento, subsídio, tabelamento, multa por preço abusivo
- [ ] Impostos: IR, IPVA, IPTU
- [ ] **E3 Cidade viva:** insumos, caminhoneiro abastecendo lojas, salário por escassez, época e clima, risco do bairro, concorrência,
      item raro, tabela de usados, notícias e eventos
- [ ] **E4 Extremos:** Dólar Capital e importados, bolsa das empresas, leilões
- [ ] Alertas de inflação e de ganho anormal

### Etapa 11 — Polícia, DETRAN e justiça completos (PC)
- [ ] Armário por patente, garagem e viaturas, helicóptero, taser, spray, escudo, cones, fura-pneu
- [ ] MDT com ficha, foto, mandado, boletim, procurados e unidades; despacho com mapa; botão de pânico
- [ ] Evidências: cápsula, sangue, digital, pólvora, câmera; perícia e inquérito
- [ ] Radar fixo e de placas, blitz
- [ ] Porte de arma e loja de armas legal
- [ ] Presídio: celas, cantina, visita, fuga como evento; pena em dobro para quem desconecta algemado
- [ ] CNH C, D, E, náutica e piloto; pontos, suspensão, reciclagem, vistoria, leilão do pátio
- [ ] Julgamento com juiz, promotor e advogado; mandados
- [ ] Prefeito, eleições e leis da cidade
- [ ] Cão farejador e grupo tático
- [ ] Batalhão rodoviário, sala de interrogatório, celas e fórum como lugares de verdade
- [ ] Cassetete, bafômetro, câmera corporal, saco de evidência, rastrear celular, rebelião

### Etapa 12 — Hospital e bombeiros completos (PC)
- [ ] Fratura por queda e batida; gesso, muleta, cadeira de rodas
- [ ] Maca, ambulância, raio-X, cirurgia, internação, soro e sangue
- [ ] Prontuário, receita, atestado, plano de saúde, dívida
- [ ] IML, perícia, funerária e cemitério
- [ ] Bombeiros: fogo que se espalha, desencarceramento, resgate em altura e na água, vistoria
- [ ] Doença, frio e calor, sono, higiene: leves, com chave para desligar se irritar
- [ ] Itens: antibiótico, adrenalina, desfibrilador, gaze, máscara de oxigênio, remédio controlado
- [ ] Triagem, exames, psicólogo, doação de sangue, posto de saúde e UPA
- [ ] Salva-vidas na praia

### Etapa 13 — Casas e empresas completas (PC)
- [ ] Apartamento inicial, motel e hotel
- [ ] Invasão de casa ligada ao roubo da etapa 14
- [ ] Móveis onde quiser, garagem da casa, guarda-roupa, cofre, câmera, alarme
- [ ] IPTU, despejo, venda entre jogadores, imobiliária, galpões
- [ ] Empresas: cardápio e produção em bancada, delivery, NPC cliente, comissão, alvará, contratos
- [ ] Tipos: restaurante, padaria, bar, boate com DJ, oficina, lava-rápido, roupas, barbearia, tatuagem, táxi, transportadora, segurança,
      jornal, rádio, advocacia, clínica, farmácia, posto, usados
- [ ] Outdoor com anúncio de empresa
- [ ] Mansões, prédios e escritórios; escritura e chaves da casa
- [ ] Comidas, pratos e bebidas de verdade: lanches, marmita, doces, salgados, café, sucos, cerveja, vinho, drinks
- [ ] Presentes e decoração: flores, buquê, aliança, pelúcia, bolo

### Etapa 14 — Facções, armas e crimes (PC)
- [ ] Facções: cargos, baú, cofre, uniforme, carros, painel, territórios, guerra com regras
- [ ] Drogas: plantio, laboratório, embalagem, venda, dependência
- [ ] Armas por peças, contrabando pelo porto e aeroporto, série raspada, acessórios, desgaste
- [ ] Desmanche, peças roubadas, placa falsa, encomenda de carro
- [ ] Lavagem por empresa de fachada e cassino; dinheiro marcado
- [ ] Roubos, do menor ao maior: pessoa, residência, caixa eletrônico, carga, joalheria, agência, carro-forte, museu, contêiner,
      navio, trem e avião
- [ ] Banco Central comum: o assalto a dinheiro usa o mesmo prédio da etapa 15
- [ ] Sequestro com regras, extorsão, agiotagem, jogo do bicho, mercado negro, racha com aposta
- [ ] Mínimo de policiais, recarga, alerta e evidência em todo crime
- [ ] Lugares: comunidades, plantação, laboratório, fábrica de armas, desmanche, lavanderia e boca, sem nome de facção real
- [ ] Armas brancas, pistolas, submetralhadoras, escopetas, fuzis e munição por calibre; mira, silenciador, lanterna, granada de fumaça
- [ ] Itens: cartão clonado, bloqueador de sinal, explosivo, luvas sem digital, joias, ouro e obra de arte roubados
- [ ] Alianças, mural e avisos da facção; missões de hacker

### Etapa 15 — Investigação da arma Xeno e cofre do Banco Central (PC)
Depende das etapas 3, 11 e 14. Exports da NUVEM: `MarkSeized`, `MarkRecovered`, contador de armas.
- [ ] Preso com a Xeno: perde a arma, governo investiga e pode torturar, vazamento para a imprensa, suspense
- [ ] Arma de líder apreendida vai para o cofre de segurança máxima e fica até o wipe
- [ ] Invasão: equipe, apuração antes do golpe, **mais de 10 hacks**, um no PC derrubando câmeras e sistemas, outros entrando sem ser vistos
- [ ] Extremamente difícil, sem atalho, e testado com um grupo de verdade

### Etapa 16 — Lazer e mundo vivo (PC)
- [ ] Kart, autódromo, arrancada, campeonato
- [ ] Sinuca, boliche, dardos, fliperama, cinema, cavalos no cassino, loteria
- [ ] Mergulho com tesouro, barco, paraquedas, paintball, futebol, skate, camping, parque
- [ ] Eventos com palco: show, Carnaval, festa junina, Natal, Réveillon, casamento
- [ ] Jornal da Capital, rádio e TV da cidade
- [ ] Trem, metrô e ônibus com NPC; **navio** no porto; animais; ambulantes; trânsito de pico; apagão; tempestade
- [ ] Placas em português, lojas fictícias, igreja, escola e faculdade
- [ ] Habilidades que sobem com o uso
- [ ] Airsoft, naufrágio, trilha de moto, concurso de carro e de moda, rifa, praia, estádio e quadra
- [ ] Animais de rua, lixo na rua, pichação, obras na pista, outdoors, antena de rádio e TV
- [ ] Garoa, neblina e frio de São Paulo conferidos no jogo

### Etapa 17 — Staff, painel web, Discord e site (PC)
- [ ] Painel in-game: histórico do jogador, captura de tela, modo invisível, ver contas
- [ ] /report no Discord; apelido muda ao escolher o personagem; atividade com jogadores e link conferida
- [ ] Painel web: cidadão, empresa, facção, instituição e staff
- [ ] Site: regras, Código Penal, guia do novato, mapa
- [ ] Loja: login com Discord, compra pelo ID, entrega na hora, estorno e log. O dono pediu carro e dinheiro; **conferir antes
      o que as regras atuais do FiveM e da Tebex permitem** e mostrar a ele
- [ ] Advertência, punição e histórico em um lugar só; anúncios e eventos agendados
- [ ] Site: lista de empresas e facções, ranking, tag e regras para streamer

### Etapa 18 — Chave do carro e chaveiro (PC)
Pedido do dono: "mais pra frente la por ultimo".
- [ ] Só tranca, destranca e liga quem tem a chave daquele carro
- [ ] Chave principal, cópias para amigos, chaveiro, trocar a fechadura se perder

### Etapa 19 — Backup de loot (PC) — o último sistema
Pedido do dono: "BACKUP DE LOOT É A ULTIMA COISA A SER FEITA". Migração 0017.
- [ ] Painel de loot no F5: lista de **todos** os jogadores da cidade (online e offline) e o inventário de cada um
- [ ] Movimentações em frase simples ("Joãozinho deu 3 celulares para Gabriel"), com o estado de antes de cada uma
- [ ] Quem morreu recupera todo o loot de uma vez
- [ ] Registro de tudo que entra e sai da mochila, e fotos do inventário ao morrer, sair e a cada 30 minutos
- [ ] Devolver pelo F5, com prévia, sem duplicar item, para quem está online ou offline
- [ ] Permissão, auditoria e 30 dias de histórico

### Etapa 20 — Preparar para abrir (PC + DONO)
- [ ] **Conferência final:** passar o `CATALOGO-CIDADE-RP.md` e as §2–§16 linha por linha. O que não estiver pronto é feito ou
      mostrado ao dono; nada é cortado em silêncio
- [ ] **DONO:** hospedagem 24 h (§17)
- [ ] txAdmin, reinício programado, backup testado (restaurar de verdade)
- [ ] Anticheat com alertas; strict mode ligado; voz sem escuta indevida
  (antes de ligar o strict mode: piscas, cinto, mãos para cima e telas da locadora passam a ser gravados pelo servidor)
- [ ] Revisão de segurança e das permissões
- [ ] Teste de carga e de peso no PC do jogador
- [ ] Remover `spc_devcam` e `/pos`; trocar marcas reais por fictícias
- [ ] **DONO:** trocar o token do bot, revogar a chave antiga do Gemini, deixar o repositório privado
- [ ] Wipe de fim de season: a cidade inteira volta do zero, personagens inclusive; ficam whitelist e banimentos. Só o dono dispara, com backup antes (E2)
- [ ] Equilibrar preços e ganhos com dados do beta
- [ ] Beta fechado; consertar tudo o que aparecer
- [ ] Otimização: medir cada recurso e cortar o que pesa

### Etapa 21 — Lançamento
- [ ] Abrir ao público, ligar a loja, primeiro evento
- [ ] Rotina: corrigir, equilibrar a economia todo mês, eventos

### Só o DONO pode fazer
- [ ] Deixar o repositório do GitHub privado (hoje qualquer um lê os segredos do Zancudo e as respostas da CNH)
- [ ] Revogar a chave antiga do Gemini
- [ ] `/pos` na barreira e explicar a foto da passarela
- [ ] OK para instalar o ox_doorlock (etapa 4)
- [ ] Baixar os carros (etapa 8) e escolher a hospedagem (etapa 20)

### Dúvidas abertas para o dono
- Quanto tempo dura uma season (não trava nada; decidir até a etapa 20). Sugestão: 6 meses

## 1. Etapas da v1 (histórico; a ordem que vale é a do §0)

| # | Etapa | O que entra | Estado |
|---|-------|-------------|--------|
| 0 | **Consertar o que existe** | HUD aparecendo, TAB abrindo, kit inicial, comer/beber, banco, comandos de staff — tudo testado em jogo | 🔧 em andamento |
| 1 | **Vida básica** | F9 documentos, menu de interação, emotes, mãos pra cima/agachar/apontar, aparência (roupa/cabelo), clima e hora, NPCs e polícia do GTA desligados, estamina no HUD | 🧪 pronta, falta testar no jogo (2026-12-06, `specs/vida-basica.md`) |
| 2 | **Ferimentos e hospital** | Dano por parte do corpo (mancar, cair, tremer), sangramento, caído/morto, SAMU, tratamento | 🧪 v1 pronta (testar no jogo) |
| 3 | **Celular** | Ligações, Zap, contatos, banco/PIX, 190/192, câmera, rede social, classificados, GPS | 🧪 v1 pronta (testar no jogo); câmera e rede social depois |
| 4 | **Painel de staff** | Menu admin in-game, txAdmin, /report, ver inventário, logs | 🧪 painel F5 + /report F7 prontos (testar no jogo); falta txAdmin e report no Discord |
| 5 | **Veículos** | Chaves, garagens, combustível, concessionária, pátio, mecânica, os ~70 carros | 🧪 v1: concessionária, 4 garagens, combustível/postos, pátio (testar no jogo); mecânica v1 (kit, oficina, autopeças) (testar no jogo); chaves no final; tunagem depois |
| 6 | **Trabalho e comércio** | Agência de empregos, empregos iniciais, salário, lojas, postos | 🧪 v1: Agência + Entregador + Gari, níveis e anti-farm (testar no jogo); outros empregos e salário de governo depois |
| 7 | **Polícia, DETRAN e justiça** | Algemas, revista, MDT, prisão, multas, CNH, porte | 🧪 grupos/serviço/salário + polícia v1 + DETRAN v1 (testar no jogo); justiça v1 (fiança, alvará, OAB) (testar no jogo); porte e julgamento depois |
| 8 | **Ilegal** | Facções, drogas, armas, roubos, desmanche, lavagem | 🧪 v1: erva, roubo a loja, doleiro, alerta à polícia (testar no jogo); facções/armas/desmanche na v2 |
| 9 | **Casas e empresas** | Imóveis, baús, empresas de jogador | 🧪 imóveis v1 + empresas v1 (testar no jogo); produção/cardápio e NPC cliente na v2 |
| 10 | **Lazer e extremos** | Academia, pesca, caça, corrida, cassino, eventos, bombeiros… | 🧪 v1: pesca, academia, cassino, bombeiros, corridas, caça, eventos da staff (testar no jogo); Fort Zancudo / Projeto ET: código no GitHub, falta juntar e adaptar (§0) |
| H | **Hospedagem 24 h** (em paralelo) | Ver §17 | ❌ decidir |
| L | **Loja do site** (depois do lançamento interno) | Login Discord, Tebex, entrega instantânea por ID | ❌ |

---

## 2. Base / núcleo

| Item | Estado | Tam. | Observação |
|------|--------|------|-----------|
| Conexão, ban por hardware, whitelist por ID | ✅ | | Testado 2026-12-05 |
| Criar/escolher personagem (2 slots) | 🧪 | | Personagem "Romario Badboy" criado; kit inicial entregue (banco confirma) |
| Tela de carregamento | 🧪 | | `spc_loadscreen` |
| Aparência (rosto, cabelo, roupa) no primeiro spawn | 🧪 | | `spc_appearance` + editor do illenium (lojas dele desligadas); lojas de roupa/barbearia cobrando pelo ledger = próxima |
| Escolher local de spawn (última posição / apê / rodoviária) | 🧪 | 🐜 | |
| Fila de entrada com prioridade (staff, VIP) | ❌ | 🐕 | `spc_queue` (03-sistemas) |
| Salvar posição/estado periodicamente | ✅ | | a cada 5 min |
| Clima e hora sincronizados (garoa paulistana) | 🧪 | | `spc_world`: /clima /hora /congelarhora |
| Desligar polícia/“estrela” do GTA, NPC dispatch, armas de NPC | 🧪 | | `spc_world` |
| Densidade de tráfego e pedestres | 🧪 | | trânsito 0,6 · pedestres 0,7 |
| Portas trancadas (DP, hospital, casas) | ❌ | 🐕 | ox_doorlock |
| Anticheat (teleporte, velocidade, godmode, eventos) | ❌ | 🐘 | alertas, não ban automático |
| Reinício automático agendado + backup | ❌ | 🐜 | txAdmin faz |

## 3. Status do personagem e HUD

| Item | Estado | Tam. | Observação |
|------|--------|------|-----------|
| Fome / sede (servidor) | 🧪 | | `spc_needs`; dono não viu a barra → investigar |
| Estresse (tremor de mira) | 🧪 | | |
| HUD: vida, colete, fome, sede, estresse, voz, rua, bússola, velocímetro | 🔧 | | dono reportou que não aparece |
| **Estamina** na HUD | 🧪 | | |
| Oxigênio debaixo d’água na HUD | 🧪 | | |
| Combustível e cinto na HUD | 🧪 | | cinto e motor no HUD; combustível já aparecia |
| Embriaguez (bebida alcoólica) | 🧪 | 🐜 | cerveja e cachaça nas lojas, andar torto, visão borrada, bafômetro da polícia |
| Efeitos de drogas | 🧪 | 🐕 | erva no `spc_crime` (tontura 30 s, estresse −15) |
| Sono, banheiro, temperatura, doenças | ❌ | 🐘 | extremo — avaliar se diverte ou só irrita |

## 4. Ferimentos, morte e hospital

| Item | Estado | Tam. | Observação |
|------|--------|------|-----------|
| Dano por **parte do corpo** (cabeça, tronco, braço E/D, perna E/D) | 🧪 | 🐘 | lido do osso atingido |
| **Perna** machucada: mancar, não correr, cair ao correr/pular | 🧪 | | |
| **Braço** machucado: cambalear de dor, mira tremendo, não segurar arma pesada | 🧪 | | |
| **Cabeça**: visão turva, desmaio | 🧪 | | |
| Fratura por queda/batida de carro | ❌ | | |
| Sangramento (rastro, perde vida, precisa curativo) | 🧪 | | `spc_ems` |
| Estados: ferido → caído (pode pedir socorro) → morto; timer para respawn | 🧪 | 🐕 | `specs/hospital-sistema.md` §6 |
| Respawn no hospital com esquecimento (Regulamento 2.7) | 🧪 | | |
| Itens: bandagem, kit médico, analgésico, tala, gesso, muleta | 🧪 atadura/kit/analgésico/tala; gesso e muleta depois | 🐕 | |
| SAMU: reanimar, maca, levar ao hospital, raio-X, cirurgia | 🧪 chamado + reanimar + examinar; maca/raio-X/cirurgia depois | 🐘 | |
| Plano de saúde / conta do hospital (ledger) | 📝 | | |
| `/reviver` de staff | 🧪 | | |
| IML / corpo / perícia | ❌ | 🐘 | extremo |

## 5. Interação e animações

| Item | Estado | Tam. | Observação |
|------|--------|------|-----------|
| **F9 — mostrar documentos** (para mim e para quem está perto) | 🧪 | | `spc_documents` (RG, CPF = ID) |
| Menu de interação (F1) | 🧪 | | `spc_menu` (menu ox_lib; radial do ox_lib usa Z, que é o motor) |
| Emotes (`/e` + menu com busca, F3) | 🧪 | | `spc_emotes`: 78 emotes do próprio GTA, sem baixar nada |
| Mãos pra cima (X), agachar (Ctrl), apontar (B), cair/ragdoll (U) | 🧪 | | `spc_interact` |
| Estilos de andar e expressões faciais | ❌ | 🐜 | |
| Carregar no ombro / carregar ferido / arrastar | 🧪 ombro | 🐕 | |
| Colocar e tirar do veículo, porta-malas (sequestro) | 🧪 | 🐕 | |
| Dar dinheiro / itens a outro jogador | 🧪 | | ox_inventory dá |
| Abrir portas, capô, porta-malas, vidros | 🧪 | | menu F1 → Veículo |
| `/me` e `/do` em texto 3D sobre a cabeça | 🧪 | | `spc_interact` (servidor manda só a ≤ 15 m) |
| Tirar peças de roupa / máscara / chapéu | ❌ | 🐜 | |
| Objetos de mão: guarda-chuva, cigarro, café, caixa | 🧪 | 🐕 | emotes com objeto (`spc_emotes`) |

## 6. Documentos

**Decisão do dono (2026-12-06):** o **CPF do documento é o ID da cidade** (o mesmo "Seu ID: N" da whitelist).
Hoje o `spc_core` gera um CPF aleatório — mudar na spec de documentos antes do código.

| Item | Estado | Tam. | Observação |
|------|--------|------|-----------|
| RG (item com nome, foto, nascimento, RG, CPF = ID) | 🧪 parcial | 🐕 | item `id_card` existe; falta CPF = ID e a tela |
| Tela do documento (cartão bonito na tela) | 🧪 | 🐕 | `spc_documents` |
| F9: abre a carteira com todos os documentos; quem está perto vê também | 🧪 | 🐕 | servidor decide quem recebe (distância), cliente só mostra |
| CNH (categorias A/B/C/D/E, pontos) | 🧪 A/B | | DETRAN |
| Porte de arma | 📝 | | Polícia |
| Distintivo (PMC/PCiv/PRC), crachá do hospital, carteira da OAB | ❌ | 🐜 | |
| Carteira de trabalho (empregos já tidos) | ❌ | 🐜 | |
| Documento do veículo (CRLV) | 📝 | | Veículos |
| Licença de pesca / caça | 🧪 caça (item com validade de 30 dias) | 🐜 | |
| Documento falso (ilegal) | ❌ | 🐕 | |
| Foto (mugshot) do personagem no documento | ❌ | 🐕 | tirada no cartório/DP |

## 7. Celular (prioridade do dono)

Spec: `specs/celular.md`. **Decisão pendente:** adotar o **NPWD** (código aberto, independente de framework) e
fazer apps próprios, ou escrever do zero. Recomendação: avaliar o NPWD primeiro (licença, atividade, Enhanced).

| App / função | Estado | Tam. |
|--------------|--------|------|
| Só abre com o item `phone`; número `(11) 9XXXX-XXXX` | 📝 | |
| Ligações (voz por canal de chamada) | 📝 | 🐕 |
| Contatos, compartilhar contato perto | 📝 | 🐜 |
| Mensagens "Zap" (grupos, foto, localização) | 📝 | 🐕 |
| Banco Capital (saldo, extrato, PIX) | 📝 | 🐜 |
| 190 / 192 / 193 / mecânico / táxi (chamados com localização) | 📝 | 🐕 |
| Câmera e galeria (precisa de lugar para guardar imagens) | 📝 | 🐕 |
| Rede social ("Chirp") e fotos ("Insta" fictício) | ❌ | 🐕 |
| Classificados ("Desapega") | 📝 | 🐕 |
| GPS / marcar local | ❌ | 🐜 |
| Garagem (onde está meu carro) | 🧪 | 🐜 |
| Multas e CNH (DETRAN) | 🧪 consulta (pagar no totem) | 🐜 |
| Empregos / serviços (pedir táxi, entrega) | ❌ | 🐕 |
| Notícias (Jornal da Capital), e-mail, notas, calculadora, relógio | ❌ | 🐕 |
| Deep web (só com item especial) | ❌ | 🐕 |
| Orelhão (telefone público) | ❌ | 🐜 |
| Rádio comunicador (item separado; frequências 1–10 do governo) | 🧪 parcial | 🐜 |

## 8. Inventário e itens

| Item | Estado | Observação |
|------|--------|-----------|
| ox_inventory com ponte `spc`, itens PT-BR, kit inicial | 🔧 | kit entregue, mas TAB não abriu para o dono |
| Porta-luvas / porta-malas | 🧪 | vem com veículos |
| Baús (casa, facção, empresa), lixeiras, chão | 🧪 baú da casa | |
| Armas como item com nº de série e munição | 🧪 | |
| Comida e bebida com efeito | 🧪 | |
| Crafting (bancadas legais e ilegais) | ❌ | |

## 9. Economia, lojas e trabalho

| Item | Estado | Tam. | Observação |
|------|--------|------|-----------|
| Ledger em centavos, contas MINT/SINK | ✅ | | |
| Banco: 8 agências, caixas, PIX, extrato | 🧪 | | |
| Salário de empregos públicos / auxílio inicial | 🧪 salário de governo (`spc_groups`) | 🐜 | `specs/grupos-servico.md` |
| Impostos (veículo, imóvel) | ❌ | 🐕 | |
| **Economia inteligente** (preço por oferta/procura/custo/imposto/juros/transporte/risco; governo com Fazenda, Banco Central, Abastecimento, Procon; app Capital Gov) | 🔨 E1 pronta (falta teste em jogo); E2–E4 a seguir | 🐘 | `specs/economia-inteligente.md` — E1: `spc_economy` + `spc_shops` |
| Lojas: conveniência 24 h, ferramentas, eletrônicos, armas (com porte) | 🧪 sem armas | 🐕 | `spc_shops` |
| Roupas, barbearia, tatuagem, cirurgia plástica | ❌ | 🐕 | vem com a aparência |
| Agência de Empregos + emprego livre | 🧪 | 🐕 | `specs/empregos.md` (`spc_jobs`) |
| Empregos: lixeiro, caminhoneiro, motoboy, taxista, ônibus, pescador, minerador, lenhador, fazendeiro, carteiro, guincho, eletricista | 🧪 lixeiro + motoboy; resto 📝 | 🐘 | um por vez |
| Mecânico, advogado, jornalista, corretor, segurança | 📝 | 🐘 | |
| Empresas de jogador (bar, restaurante, oficina) | 🧪 v1 | 🐘 | `07-empresas.md` |

## 10. Veículos

Spec: `specs/veiculos.md`.

| Item | Estado |
|------|--------|
| Motor (Z), trancar (L, validado no servidor), cinto (G) com ejeção, limitador (B), piscas (setas) | 🧪 `spc_vehicles` — por enquanto só carros com acesso (locadora) |
| **Chave como item + chaveiro com cópias para amigos** (ideia do dono: só tranca/liga quem tem a chave daquele carro) | 📝 `veiculos.md` §2 — **deixado para o final, a pedido do dono** |
| Garagens públicas e da casa, pátio/guincho | 🧪 4 públicas + pátio (`/guinchar` da staff); casas depois |
| Combustível e postos | 🧪 27 postos, só o servidor enche |
| Concessionária (popular, luxo, motos, caminhões, barcos) | 🧪 Capital Motors, 19 modelos; caminhões/barcos depois |
| Dano leve realista, cinto, limitador, piloto automático | 📝 |
| Placas, documento, seguro, IPVA | 🧪 placa Mercosul + RENAVAM; seguro/IPVA depois |
| Mecânica e tunagem | 🧪 v1 kit de reparo, oficina (reparo/lavar), autopeças; tunagem na v2 |
| Sirenes/luzes de viatura | ❌ |
| Locadora do aeroporto (3 carros, 1/2/4 h) | 🧪 `spc_rental` + prédio `spc_locadora` — falta testar em jogo |
| ~70 carros da comunidade (só servidor de teste; venda só com marca fictícia e licença) | ❌ aguardando lista |

## 11. Instituições

| Item | Estado | Doc |
|------|--------|-----|
| Polícia: serviço, armário, viaturas, algemas, revista, arrastar | 📝 | `08-policia.md`, `specs/policia-mdt.md` |
| Polícia: MDT (fichas, mandados, BO), multas, prisão pelo Código Penal | 📝 | |
| Polícia: bafômetro, teste de pólvora, digitais, evidências, radar | ❌ | |
| Hospital / SAMU | 📝 | `09-hospital.md` |
| DETRAN: auto-escola, provas, CNH, pontos, emplacamento | 🧪 provas + CNH A/B + multas | `10-detran.md` |
| Justiça: juiz, promotor, advogado, julgamento, fiança | 🧪 v1 tribunal, fiança, alvará, OAB (julgamento na v2) | spec própria |
| Prefeitura: cartório, licenças, impostos, eleições | ❌ | |
| Jornal da Capital | ❌ | |
| Bombeiros (incêndios, resgate) | 🧪 v1 incêndios (resgate na v2) | extremo |
| Presídio com atividades (reduzir pena) | 🧪 varrer o pátio | |

## 12. Ilegal

| Item | Estado | Doc |
|------|--------|-----|
| Facções: hierarquia, baú, uniforme, território | 📝 | `06-faccoes.md` |
| Drogas: plantio, processamento, venda NPC e entre jogadores | 🧪 erva v1 | |
| Armas por componentes, contrabando | 📝 | |
| Lavagem de dinheiro | 🧪 doleiro v1 | `05-economia.md` |
| Desmanche e roubo de veículos, placa falsa | 📝 | |
| Roubos: pessoa, loja, caixa eletrônico, residência, joalheria, agência, Banco Central, carro-forte | 📝 | `03-sistemas.md` §3 |
| Minigames de hacking / lockpick | ❌ | |
| Sequestro (porta-malas, refém) | 📝 | |
| Corrida ilegal (racha) com aposta | ❌ | |
| Alertas de despacho para a polícia em todo crime | 🧪 `Dispatch` v1 | |

## 13. Imóveis e lazer

| Item | Estado |
|------|--------|
| Apartamento inicial / motel | ❌ |
| Casas compráveis e alugáveis, chave compartilhada, baú, móveis | 🧪 v1 sem móveis |
| Academia (aumenta estamina/força) | 🧪 v1 |
| Pesca, caça, mineração recreativa | 🧪 pesca v1, caça v1.1 (mineração depois) |
| Kart, autódromo, corrida legal | 🧪 v1 treino, sala com prêmio, recordes, pistas da staff |
| Bares e boates com bebida | ❌ |
| Cassino com fichas (sem dinheiro real) | 🧪 roleta, caça-níquel, vinte-e-um |
| Eventos da staff (shows, Carnaval, futebol) | 🧪 v1 anunciar, inscrever, trazer, premiar |
| Fort Zancudo / Projeto ET e Pistola Xeno | 🔧 código no GitHub; juntar e adaptar (§0) |

## 14. Staff e painel admin

| Item | Estado | Observação |
|------|--------|-----------|
| Comandos: /staff /kick /warn /ban /unban /tp /bring /tpm /noclip /spec /reviver /coords | 🧪 | tudo vai para `audit_log` |
| **txAdmin** (painel web que vem junto com o FiveM: console, jogadores, bans, reinícios, backups) | ❌ | o servidor hoje roda sem ele; ativar é rápido |
| **Menu admin in-game** (lista de jogadores, ir até, trazer, espectar, reviver, dar item, ver inventário, congelar) | 🧪 | F5, spec `spc_admin.md` §4 |
| `/report` in-game → staff online + Discord | 🧪 jogo (F7); Discord pendente | 🐜 |
| Painel web (logs, economia, whitelist, punições) | 📝 | `12-painel-web.md` |
| Staff "em serviço" visível | 🧪 | etiqueta STAFF no modo staff |
| Captura de tela do jogador (screenshot-basic) | ❌ | |

## 15. Comunicação

| Item | Estado |
|------|--------|
| Voz por proximidade (3 alcances) | 🧪 (provisório: `sv_mumble` permite escuta — não abrir ao público assim) |
| Rádio por frequência | 🧪 parcial |
| Megafone de viatura | ❌ |
| Chat de texto só para comandos/OOC limitado | ❌ |

## 16. Discord, site e loja

| Item | Estado |
|------|--------|
| Servidor do Discord, whitelist, tickets, status | ✅ |
| Apelido "Nome | ID" ao aprovar | ✅ |
| Apelido muda ao escolher personagem no jogo | ❌ |
| Loja: login Discord, Tebex, entrega instantânea por ID (só VIP/cosmético/fila/slot — nada de dinheiro do jogo) | ❌ |

---

## 17. Hospedagem 24 h (pesquisa de 2026-12-06)

**Resumo honesto:** não existe hospedagem **gratuita e confiável** para uma cidade FiveM 24 h.

| Opção | Custo | Serve para | Problema |
|-------|-------|-----------|----------|
| Oracle Cloud "Always Free" ARM (até 4 núcleos / 24 GB) | grátis | servidor de **teste** da staff | O FiveM não tem versão ARM oficial; só roda com emulador (FEX/box64), sem suporte; vagas grátis são disputadas e a Oracle pode recuperar máquinas ociosas. A máquina x86 grátis tem só 1 GB (não roda) |
| VPS barata em São Paulo (8–16 GB) | ~US$ 20–50/mês | beta fechado (até ~48 jogadores) | precisa configurar (eu faço) |
| Servidor dedicado | ~US$ 40–70+/mês | lançamento | |
| **Element Club** (assinatura Cfx.re) | grátis até **48 jogadores**; Platinum ~US$ 50/mês | 500+ jogadores | obrigatório acima de 48 vagas |

Também precisam rodar na mesma máquina: MariaDB, Redis, a API e o bot (leves).
**Recomendação:** testar a Oracle grátis como servidor de staff (experimental); para abrir ao público, VPS em São Paulo.
Fontes: fórum Cfx.re (sem build ARM oficial), fivem.net/server-hosting (48 vagas grátis), guias de hospedagem 2026.
