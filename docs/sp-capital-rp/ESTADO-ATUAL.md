# SP Capital RP — Estado Atual do Projeto

**Atualizado em:** 2026-12-22 · **Branch de trabalho:** `ccr-ba2247e0-kzpupq`
**Repositório:** https://github.com/seronzera/FCLegacykjl (antigo `dseronn-code/FCLegacykjl` — mesma conta, renomeada)

> Documento de passagem de bastão: quem abrir uma sessão nova (pessoa ou Claude) deve ler isto primeiro.
> Atualize este arquivo ao terminar cada etapa.
> **O que falta e em que ordem: `PLANO-MESTRE.md`** (checklist de todos os sistemas da cidade).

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
| Plataforma | **FiveM for GTAV Enhanced** (servidor `cfx-server`, OneSync sempre ligado), `sv_entityLockdown strict`. Jogadores do FiveM Legacy não conectam |
| Núcleo | Core próprio `spc_core` sobre `ox_lib`, `oxmysql`, `ox_inventory`, `ox_target` |
| Linguagens | Lua 5.4 no jogo; TypeScript (Node 22) na API e no bot |
| Banco | MariaDB 11 (InnoDB, utf8mb4, UTC). Dinheiro **em centavos** (`BIGINT`) |
| Mensageria | Redis 7: `spc:cmd` (comandos assinados HMAC), `spc:ack:<id>`, `spc:evt`, stream `spc:logs`, set `spc:online` |
| Voz | pma-voice via compatibilidade Mumble (`setr sv_mumble true`) — **provisório**; migrar para a voz nativa do Enhanced (`voice_internal` + `CreateVoiceChannel`) |
| Dinheiro | Ledger de dupla entrada: toda movimentação passa por `exports.spc_core:Execute/Pay/Charge/Transfer`. Contas de sistema `MINT_*` (cria), `SINK_*` (destrói), `CASH_VAULT` (espécie) |
| Espécie | Item `money` do ox_inventory (1 unidade = R$ 1). `dirty_money` nunca entra no banco |
| Autoridade | Servidor decide tudo (dinheiro, itens, status, permissões). Cliente só exibe |
| Nomes | Tudo fictício (marcas, facções, órgãos). Prefixo de recursos `spc_` |

## 4. O que já existe (código + testes)

### Fase 0 — Documentação: ✅ concluída

### Fase 1 — Fundação: ✅ código concluído · ✅ primeiro boot local (Enhanced, 2026-12-05) — ver `sp-capital-rp/TESTE-LOCAL.md`

**Whitelist v1.2 (2026-12-05):** prova de múltipla escolha corrigida pela API (7 essenciais + 3 gerais, ≥ 8 acertos e
≤ 1 essencial errada, 3 min/pergunta, 15 min total) → formulário curto → admin aprova → conta do jogo liberada pelo
`discord_id` automaticamente. Servidor do Discord montado por script (`npm run setup`). Spec: `specs/discord-servidor-e-prova.md`.
| Recurso | O que faz | Spec |
|---------|-----------|------|
| `spc_core` | Conexão (ban por license/discord/steam/fivem/**token de hardware**; whitelist; vínculo license↔discord); **conta pendente com "Seu ID: N"** para liberação por ID; personagens (2 slots, CPF fictício nunca válido pela regra real, RG, telefone `(11) 9XXXX-XXXX`, R$ 5.000 iniciais via ledger); permissões de staff com herança (`helper<mod<admin<head<dev<owner`); grupos; salvamento em lote a cada 5 min; comandos externos `player.kick`, `account.refresh` | `specs/spc_core.md`, `specs/ledger.md` |
| `spc_logs` | Logs em lote (2 s / 500), sem MariaDB | `specs/logs-e-bridge.md` |
| `spc_bridge` | Redis: comandos assinados (HMAC, anti-replay, prazo 30 s), ack, eventos, logs, jogadores online | `specs/logs-e-bridge.md` |
| `spc_admin` | `/staff`, `/kick`, `/warn`, `/ban` (horas ou `perm`; mod até 72 h; grava todos os identificadores + tokens), `/unban`, `/tp`, `/bring`, `/tpm`, `/noclip`, `/spec`, `/reviver`, `/coords`; tudo em `audit_log` | `specs/spc_admin.md` |
| `spc_multichar` | NUI de criar/escolher personagem (testada em navegador) | `specs/spc_multichar.md` |
| `spc_loadscreen` | Tela de carregamento (progresso real, dicas do regulamento, garoa) — testada em navegador | `specs/tela-de-carregamento.md` |
| `spc_rental` | Locadora do aeroporto: 3 carros, 1/2/4 h, cobra pelo ledger (`SINK_RENT`), recolhe ao fim do tempo — tela testada em navegador | `specs/locadora.md` |
| `spc_locadora` | Prédio da Locadora Capital (2 andares, ~14 salas, passarela, escadarias, elevador, carro em exposição), gerado por `tools/mapgen/locadora.py`; móveis e portas são props do próprio GTA, presos no lugar; tudo branco, vidro espelhado nas salas, TVs, totem e cardápio animados (v1.6.1) — conferido no jogo com fotos em 2026-12-06 | `specs/locadora.md` §9 |
| `spc_world` | Hora (dia de 48 min) e clima de SP sincronizados; staff `/clima` `/hora` `/congelarhora`; sem polícia/despacho do GTA; trânsito mais leve | `specs/vida-basica.md` §1 |
| `spc_vehicles` | Motor (Z), trancar (L, servidor valida), cinto (G) com ejeção, limitador (B), piscas (← → ↓); acesso pelo statebag `keys` (locadora) — **corrige o carro alugado que não ligava** | `specs/vida-basica.md` §2 |
| `spc_interact` | Mãos pra cima (X), apontar (B), agachar (Ctrl), cair (U), `/me` e `/do` em 3D (≤ 15 m) | `specs/vida-basica.md` §3 |
| `spc_emotes` | 78 emotes do GTA: F3 (menu com busca), `/e nome`, `/emotes`, Y cancela | `specs/vida-basica.md` §4 |
| `spc_documents` | F9: RG (CPF = ID da cidade) para si e quem está a ≤ 3 m | `specs/vida-basica.md` §5 |
| `spc_menu` | F1 menu de interação (documentos, emotes, veículo: motor/portas/vidros), F10 ajuda com teclas | `specs/vida-basica.md` §6 |
| `spc_appearance` | Aparência: aplica a salva ao entrar; personagem novo abre o editor do illenium (só o editor, ponte em `game/vendor-patches/illenium-appearance`) e salva uma vez de graça | `specs/vida-basica.md` §7 |
| `spc_devcam` | Ferramenta de desenvolvimento: passeio de câmera que salva fotos do prédio tiradas no próprio jogo (`/fotos_locadora` ou `shots/pedido.txt`; com DLSS use o modo `janela` + `tools/devcam_janela.py`); liga só com `set spc_devcam true` — **remover antes de abrir ao público** | `TESTE-LOCAL.md` |
| `spc_economy` | Economia inteligente E1: preço de 11 produtos muda sozinho por estoque e procura (máx. 10%/h, piso 50%, teto 200%), ICMS por categoria (vai para a conta do Governo), Cesta Capital e indicadores por hora, `/economia` (painel) e `/imposto` — falta conferir em jogo | `specs/economia-inteligente.md` §9 |
| `spc_shops` | 12 lojas (conveniência 24 h ×10, ferramentas, eletrônicos) com atendente e menu; cartão ou dinheiro; lojas padrão do ox_inventory desligadas — falta conferir em jogo | `specs/economia-inteligente.md` §9.5 |
| `spc_hud` | Vida, colete, fome, sede, estresse, voz, rádio, rua/bairro, bússola, velocímetro (só envia o que mudou) | `specs/hud.md` |
| Ponte do `ox_inventory` | Framework `spc`, itens em PT-BR, kit inicial único (R$ 500, celular, RG, água, misto-quente) | `specs/inventario.md` |
| API (`services/api`) | Whitelist por formulário (criar/entrevista/aprovar/reprovar) e **por ID** (consultar/liberar/negar), status do servidor | `specs/api-e-bot-whitelist.md`, `specs/fila-whitelist.md` |
| Bot (`apps/discord-bot`) | Botão + formulário (modal), cartão de revisão com botões, **`/liberar id`**, **`/negar id motivo`**, **`/wl id`**, `/status`; dá cargo Cidadão e avisa por DM. **Tickets** (painel com 6 tipos, canal privado, assumir/fechar, transcrição + avaliação) e **monitor de status** da cidade (mensagem fixa a cada 60 s + presença do bot). `npm run audit` confere permissões no Discord real | idem |

### Fase 2 — Cidade básica: 🚧 em andamento
| Item | Estado |
|------|--------|
| Specs: necessidades, banco, veículos, DETRAN, hospital, polícia/MDT, celular | ✅ escritas e aprovadas |
| `spc_needs` — fome/sede/estresse no servidor (ciclo 60 s), comida/bebida pelo evento `ox_inventory:usedItem`, dano ao zerar, tremor por estresse | ✅ código + testes |
| `spc_bank` — 8 agências, caixas (ox_target), saque/depósito via `CASH_VAULT` com desfazimento seguro, limites (caixa R$ 2.000/op e R$ 10.000/dia), PIX pelo telefone com 1% acima de R$ 50.000, extrato | ✅ código + testes |
| `spc_vehicles` v0.2 — concessionária Capital Motors (19 modelos), 4 garagens públicas (R$ 50), combustível só-desce + 27 postos (R$ 3,25/%), pátio do DETRAN (R$ 500, `/guinchar`), placa Mercosul + RENAVAM; migração `0008` | ✅ código + testes · ⏳ testar no jogo |
| Vida básica (`[spc-life]`: mundo/clima, carro Z/L/G, /me, emotes F3, RG F9, menu F1, aparência) | ✅ código + testes · ⏳ testar no jogo |
| `spc_ems` — ferimentos por parte do corpo, sangramento, caído (10 min / 3 min sem médico), SAMU (G), respawn no hospital com perdas e taxa R$ 4.000, médico reanima (R$ 3.000, bônus 40%), Dr. Plantão R$ 800, itens atadura/kit/analgésico/tala | ✅ código + testes · ⏳ testar no jogo |
| `spc_phone` — celular próprio (ADR-0011), tecla K: ligações por voz (pma-voice, anti-escuta), contatos, Zap, banco/PIX, 190/192/193, Desapega (R$ 50), GPS; migração `0007_phone` | ✅ código + testes · ⏳ testar no jogo |
| `spc_admin` v1.1 — painel F5 (lista de jogadores e ações), /report F7, /congelar, /curar, /inventario, /daritem, /dardinheiro (ledger `MINT_STAFF`), /anuncio, etiqueta STAFF | ✅ código + testes · ⏳ testar no jogo |
| `spc_jobs` — Agência de Empregos (Prefeitura), Entregador Rapidinho (R$ 350/entrega) e Gari CapLimpa (R$ 300/ponto), veículo de trabalho, níveis 1–10 (+8 %/nível), cansaço 3 h/5 h; migração `0009` | ✅ código + testes · ⏳ testar no jogo |
| `spc_groups` — grupos de governo salvos (pmc, pciv, prc, ems, fire, detran), `/setgrupo` (head), `/servico` no posto, salário a cada 15 min pago pelo Governo (mint só abaixo do piso de R$ 100.000), anti-AFK, teto 8 h/dia; migração `0010`. Hospital e 190/192/193 passam a contar só quem está em serviço | ✅ código + testes · ⏳ testar no jogo |
| `spc_police` v1 — algemar, escoltar, pôr/tirar do carro, revistar, multar, prender com cálculo do Código Penal (atenuantes/agravantes, primário e reincidência automáticos, teto 120), presídio online, MDT por `/mdt`; migração `0011` | ✅ código + testes · ⏳ testar no jogo |
| `spc_detran` v1 — totem com atendente (Ciretran fictícia), CNH A (R$ 3.000) e B (R$ 4.200): teórica 20 de 60 perguntas (gabarito só no servidor), prática com rota de 8 pontos em instância separada e velocidade conferida pelo servidor, item `driver_license`, pagar multas no totem; concessionária exige CNH; migração `0012` | ✅ código + testes · ⏳ testar no jogo |
| `spc_crime` v1 — erva (colher em Grapeseed, processar em Sandy, vender a NPC com denúncia), roubo a loja (grampo + minigame, 2 policiais, recarga 20 min), doleiro no Porto (taxa 40%, teto R$ 25.000/dia, vira `MINT_CRIME` na conta), alerta COPOM para polícia em serviço (`exports.spc_crime:Dispatch`) | ✅ código + testes · ⏳ testar no jogo |
| `spc_housing` v1 — imóveis com interior do GTA em instância própria, comprar (R$ 350 mil / 1,2 mi) ou alugar 7 dias (R$ 2.000 / 6.000), até 2 por pessoa, chaves para 5 pessoas, baú aberto só pelo servidor, campainha, arrombamento pela polícia (log), venda ao governo por 60%, aluguel vencido + 3 dias volta a ficar livre; staff `/imovel criar|remover`; 8 imóveis de exemplo; migração `0013` | ✅ código + testes · ⏳ testar no jogo |
| `spc_business` v1 — empresas de jogador: staff cria (`/empresa criar`), dono paga licença e a empresa ganha conta própria; cargos (estagiário → dono), contratar/demitir, bater ponto com folha a cada 30 min **saindo da conta da empresa** (anti-AFK, teto 8 h), cobrança ao cliente com aceite e imposto de 6%, estoque, depósito/saque, salários por cargo; migração `0014` | ✅ código + testes · ⏳ testar no jogo |
| `spc_spawn` — escolher onde aparecer (onde parei, casa, rodoviária, aeroporto) · `spc_interact` carregar/porta-malas · bebida e bafômetro · trabalho no presídio · apps Garagem e CNH no celular | ✅ código + testes · ⏳ testar no jogo |
| `spc_leisure` v1 — pesca (2 peixarias: vara R$ 600, isca, venda até R$ 15.000/dia; píeres de Del Perro e Paleto = mar, Alamo Sea = água doce; minigame) e academia na Muscle Beach (treino tira estresse, condicionamento 0–100 vira estamina/força, 10 treinos/dia) | ✅ código + testes · ⏳ testar no jogo |
| `spc_leisure` v1.1 — caça: Loja de Caça perto de Paleto (licença R$ 2.000 por 30 dias, mosquete e munição só com licença, faca), animais na floresta de Paleto, esfolar conferido no servidor (morto por quem esfola, com faca, na área), venda de carne/couro até R$ 15.000/dia | ✅ código + testes · ⏳ testar no jogo |
| `spc_casino` v1 — Cassino Capital (Vinewood): fichas compradas/trocadas pelo ledger (limite R$ 50 mil/dia), roleta europeia, caça-níquel (retorno ~95%) e vinte-e-um contra a banca, sorteio só no servidor | ✅ código + testes · ⏳ testar no jogo |
| `spc_fire` v1 — Bombeiros: incêndios (3–6 focos) só com bombeiro em serviço, a cada 25–45 min; extintor no armário do quartel; bônus R$ 1.500 + R$ 300/foco pago pelo Governo; queima sozinho em 20 min; `/incendio` (staff) para teste | ✅ código + testes · ⏳ testar no jogo |
| `spc_race` v1 — Clube de Corrida (aeroporto): treino contra o relógio (R$ 100), sala valendo prêmio (R$ 500, 2–8 pilotos, prêmio até 85% do total), dimensão própria sem trânsito, pontos conferidos no servidor, recordes top 10; staff cria pistas com `/pista` | ✅ código + testes · ⏳ testar no jogo |
| `spc_events` v1 — eventos da staff: `/evento criar|encerrar|trazer|lista|premiar`, jogador `/participar`; blip para todos; trazer só inscritos; prêmio até R$ 10 mil por jogador e R$ 50 mil por evento (`MINT_EVENT`), tudo na auditoria | ✅ código + testes · ⏳ testar no jogo |
| `spc_justice` v1 — Tribunal de Justiça (grupo `court`, posto na Prefeitura): juiz em serviço usa `/fianca <id> <R$>` (preso aceita e paga do banco), `/soltar <id> <motivo>` (alvará) e `/oab <id>` (carteira da OAB); polícia ganhou exports `GetJailMinutes`/`Release` | ✅ código + testes · ⏳ testar no jogo |
| `spc_mechanic` v1 — kit de reparo usável (motor até 600, a pé, 15 s), oficina (empresa tipo `oficina`: funcionário em serviço faz reparo completo com 1 peça e lava), Autopeças em Burton (peça R$ 400) | ✅ código + testes · ⏳ testar no jogo |
| `spc_zancudo` (v1; a **v2 completa** está com a NUVEM, ver `PLANO-MESTRE.md` etapa 3: visita, sala do trono, líderes, interrogatório em cena) — **Fort Zancudo e Projeto ET**: soldados treinando (flexões, abdominais, corrida, marcha, tiro, hangar), 2 caças em treino, funeral com salvas quando um soldado morre; escotilha escondida → subsolo (interior do bunker) com alienígenas treinando com instrutor humano, jogando bilhar, fabricando armas e vagando; 10 pistas (panfletos na cidade, lousa "PLANEJAMENTO PROS ETs", página, rádio, pegadas) com dicas progressivas; alienígena avista → rádio → sirene nas 2 bases → perseguição 5 estrelas (soldados, caças, alienígenas, nave); captura não letal → saco na cabeça → interrogatório de 3 noites (efeitos, sem gráfico) com resgate de R$ 100.000 pelo ledger ou morte (não permanente) | 🔌 **desligado no server.cfg até ser adaptado**; servidor + testes; cliente escrito, **coordenadas e animações a validar no boot** |
| **Pistola Xeno** (`spc_xeno`): modelo 3D próprio gerado por código (`tools/xeno-pistol` + `tools/cwconvert` com CodeWalker.Core), arma add-on `WEAPON_XENOPISTOL`, raio azul que faz o alvo levitar com aura azul e sofrer dano; v1 só dos alienígenas. Na v2 são **duas armas** (comum, máx. 10 na cidade; do líder, 3 por season) e o jogador pode ter | ✅ binários gerados e validados (recarregados pelo CodeWalker); **no jogo: validar posição na mão e efeitos** |
| Interrogatório só com áudio (tela preta, legenda única "(tortura)"): braço/perna quebrando, socos, gota, porta, correntes; sons sintetizados (`tools/torture-audio`) | ✅ NUI testada em navegador |

### Testes (todos passando em 2026-12-22)
| Suíte | Resultado | Comando (a partir de `sp-capital-rp/`) |
|-------|-----------|----------------------------------------|
| Unitários Lua | 250 | `lua5.4 tests/lua/run.lua` |
| Integração (Lua real + MariaDB) | 71 | `cd tests/integration && npm ci && npm test` (precisa MariaDB; `DB_HOST/DB_USER/DB_PASSWORD` ou socket) |
| API (MariaDB + Redis reais) | 25 | `cd services/api && npm ci && npm test` (`REDIS_URL`) |
| Bot | 37 | `cd apps/discord-bot && npm ci && npm test` |
| Protocolo da ponte | 7 | `node 'game/resources/[spc-core]/spc_bridge/protocol.test.js'` (não usar `node --test` com o caminho: `[spc-core]` vira glob) |

## 5. Pendências e riscos conhecidos

1. **Primeiro boot feito** (Enhanced build 182, 2026-12-05): todos os recursos sobem; conexão → "Seu ID" → liberação OK.
   Falta testar em jogo: personagem, HUD, inventário, banco, comandos de staff (NUI agora é *strict* no Enhanced).
   Bot/Discord: montado no Discord real (layout v1.1, Comunidade + fóruns, auditoria sem problemas) e bot online; **teste de ponta a ponta da whitelist e dos tickets pendente**.
   **Strict mode de state bags DESLIGADO temporariamente (pma-voice) — religar antes do público.** **Voz:** `sv_mumble` permite canais controlados pelo cliente (escuta indevida) — não abrir ao público assim.
   **ox_lib 3.43 × Enhanced:** checagem de convars quebra (`"FilterAll" is not valid JSON`); só o aviso é afetado.
2. **CI do GitHub não inicia** (job termina em ~2 s sem logs) — provável Actions desativado ou limite de cobrança da conta.
3. ~~PR #1~~ Resolvido em 2026-12-22: a `main` só tem a cidade.
4. **Chave do Gemini** do app antigo está no histórico do git → **revogar** no Google AI Studio.
5. Versões fixadas no primeiro boot (ver `TESTE-LOCAL.md`): oxmysql 2.14.4, ox_lib 3.43.0 (+ `cfxlua-require` 1.0.2),
   ox_inventory 2.48.2, ox_target 1.18.1, pma-voice 6.6.2.
6. Caixas eletrônicos: servidor confia na posição do caixa informada pelo cliente (limitação documentada em `specs/banco.md`).
7. Partições do ledger criadas até 2027-03; worker que cria partições mensais ainda não existe.
8. Comida/bebida e a arma alienígena só existem com a sobreposição do `ox_inventory` instalada (`install-overlays.sh`).
9. `spc_zancudo`: coordenadas (base, escotilha, pistas, sala), animação do bilhar/continência, prop da nave, som da
   sirene e IDs de grito são aproximações — validar no primeiro boot com `/coords`. A escotilha ainda não tem objeto visível.
10. `spc_xeno`: posição da pistola na mão, som e força da levitação precisam de ajuste fino no jogo; para regerar o modelo:
   `sp-capital-rp/tools/xeno-pistol/build.sh` (precisa de .NET 8 e de um clone do CodeWalker).

## 6. Como montar um servidor de teste local (Windows)

> Passo a passo real, com versões e correções: **`sp-capital-rp/TESTE-LOCAL.md`**.

1. Instalar: Git, Node.js 22+ e Docker Desktop (`infra/docker-compose.dev.yml` sobe MariaDB 11.4 + Redis 7.4).
2. Aplicar migrações: `MYSQL="docker exec -i infra-mariadb-1 mariadb -uroot -pdev" bash infra/scripts/migrate.sh`.
3. Baixar o servidor **FiveM for GTAV Enhanced** (docs.fivem.net/docs/server-download → Enhanced → Windows,
   `cfx-server.exe`) e `oxmysql`, `ox_lib` (repo `overextended/ox`, inclui `cfxlua-require`), `ox_inventory`, `ox_target`, `pma-voice`.
4. No `ox_inventory`: renomear `data/items.lua` → `data/items_upstream.lua` e copiar `sp-capital-rp/game/overlays/ox_inventory/*` para dentro.
5. Copiar `sp-capital-rp/game/resources/[spc-core]` para `resources/`; `npm ci --omit=dev` em `spc_bridge`.
6. `server.cfg` a partir de `server.cfg.example`; `secrets.cfg` (fora do git) com `sv_licenseKey`, `mysql_connection_string`,
   `spc_redis_url`, `spc_bridge_secret`.
7. Conectar no FiveM (`localhost:30120`) → aparece "Seu ID: N" → no banco:
   `UPDATE accounts SET whitelist_status='approved' WHERE id=N; INSERT INTO staff (account_id, role) VALUES (N, 'owner');`
8. Testar: personagem, HUD, inventário, comer/beber, banco (agência/caixa/PIX), `/staff`, `/coords`, `/noclip`.
9. Registrar resultados em `sp-capital-rp/TESTE-LOCAL.md` (versões, o que funcionou, erros, correções).

API e bot: copiar `.env.example` → `.env` em `services/api` e `apps/discord-bot`; `SPC_API_TOKEN` igual nos dois;
`SPC_BRIDGE_SECRET` da API = convar `spc_bridge_secret`. Bot convidado com **Administrator** e *Server Members Intent*;
`npm run setup` monta o servidor do Discord e grava os IDs no `.env`; depois `npm start` (bot) e `npm start` (API).

## 7. Próximos passos (ordem sugerida)

1. Primeiro boot local/staging + correções (Fase 1 fecha).
2. `spc_vehicles` (veículos, chaves, garagens, combustível, concessionária) — spec pronta.
3. ~~`spc_ems`~~ ✅ v1 (testar no jogo).
4. `spc_police` (serviço, algemas, revista, MDT, prisão com cálculo pelo `penal-code.json`).
5. `spc_detran` (CNH, provas, multas, pátio) e celular.

## 8. Regras de trabalho

- Spec antes de código; testes junto com o código (unitário para lógica pura em `shared/*_core.lua`, integração para banco).
- Nunca confiar no cliente; nunca SQL sem parâmetros; `nil` em parâmetros passa por `bindNulls` (arrays Lua com buraco quebram o driver).
- Segredos (license key, senhas, tokens) **nunca** em arquivos versionados.
- Commits em português, pequenos e descritivos; perguntar ao dono antes de `push`/merge quando ele estiver acompanhando.
- Arquivos gerados: `python3 infra/scripts/gen-penal-code.py` e `lua5.4 infra/scripts/gen-permissions.lua` após mudar Código Penal ou permissões.
