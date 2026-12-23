# Spec: `spc_ems` — Implementação do Hospital

**Status:** APROVADO · **Versão:** 1.1 (2026-12-06: detalhes da implementação v1 no §6) · **Dono:** Lead Dev · **Fase:** F2 · **Prioridade:** P0
Regras de negócio: [09-hospital.md](../09-hospital.md).

## 1. Estados de morte
- O cliente detecta a morte (`IsEntityDead` / evento `gameEventTriggered` `CEventNetworkEntityDamage`) e informa o servidor
  com causa e parte do corpo; o servidor registra `is_dead = 1` e o estado `downed` (state bag `ems`).
- O servidor controla os temporizadores (10 min caído; respawn liberado após 3 min sem médicos em serviço).
- Desconectar caído mantém o estado (volta caído). Respawn só pelo servidor.

## 2. Atendimento
- Médico em serviço (grupo `ems`) usa `ox_target` no paciente: diagnosticar, tratar (consome itens), reanimar.
- Cobrança: `Charge(paciente, valor, contaDoHospital)` + bônus ao médico pela conta do Governo; sem saldo → dívida.
- Prontuário: tabela `medical_records`, acesso com permissão `ems.records`; polícia só com mandado (spec da justiça).

## 3. Respawn
Hospital mais próximo; perde itens configurados (ilegais e espécie acima de R$ 1.000) via `ox_inventory`; taxa NPC.

## 4. Integração
- `spc_admin` `/reviver` dispara `spc_admin:server:revive` → tratado aqui (limpa estado).
- `spc_needs` pausa decaimento enquanto caído.

## 5. Critérios de aceite
1. O cliente não consegue "levantar" sozinho.
2. Respawn aplica perdas e cobrança exatamente uma vez.

## 6. Implementação v1 (2026-12-06) — `spc_ems`
**Ferimentos (cliente aplica efeito; estado no statebag `injuries` para o médico ver):**
- Parte do corpo pelo osso atingido (`GetPedLastDamageBone`): cabeça, tronco, braço E/D, perna E/D.
- Tipo pela arma: tiro, corte (faca/arma branca), impacto (soco, queda, batida de carro).
- Efeitos: **perna** → manca e não corre; **braço** → mira tremendo; **cabeça** → visão turva curta;
  **tiro ou corte** → **sangramento** (perde 1 de vida a cada 5 s até usar atadura/kit).
- Itens: **atadura** (para sangramento, +15 vida) · **analgésico** (esconde os efeitos por 10 min) ·
  **tala** (cura perna/braço) · **kit de primeiros socorros** (vida cheia e limpa tudo, 8 s de animação).

**Caído (servidor decide):** vida zerou → o cliente avisa `spc_ems:down`; o servidor grava `is_dead = 1`,
`downed = true` e `respawnAt`. O servidor só aceita o aviso se a vida do personagem acabou mesmo (≤ 101). Respawn liberado após **10 min**, ou **3 min se não houver médico** (grupo `ems` **em serviço**, ver `grupos-servico.md`)
online. Caído não anda, não usa itens nem rádio; pode falar e apertar **G** para chamar o SAMU (avisa os médicos
com o local). Desconectar caído → volta caído. Só o servidor levanta o jogador.

**Respawn (segurar E quando liberado):** hospital mais próximo (Pillbox, Sandy Shores, Paleto); perde itens ilegais
(`dirty_money`, `lockpick`) e o dinheiro em espécie **acima de R$ 1.000** (sai do `CASH_VAULT` para `SINK_FEE` no
ledger, para o caixa bater); taxa **R$ 4.000** (`SINK_FEE`, `ems.respawn`); aviso de **esquecer os últimos 15 min**.
**Algemado ou sendo levado** pela polícia não tem respawn: espera o SAMU ou ser solto (não foge acordando no hospital).
Sem saldo para a taxa: respawn acontece mesmo assim e fica registrado no log como `debt` (cobrança de dívida = pendente).

**Médico (grupo `ems` em serviço) pelo olho (Alt) no paciente:** *Reanimar* (paciente caído, ≤ 3 m, gasta 1 kit) e
*Ver ferimentos*. Reanimação cobra **R$ 3.000** do paciente (`SINK_FEE`) e paga **40% de bônus** ao médico
(`MINT_SALARY`, `ems.bonus`). Sem saldo: reanima e registra `debt`.

**Atendimento NPC (Dr. Plantão)** no balcão de cada hospital: R$ 800, vida cheia e limpa ferimentos. Só funciona
se **não houver médico online** (regra de neutralidade: com médico, quem atende é o jogador).

**Staff:** `/reviver` do `spc_admin` → `spc_admin:server:revive` levanta e limpa tudo, sem cobrança.

**Critérios de aceite extra:** 3. Respawn cobra uma vez só, mesmo apertando E várias vezes. 4. Reanimação exige
grupo `ems` em serviço, distância e paciente caído (tudo no servidor).

### Export para outros recursos
- `exports.spc_ems:Down(src, motivo)` → `true/false`: derruba o jogador pelo caminho normal de caído (SAMU, espera, hospital).
  `false` se não há personagem carregado ou se já estava caído.
