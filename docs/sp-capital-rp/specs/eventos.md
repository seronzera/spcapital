# Spec: Eventos da staff v1 (`spc_events`) — anunciar, reunir e premiar

**Status:** APROVADO (Etapa 10 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `PLANO-MESTRE.md` §13 (eventos da staff: shows, Carnaval, futebol), `05-economia.md` (`MINT_EVENT`),
`spc_admin.md` (auditoria). Palco/objetos prontos e eventos agendados no site ficam para a v2.

## 1. Criar e anunciar
- Staff com `server.announce`: `/evento criar <nome>` cria o evento **onde está** (só 1 aberto por vez).
  Todos recebem aviso e um **blip** no mapa enquanto o evento estiver aberto.
- `/evento encerrar` fecha o evento, tira o blip e mostra o resumo (participantes e prêmios).

## 2. Participar
- Jogador: `/participar` entra na lista (precisa estar com personagem, sem estar preso, algemado ou caído).
  `/sairevento` sai da lista.
- Staff: `/evento trazer` leva **só quem se inscreveu** até o ponto do evento (fora de veículo, sem preso/algemado/caído).
  `/evento lista` mostra os inscritos.

## 3. Prêmios
- `/evento premiar <id> <valor em R$>`: paga no banco do jogador (`MINT_EVENT`, `event.prize`, ref = evento).
  Limites: **R$ 10.000 por jogador** por evento e **R$ 50.000 no total** por evento. Só para inscritos.
- Toda criação, encerramento, teleporte em massa e prêmio vai para a **auditoria** da staff.

## 4. Logs
`events/create`, `events/close`, `events/join`, `events/bring`, `events/prize`.

## Critérios de aceite
1. Sem permissão não cria nem premia. 2. Limites de prêmio respeitados (servidor). 3. Trazer só leva inscritos.
4. Testes Lua do `events_core` passando.

## Export para outros recursos
- `exports.spc_events:IsJoined(src)` → `true` se o jogador está inscrito no evento aberto.
