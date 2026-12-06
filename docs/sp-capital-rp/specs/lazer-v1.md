# Spec: Lazer v1 (`spc_leisure`) — pesca e academia

**Status:** APROVADO (Etapa 10 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.1 (caça)
**Base:** `PLANO-MESTRE.md` §13, `CATALOGO-CIDADE-RP.md` §13, `04-empregos.md` (pescador). Cassino, corrida e eventos têm spec própria.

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

## 4. Caça (v1.1)
- **Loja de Caça** (NPC) perto de Paleto. Vende: **licença de caça** R$ 2.000 (item com nome e validade de **30 dias**),
  **mosquete** R$ 3.500 e **munição** R$ 150 (10) — os dois **só com licença válida** —, e **faca** R$ 250.
  Compra pelo banco (`SINK_SHOP`, `leisure.hunt_shop`). A polícia pode apreender a licença (é item).
- **Área de caça:** floresta de Paleto / pé do Chiliad (círculo no mapa). Quem está a pé na área vê até 4 animais por perto:
  cervo (40), javali (25), coiote (20), coelho (12), puma (3 — perigoso).
- **Esfolar** (mirar no animal morto, 6 s): o servidor confere que o animal existe, está morto, **foi morto por quem esfola**,
  está na área, a ≤ 4 m, que a pessoa tem **faca**, e espera 30 s entre um e outro. Dá carne de caça e o couro do animal.
- Venda na loja: carne R$ 60 · couro de cervo R$ 250 · javali R$ 200 · coiote R$ 120 · coelho R$ 40 · puma R$ 700.
  Teto **R$ 15.000/dia** (`MINT_NPC_SALE`, `leisure.hunt_sale`, somado pelo ledger, separado da pesca).
- Itens: `hunting_license`, `hunt_meat`, `pelt_deer`, `pelt_boar`, `pelt_coyote`, `pelt_rabbit`, `pelt_lion`.

## Critérios de aceite
1. Fora da área de pesca não pesca (servidor). 2. Peixe só sai depois do tempo de espera. 3. Teto diário de venda respeitado.
4. Treino fora da academia não conta. 5. Testes Lua do `leisure_core` passando. 6. Mosquete e munição só com licença válida; esfolar animal de outro não dá nada.
