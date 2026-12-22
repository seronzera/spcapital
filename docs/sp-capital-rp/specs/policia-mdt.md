# Spec: `spc_police` — Ferramentas da Polícia e MDT

**Status:** APROVADO · **Versão:** 1.1 (implementação v1: 2026-12-06) · **Dono:** Lead Dev + Comando da Polícia · **Fase:** F2 · **Prioridade:** P0
Regras de negócio: [08-policia.md](../08-policia.md) · Código Penal: [publico/codigo-penal.md](../publico/codigo-penal.md).

## 1. Serviço
- Grupos `pmc`, `pciv`, `prc` com graus (empregos de governo). Entrar/sair de serviço no batalhão (ponto em `job_sessions`).
- Ao entrar: equipamentos do armário por patente, com número de série registrado; ao sair, devolução obrigatória.

## 2. Ações (todas validadas no servidor)
Algemar/desalgemar, escoltar, colocar no veículo, revistar (abre o inventário do alvo via `ox_inventory`), apreender
item, multar (`IssueFine` do DETRAN), prender (envia ao sistema prisional com pena calculada).

## 3. MDT (NUI)
- Busca de pessoa (nome/RG/CPF) e de veículo (placa).
- Prisão: o policial escolhe artigos do `penal-code.json`; **o servidor calcula** pena e multa (atenuantes/agravantes
  da seção "Regras de aplicação" do Código Penal), limita a 120 meses e grava `criminal_records`.
- Boletins de ocorrência, mandados (pedido ao juiz; emitidos pela justiça).
- Unidades em serviço e status por Código Q.

## 4. Despacho
Alertas de crime com atraso e imprecisão configuráveis, chamadas 190 do celular, botão de pânico.

## 5. Prisão
Pena em minutos (1 mês = 1 min), contada no servidor só com o jogador online; `jail_minutes` persiste.
Desconectar algemado ou em abordagem → pena em dobro no próximo login.

## 6. Implementação v1 (2026-12-06, Etapa 7)
Recurso `spc_police`. Polícia = grupo `pmc`/`pciv`/`prc` **em serviço** (`spc_groups`). Tudo pelo olho (Alt) no jogador:
- **Algemar / desalgemar** (≤ 2 m; alvo com mãos para cima, caído ou de costas — v1: qualquer alvo a ≤ 2 m).
  Statebag `handcuffed`; algemado não corre, não pula, não atira, não entra no carro sozinho, não abre celular.
- **Escoltar / soltar**, **colocar no veículo** (banco de trás do carro mais próximo, ≤ 5 m) e **tirar do veículo**.
- **Revistar**: abre o inventário do alvo (`ox_inventory`), só com ele algemado ou caído.
- **Multar**: valor (R$ 100 a R$ 50.000) e motivo; cobra na hora do banco (`SINK_FINE`, `fine.pay`); sem saldo,
  fica em aberto na tabela `fines` (o DETRAN cobra depois).
- **Prender** (alvo algemado a ≤ 3 m, policial a ≤ 40 m do Batalhão): escolhe artigos do Código Penal e marca
  atenuantes (confissão, colaboração, advogado com acordo) e agravantes (contra servidor em serviço, máscara, zona
  segura). O servidor soma, aplica −25 %/+25 % cada (máx. −50 %/+50 %), acrescenta **réu primário** (sem condenação em
  30 dias: −25 %) e **reincidência** (mesmo artigo em 7 dias: +25 %) sozinho, limita a 120 meses, cobra a multa
  (ou deixa em aberto) e grava `criminal_records`.
- **Presídio** (Bolingbroke): 1 mês = 1 min **online**; `characters.jail_minutes` guarda o que falta. Fugir para
  longe (> 250 m) volta para o pátio. Ao terminar, solto no portão. Voltar ao jogo preso continua a pena.
- **Trabalho no presídio**: um ponto amarelo no pátio; **E** varre por 15 s e tira **1 min** da pena, no máximo
  **metade** da pena original e nunca abaixo de 1 min (o servidor confere lugar e tempo; o teto sobrevive a sair e voltar).
- **Sair do jogo algemado**: na próxima entrada, a staff vê o alerta no log (`police.cuffed_disconnect`); pena em
  dobro automática fica para a v2 (precisa de sentença antes).
- **Bafômetro** (≤ 2 m): o servidor lê a embriaguez do alvo (`spc_needs`) e mostra mg/L ao policial:
  < 0,05 negativo, < 0,34 infração (multa), ≥ 0,34 crime (dirigir sob efeito de álcool). O alvo é avisado.
- **MDT (`/mdt`, polícia em serviço)**: busca pessoa por nome, RG ou telefone (dados, multas em aberto, ficha) e
  veículo por placa (modelo, dono, situação).
- Fica para depois: armário/equipamentos com série, mandados, boletins, fiança, despacho de crimes (o alerta COPOM veio com o `spc_crime`).

### 6.1 Prisão pedida por outro recurso (ex.: `spc_zancudo`)
- `exports.spc_police:Arrest(src, { articles, reason, months? })` → `true/false`. Prende na hora, de qualquer lugar: calcula a pena,
  cobra a multa (ou deixa em aberto), grava a ficha com `officer_cid = 'SISTEMA'` e leva ao presídio. `months` troca a soma pela pena
  exata. Recusa (`false`) artigo inexistente, quem já está preso ou caído. Não chamar `IssueFine` junto.
- `exports.spc_police:Deliver(src, { articles, reason })` → `'custody' | 'jailed' | false`. Entrega o preso algemado no Batalhão:
  - com policial jogador em serviço: avisa todos e espera; o policial prende pelo menu normal ou solta;
  - sem nenhum, ou se ninguém atender em 10 min: **15 meses** automáticos (decisões D1 e E3 do dono);
  - sair do jogo não escapa: os 15 meses valem ao voltar. Se a prisão falhar, o jogador é solto; nunca fica no limbo.
- `CountOnDuty()` e `GetStation()` (posição do Batalhão).
- Artigo **606** tem pena fixa (`fixed` no `penal-code.json`): não recebe atenuante nem agravante.

## 7. Critérios de aceite
1. Cálculo de pena idêntico ao documento público (testes unitários com o `penal-code.json`).
2. Cliente não consegue prender/multar sem estar em serviço e próximo do alvo.
