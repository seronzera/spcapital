# Spec: Servidor do Discord e Prova de Whitelist

**Status:** APROVADO (dono, 2026-12-05) · **Versão:** 1.0 · **Dono:** Dev Web · **Fase:** F1 · **Prioridade:** P0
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
  → FORMULÁRIO (modal): idade, experiência em RP, nome do personagem, história do personagem
  → Candidatura `pending` + cartão em #revisão-whitelist (nota, essenciais, erros, respostas, ID do jogo)
       e cargo "Em análise"
  → ADMIN clica Aprovar → conta do jogo `approved` (pelo discord_id) + `account.refresh` → entra sem reinício;
       cargo "Cidadão", DM com o ID liberado, aviso em #resultado
     ADMIN clica Reprovar (motivo) → espera 7 dias, DM com o motivo
```

O jogador **não precisa informar o ID**: a conta do jogo é ligada ao Discord na primeira tentativa de conexão
(`accounts.discord_id`). Se ele fizer a whitelist antes de tentar entrar, a aprovação cria a conta já `approved`.
`/liberar id` continua existindo como atalho manual da staff.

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

Idempotente: procura por **nome**; cria só o que falta; atualiza permissões e as mensagens do bot.
Grava os IDs que o bot usa no `.env` do bot. `@everyone` faz o papel de **Visitante**.

**Cargos** (de cima para baixo): Diretoria, Head, Dev, Admin, Moderador, Helper, Streamer, Apoiador Ouro/Prata/Bronze,
PMC, PCiv, Hospital, DETRAN, Justiça, Prefeitura, Cidadão, Em análise, Suspenso.
Cargos de staff no Discord só dão **visão dos canais**; o poder de aprovar vem da tabela `staff` do banco
(API confere a cada clique).

| Categoria | Canais | Quem vê / escreve |
|-----------|--------|-------------------|
| 📢 INFORMAÇÕES | boas-vindas, regras, código-penal, anúncios, changelog, status-servidor, faq | todos leem; só staff escreve |
| 🎫 WHITELIST | como-entrar, formulário, resultado | todos leem; ninguém escreve (bot publica) |
| 🆘 SUPORTE | abrir-ticket | todos leem (tickets por bot: fase seguinte) |
| 💬 COMUNIDADE | geral, mídia, clips, sugestões, off-topic | Cidadão e staff |
| 🏙️ CIDADE | jornal-da-capital, classificados, eventos | Cidadão lê; staff escreve em eventos |
| 🚓 INSTITUIÇÕES | pmc, pciv, hospital, detran, justiça, prefeitura | só o cargo da instituição + staff |
| 🏴 ORGANIZAÇÕES | (vazia: canal por facção/empresa aprovada) | staff |
| 🎙️ VOZ | Lobby, Eventos, Suporte | Cidadão e staff |
| 🛡️ STAFF | staff-chat, revisão-whitelist, punições, logs-admin, alertas-anticheat, alertas-economia | só staff |

Cargo **Suspenso** perde acesso a COMUNIDADE, CIDADE e VOZ (negação explícita).
Mensagens publicadas: boas-vindas, Regulamento Geral (de `docs/sp-capital-rp/publico/regulamento-geral.md`,
uma mensagem por seção), Código Penal (de `publico/codigo-penal.md`), como-entrar, FAQ, abrir-ticket e o botão da whitelist.

## 5. Critérios de aceite
1. `npm run setup` num servidor vazio cria tudo; rodar de novo não duplica nada.
2. Jogador faz prova + formulário; admin aprova; jogador entra no jogo sem reinício e recebe o cargo Cidadão.
3. Prova com tempo esgotado bloqueia por 1 h; reprovação por nota, por 24 h; ≥ 2 essenciais erradas reprovam mesmo com 8 acertos.
4. Responder fora de ordem/prazo ou sessão de outro Discord é recusado.
5. Clique de Aprovar de quem não está na tabela `staff` é recusado.
6. Testes da API (prova) contra MariaDB e Redis reais; testes unitários da correção e do sorteio.
