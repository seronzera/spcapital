# Spec: Lazer v1 (`spc_leisure`) — pesca e academia

**Status:** APROVADO (Etapa 10 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `PLANO-MESTRE.md` §13, `CATALOGO-CIDADE-RP.md` §13, `04-empregos.md` (pescador). Caça, cassino, kart e eventos na v2.

## 1. Pesca
- **Peixaria** (NPC) no Píer de Del Perro e na beira do Alamo Sea: vende **vara** (R$ 600) e **isca** (R$ 50 o pacote de 10),
  compra peixe. Dinheiro: compra no banco (`SINK_SHOP`, `leisure.fish_shop`), venda no banco (`MINT_NPC_SALE`, `leisure.fish_sale`).
- **Onde pescar** (o servidor confere): Píer de Del Perro e Píer de Paleto (**mar**), Alamo Sea (**água doce**).
- Com a vara usada (inventário) e isca: lança, espera 8–20 s, aparece o minigame (`lib.skillCheck`). Acertou: um peixe sorteado
  pela tabela da água; errou: perde a isca. 1% de chance de a vara quebrar a cada fisgada.

| Água | Peixe (preço de venda) — chance |
|------|---------------------------------|
| Mar | Sardinha R$ 40 — 35% · Robalo R$ 180 — 25% · Garoupa R$ 260 — 15% · Dourado R$ 320 — 10% · Bota velha R$ 0 — 15% |
| Doce | Tilápia R$ 50 — 40% · Tucunaré R$ 150 — 25% · Pintado R$ 220 — 15% · Pirarucu R$ 650 — 3% · Bota velha R$ 0 — 17% |

- Teto de venda: **R$ 15.000 por dia** por personagem (somado pelo ledger). Peixe pesa (0,3–8 kg) — mochila limita.

## 2. Academia (Muscle Beach)
- Na área da academia: menu **Treinar** (barra, flexão, abdominal, peso) — 20 s de animação parado.
- Cada treino: estresse −8 e **condicionamento** +1 (0 a 100, máximo **10 treinos por dia**). O condicionamento vira
  a estamina e a força do personagem no GTA (o servidor guarda; o cliente aplica ao entrar).
- Sem treinar por 7 dias, o condicionamento cai 1 por dia (mínimo 0).

## 3. Itens novos
`fishingrod` (Vara de pesca), `fishbait` (Isca), `fish_sardinha`, `fish_robalo`, `fish_garoupa`, `fish_dourado`, `fish_tilapia`,
`fish_tucunare`, `fish_pintado`, `fish_pirarucu`, `fish_boot` (Bota velha).

## Critérios de aceite
1. Fora da área de pesca não pesca (servidor). 2. Peixe só sai depois do tempo de espera. 3. Teto diário de venda respeitado.
4. Treino fora da academia não conta. 5. Testes Lua do `leisure_core` passando.
