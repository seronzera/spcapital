# Spec: Whitelist e Fila (`spc_queue` + bot)

**Status:** APROVADO · **Versão:** 1.1 · **Dono:** Lead Dev + Dev Web · **Revisores:** CTO, Head de Staff
**Fase:** F1 (whitelist) / F3 (fila com prioridade) · **Prioridade:** P0

## 1. Whitelist (fonte da verdade: banco)

1. O bot aplica a **prova** (v1.2, [discord-servidor-e-prova.md](discord-servidor-e-prova.md)) e, se aprovada, coleta o
   formulário e grava `whitelist_applications` (`pending`).
2. Admin revisa o cartão no Discord → `approved` ou `rejected` (a entrevista por voz `interview` é opcional, fora do bot).
3. Na aprovação, a API cria/atualiza `accounts` (`discord_id`, `whitelist_status = 'approved'`) e publica o
   comando `account.refresh` para o jogo. O bot dá o cargo `Cidadão`.
4. O servidor de jogo **nunca** consulta a API do Discord: só o banco (com cache do `spc_core`).

Estados de `whitelist_applications.status`: `pending → interview → approved | rejected`.
Reprovação: nova tentativa liberada após 7 dias (`retry_after`).

## 1.1 Liberação por ID (modo rápido, v1.1)

Fluxo alternativo, compatível com o formulário (os dois podem estar ativos):

1. Jogador sem conta tenta entrar → o `spc_core` cria `accounts` com `whitelist_status = 'pending'`
   (com `discord_id` e `license`) e recusa a conexão mostrando **"Seu ID: N"** e o canal de liberação.
   Conta `pending` que tenta de novo vê o mesmo ID (nenhuma conta nova é criada).
2. Staff com `whitelist.review` usa `/liberar id:N` no Discord.
3. Bot → `POST /v1/whitelist/accounts/:id/approve` → conta `approved` (candidaturas abertas do mesmo Discord
   também são marcadas `approved`), auditoria e `account.refresh`. O bot dá o cargo `Cidadão` e avisa por DM.
4. `/negar id:N motivo` marca a conta como `rejected` (a próxima conexão mostra "reprovada"); `/wl id:N` mostra
   dono, status e data de criação.

Regras: só contas `pending` ou `rejected` podem ser liberadas (`suspended` exige revisão manual pelo painel);
o ID é o `accounts.id`, sequencial e sem dado pessoal.

## 2. Fila (F3, antes do beta de 250 jogadores)

- Implementada nos *deferrals*, **depois** das verificações do `spc_core` (ban/whitelist).
- Ordem: `accounts.priority` (0–100) desc, depois horário de entrada na fila.
- Fontes de prioridade (a maior vale, não somam): staff 100, instituições em escala do dia 60,
  apoiador (Tebex) 10–30, padrão 0.
- **Anti-abuso:** prioridade de apoiador nunca passa à frente de instituições; reconexão em até 5 min após
  queda mantém a posição ("graça de reconexão").
- Cartão adaptativo mostra posição, tempo estimado e botão do Discord.
- Slots reservados: 16 para staff e emergência (não entram na fila pública).

## 3. Critérios de aceite
1. Jogador aprovado no painel consegue entrar em até 10 s após a aprovação (sem reiniciar o servidor).
2. Jogador reprovado ou suspenso é derrubado ao receber `account.refresh`.
3. (F3) Com servidor cheio, a ordem da fila respeita prioridade e graça de reconexão.
