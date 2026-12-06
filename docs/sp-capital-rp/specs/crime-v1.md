# Spec: Crime v1 (`spc_crime`) — drogas, roubo a loja, doleiro e alerta à polícia

**Status:** APROVADO (Etapa 8 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `03-sistemas.md` §3, `05-economia.md` §7, `06-faccoes.md` §6–7. Facções, territórios, armas e desmanche ficam para a v2.

Tudo é fictício. O servidor decide tudo (lugar, item, dinheiro, chance); o cliente só pede e mostra.

## 1. Dinheiro sujo e ledger
- Dinheiro sujo é o item `dirty_money` (R$ 1 = 1 unidade), que não pode ser depositado. Ele **não** passa pelo ledger ao
  ser criado (o ledger não aceita mint para conta de sistema); todo dinheiro sujo criado vai para o log (`crime/*` com o valor),
  e o painel de economia soma esses logs.
- Ele só vira dinheiro "de verdade" na **lavagem**: o servidor remove o item e faz `MINT_CRIME → conta do jogador` com o valor
  líquido (`crime.launder`). A taxa simplesmente some (o sujo removido nunca foi contado).

## 2. Alerta à polícia (despacho)
- `exports.spc_crime:Dispatch(coords, code, text)`: manda para **quem está em serviço** na PMC/PCiv/PRC uma notificação e um
  blip piscando por 90 s na posição (com erro de até 40 m nos alertas de "denúncia"). Log `crime/dispatch`.
- Cada crime define a chance e o atraso do alerta (tabela abaixo).

## 3. Drogas (erva)
| Etapa | Onde | Regra |
|-------|------|-------|
| Colheita | Plantação na zona rural (Grapeseed) | 1 a 3 `weed_leaf` a cada 8 s de animação, máx. 40 por hora por personagem |
| Processamento | Galpão em Sandy Shores | 4 `weed_leaf` → 1 `weed_bag`, 10 s cada, precisa estar a ≤ 6 m da mesa |
| Venda | Qualquer NPC a pé na rua (ox_target), fora de zona segura | 1 a 3 `weed_bag` por venda, R$ 90–140 cada (sujo), 20% de chance de o NPC recusar, cada NPC compra uma vez, 1 venda a cada 15 s |

- Venda: 12% de chance de **denúncia** (alerta com atraso de 20 s e posição aproximada).
- Zonas seguras (sem venda): 120 m da delegacia, dos hospitais, do DETRAN e da Agência de empregos.
- `weed_bag` pode ser usado: tira 15 de estresse (spc_needs) — efeito visual leve de 30 s.

## 4. Roubo a loja de conveniência
- 10 lojas (24 horas / bebidas). Ao mirar no caixa (`prop_till_01`), opção "Arrombar caixa" se tiver `lockpick`.
- Exige **2 policiais em serviço**; cada loja tem **20 min** de recarga (global) e cada jogador 10 min.
- Minigame `lib.skillCheck` (3 etapas). Falhar quebra o grampo com 50% de chance e não abre.
- Sucesso: 25 s de animação parado (se andar > 3 m, cancela); ganha R$ 1.200–2.400 sujos.
- Alerta **sempre** (atraso 0 s, posição exata) no começo do arrombamento.

## 5. Doleiro (lavagem)
- NPC "Contato" em ponto fixo (Porto). Aceita no mínimo R$ 1.000 e no máximo **R$ 25.000 por dia** por personagem.
- Taxa **40%**: devolve 60% na conta bancária. 10% de chance de denúncia para a Polícia Civil (sem posição: só "movimentação
  suspeita na zona portuária").
- Vende `lockpick` por R$ 350 **em espécie** (item `money`).

## 6. Itens novos
`weed_leaf` (Folha de erva, 20 g), `weed_bag` (Trouxinha de erva, 10 g). `weed_leaf`, `weed_bag` e `dirty_money` entram na lista
de itens ilegais que somem no respawn do hospital.

## 7. Logs
`crime/harvest`, `crime/process`, `crime/sale`, `crime/robbery_start|done|fail`, `crime/launder`, `crime/dispatch`.

## Critérios de aceite
1. Sem os policiais mínimos, a loja recusa. 2. Recarga respeitada mesmo se outro jogador tentar. 3. A lavagem aparece
no ledger como `MINT_CRIME` (`crime.launder`). 4. Lavagem respeita o teto diário e a taxa. 5. Polícia fora de serviço não recebe alerta.
6. Testes Lua do `crime_core` passando.
