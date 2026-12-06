# Spec: Cassino v1 (`spc_casino`) — fichas, roleta, caça-níquel e vinte-e-um

**Status:** APROVADO (Etapa 10 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `03-sistemas.md` (Cassino: fichas, limites diários, dreno), `05-economia.md` (vantagem da casa ~3–5%).
Tudo com dinheiro **do jogo**; nada de dinheiro real. Lavagem pelo cassino fica para a v2.

## 1. Fichas
- Item `casino_chip` (1 ficha = R$ 1). **Caixa** do Cassino Capital (porta do cassino em Vinewood):
  comprar fichas pelo banco (`SINK_SHOP`, `casino.chips_buy`) e trocar fichas de volta (`MINT_NPC_SALE`, `casino.chips_sell`).
  Assim a vantagem da casa vira **dreno** medido no ledger.
- Limites por personagem: comprar até **R$ 50.000 por dia**; aposta mínima 10 fichas, máxima **5.000** por rodada.
- Fichas não valem fora do cassino (não entram em loja, não são depositáveis).

## 2. Jogos (sorteio só no servidor)
| Jogo | Regras | Pagamento |
|------|--------|-----------|
| Roleta (europeia, 0–36) | Aposta em vermelho/preto, par/ímpar, baixo (1–18)/alto (19–36), dúzia, ou número | 1:1 · 1:1 · 1:1 · 2:1 · 35:1 (zero perde tudo, exceto aposta no 0) |
| Caça-níquel | 3 rolos com 🍒 🍋 🔔 ⭐ 7️⃣ | tabela no `casino_core` (retorno ~95%) |
| Vinte-e-um | Você contra a banca: pedir/parar; banca compra até 17; ás vale 1 ou 11 | vitória 1:1 · vinte-e-um natural 3:2 · empate devolve |

- A aposta sai do inventário **antes** do sorteio; o prêmio entra depois. Rodada de vinte-e-um em aberto expira em 2 min
  (a aposta é perdida). Uma rodada por vez por jogador; 1,5 s entre rodadas.

## 3. Logs
`casino/buy`, `casino/sell`, `casino/round` (jogo, aposta, resultado, prêmio). Painel de economia soma o dreno.

## Critérios de aceite
1. Sem fichas não aposta. 2. O cliente não escolhe o resultado. 3. Retorno do caça-níquel entre 90% e 98% (teste).
4. Limite diário de compra respeitado. 5. Testes Lua do `casino_core` passando.
