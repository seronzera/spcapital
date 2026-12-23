# Roteiros de teste no jogo — Etapa 2, rodadas 3 a 7

**Escrito por:** Claude da nuvem, a pedido do Claude do PC · **Data:** 2026-12-23
**Situação (2026-12-23):** o PC corrigiu 21 defeitos (`c6e94fd`) e aplicou as decisões do dono nos 2 restantes (`c78cc2a`).
**Base lida:** código do `origin/main` (commit `adee761`) em `game/resources/[spc-life]`, `[spc-crime]` e `[spc-core]`.
A versão local do PC pode estar à frente: descarte o que já tiver sido corrigido aí.

**Como usar:** cada linha tem preparação, ação e resultado esperado. Quando o resultado envolve o servidor, está indicado o que
conferir: state (`core:GetState`), retorno do callback, linha no banco ou log (`spc_logs`).
**[2J]** = precisa de dois jogadores. Hoje o PC só tem um jogador conectado, então esses roteiros ficam para depois.
Dinheiro: os valores estão em reais na tela e em **centavos** no banco (`ledger_entries.amount`).

Conferência de dinheiro que vale para todos os roteiros com cobrança:
`SELECT reason, amount FROM ledger_entries WHERE account_id = <conta do personagem> ORDER BY id DESC LIMIT 5;`
A transação precisa existir uma vez só, com o motivo indicado na linha.

---

## Rodada 3 — Carros

### Locadora (`spc_rental`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| C3.1 | Saldo ≥ R$ 150; a até 5 m do balcão do aeroporto | Alugar o Asea por 1 h | Carro numa vaga livre, jogador dentro dele (banco do motorista). Ledger `rental.payment` −15000. Linha em `vehicle_rentals` com `ended_at` NULL. Placa da locadora |
| C3.2 | C3.1 feito | Tentar alugar outro | Recusado: `already_renting` |
| C3.3 | Carro alugado | Ligar (Z) e trancar (L) | Liga e tranca: o state `keys` dá acesso a quem alugou |
| C3.4 | Carro alugado | Devolver no balcão | Carro some; `vehicle_rentals.end_reason = 'returned'`; aviso "Carro devolvido" |
| C3.5 | Saldo < R$ 150 | Alugar | Recusado: `insufficient_funds`; nenhum carro criado; nenhuma linha nova |
| C3.6 | Pacote de 2 h (10% de desconto) | Alugar o Premier | Ledger −45000 (25000 × 2 × 0,9) |
| C3.7 | Aluguel ativo | Esperar até faltar 10 min e 2 min (ou reduzir o pacote no config de teste) | Avisos "Faltam 10 minutos" e "Faltam 2 minutos" |
| C3.8 | Aluguel acabou com o jogador dentro | Ficar no carro | Aviso "Saia do carro"; recolhido no máximo 5 min depois; `end_reason = 'expired'` |
| C3.9 | Aluguel ativo | Desconectar | `end_reason = 'dropped'`; carro some (decisão: sem reembolso — conferir na spec) |
| C3.10 | Aluguel ativo | Explodir o carro | `end_reason = 'destroyed'`; aviso |

### Concessionária, garagem, posto e pátio (`spc_vehicles`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| C3.11 | Sem CNH B | Comprar o Panto | Recusado: "Precisa de CNH categoria B" |
| C3.12 | Com CNH B e saldo ≥ R$ 22.000 | Comprar o Panto na cor Branco | Ledger `vehicle.buy` −2200000; linha em `vehicles` com `state = 'garage'`, garagem padrão, placa Mercosul e RENAVAM únicos, `mods.color1 = 111` |
| C3.13 | C3.12 feito | Clicar duas vezes rápido em "Comprar" | Só uma cobrança e uma linha (`busy`) |
| C3.14 | Carro na garagem; saldo ≥ R$ 50 | Retirar na garagem | Carro numa vaga livre; `state = 'out'`; ledger `vehicle.garage_take` −5000; state `spc_vid`, `keys`, `fuel` |
| C3.15 | Todas as vagas ocupadas | Retirar | "Todas as vagas estão ocupadas" e nada cobrado |
| C3.16 | Carro na rua com combustível ≠ 100 | Guardar na garagem (≤ 30 m) | Carro some; `state = 'garage'`; `fuel`, `engine` e `body` gravados |
| C3.17 | Carro de outra pessoa [2J] | Tentar guardar | "Esse veículo não é seu." |
| C3.18 | Carro com passageiro [2J] | Guardar | "Tem gente dentro do veículo." |
| C3.19 | Dirigir até o combustível baixar | Olhar o HUD e depois consultar o state `fuel` no servidor | O combustível só desce (o servidor recusa subida vinda do cliente) |
| C3.20 | No posto, motor ligado | Abastecer | "Desligue o motor (Z)" |
| C3.21 | No posto, motor desligado, tanque em 60% | Abastecer até encher | Ledger `fuel.buy` −(40 × 325) = −13000; `fuel` = 100 |
| C3.22 | Tanque cheio | Abastecer | "O tanque já está cheio." Nada cobrado |
| C3.23 | Staff com `vehicles.manage`, carro de jogador vazio a ≤ 5 m | `/guinchar` | Carro some; `state = 'impound'`. **Ver defeito D3: hoje deve falhar** |
| C3.24 | Carro no pátio; saldo ≥ R$ 500 | Retirar no pátio do DETRAN | Ledger `vehicle.impound_release` −50000 (`SINK_FINE`); carro numa vaga do pátio |
| C3.25 | Carro na rua | Reiniciar o recurso `spc_vehicles` | O carro volta para `state = 'garage'` (não duplica) |
| C3.26 | Carro na rua | Celular → app Garagem | Mostra "Na rua" com posição |

### Mecânica (`spc_mechanic`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| C3.27 | Saldo ≥ R$ 400, na Autopeças de Burton | Comprar 1 peça | Ledger `mechanic.parts` −40000; item `car_parts` +1 |
| C3.28 | Motor abaixo de 600; item `repairkit` | Usar o kit a pé, a ≤ 4 m, por 15 s | Motor vai a 600; kit −1 |
| C3.29 | Motor acima de 600 | Usar o kit | "O motor está razoável" e o kit não é gasto |
| C3.30 | Usar o kit e se afastar antes de 15 s | — | "Você se afastou do veículo"; kit não gasto |
| C3.31 | Funcionário de oficina em serviço, perto dela, com 1 peça | Reparo completo (20 s) | Motor e lataria 1000; peça −1 |
| C3.32 | Funcionário fora de serviço | Reparo | "Só funcionário em serviço de uma oficina" |
| C3.33 | Funcionário em serviço | Lavar (8 s) | Carro limpo |

### Cinto e ejeção (`spc_vehicles` cliente)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| C3.34 | Sem cinto, a mais de 80 km/h | Bater de frente num muro | Jogador é ejetado |
| C3.35 | Com cinto (G) | Repetir a batida | Não é ejetado; aviso de cinto ligado/desligado |
| C3.36 | No carro | Limitador (B) e piscas (← → ↓) | Funcionam; os piscas aparecem para outro jogador [2J] |

---

## Rodada 4 — Trabalho, empresas, imóveis e lojas

### Agência de Empregos (`spc_jobs`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| T4.1 | Na Agência (≤ 15 m) | Começar "Entregador Rapidinho" | Player state `job = 'delivery'`; ponto no mapa com o nome do bairro |
| T4.2 | T4.1 | Pedir veículo | Faggio com placa `TRABxxxx`, state `jobVehicle` e `keys` |
| T4.3 | Pedir veículo de novo | — | "Você já tem um veículo de trabalho." |
| T4.4 | No ponto, montado na moto | Entregar | "Desça do veículo para entregar." |
| T4.5 | No ponto, a pé | Entregar | Ledger `job.delivery.task` +35000 (nível 1); `job_progress.tasks` +1, `xp` +10; novo ponto |
| T4.6 | Entregar de novo em menos de 40 s (com teleporte de staff) | — | "Rápido demais"; log `too_fast`; nada pago |
| T4.7 | Gari: começar e pedir o caminhão | Recolher num ponto com o caminhão a mais de 25 m | "Traga o caminhão para perto." |
| T4.8 | Gari com o caminhão perto | Recolher | Ledger +30000 |
| T4.9 | 20 tarefas no mesmo emprego (xp 200) | Próxima tarefa | Nível 2: pagamento +8%; aviso de subida de nível |
| T4.10 | Trabalhando | Parar | Veículo some; state `job` apagado; ponto some |
| T4.11 | Trabalhando com veículo | Desconectar | O veículo some no servidor |
| T4.12 | Trabalhar mais de 3 h seguidas (ou ajustar o config de teste) | Tarefa | Pagamento reduzido pelo cansaço (regra `J.session`) |

### Empresas (`spc_business`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| T4.13 | Staff: `/empresa criar oficina <id> Oficina Teste` | — | Linha em `businesses` com `status = 'pending'`; dono avisado; blip/ponto |
| T4.14 | Dono no ponto, com saldo para a licença | Pagar a licença | Ledger `business.license`; conta `business` criada; `status = 'active'`, `account_id` preenchido |
| T4.15 | Empresa ativa; outro jogador a ≤ 5 m [2J] | Contratar como Funcionário | Linha em `business_members` grade 1; aviso ao contratado |
| T4.16 | Funcionário [2J] | Bater ponto, ficar perto e se mexendo 30 min | Folha da conta da empresa para o funcionário: `business.payroll` |
| T4.17 | Funcionário em serviço, parado 10 min | Esperar a folha | "Sem salário neste período: parado ou longe da empresa." |
| T4.18 | Conta da empresa zerada | Esperar a folha | Funcionário e dono avisados de "sem saldo" |
| T4.19 | Funcionário em serviço, cliente a ≤ 3 m [2J] | Cobrar R$ 100 | Cliente vê o pedido e aceita; empresa +9400 (`business.sale`), `SINK_TAX` +600 |
| T4.20 | Cliente recusa [2J] | — | "O cliente recusou."; nada cobrado |
| T4.21 | Dono | Depositar R$ 1.000 e sacar R$ 500 | `business.deposit` / `business.withdraw`; saldos batem |
| T4.22 | Gerente (grade 2) | Sacar | "Sem permissão." (sacar, mudar salário e promover só o dono; depositar e contratar a partir de gerente) |
| T4.23 | Dono | Mudar salário do estagiário para R$ 25/h | "Salário entre R$ 3.000 e R$ 20.000 por hora (ou 0)" |
| T4.24 | Dono | Demitir funcionário em serviço [2J] | Linha apagada; serviço do funcionário encerrado |
| T4.25 | Staff | `/empresa fechar <id> teste` | `status = 'closed'`; quem estava em serviço sai |

### Imóveis (`spc_housing`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| T4.26 | Porta de imóvel livre (low), saldo ≥ R$ 2.000 | Alugar | Ledger `housing.rent` −200000; `properties.mode = 'rented'`, `rented_until` = +7 dias |
| T4.27 | Porta de imóvel livre (low), saldo ≥ R$ 350.000 | **Comprar** | Ledger `housing.buy`; `mode = 'owned'`, `rented_until` NULL. **Ver defeito D2: hoje deve falhar** |
| T4.28 | Já tem 2 imóveis | Comprar o terceiro | "Máximo de 2 imóveis por pessoa." |
| T4.29 | Dono | Entrar | Instância `20000 + id`; jogador no interior |
| T4.30 | Dentro | Abrir o baú (`/casa`) | Abre; outro jogador fora não consegue abrir |
| T4.31 | Dono dentro, outro jogador dentro [2J] | Dar chave | `property_keys` +1; quem recebeu entra sozinho depois |
| T4.32 | Visitante na porta, dono dentro [2J] | Tocar a campainha; dono aceita | Visitante entra; log `ring_in` |
| T4.33 | Ninguém dentro | Tocar | "Ninguém atendeu." |
| T4.34 | Policial pmc/pciv grade ≥ 2 em serviço [2J] | Arrombar | Entra; quem está dentro é avisado; log `breach` (warn) |
| T4.35 | Aluguel ativo | Renovar | +7 dias; não passa de 28 dias à frente |
| T4.36 | Imóvel comprado com o baú cheio | Vender | "Esvazie o baú antes de vender." |
| T4.37 | Baú vazio, ninguém dentro | Vender | Ledger `housing.sell` +60% do preço; imóvel livre; chaves apagadas |
| T4.38 | Dentro do imóvel | Desconectar e voltar | Volta dentro (KVP `inside:`) ou na porta, nunca preso no vazio |
| T4.39 | Aluguel vencido há mais de 3 dias | Esperar o laço | Imóvel fica livre, chaves apagadas |

### Lojas (`spc_shops` + `spc_economy`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| T4.40 | Na conveniência | Comprar 2 águas no cartão | Ledger `shop.purchase` + `tax.icms` (conta do Governo); itens +2; estoque −2; linha em `economy_sales` com `method = 'card'` |
| T4.41 | Com dinheiro vivo | Comprar 2 águas em dinheiro | Item `money` −total; ledger saindo de `CASH_VAULT`; `method = 'cash'` |
| T4.42 | Dinheiro vivo insuficiente | Comprar em dinheiro | `not_enough_cash`; nada muda |
| T4.43 | Mochila cheia | Comprar | `inventory_full`; nada cobrado |
| T4.44 | Item que a loja não vende (pelo console de testes) | Comprar | `invalid_item` |
| T4.45 | Estoque 0 | Comprar | `out_of_stock` |
| T4.46 | Comprar duas vezes em menos de 1,5 s | — | A segunda: `rate_limited` |
| T4.47 | Staff | `/imposto alimento 7` e depois `/economia` | Imposto muda; painel mostra cesta, inflação e preços |

---

## Rodada 5 — Hospital, polícia, DETRAN, justiça e bombeiros (com 2 jogadores)

### Hospital (`spc_ems`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| S5.1 | Sozinho | Levar tiro no braço, depois facada na perna, depois queda | Ferimentos por parte (`injuries` com `bullet`, `cut`, `impact`); sangramento a cada 5 s |
| S5.2 | Vida zera, sem médico em serviço | Esperar | Caído; state `downed`; `characters.is_dead = 1`; respawn liberado em 3 min |
| S5.3 | Caído | G (SAMU) duas vezes | A segunda: "Você já chamou o SAMU. Aguarde." |
| S5.4 | Caído, com R$ 5.000 vivos e erva | Respawn | Acorda no hospital mais perto; itens ilegais somem; perde o dinheiro vivo acima de R$ 1.000 (`ems.cash_lost`); taxa `ems.respawn` −400000; `is_dead = 0` |
| S5.5 | Caído | Desconectar e voltar | Volta caído (`forceDown`) |
| S5.6 | Médico em serviço com kit [2J] | Reanimar o caído a ≤ 3 m | Paciente −300000 (`ems.revive`); médico +120000 (`ems.bonus`); kit −1 |
| S5.7 | Médico [2J] | Examinar o paciente | Lista de ferimentos por parte do corpo |
| S5.8 | Sem médico em serviço | Dr. Plantão na recepção | −80000 (`ems.npc_treat`); ferimentos apagados |
| S5.9 | Com médico em serviço [2J] | Dr. Plantão | "Tem médico em serviço" |
| S5.10 | Algemado [2J] | Forçar a queda e esperar o respawn | **Não pode acordar no hospital algemado e longe da polícia. Ver defeito D6** |
| S5.11 | Ferido | Usar atadura, analgésico e tala | Cada item tem o efeito da spec; não funcionam caído |

### Polícia (`spc_police`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| S5.12 | Policial fora de serviço [2J] | Algemar | "Você não está em serviço." |
| S5.13 | Policial em serviço a ≤ 2 m [2J] | Algemar, escoltar, pôr no carro, tirar do carro | States `handcuffed` e `escortedBy`; o preso entra no banco de trás |
| S5.14 | Preso algemado [2J] | Revistar | Abre o inventário do preso; log `search` |
| S5.15 | Policial [2J] | Multar em R$ 500 com motivo | Ledger `fine.pay` −50000; linha em `fines` com `paid_at`. **Ver defeito D1: hoje a linha não grava** |
| S5.16 | Cidadão sem saldo [2J] | Multar | Multa em aberto (`paid_at` NULL); aparece no totem do DETRAN |
| S5.17 | Preso algemado no Batalhão [2J] | Prender com 2 artigos e confissão | Pena com atenuante; linha em `criminal_records`; `characters.jail_minutes`; preso vai ao pátio do presídio |
| S5.18 | Preso | Tentar sair do presídio | Volta ao pátio em até 5 s; log `escape_attempt` |
| S5.19 | Preso | Trabalhar no presídio | Pena reduz; nunca mais que 50% da original, mesmo saindo e voltando |
| S5.20 | Preso | Desconectar e voltar | Volta ao presídio com o tempo restante |
| S5.21 | Saiu algemado | Voltar | Log `cuffed_disconnect` |
| S5.22 | Policial | `/mdt` pessoa e placa | Multas em aberto, ficha e veículos; log `mdt_person` / `mdt_plate` |
| S5.23 | Policial | Bafômetro em quem bebeu [2J] | Valor em mg/L e o veredito |

### DETRAN (`spc_detran`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| S5.24 | No totem, saldo ≥ R$ 4.200 | Teórica B | Ledger `detran.exam` −420000; 20 perguntas embaralhadas |
| S5.25 | Responder tudo em menos de 1 min | — | Reprovado: "Rápido demais"; `driving_exams` com `passed = 0` |
| S5.26 | Reprovado | Tentar de novo antes de 30 min | "Nova tentativa em N min" |
| S5.27 | 14+ acertos entre 1 e 20 min | — | `licenses.status = 'theory'` |
| S5.28 | Teórica aprovada | Prática | Instância própria; carro `DETRAN`; rota de 8 pontos |
| S5.29 | Na prática | Passar de 120 km/h | Falta grave → reprovado |
| S5.30 | Na prática | Sair do carro por mais de 10 s | Reprovado: "Você saiu do veículo." |
| S5.31 | Completar a rota com até 3 faltas leves | — | `status = 'valid'`; item `driver_license` com categorias e número |
| S5.32 | Multa em aberto | Pagar no totem | `fines.paid_at` preenchido; ledger `fine.pay` |
| S5.33 | Reprovado na prática | Tentar de novo | Cobra a taxa de nova tentativa (25%) |

### Justiça (`spc_justice`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| S5.34 | Juiz (court grade ≥ 3) em serviço; preso [2J] | `/fianca <id> 5000` | Preso vê o pedido por 30 s; aceita; ledger `justice.bail` −500000; solto |
| S5.35 | Preso recusa [2J] | — | "não aceitou a fiança" |
| S5.36 | Juiz [2J] | `/soltar <id> motivo` | Solto com "Alvará de soltura: motivo" |
| S5.37 | Juiz [2J] | `/oab <id>` | Item `oab_card` com número |
| S5.38 | Não juiz | `/fianca` | "Só juiz em serviço no tribunal." |

### Bombeiros (`spc_fire`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| S5.39 | Bombeiro em serviço | Armário do quartel | Recebe extintor; pedir de novo: "Você já tem um extintor." |
| S5.40 | Staff | `/incendio` | 3–6 focos; alerta para bombeiros e polícia (10-70) |
| S5.41 | Bombeiro | Apagar todos os focos | Bônus `fire.bonus` R$ 1.500 + R$ 300 por foco, pago pela conta do Governo |
| S5.42 | Bombeiro **sem extintor** a ≤ 15 m de um foco | Mandar apagar | Deve ser recusado. **Ver defeito D10** |
| S5.43 | Ninguém apaga | Esperar 20 min | "O incêndio se apagou sozinho"; sem bônus |

---

## Rodada 6 — Ilegal e lazer

### Erva, roubo e doleiro (`spc_crime`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| I6.1 | No campo de Grapeseed | Colher (8 s) | `weed_leaf` +N; teto de 40 por hora |
| I6.2 | Colher e sair do campo antes do fim | — | Nada recebido |
| I6.3 | 4 folhas, no laboratório de Sandy | Processar (10 s) | −4 folhas, +1 `weed_bag` |
| I6.4 | Com `weed_bag`, perto de um NPC fora da zona segura | Vender | `dirty_money` +90 a +140, ou recusa (20%); denúncia 10-13 em 20 s (12%) |
| I6.5 | Vender ao mesmo NPC | — | "Essa pessoa já comprou." |
| I6.6 | Vender dentro da zona segura | — | "Aqui não. Muito movimento." |
| I6.7 | Menos de 2 policiais em serviço | Roubar loja | "Movimento fraco de polícia" |
| I6.8 | 2 policiais em serviço [2J+] | Roubar com grampo | Alerta 10-31; minigame; 25 s parado; `dirty_money` R$ 1.200–2.400 |
| I6.9 | Errar o minigame | — | 50% de chance de quebrar o grampo |
| I6.10 | Mesma loja | Roubar de novo antes de 20 min | "Esse caixa foi esvaziado há pouco" |
| I6.11 | Com R$ 350 vivos, no doleiro | Comprar grampo | `money` −350; ledger `crime.lockpick` |
| I6.12 | R$ 1.000 sujos | Lavar | `dirty_money` −1000; ledger `crime.launder` +60000 (40% de taxa) |
| I6.13 | Lavar até passar R$ 25.000 no dia | — | "Hoje só dá mais R$ …" |
| I6.14 | Com `dirty_money` | Tentar depositar no banco | Não aceita (só `money`) |

### Pesca, caça e academia (`spc_leisure`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| I6.15 | Na peixaria | Comprar vara e 1 pacote de isca | Ledger −60000 e −5000; itens |
| I6.16 | No píer de Del Perro | Lançar, esperar 8–20 s, puxar acertando | Peixe de mar; isca −1 |
| I6.17 | No Alamo Sea | Pescar | Peixe de água doce |
| I6.18 | Fora dos pontos | Lançar | "Aqui não dá peixe." |
| I6.19 | Com peixes | Vender | Ledger `leisure.fish_sale`; teto de R$ 15.000 por dia |
| I6.20 | Na Loja de Caça | Comprar mosquete sem licença | "Precisa da licença de caça válida." |
| I6.21 | Comprar a licença | — | −200000; item `hunting_license` com validade de 30 dias |
| I6.22 | Abater um cervo na área e esfolar com faca | — | Carne e couro; o animal some |
| I6.23 | Esfolar animal abatido por outro [2J] | — | "Não foi você que abateu." |
| I6.24 | Na Muscle Beach | Treinar 20 s | Estresse cai; condicionamento sobe; 10 treinos por dia no máximo |

### Cassino (`spc_casino`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| I6.25 | No caixa | Comprar 100 fichas | Ledger `casino.chips_buy` −10000; `casino_chip` +100 |
| I6.26 | Comprar acima de R$ 50.000 no dia | — | "Limite diário de compra de fichas atingido." |
| I6.27 | Na mesa | Roleta, caça-níquel e vinte-e-um | Sorteio no servidor; prêmio em fichas; log `round` |
| I6.28 | Duas apostas em menos de 1,5 s | — | "Calma, uma rodada por vez." |
| I6.29 | Mão de vinte-e-um aberta | Esperar 2 min | Mão expira; a aposta fica com a casa |
| I6.30 | Com fichas | Trocar no caixa | Ledger `casino.chips_sell` |

### Corridas (`spc_race`)
| # | Preparação | Ação | Esperado |
|---|---|---|---|
| I6.31 | No Clube, saldo ≥ R$ 100 | Treino | −10000 (`race.practice`); instância própria; carro; largada em 5 s |
| I6.32 | Treino | Pular pontos ou passar de 120 m/s (teleporte) | O servidor não conta o ponto |
| I6.33 | Completar | — | Tempo no ranking (top 10); recorde anunciado |
| I6.34 | Sala valendo prêmio com 1 piloto | Esperar 60 s | "Sala cancelada"; nada cobrado |
| I6.35 | Sala com 2 pilotos [2J] | Correr | −50000 de cada (`race.entry`); 1º lugar recebe o prêmio (`race.prize`) |
| I6.36 | Um dos 2 pilotos sem saldo [2J] | Largada | Inscrição devolvida ao outro (`race.refund`); corrida cancelada |

---

## Rodada 7 — Staff (`spc_admin`, `spc_events`)

| # | Preparação | Ação | Esperado |
|---|---|---|---|
| A7.1 | Staff | `/staff` | Modo staff ligado; etiqueta STAFF; state `staffMode` |
| A7.2 | Fora do modo staff | `/tpm`, `/noclip`, `/spec` | "staff_mode" (recusado) |
| A7.3 | Modo staff | F5 | Lista de jogadores e ações conforme as permissões |
| A7.4 | Staff | `/dardinheiro <id> 100 motivo teste` | Ledger `staff.give` +10000 (`MINT_STAFF`); linha em `audit_log` |
| A7.5 | Staff | `/daritem <id> money 10 motivo` | Recusado: "Dinheiro não se cria como item" |
| A7.6 | Staff | `/congelar`, `/curar`, `/reviver`, `/inventario` | Efeito e linha em `audit_log` para cada um |
| A7.7 | Mod | `/ban <id> 100 motivo` | Recusado (mod até 72 h) |
| A7.8 | Admin | `/ban <id> 1 teste` e tentar reconectar | Derrubado com o ID do ban; não entra; `ban_identifiers` com license e tokens |
| A7.9 | Jogador | `/report fui morto sem motivo` | Staff com `tickets.handle` avisado; "Report #N enviado" |
| A7.10 | Jogador | Outro report com o primeiro aberto | "Você já tem um report aberto." |
| A7.11 | Staff (F7) | Assumir o report | Jogador avisado; staff teleportado (se em modo staff) |
| A7.12 | Staff | Encerrar o report | Jogador avisado |
| A7.13 | Staff | `/evento criar Corrida de Natal` | Blip para todos; anúncio |
| A7.14 | Jogador | `/participar` (algemado, caído ou preso) | Recusado com o motivo |
| A7.15 | Jogador livre | `/participar` | Inscrito |
| A7.16 | Staff | `/evento trazer` | Inscritos a pé e fora de imóvel são levados; os outros recebem o aviso |
| A7.17 | Staff | `/evento premiar <id> 10000` | Ledger `event.prize` (`MINT_EVENT`); `audit_log` |
| A7.18 | Staff | Premiar acima de R$ 10.000 por jogador ou R$ 50.000 no evento | Recusado com o limite restante |
| A7.19 | Staff | `/evento encerrar` | Blip some; resumo para os inscritos |

---

## Defeitos achados na leitura (sem alterar o código do PC)

**Gravidade:** ALTA = quebra o sistema ou perde dinheiro · MÉDIA = abuso ou perda em caso raro · BAIXA = conferir.

| # | Gravidade | Arquivo:linha | Defeito | Correção sugerida |
|---|---|---|---|---|
| D1 | ALTA | `[spc-life]/spc_police/server/main.lua:64-68` | A multa do policial (`spc_police:fine`, linha 79) chama `issueFine` sem `plate`. A lista de parâmetros fica `{ cid, nil, reason, … }` → o driver desalinha os `?` (regra 4 do GUIA). Além disso, o dinheiro é cobrado (linha 66) **antes** do INSERT: se o INSERT falha, a pessoa paga e a multa não existe | Usar `SPC.DB` com `bindNulls`. Gravar a multa primeiro (`paid_at` NULL), cobrar e então marcar `paid_at` |
| D2 | ALTA | `[spc-life]/spc_housing/server/main.lua:111-112` | Na **compra** (`mode = 'owned'`), `rented_until` é `nil` no meio da lista → mesmo problema da D1: comprar imóvel falha ou grava errado | `bindNulls`, ou duas consultas (com e sem `rented_until`) |
| D3 | ALTA | `[spc-life]/spc_vehicles/server/owned.lua:144-145` (via `/guinchar`, linha 222) | `saveAndDelete(best, 'impound', nil)` passa `garage = nil` no meio da lista → o pátio não grava | `bindNulls` |
| D4 | ALTA | `[spc-life]/spc_vehicles/server/owned.lua:51-56` | A concessionária cobra antes de inserir o carro; se o INSERT falha, o dinheiro some sem carro. Se o `await` lançar erro, `busy[src]` fica preso e a pessoa não compra mais até relogar | Estornar se o INSERT falhar; `busy[src] = nil` num `pcall`/finalmente |
| D5 | ALTA | `[spc-life]/spc_business/server/main.lua:111-118` | Licença cobrada antes de `CreateAccount`; se a conta não abre, não há estorno (só o log pede para chamar a staff) | Estornar pelo ledger quando `acc` for nulo |
| D6 | ALTA | `[spc-life]/spc_ems/server/main.lua:57` e `:80-104` | `spc_ems:down` é aceito do cliente sem conferir a vida no servidor, e o respawn não confere algemas. Um preso algemado pode se "derrubar", esperar 3 min e acordar no hospital, longe da polícia | Conferir `GetEntityHealth(ped) <= 0` (ou o caminho do `Down`) e bloquear respawn com `handcuffed`/`escortedBy` |
| D7 | MÉDIA | `[spc-life]/spc_housing/server/main.lua:154-155` | Na venda, o imóvel é liberado antes do pagamento e o retorno de `core:Pay` não é conferido: se falhar, a pessoa perde o imóvel sem receber | Conferir o retorno; se falhar, devolver o imóvel |
| D8 | MÉDIA | `[spc-life]/spc_race/server/main.lua:163-167` | Se o carro não é criado, o piloto vira "não completou" sem devolver a taxa (treino R$ 100; sala R$ 500) | Estornar a taxa nesse caso |
| D9 | MÉDIA | `[spc-core]/spc_rental/server/main.lua:117-120` | Se o INSERT do aluguel falhar, `active[cid]` fica `pending` para sempre (não aluga mais até reiniciar) e o carro fica sem registro | Tratar o erro: apagar o carro, estornar e limpar `active` |
| D10 | MÉDIA | `[spc-life]/spc_fire/server/main.lua:64-76` | `spc_fire:out` só confere distância e serviço: o bombeiro ganha o bônus sem usar o extintor | Conferir `GetSelectedPedWeapon(ped) == joaat('WEAPON_FIREEXTINGUISHER')` |
| D11 | MÉDIA | `[spc-core]/spc_bank/server/main.lua:122` | O callback aceita `where = 'phone'`: dá para fazer PIX de qualquer lugar sem o item celular, por fora do app | No callback, recusar `'phone'`; deixar só o export (o app confere o celular) |
| D12 | MÉDIA | `[spc-life]/spc_detran/server/main.lua:145` × `[spc-life]/spc_race/server/main.lua:156` | Instâncias `5000 + src` (DETRAN) e `6000 + id` (corrida) se cruzam quando o `src` passa de 1000 (os IDs crescem a cada conexão; com 500 jogadores isso acontece em horas). O DETRAN também cruza com imóveis (`20000 + id`) quando `src` ≥ 15000 | Tabela única de faixas por recurso (feito pelo PC: `SPC.Buckets` no spc_core — imóveis 100000+, DETRAN 200000+, corrida 300000+, Zancudo 400000+) |
| D13 | MÉDIA | `[spc-life]/spc_phone/server/main.lua:191` | Ainda lê `Player(s).state.callChannel` (já está na lista da etapa 1) | Já planejado |
| D14 | BAIXA | `[spc-life]/spc_police/server/main.lua:287` | `plate:upper():gsub('%s', '')` dentro da tabela devolve 2 valores → vai um parâmetro a mais ao driver | Pôr entre parênteses: `(plate:upper():gsub('%s', ''))` |
| D15 | BAIXA | `spc_mechanic/server/main.lua:79`, `spc_leisure/server/main.lua:26` e `:163`, `spc_casino/server/main.lua:29` e `:59`, `spc_fire/server/main.lua:87` | Cobra e depois `AddItem` sem conferir o retorno (o `CanCarry` vem antes, mas o inventário pode mudar no meio). No cassino, prêmio em fichas com a mochila cheia se perde | Conferir o retorno e estornar |
| D16 | BAIXA | `[spc-life]/spc_events/server/main.lua:105-107` | Se o evento for encerrado enquanto o `Pay` espera, `event` vira `nil` e `E.addPrize(event, …)` dá erro | Guardar `local ev = event` antes de pagar |
| D17 | BAIXA | `[spc-life]/spc_housing/server/main.lua:205-206` | `exit` usa `props[inside[src]]` sem conferir; se o imóvel foi removido com gente dentro, erro e a pessoa fica presa | Se `p` for nulo, mandar para fora (bucket 0, última porta) |
| D18 | BAIXA | `[spc-life]/spc_police/client/main.lua:194` (`·`) e `[spc-life]/spc_jobs/client/main.lua:24` (`—`) | Texto desenhado pelo jogo com ponto do meio e travessão: pode virar quadrado | Conferir no jogo; trocar por `-` ou `|` se aparecer quadrado |
| D19 | BAIXA | `spc_phone/client/main.lua:92-102`, `spc_documents/client/main.lua:9`, `spc_rental/client/main.lua:21` | `SendNUIMessage` sem aviso de "pronta" da página. Só arrisca logo depois de (re)iniciar o recurso (ex.: ligação chegando antes da página carregar) | Mesmo padrão do HUD/multichar: guardar até a página avisar |
| D20 | BAIXA | `[spc-life]/spc_crime/server/main.lua:158-167` | Roubo concluído com a mochila cheia: as recargas de 20/10 min já contaram e nada é entregue | Conferir `CanCarry` antes de começar a esvaziar o caixa |
| D21 | BAIXA | `[spc-life]/spc_housing/server/main.lua:293` | Texto com `<id>` numa notificação do ox_lib (Markdown): o `<…>` pode sumir | Conferir no jogo; trocar por `[id]` |
| D22 | DECIDIDO | `[spc-core]/spc_admin/server/main.lua:281-292` | `/dardinheiro` não impede a staff de dar dinheiro a si mesma | **Dono (2026-12-23):** a staff pode dar dinheiro a qualquer um, inclusive a si mesma; tudo fica na auditoria |
| D23 | DECIDIDO | `[spc-life]/spc_business/server/main.lua:320-330` | Fechar empresa pela staff deixa o saldo parado na conta da empresa | **Dono (2026-12-23):** o saldo inteiro vai para a conta do dono; se a transferência falhar, a empresa não fecha (feito pelo PC em `c78cc2a`) |

**Observação:** os exports novos da etapa 1 (`spc_events:IsJoined`, `spc_police:Deliver/GetStation`, `spc_ems:Down`) ainda não
estão no GitHub. O Zancudo v2 (branch `nuvem/zancudo-completo`) depende deles.
