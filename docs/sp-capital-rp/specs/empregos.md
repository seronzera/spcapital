# Spec: `spc_jobs` — Agência de Empregos e empregos livres (v1)

**Status:** APROVADO (Etapa 6 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `docs/sp-capital-rp/04-empregos.md` (filosofia, valores de referência, anti-farm).

## 1. Agência de Empregos
- Prédio da Prefeitura (`-265,-963`), NPC com ox_target e blip. Menu: empregos livres com o ganho por tarefa no
  seu nível, **Começar**, **Pedir veículo de trabalho**, **Sair do emprego** e seu nível em cada emprego.
- Um emprego por vez. Sair do jogo encerra o expediente (o nível fica salvo).

## 2. Empregos v1
| Emprego | Veículo (grátis, só enquanto trabalha) | Tarefa | Pagamento nível 1 |
|---------|-----------------------------------------|--------|-------------------|
| **Entregador Rapidinho** | Moto `faggio` | Ir ao endereço, descer, entregar o pacote (5 s) | R$ 350 por entrega |
| **Gari CapLimpa** | Caminhão `trash` | Ir ao ponto, recolher o lixo (8 s) com o caminhão a ≤ 25 m | R$ 300 por ponto |

- O servidor sorteia o próximo destino de uma lista de pontos da cidade (nunca o mesmo seguido) e marca no mapa.
  O cliente ajusta o marcador para a rua mais próxima; o servidor aceita a tarefa se o jogador estiver a ≤ 40 m do
  ponto sorteado.
- O veículo de trabalho nasce na rua mais perto da Agência (o cliente propõe a vaga, o servidor só aceita a ≤ 80 m
  da Agência), sai com tanque cheio, só quem pediu tem acesso, e some ao sair do emprego (1 por jogador).

## 3. Pagamento, nível e anti-farm
- Pago na hora, no banco, pelo ledger: `Pay(src, valor, 'MINT_SALARY', 'job.<emprego>')` (o ledger só aceita motivo com um ponto).
- **Nível** 1–10 por emprego: +10 XP por tarefa; nível = 1 + XP ÷ 200 (máx. 10). Cada nível acima do 1 soma 8 %
  (nível 10 = +72 %). Salvo em `job_progress`.
- **Intervalo mínimo** entre tarefas: entregador 40 s, gari 20 s (mais rápido = recusado e logado como suspeito).
- **Cansaço**: após 3 h seguidas no mesmo emprego −20 %; após 5 h −40 % (zera ao ficar 30 min sem trabalhar).
- Tarefa exige estar fora do veículo (entregador) ou com o caminhão perto (gari).

## 4. Fora da v1
Ônibus, táxi, caminhoneiro (precisam de CNH/DETRAN), pescador, lenhador, minerador, agricultor, eletricista,
segurança, guincho, jornalista; salário de governo (vem com as instituições); trabalho em equipe.

## 5. Critérios de aceite
1. Pagamento só pelo servidor, depois de conferir distância e intervalo. 2. Nível salvo e aumenta o pagamento.
3. Veículo de trabalho único por jogador e removido ao sair. 4. Testes Lua do `jobs_core` passando.
