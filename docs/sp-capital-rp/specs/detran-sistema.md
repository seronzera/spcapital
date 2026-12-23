# Spec: `spc_detran` — Implementação do DETRAN

**Status:** APROVADO · **Versão:** 1.1 (implementação v1: 2026-12-06) · **Dono:** Lead Dev · **Fase:** F2 · **Prioridade:** P1
Regras de negócio: [10-detran.md](../10-detran.md). Esta spec define a implementação.

## 1. Dados
Migração com `licenses`, `driving_exams`, `fines`, `impounds` conforme [02-banco-de-dados.md](../02-banco-de-dados.md).

## 2. Prova teórica
- 20 questões sorteadas de um banco de ≥ 60 (arquivo versionado), 14 acertos para aprovar.
- **O gabarito nunca vai ao cliente**: o cliente recebe só enunciado e alternativas embaralhadas; envia as escolhas;
  o servidor corrige.
- Taxa cobrada antes de começar (`SINK_FEE`, `detran.exam`).

## 3. Prova prática
- *Routing bucket* exclusivo, veículo do DETRAN criado pelo servidor, rota de checkpoints.
- Faltas detectadas no cliente e **reportadas como eventos** (`speeding`, `collision`, `red_light`); o servidor também
  confere velocidade/posição por amostragem (a cada 2 s) e a ordem dos checkpoints. Aprova com ≤ 3 faltas leves e 0 graves.
- Ao fim: entrega o item `driver_license` (metadados: nome, categorias, validade) e grava `licenses`.

## 4. Multas e pontos
Export `IssueFine(target, code, issuerSrc)` usado pela polícia e pelos radares. Pagamento via ledger
(`SINK_FINE`, `fine.pay`). Suspensão automática ao atingir 20 pontos em 30 dias de jogo.

## 5. Exports
`HasLicense(src, type)`, `GetLicenses(citizenid)`, `IssueFine(...)`, `Impound(plate, reason, fee)`.

## 6. Implementação v1 (2026-12-06, Etapa 7)
Recurso `spc_detran`. Sem examinadores jogadores ainda: tudo pelo **totem** (modo NPC, taxa +20 %).
- **Totem** no DETRAN (ao lado do pátio, `409,-1623`): tirar CNH, ver minhas multas e pagar, ver minha CNH.
- **Categorias v1:** A (motos, R$ 3.000) e B (carros, R$ 4.200) — já com +20 %. C/D/E/náutica/piloto depois.
  Exame médico fica para quando o hospital tiver médicos jogadores.
- **Teórica:** 20 de 60 perguntas (`server/questions.lua`, nunca enviado ao cliente), 14 acertos. O cliente recebe só
  enunciado e alternativas embaralhadas; o servidor corrige. Mínimo 60 s e máximo 20 min. Reprovou: nova tentativa
  depois de 30 min pagando 25 % da taxa. Passou: fica salvo (`licenses.status = 'theory'`).
- **Prática:** *routing bucket* só do aluno (`SPC.Buckets.detran(src)` = `200000 + src`); o servidor cria o carro (A: `faggio`, B: `asea`) numa rua ao lado; 8
  pontos de rota (o cliente ajusta cada um para a rua mais próxima; o servidor aceita a ≤ 50 m do ponto sorteado e em
  ordem). Faltas: velocidade acima de 80 km/h (leve) ou de 120 km/h (grave, conferida pelo servidor a cada 2 s),
  batida forte (leve), sem cinto (leve), sair do carro (grave). Aprova com ≤ 3 leves e 0 graves; 10 min de limite.
  Reprovou: nova prática paga 25 % da taxa.
- **CNH**: item `driver_license` com metadados (nome, categorias, número, validade) e `licenses.status = 'valid'`.
  Exports `HasLicense(src, cat)` e `GetLicenses(citizenid)`. A concessionária passa a exigir CNH A (motos) ou B.
- **Multas**: lista as multas em aberto (da polícia, tabela `fines`) e paga pelo banco (`SINK_FINE`, `fine.pay`).
- Fica para depois: pontos/suspensão, IPVA, transferência, radares, leilão.

## 7. Critérios de aceite
1. Cliente modificado não consegue obter o gabarito nem aprovar sem percorrer a rota.
2. CNH aparece no inventário e nas consultas do MDT.
