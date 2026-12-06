# Spec: Servidor do Discord e Prova de Whitelist

**Status:** APROVADO (dono, 2026-12-05) · **Versão:** 1.1 · **Dono:** Dev Web · **Fase:** F1 · **Prioridade:** P0
**Complementa:** [api-e-bot-whitelist.md](api-e-bot-whitelist.md) (v1.2), [fila-whitelist.md](fila-whitelist.md), [11-discord.md](../11-discord.md)

## 1. Objetivo
1. Montar o servidor do Discord (cargos, canais, permissões, regras publicadas) **por script**, de forma repetível.
2. Trocar o formulário dissertativo por **prova de múltipla escolha corrigida pela API** + formulário curto,
   com aprovação final de um admin e **liberação automática** da conta do jogo.

## 2. Fluxo da whitelist (v1.2)

```
Jogador clica "Fazer whitelist" (#formulário)
  → API verifica se pode (não aprovado, sem pedido aberto, fora de espera)
  → PROVA: 10 perguntas, uma por vez (botões A–D), mensagem visível só para ele
       ├─ tempo esgotado (3 min na pergunta ou 15 min no total) → espera 1 h
       ├─ < 8 acertos ou > 1 essencial errada                    → reprovado, espera 24 h
       └─ passou → botão "Preencher formulário" (válido por 30 min)
  → FORMULÁRIO (modal): idade, experiência em RP, nome e sobrenome do personagem, história do personagem
  → Candidatura `pending` + cartão em #revisão-whitelist (nota, essenciais, erros, respostas, ID do jogo)
       e cargo "Em análise"
  → ADMIN clica Aprovar → conta do jogo `approved` (pelo discord_id) + `account.refresh` → entra sem reinício;
       cargo "Cidadão", apelido "Nome | ID", DM com o ID liberado, aviso em #aprovados
     ADMIN clica Reprovar (motivo) → espera 7 dias, DM com o motivo
```

O jogador **não precisa informar o ID**: a conta do jogo é ligada ao Discord na primeira tentativa de conexão
(`accounts.discord_id`). Se ele fizer a whitelist antes de tentar entrar, a aprovação cria a conta já `approved`.
`/liberar id` continua existindo como atalho manual da staff.

**Apelido no Discord:** na aprovação o bot troca o apelido para **`Nome do Personagem | ID`** (ex.: `Rafael Duarte | 12`).
O nome vem do formulário, que exige **nome e sobrenome, só letras, 5–24 caracteres** (cabe no limite de 32 do Discord).
No `/liberar` (sem formulário) o bot mantém o nome atual e acrescenta `| ID`. O Discord não permite que bots mudem
o apelido do **dono do servidor**. Fase seguinte: atualizar o apelido quando o jogador escolher outro personagem
no jogo (evento `character.selected` do `spc_core` → Redis `spc:evt` → bot).

## 3. Prova

| Regra | Valor |
|-------|-------|
| Perguntas | 10 = **7 essenciais** (uma por tema, variação sorteada) + **3 gerais** sorteadas |
| Temas essenciais | amor à vida · RDM/VDM · metagaming · powergaming · combat logging · esquecimento pós-morte · cheats/bugs/venda por dinheiro real |
| Aprovação | **≥ 8 acertos** e **no máximo 1 essencial errada** |
| Tempo | 3 min por pergunta (a partir de quando ela aparece) e 15 min no total |
| Tempo esgotado | sessão `timeout`; nova tentativa em **1 h** |
| Reprovação na prova | sessão `failed`; nova tentativa em **24 h** |
| Formulário após passar | até **30 min**; depois disso a prova precisa ser refeita (sem espera) |
| Alternativas | 4 por pergunta, ordem embaralhada por sessão |
| Gabarito | só na API (`services/api/data/whitelist-quiz.json`); o bot nunca recebe a resposta certa |
| Banco | ≥ 2 variações por tema essencial e ≥ 15 gerais, todas baseadas no Regulamento Geral |

**Servidor autoritativo:** a API guarda a sessão (perguntas sorteadas, ordem, respostas, horários), confere prazo
e índice a cada resposta e corrige no final. Responder fora de ordem, fora do prazo ou numa sessão de outra
pessoa é recusado. Uma sessão por vez por Discord.

### 3.1 API (token de serviço, como as demais rotas)
| Rota | Uso |
|------|-----|
| `POST /v1/whitelist/quiz/start` `{discordId}` | Verifica elegibilidade; retoma a sessão em andamento ou cria nova; devolve a pergunta atual (texto, 4 alternativas, prazo) |
| `POST /v1/whitelist/quiz/:id/answer` `{discordId, index, choice}` | Grava a resposta; devolve a próxima pergunta, ou o resultado (`passed`/`failed` com nota) ou `timeout` |
| `GET /v1/whitelist/quiz/:id?discordId=` | Estado atual (usado pelo bot para avisar tempo esgotado) |
| `POST /v1/whitelist/applications` `{discordId, answers, quizSessionId}` | Exige sessão `passed`, do mesmo Discord, sem candidatura, terminada há ≤ 30 min. Guarda a nota |

Erros novos: `quiz_cooldown` (com `retryAfter` e `reason`: `failed`/`timeout`), `quiz_expired`, `quiz_required`,
`wrong_question`.

### 3.2 Banco (migração 0004)
- `whitelist_quiz_sessions`: `discord_id`, `questions` (JSON: id da pergunta + ordem das alternativas),
  `answers` (JSON), `current_index`, `question_shown_at`, `status` (`in_progress|passed|failed|timeout`),
  `score`, `essential_wrong`, `started_at`, `expires_at`, `finished_at`, `retry_after`, `application_id`.
- `whitelist_applications`: `quiz_session_id`, `quiz_score`, `quiz_essential_wrong`.

## 4. Servidor do Discord (script `npm run setup` em `apps/discord-bot`)

Idempotente: procura cada canal/categoria pelo **nome atual ou por um nome antigo** (`aliases` em `src/layout.ts`)
no servidor inteiro e **renomeia/move** em vez de duplicar. Grava os IDs que o bot usa no `.env` do bot.
`@everyone` faz o papel de **Visitante**. Visual: canais `emoji┊nome・parte`, categorias `emoji✦ NOME`.

**Modo Comunidade** do Discord é ativado pelo setup (obrigatório para fóruns): canal de regras = 📜┊regras,
avisos do Discord = 📂┊logs・admin (só staff).

**Permissões base do `@everyone`** (fixadas pelo setup): ver, ler histórico, escrever, reagir, links, anexos,
emojis externos, comandos de barra, voz (conectar/falar/transmitir), apelido e convite. **Sem** @everyone/@here,
sem criar threads, sem gerenciar nada. Quem vê/escreve em cada canal é decidido por sobrescrita no canal.

**Cargos** (de cima para baixo): Diretoria, Head, Dev, Admin, Moderador, Helper, Streamer, Booster, Apoiador Ouro/Prata/Bronze,
PMC, PCiv, Hospital, DETRAN, Justiça, Prefeitura, Cidadão, Em análise, Suspenso.
Cargos de staff no Discord só dão **visão dos canais**; o poder de aprovar whitelist vem da tabela `staff` do banco
(API confere a cada clique).

| Categoria | Canais (# texto · 🗨 fórum · 🔊 voz) | Quem vê / escreve |
|-----------|--------------------------------------|-------------------|
| (topo, sem categoria) | # ⚠️┊cuidado・golpes | todos leem |
| 💛✦ BEM-VINDO À SP CAPITAL | # bem・vindos, liberar・wl, connect, status・servidor, faq | todos leem; só bot/staff escrevem |
| 📢✦ IMPORTANTE | # avisos, anúncios, atualizações, regras, código・penal | todos leem; só staff escreve |
| 👑✦ STAFF SP CAPITAL | # seja・staff, aprovados | todos leem |
| 🚀✦ BENEFÍCIOS | # boosters, streamers, seja・vip (só cosméticos — Regulamento 8.1) | todos leem |
| 💬✦ COMUNIDADE | # geral, mídia, clips, off・topic · 🗨 sugestões | Cidadão vê e escreve (sugestão = 1 postagem) |
| 💀✦ ORGS E FACÇÕES | # recrutamento・facções, recrutamento・organizações | Cidadão vê e escreve |
| 💼✦ RECRUTAMENTOS | 🗨 polícia, hospital, detran, prefeitura | Cidadão lê; postagens da staff (trancadas) |
| 📰✦ JORNAL | # jornal・da・capital, eventos (Cidadão lê) · # classificados (Cidadão escreve) | Cidadão |
| 🚓✦ INSTITUIÇÕES | # 🔒┊pmc, pciv, hospital, detran, justiça, prefeitura | só o cargo da instituição + staff |
| 🧭✦ AJUDAS E COMANDOS | 🗨 comandos・rp, tutorial・empregos | Cidadão lê |
| 🆘✦ SUPORTE | # abrir・ticket (painel do bot) | todos leem |
| 🎫✦ TICKETS | canais criados pelo bot (§5) | autor do ticket + staff |
| 🔊✦ VOZ | 🔊 Lobby, Eventos, Suporte · ⏳ Aguardando suporte (público) | Cidadão; sala de espera aberta a todos |
| 🛡️✦ STAFF | # staff・chat, revisão・whitelist, punições, logs・admin, logs・tickets, alertas・anticheat, alertas・economia | só staff |

Canais **só de quem ainda não foi aprovado** (# liberar・wl e # connect) **somem ao ganhar o cargo Cidadão**
(negação do cargo Cidadão; a staff continua vendo).
Cargo **Suspenso** perde acesso a tudo que é de Cidadão (negação explícita). Ninguém além da staff cria threads.
Todo canal de texto/fórum tem conteúdo publicado (documentos públicos, textos do bot ou apresentação curta do canal);
fóruns recebem uma postagem por assunto, trancada. Os dados vêm dos documentos
([04-empregos](../04-empregos.md), [08-policia](../08-policia.md), [09-hospital](../09-hospital.md), [10-detran](../10-detran.md)).

**Auditoria:** `npm run audit` (só leitura) lista, canal a canal, o que o Visitante e o Cidadão veem/escrevem e aponta
cargo fora da staff com permissão perigosa, canal fora do layout, staff/instituição visível, visitante escrevendo,
@everyone liberado e membros criando threads. Os mesmos invariantes rodam como teste em `npm test`.

## 5. Tickets (bot)

Interface em **Components V2** do Discord (caixas com cor, seções com foto, separadores).

1. Painel em #🎫┊abrir・ticket: menu com **Dúvida · Denúncia · Bug · Revisão de punição · Doação · Facção/Empresa**.
2. Escolheu → formulário (descrição até 1000 caracteres; o **bot** exige no mínimo 10 e explica — o mínimo no
   próprio campo faz o Discord recusar com erro genérico) → canal privado em 🎫✦ TICKETS, nome `emoji・0007・usuário`,
   visível só para o autor e a staff. **Um ticket aberto por pessoa.** Número sequencial em `apps/discord-bot/data/tickets.json`.
3. Estado no tópico do canal: `ticket:<autor>:<tipo>:<abertoEm>:<número>:<atendente|->:<prioridade>` (formato antigo ainda lido).
4. **Cartão do ticket:** número e tipo, autor com foto, **ID na cidade** (rota interna da API `GET /v1/whitelist/accounts/by-discord/:id`,
   só token de serviço), idade da conta Discord, data de entrada no servidor, cargos, status (aguardando / em atendimento por X)
   e prioridade (🟢 baixa · 🔵 normal · 🟠 alta · 🔴 urgente — cor da caixa).
5. **Aviso à staff na abertura:** Dúvida e Bug avisam Helper e Moderador; Denúncia, Revisão, Doação e Facção/Empresa avisam Admin.
6. **Botões:** Assumir/Soltar · Chamar autor (DM com link) · Fechar · Fechar com motivo · Adicionar pessoa · Remover pessoa ·
   Transcrição (até agora) · menu de prioridade. Só a staff gerencia; autor ou staff fecham. Só quem assumiu (ou admin) solta.
7. **Ao fechar:** transcrição **HTML** com cara de Discord (texto de usuário escapado; imagens embutidas) vai para
   #🎫┊logs・tickets com resumo (autor, atendente, quem fechou, duração, mensagens, participantes, motivo) e por DM ao autor,
   com avaliação de 1 a 5 ⭐ (registrada nos logs). O canal é apagado 5 s depois. Abertura e "assumido" também vão para os logs.
8. Revisão de punição deve ser atendida por staff diferente de quem aplicou (regra de conduta, não forçada pelo bot).
9. Fase seguinte: transcrição salva no painel web (11-discord §5); fechamento automático por inatividade.

## 6. Status da cidade (bot)

1. A cada **60 s** o bot lê `<FIVEM_URL>/dynamic.json` (dado público do servidor FiveM, timeout 5 s).
2. Mantém **uma** mensagem fixa em #🟢┊status・servidor (editada, não reenviada): online/offline, jogadores X/Y,
   desde quando, como entrar e botão **Entrar na cidade** se `CONNECT_URL` (https, ex.: cfx.re/join) estiver configurado.
3. Presença do bot: “Assistindo X/Y na cidade” ou “cidade offline”.
4. Queda só é declarada após **2 falhas seguidas** (evita alarme em soluço); ao cair/voltar o bot posta um aviso
   no canal (apagado após 6 h).
5. `/status` responde com o último estado medido.

## 7. Critérios de aceite
1. `npm run setup` num servidor vazio cria tudo; rodar de novo não duplica nada.
2. Jogador faz prova + formulário; admin aprova; jogador entra no jogo sem reinício e recebe o cargo Cidadão.
3. Prova com tempo esgotado bloqueia por 1 h; reprovação por nota, por 24 h; ≥ 2 essenciais erradas reprovam mesmo com 8 acertos.
4. Responder fora de ordem/prazo ou sessão de outro Discord é recusado.
5. Clique de Aprovar de quem não está na tabela `staff` é recusado.
6. Testes da API (prova) contra MariaDB e Redis reais; testes unitários da correção e do sorteio.
7. Ticket: só autor + staff veem; segundo ticket do mesmo autor é recusado; ao fechar, a transcrição chega aos logs e à DM.
8. Status: derrubar o FiveM muda a mensagem para offline em até 2 min; religar volta para online.
9. `npm run audit` sem problemas depois do setup.
