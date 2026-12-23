# Spec: Bombeiros v1 (`spc_fire`) — incêndios e combate

**Status:** APROVADO (Etapa 10 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `09-hospital.md` (bombeiros), `grupos-servico.md` (grupo `fire`, salário por serviço). Resgate em altura,
desencarceramento e incêndio criado por jogador (molotov) ficam para a v2.

## 1. Incêndios
- Só acontecem com **pelo menos 1 bombeiro em serviço**. A cada 25–45 min o servidor escolhe um dos lugares da lista
  (lixeira, carro abandonado, mato, galpão) e cria um **incidente** com 3 a 6 focos ao redor.
- Todos os jogadores perto (≤ 300 m) veem os mesmos focos: o servidor manda a lista e cada cliente acende o fogo local nos
  mesmos pontos (e reacende se apagar sozinho enquanto o foco estiver ativo).
- O incidente acaba quando todos os focos são apagados, ou em **20 min** (o fogo "queima tudo" — log `fire/burned_out`).
- Alerta para os bombeiros em serviço (notificação + blip por 3 min) e aviso para a polícia em serviço.

## 2. Combate
- No quartel (posto do grupo `fire`): **Armário** entrega um **extintor** (`WEAPON_FIREEXTINGUISHER`) para quem está em serviço e não tem.
- Um foco conta como apagado quando um bombeiro em serviço a ≤ 15 m informa que não há mais fogo naquele ponto há 3 s.
  O servidor confere grupo em serviço, distância e **extintor na mão**; marca o foco, avisa todo mundo para apagar.
- Ao final, cada bombeiro que apagou pelo menos 1 foco ganha **R$ 1.500 + R$ 300 por foco** pagos pelo Governo
  (`PayFromGovernment`, `fire.bonus`), além do salário normal do serviço.

## 3. Logs
`fire/start`, `fire/out`, `fire/done`, `fire/burned_out`, `fire/locker`.

## Critérios de aceite
1. Sem bombeiro em serviço não começa incêndio. 2. Quem não está em serviço não apaga (servidor ignora). 3. Bônus só
para quem apagou foco. 4. Testes Lua do `fire_core` passando.
