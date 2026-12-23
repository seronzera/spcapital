# Spec: Corridas legais v1 (`spc_race`) — treino contra o relógio e corrida valendo prêmio

**Status:** APROVADO (Etapa 10 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `PLANO-MESTRE.md` §13 (kart, autódromo, corrida legal), `05-economia.md` (sink/mint). Racha ilegal com aposta,
arrancada e campeonato ficam para a v2.

## 1. Clube de Corrida
- NPC no **Aeroporto de Los Santos** (estacionamento do terminal). Menu: **Treino** · **Corrida valendo** · **Recordes**.
- Toda corrida acontece numa **dimensão própria** (routing bucket `SPC.Buckets.race(id)` = `300000 + id`), sem trânsito nem pedestres, com **carro do
  clube** criado pelo servidor (kart `veto2`; se o modelo não existir no jogo, `sultan`). Ao terminar, o carro some e o
  jogador volta para o clube.

## 2. Pistas
- Cada pista: nome, voltas (1 a 5), ponto de largada com direção e **3 a 30 pontos de passagem**, em ordem.
- Vem com 1 pista padrão (Aeroporto). A staff (`server.announce`) cria pistas no jogo:
  `/pista nova <nome> <voltas>` (largada = onde está, na direção que olha) → `/pista ponto` (adiciona onde está) →
  `/pista salvar` · `/pista remover <nome>` · `/pista lista`. Pistas ficam salvas no servidor (KVP do recurso).

## 3. Treino (sozinho)
- Taxa **R$ 100** (banco, `SINK_FEE`, `race.practice`). Corre sozinho; o tempo vale para os recordes.

## 4. Corrida valendo
- Inscrição **R$ 500** por pessoa. Quem escolhe a pista abre a **sala**; outros entram pelo mesmo menu. A sala fecha
  **60 s** depois de aberta (ou ao chegar a **8** pessoas). Com menos de 2, é cancelada (ninguém pagou nada).
- A inscrição é cobrada **na largada** (`SINK_FEE`, `race.entry`); quem não tiver saldo fica de fora.
- Corrida cancelada por falta de pilotos devolve a inscrição como estorno de `SINK_FEE` (`race.refund`).
- Prêmio (pago pelo sistema, `MINT_EVENT`, `race.prize`), sobre o total das inscrições:
  2 pilotos → 1º leva 70% · 3 ou mais → 1º 50%, 2º 25%, 3º 10%. O resto some (sink) — a corrida tira dinheiro da economia.

## 5. Regras na pista (servidor confere)
- Largada em grid (2 colunas, 6 m entre filas), 5 s de contagem com o carro travado.
- O cliente avisa quando passa num ponto; o servidor aceita só **na ordem**, a **≤ 30 m** do ponto, depois da largada e
  com velocidade plausível desde o ponto anterior (**≤ 120 m/s**). O tempo é medido no servidor.
- Fim: todos chegaram, **90 s** depois do primeiro, ou **10 min** no total. Quem não chegou: "não completou".
- Sair do carro por mais de 15 s, sair do jogo ou `/abandonar` = não completou (sem devolução).

## 6. Recordes
- Melhor tempo por pista (top 10, 1 linha por personagem), em treino ou corrida. Novo recorde da pista avisa todos no clube.

## 7. Logs
`race/start`, `race/finish`, `race/prize`, `race/dnf`, `race/track_saved`, `race/track_removed`, `race/reject` (ponto recusado).

## Critérios de aceite
1. Ponto fora de ordem, longe ou "rápido demais" é recusado. 2. Inscrição só é cobrada na largada; sala cancelada não cobra.
3. Prêmio total ≤ 85% das inscrições. 4. Testes Lua do `race_core` passando.
