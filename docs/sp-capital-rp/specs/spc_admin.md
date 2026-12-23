# Spec: `spc_admin` — Ferramentas de Staff no Jogo

**Status:** APROVADO · **Versão:** 1.1 (painel F5 e /report: 2026-12-06, Etapa 4 do Plano Mestre) · **Dono:** Lead Dev + Head de Staff · **Fase:** F1 · **Prioridade:** P0

## 1. Princípios
- Toda ação exige permissão (`exports.spc_core:HasPermission`) **verificada no servidor**.
- Toda ação é gravada em `audit_log` (MariaDB) **e** em `spc_logs` (`admin.*`).
- Ações que afetam outro jogador exigem **motivo** (mín. 5 caracteres).
- Staff precisa estar **em modo staff** (`/staff`) para usar noclip, invisibilidade e teleporte; o modo staff
  aparece para outros staff (state bag `staffMode`) e é logado.

## 2. Comandos
| Comando | Permissão | Efeito |
|---------|-----------|--------|
| `/staff` | `players.read` | Liga/desliga modo staff |
| `/kick <id> <motivo>` | `players.kick` | Derruba |
| `/warn <id> <pontos 1-3> <motivo>` | `warnings.write` | Advertência (expira em 60 dias) |
| `/ban <id> <horas \| perm> <motivo>` | `bans.temp` (até 72 h) / `bans.write` (qualquer, inclusive permanente) | Grava `bans` + todos os identificadores do jogador em `ban_identifiers`, derruba |
| `/unban <banId> <motivo>` | `bans.write` | Define `revoked_at` |
| `/tp <id>` · `/bring <id>` · `/tpm` (marcador) | `players.teleport` | Teleporte (só em modo staff) |
| `/noclip` | `players.teleport` | Alterna noclip (cliente, só em modo staff) |
| `/spec <id>` | `players.spectate` | Observa o jogador (servidor fornece coordenadas; cliente usa *routing* do OneSync) |
| `/reviver <id>` | `players.revive` | Evento `spc_admin:revive` (o sistema de hospital tratará; até lá, ressuscita o ped) |
| `/coords` | `players.read` | Mostra coordenadas (útil para mapeamento) |

### Comandos novos (v1.1)
| Comando | Permissão | Efeito |
|---------|-----------|--------|
| `/painel` (**F5**) | `players.read` | Abre o painel da staff (§4) |
| `/congelar <id>` | `players.freeze` (mod) | Congela/descongela o jogador |
| `/curar <id>` | `players.revive` | Vida e colete cheios, tira ferimentos (não levanta caído: use `/reviver`) |
| `/inventario <id>` | `inventory.read` (admin) | Abre o inventário do jogador (ox_inventory) |
| `/daritem <id> <item> <qtd> <motivo>` | `items.give` (head) | Cria item; nunca `money`/`dirty_money` (dinheiro só pelo ledger) |
| `/dardinheiro <id> <reais> <motivo>` | `economy.manage` (head) | Deposita no banco do jogador via ledger (`MINT_STAFF`), até R$ 1.000.000 por vez. Pode ser para qualquer um, inclusive a própria staff (decisão do dono, 23/12); tudo fica na auditoria |
| `/anuncio <texto>` | `server.announce` (admin) | Aviso para toda a cidade (10 s na tela) |
| `/report <texto>` (**F7**) | todos | Pede ajuda à staff (§5) |
| `/reports` | `tickets.handle` | Lista os reports abertos |

## 3. Regras de ban
- Duração: `perm` ou 1–8760 horas. Moderador (`bans.temp`) limitado a 72 h.
- Identificadores gravados: todos os `license`, `license2`, `discord`, `fivem`, `steam` do jogador no momento
  do ban, mais os *tokens* de hardware (`GetPlayerTokens`) — gravados como `token:<valor>`.
- O `spc_core` passa a verificar também os tokens na conexão.
- Staff não pode banir papel igual ou superior ao seu.

## 4. Painel da staff (F5)
- Menu do ox_lib, aberto só se o servidor confirmar `players.read`. Mostra: modo staff (liga/desliga), noclip, ir ao
  marcador, reports abertos, anúncio, e a **lista de jogadores online** (ID, nome do personagem, ping).
- Escolher um jogador abre as ações: ir até, trazer, espectar, reviver, curar, congelar, ver inventário, dar item,
  dar dinheiro, advertir, kick, ban. Cada ação **chama o mesmo comando** (o servidor confere permissão, modo staff,
  motivo e hierarquia de novo). Ações que exigem motivo abrem uma caixa de texto.
- Staff em modo staff aparece com a etiqueta **STAFF** sobre a cabeça para quem está a até 25 m (transparência para
  os jogadores; sem modo invisível na v1.1).

## 5. /report
- Texto de 5 a 200 caracteres; 1 report aberto por jogador; 1 a cada 2 min. Guardado em memória (some no reinício) e
  no log (`admin.report_*`).
- Toda staff online com `tickets.handle` recebe aviso com o ID e o texto. Em `/reports` ou no painel: **Atender**
  (marca quem atendeu, avisa o jogador e leva o staff até ele, se estiver em modo staff) e **Fechar**.
- Evento `report.created` publicado pelo `spc_bridge` (Redis `spc:evt`). **Pendente:** o bot do Discord ainda não
  ouve esse canal; quando ouvir, posta no canal da staff.

## 6. Critérios de aceite
1. Comando sem permissão é recusado e logado como `permission.denied`.
2. Ban grava todos os identificadores e impede a reconexão (inclusive com outra conta Discord no mesmo PC).
3. Toda ação aparece em `audit_log` com antes/depois quando aplicável.
4. Painel só abre para staff; cada botão passa pelas mesmas checagens do comando.
5. `/daritem` recusa `money`/`dirty_money`; `/dardinheiro` passa pelo ledger.
