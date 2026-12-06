# Spec: `spc_groups` — Grupos de governo, serviço e salário (v1)

**Status:** APROVADO (Etapa 7 do Plano Mestre) · **Versão:** 1.0 · Base: `04-empregos.md` §4, `05-economia.md`.

## 1. Grupos
| Grupo | Nome | Graus (0 → máx.) | Salário R$/h (grau 0 → máx.) | Ponto de serviço |
|-------|------|------------------|------------------------------|------------------|
| `pmc` | Polícia Militar da Capital | Recruta, Soldado, Cabo, Sargento, Tenente, Capitão, Coronel | 5.000 → 12.000 | Batalhão (`441,-982`) |
| `pciv` | Polícia Civil | Agente, Investigador, Escrivão, Delegado, Delegado-Geral | 5.500 → 12.000 | Batalhão |
| `prc` | Polícia Rodoviária da Capital | Agente, Inspetor, Chefe, Superintendente | 5.000 → 11.000 | Batalhão |
| `ems` | Hospital / SAMU | Estagiário, Socorrista, Enfermeiro, Médico, Cirurgião, Diretor | 5.500 → 13.000 | Recepção do Pillbox |
| `fire` | Bombeiros | Soldado, Cabo, Sargento, Tenente, Comandante | 5.000 → 11.000 | Quartel (`199,-1644`) |
| `detran` | DETRAN | Atendente, Examinador, Supervisor, Diretor | 4.500 → 9.000 | Pátio do DETRAN |
| `court` | Tribunal de Justiça | Escrivão, Defensor Público, Promotor, Juiz, Desembargador | 6.000 → 15.000 | Prefeitura (Rockford Hills) — ver `justica.md` |

- Salvo em `character_groups (citizenid, grp, grade)`; carregado ao entrar com o personagem (`SetGroup`).
- Staff com `orgs.manage` (head): `/setgrupo <id> <grupo> <grau>` contrata/promove; `/setgrupo <id> <grupo> -1`
  demite. Auditado em `audit_log` e no log.

## 2. Serviço
- `/servico` (ou ox_target no ponto) a até 30 m do ponto do grupo liga/desliga. Statebag do jogador `duty = <grupo>`.
- **Só quem está em serviço conta** como médico/polícia online (hospital, 190/192/193 do celular).
- Sair do jogo encerra o serviço.

## 3. Salário
- A cada 15 min em serviço: ¼ do salário/hora do grau, **pago pela conta do Governo** (`spc_economy`,
  `PayFromGovernment`, `salary.<grupo>`); se o Governo não tiver saldo, não paga e gera alerta (`economy.gov_broke`).
- **AFK**: sem se mover 10 min → aquele pagamento não sai.
- Máximo 8 h pagas por personagem por dia (contado em memória; zera no reinício — v1).

## 4. Critérios de aceite
1. Grupo continua após sair e voltar. 2. Salário só em serviço, pelo ledger, da conta do Governo.
3. Testes Lua do `groups_core` passando.
