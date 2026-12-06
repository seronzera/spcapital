# Spec: Justiça v1 (`spc_justice`) — tribunal, fiança, soltura e carteira da OAB

**Status:** APROVADO (Etapa 7 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `grupos-servico.md` (grupos com salário por serviço), `policia-mdt.md` (prisão por artigos). Julgamento com
audiência marcada, mandados no MDT e porte de arma ficam para a v2.

## 1. Tribunal (grupo `court`)
- Novo grupo de serviço **Tribunal de Justiça** (posto na Prefeitura, Rockford Hills), salário por serviço como os outros:
  graus Escrivão (0), Defensor Público (1), Promotor (2), **Juiz (3)**, **Desembargador (4)**. A staff contrata com `/grupo`.
- Os comandos abaixo exigem **estar em serviço** no tribunal e **grau Juiz ou acima**.

## 2. Fiança
- `/fianca <id> <valor em R$>`: oferece fiança a um **preso** (valor de R$ 500 a R$ 100.000). O preso vê uma janela por
  **30 s** para aceitar. Aceitou e tem saldo: paga do banco (`SINK_FINE`, `justice.bail`) e é solto na saída do presídio.
- Uma oferta por preso a cada 2 min (evita spam). Recusa, tempo esgotado ou sem saldo: continua preso.

## 3. Soltura (alvará)
- `/soltar <id> <motivo>`: solta o preso na hora (habeas corpus, erro na prisão). Motivo obrigatório (mín. 5 letras), vai pro log.

## 4. Carteira da OAB
- `/oab <id>`: entrega a **carteira da OAB** (item com nome e número) a um jogador perto (≤ 3 m) — ele passa a poder se
  apresentar como advogado. Polícia e juiz podem apreender (é item). Um juiz não pode dar a si mesmo.

## 5. Logs
`justice/bail_offer`, `justice/bail_paid`, `justice/bail_refused`, `justice/release`, `justice/oab`.

## Critérios de aceite
1. Quem não é juiz em serviço não usa os comandos (servidor). 2. Fiança fora do intervalo é recusada. 3. Só solta quem
está preso. 4. Testes Lua do `justice_core` passando.
