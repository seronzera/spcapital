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

## 0. Onde estamos agora (plano de organização, 2026-12-22)

**Situação:** as etapas 1 a 10 têm a v1 em código, mas quase nada foi testado em jogo.
**Regra:** uma fase por vez. **Sistema novo só depois da Fase 2.** Problema achado no teste entra na fila da Fase 2.
**Estado:** em andamento. Junção e Fase 1B prontas no PC (falta conferir no jogo); próximo passo: push com OK do dono.

### Fase 1 — Fechar o que ficou aberto
- [ ] Ligar banco (Docker), API, bot e servidor
- [ ] Espelho da locadora: já está no servidor e commitado; falta ver no jogo
- [ ] Parede invisível ao lado da locadora — **dono:** encostar e digitar `/pos`
- [ ] Foto da passarela — **dono:** dizer qual era o problema
- [x] **Juntar com o GitHub** (antes do push): o GitHub ganhou o Fort Zancudo, a Pistola Xeno e o `GUIA-COMPLETO.md`
      (commit `5ba6ae9`) enquanto o PC seguiu outro caminho. Detalhes em "Fort Zancudo" logo abaixo das fases
- [ ] Push dos commits locais — **dono:** autorizar. Nunca com `--force` (apagaria o Zancudo do GitHub)

**Pronto quando:** não sobrar nada pela metade e o código estiver no GitHub.

### Fase 1B — Segurança e dinheiro (antes dos testes; achado na conversa com o outro chat, 2026-12-22)
- [x] **Trapaceiro pode virar policial ou médico, se soltar das algemas ou zerar a fome.** O servidor lê de volta state bags que o cliente
      consegue alterar (`sv_stateBagStrictMode` está desligado por causa do pma-voice, que escreve state bags no cliente).
      Correção: a verdade fica em memória no servidor; o state bag só é escrito para os clientes verem
  - `duty`: polícia, hospital, bombeiros, justiça, crime, celular, imóveis → usar `spc_groups:GetDuty`
  - `handcuffed`, `downed`, `jailed`: polícia, celular, eventos, spawn, admin → exports de `spc_police`/`spc_ems`
  - `status`, `drunk`, `staffMode`, `jailMinutes`: `spc_core/persistence.lua` e `spc_needs`
  - Conferir também os state bags de veículo (`fuel`, `spc_vid`)
- [x] **Compra em loja com dinheiro vivo falha sempre** (visto no código, falta confirmar no jogo): `spc_economy` lança
      `CASH_VAULT` → `SINK_SHOP`, que o ledger recusa. O dinheiro é devolvido e a compra não sai. Mesma correção do item abaixo;
      o estorno (`SINK_SHOP` → `CASH_VAULT`) também precisa ser aceito
- [x] **Dinheiro vivo que sai sem lançamento:** lockpick e espécie perdida ao morrer. O ledger hoje recusa conta de sistema →
      conta de sistema; liberar **só** `CASH_VAULT` → `SINK_*`, com teste e spec, e lançar os dois casos
  - **Regra combinada com o outro chat:** permitido `CASH_VAULT` → `SINK_*`; permitido `SINK_*` → `CASH_VAULT` só como estorno,
    com `ref` da transação original; qualquer outro sistema → sistema continua proibido
  - Estorno conta como sink **negativo** em `flows()` (hoje não é descontado nem no cartão)
  - Motivo do estorno com um ponto só (`shop.refund`): o ledger recusa dois pontos
  - Já existe estorno em uso (loja e locadora): conferir desde já que ele, **somado aos estornos anteriores da mesma
    transação**, não passa do valor original. O da loja precisa apontar para a transação (hoje aponta para a loja)
  - Corrida: devolver a inscrição como estorno de `SINK_FEE` (hoje sai de `MINT_EVENT` e infla os dois lados)
  - Relatórios: tirar `CASH_VAULT` do `mint_sink_daily.sql` e criar `cash_in_circulation.sql`
  - Mudar junto: `test_ledger_core.lua` e `specs/ledger.md` (§2, §3 e §6)
- [x] Regerar `packages/shared/permissions.json` (faltam 4 permissões) e corrigir a contagem de testes no `ESTADO-ATUAL.md`
- [x] Testes de integração (53) e da API (24) com o banco ligado, antes do push

### Fase 2 — Testar no jogo (uma rodada por vez; conserta antes de passar para a próxima)
- [ ] Rodada 1 — Entrar: criar personagem, HUD, TAB, comer/beber, F9, emotes
- [ ] Rodada 2 — Telas: celular, banco/PIX, menus (conferir se abrem em qualquer PC)
- [ ] Rodada 3 — Carros: locadora, concessionária, garagem, posto, pátio, mecânica
- [ ] Rodada 4 — Trabalho: agência, entregador, gari, empresas, imóveis
- [ ] Rodada 5 — Serviços: hospital, polícia, DETRAN, justiça, bombeiros (2 jogadores)
- [ ] Rodada 6 — Ilegal e lazer: erva, roubo a loja, doleiro, pesca, caça, academia, cassino, corridas
- [ ] Rodada 7 — Staff: painel F5, /report F7, eventos

**Pronto quando:** cada etapa testada virar ✅ na tabela abaixo.

### Fase 3 — Completar a cidade (uma spec por vez, nesta ordem)
0. **Fort Zancudo / Projeto ET + Pistola Xeno** (código já existe: adaptar, testar e ligar — ver abaixo)
1. Mais empregos e salário de governo
2. Porte de arma
3. Facções, armas e desmanche
4. Portas trancadas (ox_doorlock — pedir confirmação antes de instalar)
5. Barbearia e tatuagem
6. Impostos e economia E2–E4
7. Espelho com reflexo de verdade (banheiro vira interior/MLO)
8. Lista de carros — **dono:** enviar
9. Chave do carro como item + chaveiro (por último, pedido do dono)

### Fase 4 — Preparar para abrir
- [ ] Hospedagem 24 h — **dono:** decidir (§17)
- [ ] txAdmin, backup e reinício automático
- [ ] Anticheat e fila de entrada
- [ ] /report no Discord
- [ ] Limpeza: remover `spc_devcam` e `/pos`, trocar o token do bot, corrigir `sv_mumble`
- [ ] Beta fechado com poucas pessoas

### Fase 5 — Lançamento
- [ ] Abrir ao público; depois, loja do site

### Fort Zancudo / Projeto ET (`spc_zancudo` + `spc_xeno`)
Veio do GitHub (zip conferido em 2026-12-22). Spec aprovada: `specs/fort-zancudo-projeto-et.md` (chega junto com a junção).
**O que é:** base militar viva, 10 pistas pela cidade, escotilha secreta, subsolo com alienígenas, alarme e perseguição
5 estrelas, captura e interrogatório de 3 noites (12 min, só áudio) com resgate de R$ 100.000.

**A. Juntar o código (Fase 1)** — os dois recursos entram **desligados** (sem `ensure`)
- [ ] Resolver conflitos: `ESTADO-ATUAL.md` (3) e `tests/lua/run.lua` (1); os outros arquivos juntam sozinhos
- [x] Renomear a migração `0004_zancudo.sql` → `0015_zancudo.sql` (já temos uma 0004)
- [ ] Atualizar o `GUIA-COMPLETO.md`, que não conhece os sistemas feitos no PC
- [ ] Rodar todos os testes dos dois lados

**Respostas do outro chat (2026-12-22):** tudo dele já está no GitHub e ele não mexe na branch até o dono avisar.
Nada rodou num FiveM de verdade; só testes automáticos.

**Divisão proposta (falta o dono confirmar):** PC = junção, `game/resources`, mapas, migrações e testes no jogo.
Nuvem, em branch própria depois da junção = testes de integração (começando por dinheiro), worker das partições do ledger
(prazo: 2027-03), `GUIA-COMPLETO.md` e `--gen9` no `cwconvert`. Próxima migração livre: 0016.

**B. Adaptar aos sistemas atuais (Fase 3)**

*Primeiro — decide se o resto vale:*
- [ ] **Arma no formato certo:** `w_pi_xeno.ydr/.ytd` estão em Legacy (Gen8) e nosso servidor é Enhanced. Gerar em Gen9
      (opção `--gen9` no `cwconvert`, nunca testada, ou pelo Blender/Sollumz, que já usamos na locadora)
- [ ] Conferir se existem: nave (`p_spinning_anus_s`), caixão, bancada, capelão, continência, bilhar, sirene, `PlayPain`,
      sets do bunker, som da arma e o hash da marcha (`0x7D8F4411`, de memória). Trocar o que não existir

*Ninguém pode ficar preso:*
- [ ] **Tela preta para sempre:** o `spc_ems:Kill` foi palpite e não existe aqui. O fim do interrogatório passa a **sempre**
      devolver tela e controle; o `spc_ems` cuida só do estado (caído → socorro ou hospital)
- [ ] **Resgate sem NUI:** aviso e confirmação desenhados pelo jogo. Sons continuam em NUI: se falhar, só fica sem som
- [ ] Bloquear a captura de quem está caído, preso, algemado, na autoescola, em corrida ou em evento
      (instância diferente de 0 cobre autoescola, corrida e imóvel; evento precisa de flag). Em veículo: tirar do carro antes
- [ ] Encerrar nave, guardas e perseguidores se o jogador morrer ou cair do servidor

*Segurança e desempenho:*
- [ ] Servidor conferir mais: avistamento só no subsolo; captor `alien` só no subsolo ou com a nave ativa; morte de soldado
      confere a distância até aquele soldado (hoje um trapaceiro dispara alarme e funeral para todos)
- [ ] Instâncias: 5000 + ID → 40000 + ID (só `BucketBase` no config)
- [ ] Caças recebem ordem a cada segundo: medir e espaçar
- [ ] Instalar a sobreposição `weapons.lua` do ox_inventory e aplicar a migração 0015

**C. Testar no jogo e só então ligar**
- [ ] **Todas as coordenadas** foram postas de memória. Mais confiáveis: portão, soltura, hospital e interior do bunker.
      Chute: centro da base, escotilha, 10 pistas, estande, hangar, torre, funeral, sala, bilhar e bancada
- [ ] Escotilha e panfletos ainda não têm objeto visível
- [ ] Pistola Xeno: tamanho (~36 cm, grande), posição na mão, boca do cano, recarga, raio, levitação e som
- [ ] Perseguição com 2 jogadores; peso no cliente

**D. Decisões do dono**
- [ ] A Pistola Xeno é só dos alienígenas (como está hoje) ou jogador também pode ter?
- [ ] Manter o aviso "[E] pagar R$ 100.000" por 10 s em cada noite? (o pedido original era só tela preta e "(tortura)")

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
