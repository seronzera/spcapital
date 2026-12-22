# Spec: SPhone — Celular

**Status:** APROVADO · **Versão:** 1.1 · **Dono:** UI + Lead Dev · **Fase:** F2 · **Prioridade:** P1

## 1. Decisão
Celular próprio, `spc_phone` (ADR-0011). Abre com **K** (ou F1 → Celular), só com o item `phone` no inventário.

## 2. Apps
| App | Dados | v1 (2026-12-06) |
|-----|-------|-----------------|
| Telefone e Contatos | `phone_contacts`, `phone_calls` | ✅ discar, atender/recusar, desligar, recentes, contatos |
| Mensagens ("Zap") | `phone_messages` | ✅ conversas, enviar, não lidas |
| Banco Capital | `spc_bank` (saldo, extrato, PIX) | ✅ mesmas validações do caixa, sem exigir proximidade |
| 190 / 192 / 193 | Despacho | ✅ 190 → polícia (`pmc`/`pciv`/`prc`), 192 → `ems`, 193 → `fire` — só quem está **em serviço**; local aproximado (±40 m) |
| Classificados ("Desapega") | `phone_ads` | ✅ taxa R$ 50 (dreno `SINK_FEE`), 3 dias, máx. 3 por pessoa |
| GPS | Lista de lugares | ✅ marca no mapa |
| Garagem | `exports.spc_vehicles:MyVehicles` | ✅ lista os veículos e onde estão (garagem, pátio, na rua); toque marca no GPS |
| CNH e multas | `exports.spc_detran:GetLicenses/GetOpenFines` | ✅ só consulta; pagar continua no totem do DETRAN |
| Câmera e galeria | URLs de imagem em CDN | ⏳ depois (precisa do serviço de upload) |

## 3. Regras
- Precisa do item `phone`; sem ele o celular não abre, não recebe ligação (dá "fora de área") e mensagens ficam guardadas.
- Número = `characters.phone_number`, formato `(11) 9XXXX-XXXX`; o app aceita só dígitos e normaliza.
- Caído (`downed`) ou algemado: não abre.
- Mensagens: 1 a 500 caracteres, 1 por segundo por jogador. Guardadas 90 dias (limpeza diária no servidor).
- Mensagens e chamadas são logadas (metadados), conteúdo só acessível com mandado (spec da justiça).
- Contatos: até 200 por personagem; nome até 32 caracteres.

## 4. Ligações
- O servidor cria a chamada com um canal aleatório entre 100.000 e 2.000.000.000 e só coloca os dois jogadores
  nele (`exports['pma-voice']:setPlayerCall`) quando o destino atende. Toque por até 30 s, depois "não atendeu".
- Ocupado se o destino já está em chamada. Desliga sozinha se um dos dois sai do jogo, cai ou perde o celular.
- Anti-escuta: o servidor escuta o pedido de canal (`pma-voice:setPlayerCall`), sem ler state bag; quem pedir um canal que não é o da
  sua chamada volta para 0 e o caso vai para o log (`phone.call_channel_mismatch`, nível `warn`).
- Grava em `phone_calls`: quem ligou, para quem, se atendeu, duração.

## 5. Emergência
- Mensagem livre (até 200 caracteres) + local aproximado. Todos do grupo recebem aviso e um ponto no mapa por 5 min.
- Sem ninguém do grupo online: "Ninguém disponível agora" (e o 192 lembra do Dr. Plantão).
- 1 chamado por minuto por jogador.

## 6. Critérios de aceite
1. Sem item `phone` não abre. 2. Ligação só junta voz depois de atender e solta ao desligar. 3. Mensagem chega
na hora se online e fica guardada se offline. 4. PIX pelo celular passa pelas mesmas regras do `spc_bank`.
5. Anúncio cobra a taxa pelo ledger. 6. Testes Lua do `phone_core` passando.
