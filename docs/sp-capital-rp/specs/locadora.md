# Spec: Locadora de veículos do aeroporto (`spc_rental`)

**Status:** APROVADO (dono, 2026-12-06) · **Versão:** 1.0 · **Fase:** F2 · **Prioridade:** P0
**Pedido do dono (2026-12-06):** locadora na frente do aeroporto; o jogador escolhe o carro e por quanto tempo;
carro melhor e mais tempo = mais caro; carros de nível baixo e médio; o dinheiro inicial dá para qualquer das 3 opções.

## 1. Objetivo
Dar ao jogador novo um jeito de se locomover nas primeiras horas, antes de ter carro próprio, e criar o primeiro
dreno de dinheiro do dia a dia (o dinheiro do aluguel some da economia — conta `SINK_RENT`).

## 2. Onde
- Balcão na frente do desembarque do aeroporto (LSIA), com atendente NPC e blip "Locadora".
- 4 vagas de retirada ao lado do balcão. Coordenadas exatas definidas em jogo com `/coords` e gravadas em `config.lua`.

## 3. Carros (modelos do próprio GTA — marcas fictícias)
| Opção | Modelo | Nível | Como se sente |
|-------|--------|-------|---------------|
| Econômico | `asea` (sedã velho) | baixo | o "piorzinho": lento, freia mal |
| Conforto | `premier` (sedã) | médio | ok para a cidade |
| Executivo | `tailgater` (sedã esportivo) | médio+ | visivelmente mais rápido e firme |

A tela mostra barras de velocidade, aceleração e freio de cada um, para a diferença ficar clara.

## 4. Preço (em centavos no código)
Preço = valor por hora do carro × horas × desconto do pacote.

| Carro | 1 h | 2 h (−10%) | 4 h (−20%) |
|-------|-----|------------|------------|
| Econômico (R$ 150/h) | R$ 150 | R$ 270 | R$ 480 |
| Conforto (R$ 250/h) | R$ 250 | R$ 450 | R$ 800 |
| Executivo (R$ 400/h) | R$ 400 | R$ 720 | R$ 1.280 |

- O personagem começa com R$ 5.000 no banco: dá para qualquer combinação.
- Horas são **reais** e o tempo corre mesmo se o jogador sair do carro.
- Pagamento: **débito na conta** (`exports.spc_core:Charge(src, valor, 'SINK_RENT', 'rental.payment', ref)`).
  Saldo insuficiente → aviso, nada é cobrado.

## 5. Regras
1. **Um aluguel por personagem** por vez.
2. O cliente só manda **qual carro e qual pacote** (índices). Preço, modelo, vaga e placa são decididos no servidor.
3. O servidor confere se o jogador está a até 5 m do balcão (posição do ped no servidor, OneSync).
4. O carro nasce **no servidor** numa vaga livre, com tanque cheio e placa `LOC` + 5 dígitos, e o locatário
   já entra no banco do motorista. Até existir o sistema de chaves (`specs/veiculos.md`), o carro fica destrancado.
   Se o carro não puder ser criado, o valor é devolvido na hora (`rental.refund`).
5. Avisos: faltando 10 min e 2 min.
6. **Fim do tempo:** o carro some assim que estiver vazio. Se tiver gente dentro, aviso para devolver e
   o carro some quando esvaziar (no máximo 5 min depois: aí ele é recolhido mesmo com gente dentro).
7. **Devolver antes:** no balcão, "Devolver" → carro some. Sem reembolso (v1).
8. Carro destruído, jogador desconectou ou trocou de personagem → aluguel termina e o carro some.
9. Não exige CNH na v1. Quando o DETRAN existir: exigir CNH B.
10. Tudo logado (`spc_logs`): alugou, devolveu, expirou, destruído.

## 6. Dados
Tabela `vehicle_rentals` (migração `0005`): `id`, `character_id`, `model`, `plate`, `hours`, `price` (centavos),
`ledger_tx`, `started_at`, `ends_at`, `ended_at`, `end_reason` (`returned`, `expired`, `destroyed`, `dropped`).
Ao iniciar o servidor, aluguéis sem `ended_at` são fechados com `dropped` (o carro não existe mais).

## 7. Tela (NUI)
3 cartões lado a lado (categoria, nome, frase, barras, preço por hora), seletor 1 h / 2 h / 4 h, total em destaque,
saldo da conta e botão "Alugar". Visual da SP Capital (amarelo `#ffcc33`). Fecha com Esc.

## 8. Critérios de aceite
1. Com R$ 5.000, consigo alugar qualquer carro por qualquer pacote; o valor sai do extrato com motivo `rental.payment`.
2. Não consigo alugar dois carros ao mesmo tempo nem alugar longe do balcão.
3. O Executivo é claramente melhor que o Econômico ao dirigir.
4. O carro some quando o tempo acaba (estando vazio) e quando devolvo no balcão.
5. Mandar um preço falso pelo cliente não muda nada (o cliente não manda preço).
