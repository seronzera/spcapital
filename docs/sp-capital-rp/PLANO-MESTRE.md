# SP Capital RP — Plano Mestre (o mapa da cidade inteira)

**Criado em:** 2026-12-06 · **Atualizar sempre que um item mudar de estado.**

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

## 0. Onde estamos agora

- **Etapa atual:** 0 — fazer funcionar no jogo o que já existe.
- **Próximo passo:** testar no jogo com o F8 aberto (console) e me mandar os erros vermelhos: HUD, TAB, comer/beber.
- **Já pronto fora do jogo:** Discord completo (layout, whitelist, tickets, status), API, banco de dados, ledger.

## 1. Ordem das etapas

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
| 10 | **Lazer e extremos** | Academia, pesca, caça, corrida, cassino, eventos, bombeiros… | 🧪 v1: pesca, academia, cassino, bombeiros, corridas, caça, eventos da staff (testar no jogo) |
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
