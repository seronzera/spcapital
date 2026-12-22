# SP Capital RP — Estado Atual do Projeto

**Atualizado em:** 2026-12-22 · **Branch de trabalho:** `ccr-ba2247e0-kzpupq`
**Repositório:** https://github.com/seronzera/FCLegacykjl (antigo `dseronn-code/FCLegacykjl` — mesma conta, renomeada)

> Documento de passagem de bastão: quem abrir uma sessão nova (pessoa ou Claude) deve ler isto primeiro.
> Atualize este arquivo ao terminar cada etapa.

---

## 1. O que é o projeto

Cidade GTA RP (FiveM) ambientada numa São Paulo fictícia, para **500+ jogadores simultâneos**, roleplay sério,
economia controlada, instituições funcionais (polícia, hospital, DETRAN, justiça). Idioma: português (BR).

**Regra de ouro:** documentar antes de programar. Todo sistema tem spec aprovada em `docs/sp-capital-rp/specs/`
antes de virar código. Mudança de comportamento → atualizar a spec junto.

## 2. Onde está cada coisa

```
CLAUDE.md                          instruções para sessões do Claude Code
docs/sp-capital-rp/
  00..13-*.md                      14 documentos de design (aprovados v1.0)
  adr/                             decisões de arquitetura 0001–0010
  specs/                           specs de implementação (P0 da Fase 1 e Fase 2)
  publico/                         Código Penal (49 artigos) e Regulamento Geral
  ESTADO-ATUAL.md                  este arquivo
sp-capital-rp/
  game/resources/[spc-core]/       recursos FiveM (Lua; spc_bridge em JS)
  game/overlays/ox_inventory/      ponte "spc" + itens (instalar com infra/scripts/install-overlays.sh)
  game/server.cfg.example          configuração de referência do servidor
  services/api/                    API Fastify + TypeScript
  apps/discord-bot/                bot discord.js v14
  packages/db/migrations/          SQL versionado (0001–0004)
  packages/shared/                 penal-code.json e permissions.json (GERADOS — não editar à mão)
  infra/                           docker-compose de dev, config MariaDB, scripts
  tests/lua/                       testes unitários (Lua 5.4 puro)
  tests/integration/               Lua real do servidor (wasmoon) + FiveM/oxmysql simulados + MariaDB real
.github/workflows/spc-ci.yml       CI (ver pendências: não está iniciando no GitHub)
```

## 3. Stack e decisões principais

| Tema | Decisão |
|------|---------|
| Plataforma | FiveM + OneSync Infinity, `sv_entityLockdown strict` |
| Núcleo | Core próprio `spc_core` sobre `ox_lib`, `oxmysql`, `ox_inventory`, `ox_target` |
| Linguagens | Lua 5.4 no jogo; TypeScript (Node 22) na API e no bot |
| Banco | MariaDB 11 (InnoDB, utf8mb4, UTC). Dinheiro **em centavos** (`BIGINT`) |
| Mensageria | Redis 7: `spc:cmd` (comandos assinados HMAC), `spc:ack:<id>`, `spc:evt`, stream `spc:logs`, set `spc:online` |
| Voz | pma-voice |
| Dinheiro | Ledger de dupla entrada: toda movimentação passa por `exports.spc_core:Execute/Pay/Charge/Transfer`. Contas de sistema `MINT_*` (cria), `SINK_*` (destrói), `CASH_VAULT` (espécie) |
| Espécie | Item `money` do ox_inventory (1 unidade = R$ 1). `dirty_money` nunca entra no banco |
| Autoridade | Servidor decide tudo (dinheiro, itens, status, permissões). Cliente só exibe |
| Nomes | Tudo fictício (marcas, facções, órgãos). Prefixo de recursos `spc_` |

## 4. O que já existe (código + testes)

### Fase 0 — Documentação: ✅ concluída

### Fase 1 — Fundação: ✅ código concluído (falta boot real)
| Recurso | O que faz | Spec |
|---------|-----------|------|
| `spc_core` | Conexão (ban por license/discord/steam/fivem/**token de hardware**; whitelist; vínculo license↔discord); **conta pendente com "Seu ID: N"** para liberação por ID; personagens (2 slots, CPF fictício nunca válido pela regra real, RG, telefone `(11) 9XXXX-XXXX`, R$ 5.000 iniciais via ledger); permissões de staff com herança (`helper<mod<admin<head<dev<owner`); grupos; salvamento em lote a cada 5 min; comandos externos `player.kick`, `account.refresh` | `specs/spc_core.md`, `specs/ledger.md` |
| `spc_logs` | Logs em lote (2 s / 500), sem MariaDB | `specs/logs-e-bridge.md` |
| `spc_bridge` | Redis: comandos assinados (HMAC, anti-replay, prazo 30 s), ack, eventos, logs, jogadores online | `specs/logs-e-bridge.md` |
| `spc_admin` | `/staff`, `/kick`, `/warn`, `/ban` (horas ou `perm`; mod até 72 h; grava todos os identificadores + tokens), `/unban`, `/tp`, `/bring`, `/tpm`, `/noclip`, `/spec`, `/reviver`, `/coords`; tudo em `audit_log` | `specs/spc_admin.md` |
| `spc_multichar` | NUI de criar/escolher personagem (testada em navegador) | `specs/spc_multichar.md` |
| `spc_hud` | Vida, colete, fome, sede, estresse, voz, rádio, rua/bairro, bússola, velocímetro (só envia o que mudou) | `specs/hud.md` |
| Ponte do `ox_inventory` | Framework `spc`, itens em PT-BR, kit inicial único (R$ 500, celular, RG, água, misto-quente) | `specs/inventario.md` |
| API (`services/api`) | Whitelist por formulário (criar/entrevista/aprovar/reprovar) e **por ID** (consultar/liberar/negar), status do servidor | `specs/api-e-bot-whitelist.md`, `specs/fila-whitelist.md` |
| Bot (`apps/discord-bot`) | Botão + formulário (modal), cartão de revisão com botões, **`/liberar id`**, **`/negar id motivo`**, **`/wl id`**, `/status`; dá cargo Cidadão e avisa por DM | idem |

### Fase 2 — Cidade básica: 🚧 em andamento
| Item | Estado |
|------|--------|
| Specs: necessidades, banco, veículos, DETRAN, hospital, polícia/MDT, celular | ✅ escritas e aprovadas |
| `spc_needs` — fome/sede/estresse no servidor (ciclo 60 s), comida/bebida pelo evento `ox_inventory:usedItem`, dano ao zerar, tremor por estresse | ✅ código + testes |
| `spc_bank` — 8 agências, caixas (ox_target), saque/depósito via `CASH_VAULT` com desfazimento seguro, limites (caixa R$ 2.000/op e R$ 10.000/dia), PIX pelo telefone com 1% acima de R$ 50.000, extrato | ✅ código + testes |
| `spc_zancudo` — **Fort Zancudo e Projeto ET**: soldados treinando (flexões, abdominais, corrida, marcha, tiro, hangar), 2 caças em treino, funeral com salvas quando um soldado morre; escotilha escondida → subsolo (interior do bunker) com alienígenas treinando com instrutor humano, jogando bilhar, fabricando armas e vagando; 10 pistas (panfletos na cidade, lousa "PLANEJAMENTO PROS ETs", página, rádio, pegadas) com dicas progressivas; alienígena avista → rádio → sirene nas 2 bases → perseguição 5 estrelas (soldados, caças, alienígenas, nave); captura não letal → saco na cabeça → interrogatório de 3 noites (efeitos, sem gráfico) com resgate de R$ 100.000 pelo ledger ou morte (não permanente) | ✅ servidor + testes; cliente escrito, **coordenadas e animações a validar no boot** |
| **Pistola Xeno** (`spc_xeno`): modelo 3D próprio gerado por código (`tools/xeno-pistol` + `tools/cwconvert` com CodeWalker.Core), arma add-on `WEAPON_XENOPISTOL`, raio azul que faz o alvo levitar com aura azul e sofrer dano; usada pelos alienígenas | ✅ binários gerados e validados (recarregados pelo CodeWalker); **no jogo: validar posição na mão e efeitos** |
| Interrogatório só com áudio (tela preta, legenda única "(tortura)"): braço/perna quebrando, socos, gota, porta, correntes; sons sintetizados (`tools/torture-audio`) | ✅ NUI testada em navegador |
| Veículos, garagens, combustível, concessionária | ⏳ **próximo** (spec `specs/veiculos.md`) |
| Hospital, polícia/MDT/prisão, DETRAN, celular | ⏳ especificado, a implementar |

### Testes (todos passando em 2026-12-22)
| Suíte | Resultado | Comando (a partir de `sp-capital-rp/`) |
|-------|-----------|----------------------------------------|
| Unitários Lua | 74 | `lua5.4 tests/lua/run.lua` |
| Integração (Lua real + MariaDB) | 69 | `cd tests/integration && npm ci && npm test` (precisa MariaDB; `DB_HOST/DB_USER/DB_PASSWORD` ou socket) |
| API (MariaDB + Redis reais) | 16 | `cd services/api && npm ci && npm test` (`REDIS_URL`) |
| Bot | 10 | `cd apps/discord-bot && npm ci && npm test` |
| Protocolo da ponte | 7 | `node 'game/resources/[spc-core]/spc_bridge/protocol.test.js'` (não usar `node --test` com o caminho: `[spc-core]` vira glob) |

## 5. Pendências e riscos conhecidos

1. **Nunca executado num FXServer real nem num Discord real.** O primeiro boot é o próximo critério de aceite da Fase 1.
   Espera-se encontrar erros de integração (API real do oxmysql/ox_inventory, natives).
2. **CI do GitHub não inicia** (job termina em ~2 s sem logs) — provável Actions desativado ou limite de cobrança da conta.
3. **PR #1** (branch → `main`) ainda **não foi mergeado**: a `main` ainda contém o app antigo FC 26.
4. **Chave do Gemini** do app antigo está no histórico do git → **revogar** no Google AI Studio.
5. Versões de `oxmysql`, `ox_lib`, `ox_inventory`, `ox_target`, `pma-voice` **ainda não fixadas** — registrar no primeiro boot.
6. Caixas eletrônicos: servidor confia na posição do caixa informada pelo cliente (limitação documentada em `specs/banco.md`).
7. Partições do ledger criadas até 2027-03; worker que cria partições mensais ainda não existe.
8. Comida/bebida e a arma alienígena só existem com a sobreposição do `ox_inventory` instalada (`install-overlays.sh`).
9. `spc_zancudo`: coordenadas (base, escotilha, pistas, sala), animação do bilhar/continência, prop da nave, som da
   sirene e IDs de grito são aproximações — validar no primeiro boot com `/coords`. A escotilha ainda não tem objeto visível.
10. `spc_xeno`: posição da pistola na mão, som e força da levitação precisam de ajuste fino no jogo; para regerar o modelo:
   `sp-capital-rp/tools/xeno-pistol/build.sh` (precisa de .NET 8 e de um clone do CodeWalker).

## 6. Como montar um servidor de teste local (Windows)

1. Instalar: Git, Node.js 22 LTS, MariaDB 11, Redis (Memurai ou via WSL).
2. Criar banco `spcapital` e aplicar `sp-capital-rp/packages/db/migrations/*.sql` em ordem.
3. Baixar FXServer (Windows) e `oxmysql`, `ox_lib`, `ox_inventory`, `ox_target`, `pma-voice`.
4. No `ox_inventory`: rodar `infra/scripts/install-overlays.sh` (renomeia `items.lua`/`weapons.lua` para `*_upstream.lua` e copia as sobreposições).
5. Copiar `sp-capital-rp/game/resources/[spc-core]` para `resources/`; `npm ci --omit=dev` em `spc_bridge`.
6. `server.cfg` a partir de `server.cfg.example`; `secrets.cfg` (fora do git) com `sv_licenseKey`, `mysql_connection_string`,
   `spc_redis_url`, `spc_bridge_secret`.
7. Conectar no FiveM (`localhost:30120`) → aparece "Seu ID: N" → no banco:
   `UPDATE accounts SET whitelist_status='approved' WHERE id=N; INSERT INTO staff (account_id, role) VALUES (N, 'owner');`
8. Testar: personagem, HUD, inventário, comer/beber, banco (agência/caixa/PIX), `/staff`, `/coords`, `/noclip`.
9. Registrar resultados em `sp-capital-rp/TESTE-LOCAL.md` (versões, o que funcionou, erros, correções).

API e bot: copiar `.env.example` → `.env` em `services/api` e `apps/discord-bot`; `SPC_API_TOKEN` igual nos dois;
`SPC_BRIDGE_SECRET` da API = convar `spc_bridge_secret`. O bot precisa de "Gerenciar cargos" e do cargo dele acima de "Cidadão".

## 7. Próximos passos (ordem sugerida)

1. Primeiro boot local/staging + correções (Fase 1 fecha).
2. `spc_vehicles` (veículos, chaves, garagens, combustível, concessionária) — spec pronta.
3. `spc_ems` (hospital, estados de morte) — necessário para tirar o `/reviver` como única forma de reviver.
4. `spc_police` (serviço, algemas, revista, MDT, prisão com cálculo pelo `penal-code.json`).
5. `spc_detran` (CNH, provas, multas, pátio) e celular.

## 8. Regras de trabalho

- Spec antes de código; testes junto com o código (unitário para lógica pura em `shared/*_core.lua`, integração para banco).
- Nunca confiar no cliente; nunca SQL sem parâmetros; `nil` em parâmetros passa por `bindNulls` (arrays Lua com buraco quebram o driver).
- Segredos (license key, senhas, tokens) **nunca** em arquivos versionados.
- Commits em português, pequenos e descritivos; perguntar ao dono antes de `push`/merge quando ele estiver acompanhando.
- Arquivos gerados: `python3 infra/scripts/gen-penal-code.py` e `lua5.4 infra/scripts/gen-permissions.lua` após mudar Código Penal ou permissões.
