# SP Capital RP — Guia Completo do Projeto

> **Para quem é:** qualquer pessoa ou sessão do Claude que vai continuar este projeto.
> **Como ler:** a seção 1 dá o mapa de tudo; as seções 2 e 3 explicam os conceitos e os fluxos (leia antes de mexer em
> qualquer código); da seção 4 em diante, cada arquivo é explicado parte por parte: para que serve, o que cada função
> faz, quem chama, o que devolve e o que NÃO fazer.
> **Atualizado em:** 2026-12-22 · **Branch:** `main` · **Repositório:** https://github.com/seronzera/spcapital

---

## Sumário
0. [Como baixar e por onde começar](#0-como-baixar-e-por-onde-começar)
1. [Mapa do repositório](#1-mapa-do-repositório)
2. [Conceitos que você precisa entender antes de mexer](#2-conceitos-que-você-precisa-entender-antes-de-mexer)
3. [Fluxos de ponta a ponta](#3-fluxos-de-ponta-a-ponta)
4. [Banco de dados (migrações, tabelas e colunas)](#4-banco-de-dados)
5. [Recursos do jogo, arquivo por arquivo](#5-recursos-do-jogo-arquivo-por-arquivo)
6. [Sobreposição do ox_inventory](#6-sobreposição-do-ox_inventory)
7. [API (services/api)](#7-api-servicesapi)
8. [Bot do Discord (apps/discord-bot)](#8-bot-do-discord-appsdiscord-bot)
9. [packages/shared, infra e tools](#9-packagesshared-infra-e-tools)
10. [Testes](#10-testes)
11. [CI (GitHub Actions)](#11-ci-github-actions)
12. [Documentos (docs/)](#12-documentos-docs)
13. [Configurações, convars e segredos](#13-configurações-convars-e-segredos)
14. [Regras de ouro e armadilhas (leia!)](#14-regras-de-ouro-e-armadilhas)
15. [Códigos de erro (referência)](#15-códigos-de-erro)
16. [O que falta e o que validar no jogo](#16-o-que-falta-e-o-que-validar-no-jogo)

---

## 0. Como baixar e por onde começar

**Baixar tudo (sem precisar de git):**
https://github.com/seronzera/spcapital/archive/refs/heads/main.zip
(extraia; a pasta raiz terá `CLAUDE.md`, `README.md`, `docs/`, `sp-capital-rp/`, `.github/`).

**Com git:** `git clone https://github.com/seronzera/spcapital.git`

**Ordem de leitura recomendada para uma sessão nova:**
1. `CLAUDE.md` (regras curtas do projeto).
2. `docs/sp-capital-rp/PLANO-MESTRE.md` (a ordem de tudo) e `ESTADO-ATUAL.md` (o que existe). `MAPA-RECURSOS.md` lista cada recurso.
3. Este guia, seções 2, 3 e 14 (conceitos, fluxos, armadilhas).
4. A spec do sistema que vai mexer em `docs/sp-capital-rp/specs/`.

**Regra número 1:** documentar antes de programar. Nenhum sistema novo sem spec em `docs/sp-capital-rp/specs/`.
Mudou o comportamento de algo → atualize a spec no mesmo commit.

**O que é o projeto:** uma cidade GTA RP no FiveM, em português, ambientada numa São Paulo fictícia ("SP Capital"),
pensada para 500+ jogadores ao mesmo tempo. Tudo (marcas, órgãos, facções) é fictício.

**Estado:** o servidor local (FiveM for GTAV Enhanced) liga com 45 recursos e o dono já entrou na cidade; o Discord está no ar.
A maior parte dos sistemas só foi testada fora do jogo. Ver seção 16.

---

## 1. Mapa do repositório

```
/ (raiz)
├─ CLAUDE.md                         Regras do projeto lidas automaticamente pelo Claude Code
├─ README.md                         Porta de entrada: links para docs e código
├─ .gitignore                        O que o git ignora (node_modules, segredos, builds)
├─ .github/workflows/spc-ci.yml      CI: roda todos os testes no GitHub
├─ docs/sp-capital-rp/               TODA a documentação
│  ├─ 00..13-*.md                    14 documentos de design (visão, arquitetura, economia...)
│  ├─ ESTADO-ATUAL.md                O que existe / falta (atualizar a cada etapa)
│  ├─ GUIA-COMPLETO.md               Este arquivo
│  ├─ PLANO-MESTRE.md                Ordem de tudo que será feito (21 etapas)
│  ├─ MAPA-RECURSOS.md               GERADO: exports, comandos, tabelas de cada recurso
│  ├─ CATALOGO-CIDADE-RP.md          Catálogo de tudo que uma cidade RP tem
│  ├─ README.md                      Índice da documentação
│  ├─ adr/                           Decisões de arquitetura (por que escolhemos X)
│  ├─ specs/                         Especificação de cada sistema (contrato antes do código)
│  ├─ publico/                       Código Penal e Regulamento (documentos para jogadores)
│  └─ assets/                        Imagens (prévia da Pistola Xeno)
└─ sp-capital-rp/                    TODO o código
   ├─ README.md                      Estado do código e como rodar
   ├─ game/                          Tudo que roda no servidor FiveM
   │  ├─ server.cfg.example          Configuração de exemplo do servidor
   │  ├─ resources/[spc-core]/       Base da cidade (os principais abaixo)
   │  │  ├─ spc_core/                Núcleo: conexão, personagens, permissões, dinheiro (ledger)
   │  │  ├─ spc_logs/                Logs de jogo em lote
   │  │  ├─ spc_bridge/              Ponte com o Redis (API, bot, logs) — JavaScript
   │  │  ├─ spc_admin/               Comandos de staff
   │  │  ├─ spc_multichar/           Tela de criar/escolher personagem
   │  │  ├─ spc_hud/                 HUD (vida, fome, sede, voz, velocímetro...)
   │  │  ├─ spc_needs/               Fome, sede e estresse
   │  │  ├─ spc_bank/                Banco Capital (agências, caixas, PIX)
   │  │  ├─ spc_zancudo/             Fort Zancudo e Projeto ET (alienígenas)
   │  │  └─ spc_xeno/                Pistola Xeno (arma alienígena com modelo 3D próprio)
   │  ├─ resources/[spc-life]/       Vida na cidade: polícia, hospital, empregos, casas, celular... (23 recursos)
   │  ├─ resources/[spc-crime]/      Crimes
   │  ├─ resources/[spc-maps]/       Prédios 3D (locadora)
   │  ├─ resources/[spc-dev]/        Ferramentas de desenvolvimento (não vão para produção)
   │  └─ overlays/ox_inventory/      Arquivos nossos que vão DENTRO do ox_inventory
   ├─ services/api/                  API (Fastify/TypeScript): whitelist, status
   ├─ apps/discord-bot/              Bot do Discord (discord.js)
   ├─ packages/
   │  ├─ db/migrations/              SQL do banco, em ordem (0001..0015)
   │  ├─ db/queries/                 Consultas de auditoria (reconciliação, dinheiro criado/destruído)
   │  └─ shared/                     JSONs GERADOS (Código Penal, permissões) — não editar à mão
   ├─ infra/                         Docker de dev, config do MariaDB, scripts
   ├─ tools/                         Ferramentas: modelo 3D da pistola, conversor, sons
   └─ tests/                         Testes (Lua puro e integração com banco)
```

---

## 2. Conceitos que você precisa entender antes de mexer

### 2.1 Servidor autoritativo
O **servidor** decide tudo que importa: dinheiro, itens, status (fome/sede), permissões, prisão, captura.
O **cliente** (o jogo de cada jogador) só mostra coisas e pede ações. Todo pedido do cliente é **validado** no servidor
(distância, permissão, cooldown, estado). **Nunca** confie num número vindo do cliente.

### 2.2 Dinheiro: ledger (livro-razão), centavos e contas de sistema
- Todo valor no banco de dados é em **centavos** (`BIGINT`). R$ 5.000,00 = `500000`.
- **Nenhum código altera saldo direto.** Toda movimentação passa pelo ledger do `spc_core`
  (`exports.spc_core:Execute/Pay/Charge/Transfer`).
- Cada transação tem um `tx_id` (ULID) e um ou mais **movimentos** (de → para, valor, motivo). Cada movimento gera
  2 lançamentos em `ledger_entries` (um negativo e um positivo). **A soma de uma transação é sempre zero.**
- **Contas de sistema** representam "fora da economia":
  - `MINT_*` = **cria** dinheiro (salário de NPC, dinheiro inicial, prêmio de evento...);
  - `SINK_*` = **destrói** dinheiro (impostos, lojas NPC, taxas, multas, resgate do Zancudo...);
  - `CASH_VAULT` = **neutra**: é a contrapartida do dinheiro em espécie (saque/depósito).
- Isso permite medir exatamente quanto dinheiro entrou e saiu da cidade (controle de inflação).
- **Idempotência:** repetir o mesmo `tx_id` não duplica (a tabela `ledger_tx` impede).
- **Atomicidade:** se um movimento de uma transação falha (ex.: saldo insuficiente), **nada** é aplicado.

### 2.3 Dinheiro em espécie
É o **item `money`** do ox_inventory (1 unidade = R$ 1). Não existe "saldo de espécie" no core. Converter banco ↔ espécie
só pelo `spc_bank` (saque/depósito), que usa o ledger com `CASH_VAULT`. `dirty_money` (dinheiro sujo) nunca entra no banco.

### 2.4 State bags (estado replicado)
Um state bag é um valor do jogador que **todos os clientes** leem (`LocalPlayer.state.chave`). **Um cliente modificado
consegue escrever no próprio state bag**, então ele serve só para mostrar coisas na tela.
**O servidor nunca decide lendo state bag.** O valor de confiança fica no `spc_core`:
`exports.spc_core:SetState(src, 'duty', 'pmc')` grava e replica; `GetState(src, 'duty')` lê o valor verdadeiro
(`GetEntityState`/`SetEntityState` para veículos). Valores mais usados: `duty`, `downed`, `handcuffed`, `escortedBy`, `jailed`.
| State bag | Quem escreve | Para quê |
|-----------|--------------|----------|
| `citizenid`, `name`, `loaded` | spc_core | Identificação do personagem carregado |
| `status` | spc_core / spc_needs | `{hunger, thirst, stress}` (0–100) — o HUD mostra |
| `jailMinutes` | spc_core | Pena restante (futuro sistema prisional) |
| `groups` | spc_core (`SetGroup`) | Empregos/facções no formato do ox_inventory |
| `staffMode` | spc_admin | Staff em modo staff |
| `zancudoUnder` | spc_zancudo | Jogador está no subsolo alienígena |
| `zancudoChased` | spc_zancudo | Jogador está sendo perseguido (5 estrelas) |
| `zancudoCaptured` | spc_zancudo | Jogador está no interrogatório |

### 2.5 Eventos: locais × de rede (SEGURANÇA)
- `RegisterNetEvent('x', fn)` = o **cliente pode disparar** esse evento no servidor. Só usar quando é intencional e
  sempre validar tudo dentro.
- `AddEventHandler('x', fn)` **sem** `RegisterNetEvent` = só o **próprio servidor** pode disparar. É assim que os comandos
  do painel/bot (`spc:cmd:*`) e os eventos internos (`spc_core:server:*`) são tratados.
- **Nunca** faça `RegisterNetEvent('spc:cmd:...')` nem `RegisterNetEvent('spc_core:server:...')`: abriria uma porta para
  qualquer jogador executar comandos de staff.
- Preferimos **callbacks** do ox_lib (`lib.callback.register` no servidor / `lib.callback.await` no cliente) para
  pedidos do cliente, porque devolvem resposta e passam por rate limit.

### 2.6 Exports
Funções que um recurso oferece aos outros: `exports.spc_core:GetPlayer(src)`. Só recursos do servidor chamam exports
do servidor. O `spc_core` grava qual recurso chamou (`GetInvokingResource()`) nas transações de dinheiro (auditoria).

### 2.7 Routing buckets (instâncias)
`SetPlayerRoutingBucket(src, n)` coloca o jogador numa "dimensão" separada. Usado na sala de interrogatório
(bucket `5000 + src`) para cada preso ficar sozinho. Bucket `0` é o mundo normal.

### 2.8 NUI
Páginas HTML/JS dentro do jogo (tela de personagens, HUD, áudio do interrogatório). O Lua manda mensagens com
`SendNUIMessage({...})`; a página responde com `fetch('https://NOME_DO_RECURSO/callback', ...)` tratado por
`RegisterNUICallback` no Lua.

### 2.9 `bindNulls` (MUITO IMPORTANTE)
Em Lua, uma tabela com `nil` no meio (`{1, nil, 3}`) **perde posições** quando vai para o driver do banco, e os valores
ficam desalinhados com os `?` do SQL. Todo acesso ao banco passa por `SPC.Util.bindNulls(sql, params)`, que troca cada
`?` cujo parâmetro é `nil` por `NULL` literal. **Se você escrever SQL novo, use `SPC.DB.*` (spc_core) ou o `DB.*` do
spc_admin; nos outros recursos, `MySQL.x.await(SPC.Util.bindNulls(sql, params))` com `'@spc_core/shared/util.lua'` no
fxmanifest. Nunca `MySQL.*` direto com parâmetros que podem ser `nil`** (já causou multa e compra de casa com colunas trocadas). Premissa: o SQL não pode ter `?` dentro de textos.

### 2.10 Lógica pura × lógica com o jogo
Toda regra de negócio fica em arquivos `shared/*_core.lua` **sem** chamar funções do FiveM nem do banco. Assim dá para
testar com Lua puro (`tests/lua/`). Os arquivos `server/` e `client/` só ligam essas regras ao jogo e ao banco.

### 2.11 Comandos assinados (Redis)
API e bot falam com o jogo pelo Redis. Todo comando vai num envelope `{ "body": "<json>", "sig": "<hmac>" }`, com
assinatura HMAC-SHA256 usando um segredo compartilhado (`spc_bridge_secret` no jogo = `SPC_BRIDGE_SECRET` na API).
O jogo recusa: assinatura errada, comando com mais de 30 s, id repetido (replay), tipo fora do padrão.

---

## 3. Fluxos de ponta a ponta

### 3.1 Entrar na cidade (whitelist por ID)
1. Jogador abre o FiveM e conecta. `spc_core/server/connection.lua` (`playerConnecting`) lê os identificadores
   (license, discord, steam, fivem) e os **tokens de hardware**.
2. Sem `discord:` → recusa ("Abra o Discord antes do FiveM"). Sem `license:` → recusa.
3. Procura **ban** por qualquer identificador/token ou pela conta → recusa mostrando o id do ban.
4. Procura a **conta** por license ou discord:
   - não existe → **cria conta `pending`** e recusa mostrando **"Seu ID: N"** e o canal (`spc_whitelist_channel`);
   - `pending`/`rejected`/`suspended` → recusa com a mensagem do estado (mostra o ID);
   - license de outra pessoa no mesmo discord (ou o contrário) → recusa "vínculo divergente";
   - `approved` → aceita, grava a license se era a primeira vez, guarda a sessão pendente.
5. Staff no Discord: `/liberar id:N` → bot → API `POST /v1/whitelist/accounts/N/approve` → conta `approved`,
   auditoria, e a API publica o comando assinado `account.refresh` no Redis → `spc_bridge` → `spc_core` atualiza.
6. Jogador conecta de novo → entra. `playerJoining` cria a sessão em memória (`SPC.Players`).
7. **Primeira conta de staff:** não existe staff para usar `/liberar`, então o dono se libera direto no banco:
   `UPDATE accounts SET whitelist_status='approved' WHERE id=N; INSERT INTO staff (account_id, role) VALUES (N,'owner');`

**Alternativa por formulário:** botão "Fazer whitelist" no Discord → modal com 5 perguntas → cartão de revisão com botões
(Entrevista / Aprovar / Reprovar). Os dois fluxos convivem.

### 3.2 Personagem e spawn
1. `spc_multichar` abre a tela (câmera fixa, NUI) e pede `spc_core:characters:list`.
2. Criar → `spc_core:characters:create` → valida nome/nascimento/gênero/nacionalidade → numa **transação**: cria o
   personagem (citizenid, CPF fictício, RG, telefone), a conta corrente e transfere **R$ 5.000** de `MINT_STARTER`.
3. Escolher → `spc_core:characters:select` → carrega, grava state bags, dispara `spc_core:server:characterLoaded`
   (servidor) e `spc_core:client:characterLoaded` (cliente, que faz o spawn).
4. Ao carregar: o ox_inventory (ponte `spc`) carrega o inventário e entrega o **kit inicial uma única vez**; o
   `spc_needs` normaliza fome/sede; o `spc_zancudo` verifica se havia captura ativa (volta para a sala).
5. A cada 5 min e ao sair: posição e status são salvos (`persistence.lua`).

### 3.3 Saque no caixa
1. Jogador mira no caixa (ox_target) → menu → valor → `spc_bank:withdraw`.
2. Servidor: personagem carregado? cooldown 2 s? perto do caixa? valor válido (≤ R$ 2.000)? limite diário (≤ R$ 10.000,
   somando os débitos `atm.withdraw` do dia no ledger)? cabe no inventário?
3. Ledger: conta → `CASH_VAULT` (`atm.withdraw`). Depois entrega o item `money`. Se a entrega falhar, faz a transação
   inversa `cash.withdraw_revert` (dinheiro nunca some).

### 3.4 PIX
Chave = telefone do personagem. `spc_bank:pix` → normaliza o telefone → acha a conta → se o valor > R$ 50.000, a mesma
transação tem um segundo movimento de 1% para `SINK_TAX` → notifica quem recebeu se estiver online.

### 3.5 Ban
`/ban ID horas|perm motivo` → spc_admin valida permissão (`bans.temp` até 72 h, `bans.write` qualquer), hierarquia
(não bane cargo igual/superior) e motivo (≥ 5 caracteres) → grava `bans` + **todos** os identificadores e tokens em
`ban_identifiers` numa transação → auditoria → derruba. Na próxima conexão, qualquer identificador/token bate e recusa.

### 3.6 Fort Zancudo: pista → escotilha → avistado → captura → interrogatório
1. **Pista:** ox_target na pista → `spc_zancudo:clue` → servidor confere distância (≤ 3 m), grava em `zancudo_clues`
   (uma vez por personagem) e devolve texto + dica nova (com 3, 6 e 9 pistas).
2. **Escotilha:** ox_target → `spc_zancudo:enterHatch` → servidor confere distância → state `zancudoUnder = true` →
   teleporta para o subsolo (interior do bunker).
3. **Avistado:** um alienígena (NPC local do cliente) vê o jogador por 2 s → pega o rádio por 4 s; se morrer antes,
   nada acontece; se terminar → `spc_zancudo:spotted` → servidor: alarme (cooldown global 5 min) para todos perto e
   perseguição (até 3 simultâneas) → `zancudoChased = true` → cliente cria perseguidores e mostra 5 estrelas.
4. **Fuga:** servidor confere a cada 2 s: 60 s seguidos a mais de 2,5 km da base, ou 8 min de perseguição. No subsolo
   não existe fuga por distância.
5. **Captura:** vida baixa (≤ 120) durante a perseguição, perseguidor colado por 3 s, ou nave 5 s em cima →
   `spc_zancudo:captured` (`alien`/`army`) → servidor grava `zancudo_captures` (`active`), põe no bucket isolado,
   teleporta para a sala → cliente: tela preta, sons.
6. **Noites:** servidor avança a cada `NightMinutes` (4 min); na 3ª noite sem pagar → `died` → hospital (sem morte
   permanente). **Resgate:** `spc_zancudo:payRansom` → `Charge` de R$ 100.000 para `SINK_FEE` (`zancudo.ransom`) → solto.
7. **Sair do jogo não escapa:** ao carregar o personagem, se há captura `active`, volta para a sala na mesma noite.

### 3.7 Tiro da Pistola Xeno
1. Quem atira (jogador ou NPC alienígena rastreado) → cliente desenha o raio azul e manda `spc_xeno:server:beam`.
2. Servidor valida (origem ≤ 150 m de quem enviou, alcance ≤ 85 m, ≤ 3 tiros/s) e repassa para quem está a ≤ 200 m.
3. Quem **controla** o ped atingido (o próprio jogador ou o dono do NPC) recebe o evento de dano do jogo com a arma
   Xeno → levita 2,5 s com aura azul, toma 3 de dano a cada 0,5 s, cai.

---

## 4. Banco de dados

**Banco:** MariaDB 11 (funciona também no 10.11), InnoDB, `utf8mb4`, horário **UTC** (`default_time_zone='+00:00'` em
`infra/mariadb/spc.cnf`). Migrações em `sp-capital-rp/packages/db/migrations/`, aplicadas **em ordem** por
`infra/scripts/migrate.sh`, que registra cada uma em `schema_migrations` (rodar duas vezes não reaplica).
**Nunca altere uma migração já aplicada em produção — crie a próxima (0016 é do Zancudo; 0017, do backup de loot).**

### 4.1 `0001_core.sql` — contas, personagens, staff, bans, whitelist, auditoria

**`accounts`** — uma linha por pessoa real (conta Discord).
| Coluna | Para que serve |
|--------|----------------|
| `id` | **O "ID" que aparece na tela de whitelist** e que a staff usa no `/liberar`. |
| `discord_id` | ID numérico do Discord (sem o prefixo `discord:`). Único. Obrigatório. |
| `license` | Licença Rockstar (`license:...`). Gravada na primeira conexão aprovada. Única. |
| `license2`, `fivem_id`, `steam_id` | Outros identificadores, guardados para ban e auditoria. |
| `whitelist_status` | `pending` (esperando), `approved` (liberado), `rejected` (negado), `suspended` (suspenso). Só `approved` entra. |
| `char_slots` | Quantos personagens pode ter (padrão 2). |
| `priority` | Prioridade de fila (0–100), para a fila futura (spec fila-whitelist §2). |
| `playtime_minutes` | Minutos jogados (somados ao sair). |
| `last_login_at` | Última conexão aceita. |
| `created_at`, `updated_at` | Datas automáticas. |

**`characters`** — personagens.
| Coluna | Para que serve |
|--------|----------------|
| `id` | Id interno (usado pelo ox_inventory como dono do inventário). |
| `citizenid` | ID público do personagem, `SPC` + 5 caracteres (ex.: `SPC4F2A1`). Único. |
| `account_id` | Dono (FK `accounts`). |
| `first_name`, `last_name` | Nome normalizado ("João Da Silva"). |
| `birthdate` | `AAAA-MM-DD`; idade 18–90. |
| `gender` | `m`, `f`, `x`. |
| `nationality` | Da lista da config (padrão "Brasileira"). |
| `cpf` | Número interno único; o CPF **mostrado** é o ID da conta (`GetPlayer().character.cpf`). Formato **fictício** `000.000.000-00` que **nunca é válido pela regra real** (o 1º dígito verificador é deslocado +1). Único. |
| `rg` | `00.000.000-0`. Único. |
| `phone_number` | `(11) 9XXXX-XXXX`. Único. **É a chave PIX.** |
| `appearance` | JSON de roupas/rosto (para o futuro sistema de aparência). |
| `inventory` | (migração 0003) JSON do inventário — **gerenciado só pelo ox_inventory**. |
| `starter_items_at` | (migração 0003) Quando o kit inicial foi entregue. `NULL` = ainda não. Garante entrega única. |
| `position` | JSON `{x,y,z,h}` salvo pelo servidor. |
| `status` | JSON `{hunger, thirst, stress}`. |
| `is_dead` | Para o futuro sistema de hospital. |
| `jail_minutes` | Pena restante (futuro sistema prisional). |
| `last_played_at` | Último salvamento. |
| `ck_at` | Morte permanente (CK). Personagem com isso não aparece nem conta slot. |
| `deleted_at` | Apagado (soft delete). |

**`staff`** — quem é staff. `account_id` (PK, FK accounts), `role` (`helper` < `mod` < `admin` < `head` < `dev` < `owner`;
cada um herda as permissões dos anteriores), `totp_secret` (2FA do painel futuro), `active` (1 = ativo; 0 = desativado
sem apagar).

**`bans`** — punições de banimento. `account_id` (pode ser `NULL` se banido só por identificador), `reason`,
`staff_account_id` (quem baniu; `NULL` = console), `expires_at` (`NULL` = **permanente**), `revoked_at` (preenchido no
`/unban`), `created_at`. Ban ativo = `revoked_at IS NULL` e (`expires_at IS NULL` ou `expires_at > NOW()`).

**`ban_identifiers`** — todos os identificadores de um ban: `ban_id` + `identifier` (`license:...`, `license2:...`,
`discord:...`, `fivem:...`, `steam:...`, `token:...`). `identifier` foi ampliado para 160 caracteres na 0003 (tokens de
hardware são longos). A conexão procura aqui. Apagar um ban apaga os identificadores (`ON DELETE CASCADE`).

**`warnings`** — advertências: `account_id`, `reason`, `points` (1–3), `staff_account_id`, `expires_at` (60 dias).
Pontos ativos = soma dos não expirados (5 = ban de 7 dias pelo regulamento; a aplicação disso ainda é manual).

**`whitelist_applications`** — formulários do Discord: `discord_id`, `answers` (JSON com as respostas), `status`
(`pending` → `interview` → `approved`|`rejected`), `reviewer_account_id`, `interview_at`, `retry_after` (quando pode
tentar de novo após reprovação: +7 dias).

**`audit_log`** — **toda ação de staff**: `staff_account_id`, `action` (ex.: `ban`, `kick`, `warn`, `whitelist.approve_id`),
`target` (ex.: `account:12`), `before_data`/`after_data` (JSON), `ip`, `created_at` (milissegundos).

### 4.2 `0002_bank_ledger.sql` — banco e livro-razão
**`bank_accounts`** — contas bancárias.
| Coluna | Para que serve |
|--------|----------------|
| `id` | Id da conta (o que o ledger usa). |
| `number` | Número visível. Personagens: `0002-0000123` (agência 0002 + id com 7 dígitos). Governo: `0001-000001`. |
| `owner_type` / `owner_id` | Dono: `character`, `business`, `organization` ou `government` + id. |
| `kind` | `checking` (corrente), `savings`, `salary`, `business`, `dirty` (sujo, para facções), `government`. |
| `balance` | **Saldo em centavos.** É um cache do ledger: **nunca altere à mão**; a reconciliação compara com a soma do ledger. |
| `pix_key` | Reservado (hoje a chave PIX é o telefone do personagem). |
| `frozen` | 1 = bloqueada (não pode ser debitada; pode receber). |
- Restrição: saldo não pode ficar negativo, exceto conta `government`.
- A migração cria a **conta do Governo** (`0001-000001`), que paga salários públicos e recebe impostos (no futuro).

**`ledger_tx`** — uma linha por transação: `tx_id` (ULID, PK — é isso que impede duplicar), `actor` (quem pediu:
`char:SPC...`, `staff:N`, `system`), `resource` (qual script pediu — auditoria), `created_at`.

**`ledger_entries`** — os lançamentos (particionada por mês). `tx_id`, `leg` (nº do movimento dentro da transação),
`account_id` (conta real) **ou** `system_account` (`MINT_*`/`SINK_*`/`CASH_VAULT`), `amount` (+ crédito / − débito, em
centavos), `balance_after` (saldo após, só para contas reais), `reason` (motivo padronizado `grupo.acao`, ex.:
`pix.send`), `ref_type`/`ref_id` (a que se refere, ex.: `zancudo_capture` / `7`), `actor`, `created_at`.
O `spc_core` cria sozinho as partições dos próximos 3 meses (`server/partitions.lua`); o que passar cai em `pmax`.

### 4.3 `0003_inventory_vehicles.sql`
- `characters.inventory` e `characters.starter_items_at` (ver acima).
- **`vehicles`** (mínima, para o ox_inventory ter porta-luvas/porta-malas): `owner_type`/`owner_id`, `model`, `plate`
  (Mercosul `ABC1D23`, única), `state` (`garage`/`out`/`impound`/`destroyed`/`seized`), `garage`, `fuel` (0–100),
  `engine`/`body` (0–1000), `mods` (JSON), `mileage_km`, `glovebox`/`trunk` (JSON do ox_inventory).
  Usada pelo `spc_vehicles` (spec `specs/veiculos.md`), que ganhou mais colunas na migração 0008.
- `ban_identifiers.identifier` → 160 caracteres.

### 4.4 `0015_zancudo.sql`
**`zancudo_captures`** — capturas do Projeto ET: `character_id`, `captured_by` (`alien`|`army`), `night` (1–3),
`status` (`active` = preso agora; `paid` = pagou o resgate; `died` = morreu na 3ª noite; `released` (reservado);
`escaped_staff` = solto pela staff), `created_at`, `ended_at`. **Uma captura `active` faz o personagem voltar para a sala
ao entrar no jogo.**
**`zancudo_clues`** — pistas achadas: `character_id` + `clue_id` (PK: uma vez por personagem), `found_at`.

### 4.5 Demais migrações
`0004` prova da whitelist · `0005` aluguel de carros · `0006` economia · `0007` celular · `0008` veículos dos jogadores ·
`0009` empregos · `0010` grupos de serviço · `0011` polícia (ficha e multas) · `0012` CNH · `0013` imóveis · `0014` empresas.
As colunas estão comentadas no próprio SQL; quem usa cada tabela está em `MAPA-RECURSOS.md`.

### 4.6 Consultas de auditoria (`packages/db/queries/`)
- `reconcile.sql`: deve retornar **0 linhas** — contas cujo `balance` difere da soma do ledger, e transações que não somam zero.
- `mint_sink_daily.sql`: dinheiro criado (`MINT_*`) e destruído (`SINK_*`) por dia nos últimos 30 dias.

---

## 5. Recursos do jogo, arquivo por arquivo

Esta seção detalha os recursos da **base**. Os demais (polícia, hospital, empregos, casas, crimes, cassino...) estão
resumidos em `MAPA-RECURSOS.md`, gerado do código, e explicados na spec de cada um.

Ficam em `sp-capital-rp/game/resources/`. A pasta entre colchetes é só agrupamento do FiveM.
Cada recurso tem um `fxmanifest.lua` (a "ficha" do recurso: nome, versão, dependências, quais arquivos rodam no
servidor `server_scripts`, no cliente `client_scripts`, nos dois `shared_scripts`, e a página NUI `ui_page`).

**Ordem de inicialização no `server.cfg` (importa!):**
a lista certa está em `game/server.cfg.example`. Regras: `oxmysql` e `ox_lib` primeiro; `spc_bridge` e `spc_logs` antes do
`spc_core`; `ox_inventory` depois do `spc_core`; `spc_phone` depois do `pma-voice`.
`spc_xeno` (antes do `ox_inventory`, por causa da arma `WEAPON_XENOPISTOL`) e `spc_zancudo` seguem desligados até a Etapa 3.

### 5.1 `spc_core` — o núcleo
**Função:** quem é o jogador (conta), qual personagem está usando, o que pode fazer (permissões) e todo o dinheiro
(ledger). Todos os outros recursos dependem dele. Spec: `specs/spc_core.md` e `specs/ledger.md`.

**`fxmanifest.lua`** — depende de `oxmysql` e `ox_lib`. Lógica e config só no servidor (o cliente não recebe regras).
Carrega na ordem: config → util → identity → permissions_core → ledger_core → db → log → players → permissions →
ledger → connection → characters → persistence → commands → exports → dev. Cliente: `client/main.lua`.

**`shared/config.lua`** — todas as configurações (mude aqui, não no meio do código):
| Chave | Valor | Para que serve |
|-------|-------|----------------|
| `DefaultCharSlots` | 2 | Vagas de personagem quando a conta não define |
| `StarterMoney` | 500000 | Dinheiro inicial em **centavos** (R$ 5.000) |
| `Nationalities` | lista | Nacionalidades aceitas na criação |
| `MinAge` / `MaxAge` | 18 / 90 | Idade permitida do personagem |
| `BlockedNameWords` | lista | Palavras proibidas em nomes (compara sem acento e minúsculo; "teste" está na lista!) |
| `DefaultSpawn` | aeroporto | Onde nasce quem não tem posição salva |
| `SaveIntervalMs` | 5 min | Intervalo do salvamento automático |
| `SaveBatchSize` / `SaveBatchDelayMs` | 25 / 1 s | Salva em lotes de 25 com 1 s de pausa (não trava o servidor com 500 jogadores) |
| `RateLimits` | por callback | Tempo mínimo entre chamadas: listar 1 s, criar 5 s, selecionar 2 s |
| `StaffRoles` | ordem | Hierarquia de staff, do menor ao maior |
| `RolePermissions` | por cargo | Permissões que cada cargo **acrescenta** (herda as anteriores). `owner` tem `*` (tudo). |
| `Ledger.MaxLegs` | 10 | Máximo de movimentos por transação |
| `Ledger.MaxAmount` | 10^12 | Valor máximo por movimento (centavos) |
| `Ledger.GovernmentCanGoNegative` | false | Se a conta do governo pode ficar negativa |
| `Ledger.SystemAccounts` | mapa | Contas de sistema válidas e o tipo (`mint`/`sink`/`neutral`). **Conta fora desta lista é recusada.** |
| `Ledger.AlertSingleMovement` | 100000000 | Movimento ≥ R$ 1 milhão gera log de alerta |

Permissões existentes hoje: `players.read`, `whitelist.review`, `tickets.handle` (helper); `players.kick`,
`players.spectate`, `players.teleport`, `players.revive`, `warnings.write`, `bans.temp`, `logs.read` (mod);
`bans.write`, `inventory.read`, `vehicles.manage` (admin); `economy.read`, `orgs.manage`, `staff.manage` (head);
`server.manage`, `economy.revert` (dev); `*` (owner). **Mudou permissões? Rode `lua5.4 infra/scripts/gen-permissions.lua`**
para atualizar `packages/shared/permissions.json` (a API usa esse arquivo).

**`shared/util.lua`** — utilitários puros:
- `SPC.RateLimit.new()` → limitador; `:allow(chave, intervaloMs, agoraMs)` devolve `true` se passou o intervalo;
  `:clear(prefixo)` apaga as chaves de um jogador (ao sair).
- `SPC.Util.ulid(agoraMs, rand)` → id de 26 caracteres ordenável por tempo (usado como `tx_id`).
- `SPC.Util.isUlid(s)` → valida o formato.
- `SPC.Util.formatBRL(centavos)` → `"R$ 1.234,56"` (negativo: `"-R$ 999,50"`).
- `SPC.Util.bindNulls(sql, params)` → ver seção 2.9. **Este arquivo também é carregado pelo spc_admin e spc_zancudo**
  (`@spc_core/shared/util.lua`).

**`shared/identity.lua`** — regras de identidade (puras):
- `citizenId(rand)` → `SPC` + 5 caracteres base36.
- `cpf(rand)` → CPF fictício; `isGameCpf(cpf)` valida pela regra do jogo; `isRealCpf(cpf)` valida pela regra real
  (usada nos testes para garantir que **nunca** geramos um CPF real válido). Não troque a regra.
- `rg(rand)`, `phone(rand)` → formatos de RG e telefone `(11) 9XXXX-XXXX`.
- `foldAscii(s)` → tira acentos e põe minúsculo (para comparar com a lista bloqueada).
- `normalizeName(nome, bloqueadas)` → valida (2–20 caracteres, só letras/acentos/espaço/hífen/apóstrofo, ≥ 2 letras,
  sem palavra bloqueada) e capitaliza. Devolve `nome` ou `nil, erro`.
- `validateBirthdate('AAAA-MM-DD', hoje, min, max)` → data real (inclui 29/02 em bissexto) e idade no intervalo.
- `isValidGender(g)` → `m`/`f`/`x`.

**`shared/permissions_core.lua`** — `build(cargos, permissõesPorCargo)` monta o conjunto efetivo de cada cargo com
herança; `has(conjunto, perm)` aceita `*` e curinga por prefixo (`players.*`).

**`shared/ledger_core.lua`** — o cérebro do dinheiro (puro, sem banco):
- `validate(tx, cfg)` → confere formato: 1–10 movimentos; valor **número inteiro** 1..MaxAmount (string é recusada);
  motivo no padrão `^[a-z_]+%.[a-z_]+$`; contas válidas; não pode ser a mesma conta; não pode ser sistema→sistema;
  `txId` (se veio) tem de ser ULID.
- `accountIds(tx)` → ids das contas reais em ordem crescente (ordem de bloqueio no banco, evita deadlock).
- `plan(tx, contas, cfg)` → aplica os movimentos em sequência sobre os saldos lidos e devolve os saldos novos e os
  lançamentos; recusa conta inexistente, conta **congelada** (atenção: o banco devolve `0/1`, e em Lua `0` é verdadeiro,
  por isso a comparação é explícita) e saldo insuficiente (exceto governo se permitido).
- `flows(tx, cfg)` → quanto foi criado (mint) e destruído (sink), para métricas.

**`server/db.lua`** — adaptador do oxmysql. `SPC.DB.query/single/scalar/insert/update` (todos passam por `bindNulls`),
`SPC.DB.transaction(fn)` (usa `MySQL.startTransaction`; `fn(query)` devolve `true` para gravar, `false` para desfazer;
erro de SQL também desfaz), `SPC.DB.int(v)` (converte número/string de BIGINT em inteiro), `SPC.DB.placeholders(n)`
(`"?, ?, ?"`). **Único arquivo que conhece a API do oxmysql.**

**`server/log.lua`** — `SPC.Log(categoria, ação, dados, nível)`: manda para o `spc_logs` se estiver rodando; se não,
imprime só `warn`/`alert` no console.

**`server/players.lua`** — sessões em memória: `SPC.Players.add/get/setCharacter/remove/sourceByCitizen/byDiscord`.
`snapshot(src)` devolve uma **cópia** só de leitura (nunca exponha a tabela interna). `SPC.Limiter` + `SPC.allow(src, nome)`
aplicam os rate limits da config.

**`server/permissions.lua`** — `SPC.Permissions.has(src, perm)` (console `src == 0` pode tudo; staff pelo cargo;
depois pergunta aos "provedores" registrados por outros recursos), `registerProvider(fn, recurso)` (provedores são
removidos quando o recurso para), `rank(cargo)`, `outranks(a, b)` (a tem cargo **estritamente** maior que b).

**`server/ledger.lua`** — o ledger com banco:
- `executeWith(query, tx, ator, recurso)` → dentro de uma transação já aberta: valida; grava `ledger_tx` com
  `INSERT IGNORE` (se já existia → devolve `duplicate = true` e não faz nada); bloqueia as contas (`FOR UPDATE`, em ordem);
  planeja; atualiza saldos; insere os lançamentos (um insert com várias linhas). Usado também na criação de personagem.
- `afterCommit(tx, resultado, ator, recurso)` → log `money.tx` (alerta se ≥ R$ 1 milhão) e evento
  `spc_core:server:ledgerCommitted(txId, mint, sink, saldos)`.
- `execute(tx, ator, recurso)` → valida, gera o `txId` **antes** (para nova tentativa ser idempotente), abre a transação,
  chama `executeWith`, devolve `true, {txId, duplicate}` ou `false, códigoDeErro`.
- `pay(src, valor, deOnde, motivo, ref, recurso)` → credita o personagem ativo a partir de `MINT_*` (string) ou de uma conta
  real (número). `charge(src, valor, paraOnde, motivo, ref, recurso)` → debita para `SINK_*` ou conta real.
  `transfer(de, para, valor, motivo, ref, ator, recurso)` → entre duas contas reais.
- `balance(conta)`, `statement(conta, limite)` (últimos lançamentos, máx. 100), `debitedToday(conta, motivo)` (soma dos
  débitos do dia em UTC — usado no limite diário de caixa).

**`server/connection.lua`** — conexão (fluxo 3.1):
- `MESSAGES` = textos mostrados ao jogador recusado (pending mostra o ID e o canal `spc_whitelist_channel`).
- `identifiersOf(src)` e `SPC.tokensOf(src)` (tokens de hardware como `token:...`).
- `findBan(identificadores, conta)` → ban ativo por identificador/token ou por conta.
- `SPC.checkAccount(ids, tokens)` → devolve a conta aprovada ou `nil, motivo, ban, info` (`info.id` = ID da conta para
  mostrar). **Cria a conta pendente** quando não existe nenhuma.
- `playerConnecting` → usa `deferrals` (tela de carregamento com mensagens), aplica tudo, guarda a sessão em `pending`
  (por license, válida por 120 s).
- `playerJoining` → transforma a pendência em sessão com o `source` definitivo; dispara `spc_core:server:playerJoined`.
- Uma thread limpa pendências velhas a cada 60 s.

**`server/characters.lua`** — personagens (fluxo 3.2):
- `Characters.list(conta)`, `Characters.validate(dados)`, `Characters.create(sessão, dados)` (até 5 tentativas se gerar
  citizenid/CPF/RG/telefone repetido; tudo numa transação: personagem + conta bancária + R$ 5.000 iniciais),
  `Characters.select(sessão, citizenid)` (só da própria conta; grava state bags; dispara os eventos de carregado).
- Callbacks para o cliente, todos com sessão obrigatória e rate limit: `spc_core:characters:list` (devolve também
  `slots` e `nationalities`), `spc_core:characters:create`, `spc_core:characters:select`.

**`server/persistence.lua`** — `SPC.saveCharacter(src, sessão)` (posição lida **no servidor**, status do state bag);
thread de salvamento em lotes; `playerDropped` salva, soma o tempo jogado, remove a sessão e dispara
`spc_core:server:playerDropped(src, citizenid)`; `onResourceStop` salva todos (restart).

**`server/commands.lua`** — comandos vindos do painel/bot pelo `spc_bridge` (só `AddEventHandler`!):
`spc:cmd:player.kick` (`{citizenid}` ou `{license}`, `reason`) e `spc:cmd:account.refresh` (`{discordId}`: reconfere a
conta; se não está mais aprovada, derruba; atualiza cargo de staff e slots). Respondem com `exports.spc_bridge:Ack`.

**`server/exports.lua`** — API pública para outros recursos:
| Export | Retorno / uso |
|--------|---------------|
| `GetPlayer(src)` | Cópia `{source, accountId, license, discordId, staffRole, character={id, citizenid, firstName, lastName, birthdate, gender, cpf, rg, phone, bankAccountId}}` ou `nil` |
| `GetSourceByCitizenId(cid)` | `source` online ou `nil` |
| `HasPermission(src, perm)` | `true/false` |
| `GetBankAccountId(src)` | Conta corrente do personagem ativo |
| `Outranks(a, b)` | Cargo de `a` > cargo de `b` |
| `GetGroups(src)` / `SetGroup(src, nome, grau)` | Grupos (emprego/facção); `SetGroup` atualiza state bag e avisa o ox_inventory (`spc_core:server:groupsChanged`) |
| `RegisterPermissionProvider(fn)` | Outro recurso responde permissões próprias (ex.: polícia) |
| `Execute(tx, ator)` | Transação genérica |
| `Transfer(de, para, valor, motivo, ref, ator)` | Entre contas |
| `Pay(src, valor, de, motivo, ref)` / `Charge(src, valor, para, motivo, ref)` | Creditar/debitar o personagem |
| `GetBalance(conta)`, `GetStatement(conta, limite)`, `GetDebitedToday(conta, motivo)` | Consultas |
| `GetAccountByPhone(telefone)` | `{accountId, citizenid, name}` — usado no PIX |

**`server/dev.lua`** — **só com `setr spc_dev 1`** (nunca em produção): `/spc_personagens`, `/spc_criar Nome Sobrenome
AAAA-MM-DD m|f|x`, `/spc_entrar SPCXXXXX`, `/spc_saldo`. Existiam para testar antes da tela de personagens.

**`client/main.lua`** — recebe `spc_core:client:characterLoaded` e faz o spawn (modelo masculino/feminino, posição,
colisão, tira a tela de carregamento) e dispara `spc_core:client:spawned` (o HUD e a tela de personagens escutam).
Usa `GetHashKey` em vez da sintaxe `` `modelo` `` para o arquivo passar no `luac` do CI.

### 5.2 `spc_logs` — logs de jogo
`exports.spc_logs:Log(categoria, ação, dados, nível)`; níveis `debug`/`info`/`warn`/`alert`. Junta em memória e envia a
cada 2 s ou 500 registros para o `spc_bridge` (evento local `spc_bridge:logs`). Se a ponte não estiver ligada, segura até
20.000 (descarta `debug` primeiro). `alert` também aparece no console. Com `spc_dev 1` e sem ponte, imprime tudo.
Se `dados.src` existir, preenche `citizenid` e `license` sozinho. **Nunca grava no MariaDB** (decisão ADR-0007).

### 5.3 `spc_bridge` — ponte com o Redis (JavaScript)
- **`protocol.js`** (puro): `sign(segredo, corpo)`; `verify(bruto, segredo, agora, cache)` valida o envelope
  (assinatura em tempo constante, id ≤ 64, tipo `^[a-z]+\.[a-z_]+$`, ator string, `ts` com no máximo 30 s de diferença,
  id não repetido); `ReplayCache` guarda ids por 10 min.
- **`server.js`**: lê as convars `spc_redis_url` e `spc_bridge_secret` (sem segredo = recusa todos os comandos);
  - recebe lotes de log (`on('spc_bridge:logs')`) e grava no stream `spc:logs` (até 50 lotes em espera se o Redis cair);
  - assina o canal `spc:cmd` → valida → dispara o evento local `spc:cmd:<tipo>(id, payload, ator)` → espera
    `exports.spc_bridge:Ack(id, ok, resultado)` por 10 s (senão responde `timeout`) em `spc:ack:<id>`;
  - mantém o conjunto `spc:online` (jogadores online) para o `/status`;
  - publica eventos `player.joined`/`player.dropped` em `spc:evt`;
  - exports: `Ack`, `Publish(tipo, payload)`, `IsConnected()`.
- **Instalação:** rodar `npm ci --omit=dev` dentro de `spc_bridge/` (gera `node_modules` com a biblioteca `redis`).
- **`protocol.test.js`**: testes; rodar com `node 'caminho/protocol.test.js'` (**não** `node --test` com o caminho, porque
  `[spc-core]` vira padrão de busca e roda 0 testes).

### 5.4 `spc_admin` — staff
- **`shared/admin_core.lua`** (puro): `parseDuration('24'|'perm')` (1–8760 h), `canBan(duração, temBansWrite, temBansTemp)`
  (moderador até 72 h), `reason(args, a_partir_de)` (junta palavras, mínimo 5 caracteres, máximo 255), `parseTarget`,
  `parsePoints` (1–3). `WarnDays = 60`.
- **`server/db.lua`**: `DB.insert/update/scalar/transaction` com `bindNulls` (este recurso é o dono da **escrita** em
  `bans`, `ban_identifiers`, `warnings`, `audit_log`).
- **`server/main.lua`**: comandos (todos conferem permissão no servidor e gravam auditoria + log):
  | Comando | Permissão | O que faz |
  |---------|-----------|-----------|
  | `/staff` | `players.read` | Liga/desliga modo staff (state bag `staffMode`); necessário para tp/noclip/spec |
  | `/kick ID motivo` | `players.kick` | Derruba (não funciona em staff de cargo ≥ ao seu) |
  | `/warn ID 1-3 motivo` | `warnings.write` | Advertência por 60 dias; mostra pontos ativos |
  | `/ban ID horas\|perm motivo` | `bans.temp` (≤72 h) / `bans.write` | Ban com todos os identificadores e tokens |
  | `/unban banId motivo` | `bans.write` | Revoga |
  | `/tp ID`, `/bring ID`, `/tpm` | `players.teleport` + modo staff | Teleportes (`/tpm` = marcador do mapa) |
  | `/noclip` | `players.teleport` + modo staff | Voar atravessando paredes |
  | `/spec ID` (sem ID para sair) | `players.spectate` + modo staff | Observar |
  | `/reviver ID` | `players.revive` | Dispara `spc_admin:server:revive` (futuro hospital) e ressuscita |
  | `/coords` | `players.read` | Mostra `vec4(x, y, z, h)` — **use para ajustar coordenadas** |
  O console do servidor (`src = 0`) pode usar os comandos de punição. `SPCAdmin.ban` existe para os testes.
- **`client/main.lua`**: noclip (W/S/Espaço/Ctrl, Shift rápido, Alt lento), `/tpm` (acha o chão), spectate (aproxima
  invisível e observa), reviver.

### 5.5 `spc_multichar` — tela de personagens
- **`client.lua`**: quando o jogador fica ativo, congela, põe câmera fixa, esconde HUD, pede a lista (tenta 15 vezes,
  1 por segundo, porque a sessão do servidor pode estar sendo criada), abre a NUI. Callbacks NUI `create` e `select`
  chamam o `spc_core`. Ao spawnar, mostra o ped e o HUD.
- **`html/index.html`, `style.css`, `app.js`**: cartões dos personagens + cartões vazios ("+ Criar personagem");
  formulário (nome, sobrenome, nascimento, gênero, nacionalidade); traduz os códigos de erro do servidor para português.
  Importante: `[hidden] { display: none !important; }` no CSS (sem isso, a lista e o formulário aparecem juntos).

### 5.6 `spc_hud` — HUD
- **`client.lua`**: envia para a NUI **só o que mudou**: vida e colete (250 ms), voz (`pma-voice` state `proximity`,
  falando), rua/bairro e bússola (500 ms), velocímetro e combustível (100 ms, só no veículo; radar só no veículo).
  Fome/sede/estresse e rádio chegam por state bag (sem laço). Export `SetVisible(bool)`. Começa escondido e aparece
  no spawn.
- **`html/`**: barras verticais (vida, colete, fome, sede, estresse), indicador de voz, rádio, bússola com rua,
  velocímetro. Dentro de veículo, as barras sobem para não cobrir o radar.

### 5.7 `spc_needs` — fome, sede e estresse
- **`shared/needs_core.lua`** (puro): `Defaults` (100/100/0), `DecayPerMinute` (fome 0,55, sede 0,83, estresse −1),
  `Items` (efeitos: água +35 sede; refrigerante +5 fome +25 sede −2 estresse; café +10 sede −5 estresse; misto +30 fome;
  pastel +35 fome −5 sede −3 estresse), `normalize`, `decay(status, minutos, fator)` (fator 0 = pausado, 0,5 = preso),
  `applyItem`, `starveDamage` (5 se fome ou sede = 0), `isLow` (< 15).
- **`server/main.lua`**: a cada 60 s, para todos os personagens carregados: decai (pausa em modo staff ou caído;
  metade preso), dano se zerado, aviso a cada 5 ciclos. Ao comer/beber: escuta o evento local
  `ox_inventory:usedItem(jogador, item)` e aplica a tabela. Exports `GetStatus`, `AddStress(src, valor, motivo)`,
  `SetStatus(src, chave, valor)` (logado).
- **`client/main.lua`**: aplica o dano de fome e o tremor de câmera conforme o estresse (60+ leve, 85+ forte).

### 5.8 `spc_bank` — Banco Capital
- **`shared/config.lua`**: 8 agências (coordenadas a conferir no jogo), modelos de caixa eletrônico, distância máxima
  3 m, limites (caixa: saque R$ 2.000/op e R$ 10.000/dia, depósito R$ 2.000/op; agência: saque R$ 50.000/op, depósito
  R$ 1.000.000/op; PIX R$ 100.000/op; imposto 1% acima de R$ 50.000), cooldown 2 s.
- **`shared/bank_core.lua`** (puro): `parseAmount`, `distance`, `nearBranch`, `pixTax`, `pixLegs` (movimentos do PIX
  com o imposto na mesma transação), `normalizePhone` (aceita só dígitos ou formatado; exige `119...`).
- **`server/main.lua`**: `context(src, onde, coordsCaixa)` (carregado? cooldown? perto?), `withdraw`, `deposit`, `pix`,
  `info` (saldo + extrato de 20). Callbacks `spc_bank:info/withdraw/deposit/pix`. Exports `Pix(src, telefone, valor)` e
  `Info(src)` para o futuro app do celular (`onde = 'phone'`: sem exigir proximidade, mas não saca nem deposita).
  **Limitação documentada:** no caixa, o servidor confia na posição do caixa enviada pelo cliente.
- **`client/main.lua`**: ox_target nos modelos de caixa e nas agências (com blip); menus do ox_lib (saldo, sacar,
  depositar, PIX, extrato); traduz erros.

### 5.9 `spc_zancudo` — Fort Zancudo e Projeto ET
Spec: `specs/fort-zancudo-projeto-et.md`. Fluxo completo na seção 3.6.

**`fxmanifest.lua`** — depende de `spc_core`, `oxmysql`, `ox_lib`, `ox_target`. Carrega `@spc_core/shared/util.lua`
(para `bindNulls`). NUI `html/index.html` com os sons `html/sounds/*.ogg`.

**`shared/config.lua`** (`SPCZ.Config`) — **todas as coordenadas são aproximadas: conferir no jogo com `/coords`.**
| Chave | Para que serve |
|-------|----------------|
| `Base` | Centro da base (referência de distância) |
| `SpawnRadius` / `DespawnRadius` | NPCs da superfície nascem a ≤ 450 m e somem a > 550 m |
| `NearBaseRadius` | 600 m: distância máxima para o servidor aceitar avistamento/morte de soldado |
| `Hatch` / `HatchRadius` | Escotilha escondida e raio de interação (1,5 m) |
| `Underground.Interior` | Ponto do interior do bunker (para ligar os "entity sets") |
| `Underground.Arrival` / `Exit` / `Ladder` | Chegada no subsolo, saída ao lado da escotilha, escada de volta |
| `Underground.EntitySets` | Decoração do bunker que é ligada |
| `Interrogation.Room` / `BucketBase` | Sala de interrogatório e base do bucket isolado (`5000 + source`) |
| `ReleasePoint` | Onde é solto quem paga o resgate (estrada fora do portão) |
| `HospitalPoint` | Onde acorda quem morre (até o `spc_ems` existir) |
| `Alarm` | Cooldown 5 min, sirene 90 s, nome do som da sirene |
| `Spot` | Avistamento: 25 m de distância, 2 s vendo, 4 s de rádio |
| `Chase` | Até 3 perseguições ao mesmo tempo, 8 min máx., fuga a 2,5 km por 60 s, captura com vida ≤ 120, raio da nave 5 s/15 m, 5 estrelas |
| `Nights` / `NightMinutes` | 3 noites de 4 minutos reais |
| `RansomReais` | 100000 (R$ 100 mil) |
| `Funeral` | Cooldown 5 min, soldado volta em 10 min, 1 aviso por jogador a cada 10 s, local da cerimônia |
| `Clues` | 10 pistas: id → coordenada, título e texto (panfletos, lousa "PLANEJAMENTO PROS ETs", página, rádio, pegadas) |
| `ClueHints` | Dicas liberadas com 3, 6 e 9 pistas |
| `Texts.Sessions` | Tipos de noite que alternam: `drip` (gota) e `room` (sala sem dormir) |

**`shared/npcs.lua`** — listas de NPCs. **A ordem (índice) é a identidade do NPC**: todos os clientes geram a mesma lista,
e o servidor anuncia "soldado #7 morreu". Não reordene a lista com o servidor rodando.
- `SPCZ.Soldiers`: 8 em treino físico + instrutor, 2 guardas no portão, vigia na torre, 4 marchando (`slot` = posição na
  fila), 3 no estande de tiro (`target` = alvo), 2 mecânicos. Campos: `model`, `coords`, `scenario` (animação do GTA),
  `role`, `weapon`.
- `SPCZ.MarchRoute`: pontos do circuito da marcha. `SPCZ.Jets` / `SPCZ.JetRoute`: 2 caças e o circuito de voo.
- `SPCZ.FuneralLayout`: caixão, capelão e 6 posições da guarda de honra.
- `SPCZ.Aliens`: instrutor humano, 6 alienígenas treinando, 2 no bilhar (`slot` 0/1 alternam a tacada), 3 na fábrica,
  4 vagando e 2 guardas (armados com a Pistola Xeno).
- `SPCZ.PoolTable`, `SPCZ.WeaponBench`, `SPCZ.Ufo` (prop da nave e altura).

**`shared/zancudo_core.lua`** (puro): `distance`, `near`, `canAlarm` (cooldown), `escapeProgress` (acumula tempo longe;
zera se voltar perto), `chaseExpired`, `validCaptor` (`alien`/`army`), `startInterrogation`, `advance` (troca de noite ou
`died` na 3ª), `sessionFor(noite)`, `ransomCents`, `hintFor`, `newHint`.

**`server/main.lua`** — decide tudo:
- Estado em memória `SPCZ.State`: último alarme, último funeral, soldados mortos (índice → hora de voltar),
  perseguições, capturas, quem está no subsolo, último aviso de cada jogador.
- `SPCZ.findClue(src, id)`, `SPCZ.enterHatch(src)`, `SPCZ.exitLadder(src)`, `SPCZ.spotted(src)`, `SPCZ.endChase(src, motivo)`,
  `SPCZ.checkChases(deltaMs)` (no subsolo não há fuga por distância), `SPCZ.capture(src, por)`, `SPCZ.finish(src, status,
  destino)`, `SPCZ.payRansom(src)`, `SPCZ.checkCaptures()`, `SPCZ.soldierKilled(src, índice)`.
- Callbacks com rate limit: `spc_zancudo:clue`, `enterHatch`, `exitLadder`, `spotted`, `captured`, `payRansom`,
  `soldierKilled`, e `spc_zancudo:deadSoldiers` (lista para quem chega perto).
- Laço de 2 s: confere perseguições e noites.
- Ao carregar o personagem: retoma captura `active`.
- Comando de staff `/zancudo soltar ID` (permissão `players.revive`).
- Ao morrer na 3ª noite: se o `spc_ems` existir, chama `exports.spc_ems:Kill(src, 'zancudo_interrogation')`; senão, o
  cliente acorda no hospital.

**`client/util.lua`** (`SPCZC.U`): carregar modelo/animação, criar ped local (ou de rede para perseguidores), dar arma,
apagar entidade, distância, avisos, janela de texto (`readText`), grupos de relacionamento `SPCZ_ARMY`/`SPCZ_ALIEN`
(`setHostile(true)` durante a perseguição).
**`client/ambient.lua`**: nasce/some por distância; marcha; caças em circuito; detecta soldado morto **por você** e avisa o
servidor; funeral (caixão, capelão, continência, 3 salvas, ~2 min); soldados voltam após o tempo.
**`client/underground.lua`**: liga o interior do bunker, cria mesa de bilhar, bancada e a Pistola Xeno na bancada,
alienígenas (registra os armados no `spc_xeno` com `Track`), bilhar alternando, detecção (linha de visão + 2 s → rádio
4 s; se o alienígena morrer, nada), escada de volta.
**`client/clues.lua`**: zonas ox_target "Examinar" em cada pista e "Abrir a escotilha" (sem blip).
**`client/chase.lua`**: sirene (se perto), perseguição (estrelas visuais `SetFakeWantedLevel`, sem acionar polícia do GTA):
no subsolo 4 alienígenas com a Pistola Xeno; na superfície 2 blindados com soldados de arma de choque, 2 caças que só
acompanham e a nave com raio. Captura por vida baixa, perseguidor colado 3 s, ou nave 5 s em cima. Saiu do subsolo
perseguido → a caçada continua na superfície.
**`client/interrogation.lua`**: **tela 100% preta, só áudio**; transporte com som (raio da nave ou caminhão + respiração
no saco); ambiente da noite; atos a cada 35–55 s (`braco`, `perna`, `socos`) com a legenda única "(tortura)"; gritos com
`PlayPain` (IDs em `SCREAMS`/`GROANS`, a validar no jogo); tecla **E** abre o resgate; aviso discreto do resgate por 10 s
no começo de cada noite; ao sair libera tudo (ou fica preto até acordar no hospital se morreu).
**`html/index.html` + `app.js`**: toca os sons (`play`, `loop`, `stop`, `stopAll`) e mostra só "(tortura)", o aviso do
resgate e o retorno ("saldo insuficiente"). **`html/sounds/*.ogg`**: 12 sons sintetizados por `tools/torture-audio`
(crack, crack_heavy, punch, drip, chain, door, heart, breath_fast, breath_bag, hum, truck, beam_up).

### 5.10 `spc_xeno` — Pistola Xeno
- **`stream/w_pi_xeno.ydr`** (modelo 3D) e **`stream/w_pi_xeno.ytd`** (texturas): **gerados** por
  `tools/xeno-pistol/build.sh`. Não edite à mão; regenere.
- **`meta/weapons.meta`**: a arma `WEAPON_XENOPISTOL` (modelo `w_pi_xeno`, som `AUDIO_ITEM_STUNGUN`, munição do tipo
  pistola, 10 tiros por pente, dano 16, 0,65 s entre tiros, alcance 80 m, sem clarão/rastro de bala — o raio é feito
  pelo script —, luz do disparo azul, nome exibido `WT_XENOPISTOL`).
- **`meta/weaponarchetypes.meta`**: liga o modelo `w_pi_xeno` às texturas `w_pi_xeno`.
- **`meta/weaponanimations.meta`**: animações de pistola do jogo em 3ª pessoa (`Default`) e 1ª pessoa
  (`FirstPerson`, `FirstPersonAiming`, `FirstPersonRNG`).
- **`fxmanifest.lua`**: declara os 3 `.meta` como `data_file` (WEAPONINFO_FILE, WEAPON_METADATA_FILE,
  WEAPON_ANIMATIONS_FILE). Tudo em `stream/` é carregado automaticamente.
- **`shared/xeno_core.lua`** (puro): `Config` (cor azul, duração do raio, alcance 80, levitação 2,5 s, altura 2,6 m,
  dano 3 a cada 0,5 s, raio de retransmissão 200 m, 3 tiros/s), `validBeam`, `liftVelocity`, `ticksDue`, `allowShot`.
- **`server/main.lua`**: evento de rede `spc_xeno:server:beam(de, para)` (**é rede de propósito**: só visual) → valida e
  repassa para quem está perto.
- **`client/main.lua`**: nome da arma (`AddTextEntry`); raio (linhas azuis + luz + efeitos `scr_rcbarry1`); detecta
  seus disparos e os dos NPCs registrados (`exports.spc_xeno:Track(ped)`); levitação de quem é atingido (escuta
  `CEventNetworkEntityDamage` com a arma Xeno; só quem controla o ped aplica); export `IsXeno(hash)`.

---

## 6. Sobreposição do ox_inventory

`sp-capital-rp/game/overlays/ox_inventory/` = arquivos nossos copiados **para dentro** do `ox_inventory` por
`infra/scripts/install-overlays.sh <caminho do ox_inventory>`. O script renomeia (uma vez) `data/items.lua` →
`items_upstream.lua` e `data/weapons.lua` → `weapons_upstream.lua` e copia os nossos, que carregam os originais e
acrescentam/substituem os nossos. **No `server.cfg`: `setr inventory:framework "spc"`.**
- **`modules/bridge/spc/server.lua`**: ponte de framework "spc": inventário do jogador na coluna `characters.inventory`
  (dono = `characters.id`), porta-luvas/porta-malas na tabela `vehicles`; carrega ao `spc_core:server:characterLoaded`;
  salva/remove ao `spc_core:server:playerDropped`; atualiza grupos ao `groupsChanged`; recarrega todos se o ox_inventory
  reiniciar; **kit inicial uma única vez** (`UPDATE ... starter_items_at ... IS NULL` só entrega se mudou 1 linha):
  R$ 500, celular, RG com nome/RG/CPF/nascimento, 2 águas, 2 mistos-quentes. Licenças (CNH) ainda retornam `false`.
- **`modules/bridge/spc/client.lua`**: grupos do state bag `groups` para o ox_inventory.
- **`data/items.lua`**: itens em português — `money` (dinheiro), `dirty_money`, `phone`, `radio`, `id_card` (RG),
  `driver_license` (CNH), `water`, `soda`, `coffee`, `sandwich` (misto-quente), `pastel`, `bandage`, `medkit`,
  `lockpick`, `repairkit`, `fuelcan`. Comida e bebida têm animação de uso (é ela que dispara o evento que o `spc_needs`
  escuta) e **substituem** os originais (para não herdar o `client.status` do ox_inventory).
- **`data/weapons.lua`**: adiciona `WEAPON_XENOPISTOL` ("Pistola Xeno", munição `ammo-plasma`) e a munição
  `ammo-plasma` ("Célula de plasma"). Arma de NPC: não vender nem deixar fabricar.

---

## 7. API (`services/api`)

Fastify + TypeScript (Node 22). Serve o bot (e, no futuro, o painel). Spec: `specs/api-e-bot-whitelist.md`.

| Arquivo | Para que serve |
|---------|----------------|
| `src/config.ts` | Lê variáveis de ambiente e valida (zod). Obrigatórias: `SPC_API_TOKEN` (≥ 32 caracteres), `SPC_BRIDGE_SECRET` (≥ 16). Banco: `DB_HOST/DB_PORT/DB_USER/DB_PASSWORD/DB_NAME` ou `DB_SOCKET`. `REDIS_URL`. `PORT` (padrão 3100). |
| `src/permissions.ts` | `roleHas(cargo, permissão)` usando `packages/shared/permissions.json` (mesma regra do jogo). |
| `src/bridge.ts` | `buildEnvelope(segredo, tipo, payload, ator)` e `sendCommand(...)`: monta e publica o comando assinado no canal `spc:cmd`. |
| `src/whitelist.ts` | Regras: `requireStaff(db, discordId, perm)` (confere na tabela `staff`), `createApplication`, `listApplications`, `markInterview`, `approve`, `reject` (formulário) e `getAccount`, `approveAccount`, `rejectAccount` (por ID). Toda mudança de staff grava `audit_log`. Erros saem como `HttpError(status, código)`. |
| `src/app.ts` | As rotas (abaixo), autenticação por token e tratamento de erro (`{ error: "<código>" }`). |
| `src/server.ts` | Liga tudo: pool do MariaDB, Redis, porta. |
| `test/api.test.ts` | 16 testes contra MariaDB e Redis reais (recria o banco `spc_api_test`). |

**Autenticação:** todas as rotas (menos `/health`) exigem `Authorization: Bearer <SPC_API_TOKEN>`. Ações de staff mandam
`staffDiscordId` e a API confere se é staff ativa com a permissão `whitelist.review`.

| Rota | O que faz |
|------|-----------|
| `GET /health` | Teste de vida (sem token) |
| `POST /v1/whitelist/applications` | Cria formulário (`discordId`, `answers`: 1–10 respostas, ≤ 8 KB). Recusa se já aprovado, suspenso, já tem pedido aberto ou está no prazo de 7 dias |
| `GET /v1/whitelist/applications?status=&staffDiscordId=` | Lista formulários |
| `POST /v1/whitelist/applications/:id/interview` | Marca para entrevista |
| `POST /v1/whitelist/applications/:id/approve` | Aprova formulário: cria/atualiza conta `approved` + `account.refresh` |
| `POST /v1/whitelist/applications/:id/reject` | Reprova com `reason` (5–500); +7 dias para tentar de novo |
| `GET /v1/whitelist/accounts/:id?staffDiscordId=` | Consulta conta pelo ID (o "Seu ID") |
| `POST /v1/whitelist/accounts/:id/approve` | **`/liberar`**: só de `pending`/`rejected`; resolve formulários abertos; `account.refresh` |
| `POST /v1/whitelist/accounts/:id/reject` | **`/negar`**: só de `pending`; motivo obrigatório |
| `GET /v1/server/status` | `{ online: N }` (conjunto `spc:online` do Redis) |

Rodar: copiar `.env.example` → `.env`, preencher, `npm ci`, `npm start`.

---

## 8. Bot do Discord (`apps/discord-bot`)

discord.js v14 (versões fixadas; o `package.json` tem `overrides` para o `discord-api-types` não conflitar — não remova).
| Arquivo | Para que serve |
|---------|----------------|
| `src/config.ts` | Variáveis: `DISCORD_TOKEN`, `DISCORD_GUILD_ID`, `CHANNEL_FORM_ID`, `CHANNEL_REVIEW_ID`, `ROLE_CITIZEN_ID`, `SPC_API_URL`, `SPC_API_TOKEN` |
| `src/api.ts` | Cliente da API (`createApplication`, `interview`, `approve`, `reject`, `getAccount`, `approveAccount`, `rejectAccount`, `status`) |
| `src/whitelist.ts` | Lógica pura: as 5 perguntas do formulário, `encodeId/decodeId` dos botões (`wl:acao:id:discord`), idade da conta Discord, mensagens de erro em português, `validateAge` (mínimo 16), `slashCommands` (definição de `/status`, `/liberar`, `/negar`, `/wl`) |
| `src/index.ts` | O bot: ao iniciar registra os comandos no servidor e posta (se não existir) a mensagem com o botão "Fazer whitelist" no canal do formulário |
| `test/whitelist.test.ts` | 10 testes |

**O que o bot faz:**
- Botão **Fazer whitelist** → modal com 5 perguntas → envia à API → cartão no canal de revisão com **Chamar p/ entrevista**,
  **Aprovar**, **Reprovar** (pede motivo) e aviso "conta recente" se a conta Discord tem < 30 dias.
- **`/liberar id`** → libera pelo ID, dá o cargo Cidadão, manda DM, responde no canal.
- **`/negar id motivo`** → nega e manda DM. **`/wl id`** → mostra dono, situação, data e personagens.
- **`/status`** → jogadores online.
- Os comandos de staff só aparecem para quem pode **gerenciar cargos**, mas a permissão de verdade é conferida na API
  (tabela `staff`).
- **Requisitos no Discord:** o bot precisa de "Gerenciar cargos" e o cargo dele tem de estar **acima** do cargo Cidadão.

---

## 9. packages/shared, infra e tools

### `packages/shared/` (GERADOS — não editar à mão)
- `penal-code.json`: gerado do `docs/sp-capital-rp/publico/codigo-penal.md` por `python3 infra/scripts/gen-penal-code.py`
  (49 artigos: número, título, crime, meses, se é adicional, multa em centavos, fiança, julgamento). Mudou o Código Penal
  (o `.md`)? Rode o script. O CI falha se o JSON estiver desatualizado.
- `permissions.json`: gerado da config do spc_core por `lua5.4 infra/scripts/gen-permissions.lua`.

### `infra/`
- `docker-compose.dev.yml`: MariaDB 11.4 (senha `dev`, banco `spcapital`) e Redis 7.4 para desenvolvimento.
- `mariadb/spc.cnf`: UTC, utf8mb4, buffer pool, binlog.
- `scripts/migrate.sh`: aplica as migrações pendentes. Uso: `MYSQL="mariadb -h127.0.0.1 -uroot -pdev" DB_NAME=spcapital infra/scripts/migrate.sh`.
- `scripts/install-overlays.sh <ox_inventory>`: instala a sobreposição (seção 6).
- `scripts/gen-penal-code.py`, `scripts/gen-permissions.lua`: geradores (acima).

### `tools/`
- **`xeno-pistol/generate.py`**: desenha a Pistola Xeno por código (malha 3D: corpo, empunhadura, guarda-mato, gatilho,
  garras, espinhos; partes brilhantes: olho, anel, carga, pontas, veias) e as texturas (`xeno_body_d`, `xeno_body_s`,
  `xeno_glow_d`); escreve o XML do CodeWalker e prévias PNG em `build/`. Eixos: +X = cano, +Z = cima, origem = mão.
  Mexer na forma: funções `body_center`, `body_radius`, `build`.
- **`xeno-pistol/build.sh`**: roda o gerador, compila o conversor e copia `w_pi_xeno.ydr/.ytd` para `spc_xeno/stream`.
  Precisa de Python 3 (numpy, pillow, matplotlib), .NET 8 e um clone do CodeWalker (padrão `../../../../dexyfex/codewalker`
  relativo à pasta, ou `CODEWALKER_CORE=/caminho/CodeWalker.Core.csproj`). Resultado reprodutível.
- **`cwconvert/`** (C#): `cwconvert ydr|ytd <xml> <pasta_dds> <saída>` e `cwconvert info <arquivo>` (relê o binário e
  mostra modelos/geometrias/vértices/shaders ou texturas — validação). O CodeWalker **não** está no repositório.
- **`torture-audio/generate.py`**: sintetiza os 12 sons do interrogatório (precisa de numpy e ffmpeg) direto em
  `spc_zancudo/html/sounds/`.

---

## 10. Testes

Rodar a partir de `sp-capital-rp/`:
| Comando | O que testa | Precisa |
|---------|-------------|---------|
| `lua5.4 tests/lua/run.lua` | **258** testes das regras puras de todos os sistemas | Lua 5.4 |
| `cd tests/integration && npm ci && npm test` | **93** testes que rodam o **Lua real do servidor** (Lua em WebAssembly, "wasmoon") com FiveM/oxmysql **simulados** (`fivem_fake.lua`) contra **MariaDB real**: conexão, ban, personagem, ledger, admin, needs, banco, Zancudo, empresas, imóveis, crime, cassino, prisão | MariaDB (`DB_HOST/DB_USER/DB_PASSWORD` ou socket) |
| `cd services/api && npm ci && npm test` | **25** testes da API, inclusive que o comando assinado pela API é aceito pela ponte do jogo | MariaDB + Redis (`REDIS_URL`) |
| `cd apps/discord-bot && npm ci && npm test` | **37** testes da lógica do bot | — |
| `node 'game/resources/[spc-core]/spc_bridge/protocol.test.js'` | **7** testes do protocolo assinado | — |

**`tests/integration/fivem_fake.lua`** finge o FiveM: `MySQL.*` (via mysql2 de verdade), `AddEventHandler`/`Fake.emit`,
callbacks, exports, state bags, comandos (`Fake.run(src, 'ban 21 24 motivo')`), coordenadas (`Fake.coords`), buckets,
inventário (`Fake.inv`), relógio (`Fake.now`). **`run.mjs`** carrega os arquivos na ordem e roda as suítes
`test_server.lua`, `test_admin.lua`, `test_phase2.lua`, `test_zancudo.lua` e, por último, `test_city.lua` (com `fake_city.lua`). Para testar um recurso novo: acrescente
seus arquivos em `run.mjs` e crie uma suíte.

**Limite dos testes:** não testam natives de cliente (câmera, animação, efeitos, NUI dentro do jogo). Isso só no jogo.

---

## 11. CI (GitHub Actions)

`.github/workflows/spc-ci.yml` roda em push/PR que mexe em `sp-capital-rp/`, `docs/sp-capital-rp/` ou no próprio
workflow: sintaxe Lua, sintaxe JS, testes Lua, protocolo, JSONs gerados atualizados, migrações (duas vezes),
integração, API (tipos + testes) e bot (tipos + testes), com MariaDB 11.4 e Redis 7.4 como serviços.
**Problema conhecido:** no GitHub o job termina em ~2 s sem logs (não inicia) → ver Settings → Actions do repositório
e Billing da conta.

---

## 12. Documentos (`docs/`)

| Documento | Conteúdo |
|-----------|----------|
| `00-documento-mestre.md` | Visão, pilares, público, regras de ouro, mapa SP Capital, time, roadmap F0–F5, KPIs, riscos |
| `01-arquitetura.md` | Stack, topologia, hardware, técnicas para 500+ jogadores, segurança, monorepo, observabilidade |
| `02-banco-de-dados.md` | Modelo de dados completo planejado (inclui tabelas futuras) |
| `03-sistemas.md` | Catálogo de sistemas com prioridade e crimes com mínimo de policiais |
| `04-empregos.md` … `12-painel-web.md` | Empregos, economia, facções, empresas, polícia, hospital, DETRAN, Discord, painel web |
| `13-processo-desenvolvimento.md` | Como trabalhar (spec → código → testes), padrões e andamento |
| `PLANO-MESTRE.md` | As 21 etapas, na ordem, com o que falta em cada uma |
| `MAPA-RECURSOS.md` | Gerado do código: exports, comandos, eventos e tabelas de cada recurso |
| `ESTADO-ATUAL.md` | O que existe e o que falta (atualizar sempre) |
| `adr/0001..0010` | Por que escolhemos FiveM/OneSync, core próprio, Lua, TypeScript, MariaDB, Redis, logs fora do banco, Next/Fastify, monorepo, pma-voice |
| `specs/*.md` | Contrato de cada sistema e as decisões do dono (`decisoes-dono-zancudo.md`) |
| `publico/codigo-penal.md` | 50 crimes com pena (1 mês = 1 min), multa e fiança |
| `publico/regulamento-geral.md` | Regras para os jogadores e tabela de punições |

---

## 13. Configurações, convars e segredos

**`server.cfg`** (copie de `game/server.cfg.example`):
| Linha | Para que serve |
|-------|----------------|
| `set onesync on`, `sv_entityLockdown strict` | OneSync e só o servidor cria entidades de rede |
| `sv_maxclients 512` | Vagas |
| `exec secrets.cfg` | Carrega os segredos (arquivo fora do git) |
| `set spc_whitelist_channel "#liberação"` | Canal que aparece na mensagem "Seu ID" |
| `setr spc_dev 0` | **1 só em desenvolvimento** (comandos `/spc_*`) |
| `setr inventory:framework "spc"` | Usa a nossa ponte do ox_inventory |
| `setr inventory:police [...]`, `inventory:slots`, `inventory:weight` | Config do inventário |
| `ensure ...` | Ordem dos recursos (seção 5) |

**`secrets.cfg`** (NUNCA no git): `sv_licenseKey "..."`, `set mysql_connection_string "mysql://usuario:senha@host/spcapital?charset=utf8mb4"`,
`set spc_redis_url "redis://host:6379"`, `set spc_bridge_secret "..."` (gerar aleatório).

**`services/api/.env`** e **`apps/discord-bot/.env`**: copiar dos `.env.example`. `SPC_API_TOKEN` igual nos dois;
`SPC_BRIDGE_SECRET` da API **igual** ao `spc_bridge_secret` do jogo.

---

## 14. Regras de ouro e armadilhas

1. **Dinheiro só pelo ledger** e em **centavos**. Nunca `UPDATE bank_accounts SET balance`. Nunca dar `money` sem o ledger (exceto o kit inicial já previsto).
2. **Contas de sistema** só as da `Config.Ledger.SystemAccounts`. Criou um tipo novo de gasto/ganho? Acrescente lá (`SINK_...`/`MINT_...`).
3. **Motivo** do ledger sempre `grupo.acao` em minúsculas (`job.pay`, `shop.buy`).
4. **`nil` em parâmetros de SQL** → use `SPC.DB.*`/`DB.*` (com `bindNulls`). E nada de `?` dentro de textos no SQL.
5. **`0` é verdadeiro em Lua**: valores `TINYINT` do banco (`frozen`, `active`) comparar com `== 1`.
6. **`math.tointeger` aceita string** no Lua 5.4: para valores de dinheiro, exigir `type(v) == 'number'`.
7. **Eventos `spc:cmd:*` e `spc_core:server:*`**: só `AddEventHandler`, **nunca** `RegisterNetEvent`.
8. **Nunca confiar no cliente**: posição, distância e valores sempre conferidos no servidor.
9. **Arquivos gerados** (`packages/shared/*.json`, `spc_xeno/stream/*`, `spc_zancudo/html/sounds/*`): regenere pelos scripts, não edite.
10. **Migrações**: nunca editar uma aplicada; criar a próxima.
11. **Lista de NPCs do Zancudo**: o índice é a identidade; não reordene com o servidor rodando.
12. **Palavra "teste" é bloqueada** em nomes de personagem (a lista é da config).
13. **`node --test` com caminho contendo `[spc-core]`** roda 0 testes: execute o arquivo direto com `node`.
14. **Sintaxe `` `modelo` ``** (hash com crase) funciona no FiveM mas quebra o `luac` do CI: use `GetHashKey('modelo')`.
15. **Ordem dos `ensure`** importa (seção 5).
16. **Nada de entidades reais**: marcas, facções, órgãos fictícios.
17. **Segredos**: nunca em arquivo versionado nem em mensagem de chat.
18. **Spec primeiro**: mudou o comportamento, atualize a spec no mesmo commit; ao terminar uma etapa, atualize `ESTADO-ATUAL.md`.

---

## 15. Códigos de erro

| Código | Significado |
|--------|-------------|
| `invalid_tx`, `invalid_amount`, `invalid_reason`, `invalid_account`, `same_account` | Transação mal formada |
| `account_not_found`, `account_frozen`, `insufficient_funds` | Conta inexistente, bloqueada, sem saldo |
| `player_not_loaded`, `not_loaded`, `no_session` | Jogador sem personagem/sessão |
| `db_error` | Falha no banco (a transação foi desfeita) |
| `rate_limited` | Pediu rápido demais |
| `invalid_name*`, `blocked_name`, `invalid_birthdate`, `invalid_age`, `invalid_gender`, `invalid_nationality`, `no_slots`, `not_found`, `already_loaded` | Personagem |
| `too_far`, `over_limit`, `daily_limit`, `inventory_full`, `not_enough_cash`, `pix_key_invalid`, `pix_key_not_found`, `pix_self`, `invalid_place` | Banco |
| `invalid_clue`, `busy`, `not_underground`, `not_chased`, `invalid_captor`, `not_captured`, `invalid_soldier`, `already_dead` | Zancudo |
| `no_permission`, `staff_mode`, `invalid_target`, `reason_required`, `invalid_duration`, `temp_limit`, `outranked`, `invalid_points` | Admin |
| API: `unauthorized`, `forbidden`, `invalid_body`, `not_found`, `invalid_state`, `already_pending`, `already_approved`, `suspended`, `retry_later`, `internal_error` | API/bot |
| Ponte: `no_secret`, `invalid_json`, `invalid_signature`, `invalid_id`, `invalid_type`, `invalid_actor`, `expired`, `replay`, `timeout` | Comandos Redis |

---

## 16. O que falta e o que validar no jogo

**Lista única e na ordem:** `PLANO-MESTRE.md`. Não mantenha outra lista aqui.

- O que existe e como foi testado: `ESTADO-ATUAL.md`. Instalação e correções do servidor local: `sp-capital-rp/TESTE-LOCAL.md`.
- 🧪 no plano = programado e testado fora do jogo, falta conferir dentro dele (Etapa 2, em 8 rodadas).
- Testes automáticos não pegam: câmera, animação, som, telas dentro do jogo e posição de NPCs e prédios.
