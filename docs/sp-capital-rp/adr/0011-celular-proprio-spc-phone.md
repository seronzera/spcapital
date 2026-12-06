# ADR-0011: celular próprio (`spc_phone`) em vez de npwd

**Status:** ACEITO · **Data:** 2026-12-06 · **Decisor:** Lead Dev (pedido do dono: "vamos começar a colocar tudo")

## Contexto
A spec do celular pedia avaliar um celular aberto (ex.: npwd) antes de escrever um. O npwd está sem manutenção
ativa, exige compilação com pnpm/React e uma ponte de framework, e traz lógica no cliente que teríamos de auditar.

## Decisão
Escrever `spc_phone`: NUI em HTML/CSS/JS puro (sem build), apps registrados no próprio recurso, todo dado e
dinheiro decidido no servidor (ledger, `spc_bank`), voz pelas chamadas do `pma-voice`.

## Consequências
+ Sem dependência nova nem etapa de build; fácil de mudar; 100% em português; regras do projeto respeitadas.
- Mais trabalho para ter o visual de um celular de verdade; apps extras (rede social, câmera) vêm depois.
- O `pma-voice` aceita que o cliente escolha o canal de chamada (`pma-voice:setPlayerCall`): mitigamos com canais
  aleatórios grandes e conferência no servidor (spec `celular.md` §4).

## Alternativas consideradas
npwd (sem manutenção, build pesado); celulares pagos (código fechado, não auditável).
