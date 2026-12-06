# Spec: Economia inteligente e Governo econômico (`spc_economy`)

**Status:** APROVADO (dono, 2026-12-06: "faz tudo isso") · **Versão:** 1.1 · **Fase:** F3 · **Prioridade:** P1
**Pedido do dono (2026-12-06):** "economia inteligente, com absolutamente tudo o que influencia um valor na vida
real; pessoas do governo responsáveis por isso; e quem trabalha pro governo tem um sisteminha completo de mercado."

Base: [05-economia.md](../05-economia.md) (moeda, fontes, drenos, metas) e [ledger.md](ledger.md) (todo dinheiro
passa pelo ledger, em centavos). Esta spec diz **como os preços se mexem sozinhos** e **quem do governo mexe nas
alavancas**.

---

## 1. Ideia em uma frase
Cada produto e serviço da cidade tem um **preço que nasce de causas reais** (estoque, procura, custo, imposto,
juros, transporte, risco, época). O **governo** (jogadores) não escolhe preços — ele mexe em **alavancas**
(impostos, juros, subsídios, tabelamento de emergência) e vê o resultado num **sistema de mercado** no tablet.

## 2. O que influencia um preço (vida real → cidade)

| # | Causa na vida real | Como funciona na cidade | Fase |
|---|--------------------|-------------------------|------|
| 1 | **Oferta e procura** | Cada produto tem estoque na cidade. Venda acima do normal na última hora → preço sobe; estoque parado → cai | E1 |
| 2 | **Custo de produção** | Produto feito de insumos (lanche = pão + carne + embalagem). Se o insumo sobe, o produto sobe junto | E3 |
| 3 | **Impostos** | Imposto sobre venda (ICMS da Capital) entra no preço final; IR no salário; IPVA/IPTU | E1 |
| 4 | **Transporte/logística** | Lojas são reabastecidas por entregas. Sem caminhoneiro trabalhando, o estoque cai e o preço sobe; loja longe do centro custa um pouco mais | E3 |
| 5 | **Juros (Selic da Capital)** | Definem rendimento da poupança e custo do financiamento. Juros altos → menos compra a prazo, preços de carro/imóvel esfriam | E2 |
| 6 | **Inflação** | Calculada pela cesta de preços e pelo dinheiro em circulação por jogador. Alimenta reajuste sugerido de salários | E1 |
| 7 | **Mercado de trabalho** | Poucos trabalhando num emprego (ex.: lixeiro) → salário daquele emprego ganha bônus; muitos → bônus some | E3 |
| 8 | **Época e horário** | Fim de semana, noite, chuva e feriado mudam a procura (ex.: guarda-chuva/táxi na chuva, bar à noite) | E3 |
| 9 | **Risco e crime** | Bairro com muitos roubos → loja cobra mais e seguro fica mais caro; roubo de carga tira estoque | E3 |
| 10 | **Concorrência** | Empresa de jogador pode vender mais barato que a loja NPC; o preço da loja NPC é a "âncora" | E3 |
| 11 | **Escassez** | Itens raros têm quantidade máxima na cidade | E3 |
| 12 | **Depreciação** | Carro usado perde valor por idade e quilometragem (Tabela Capital, tipo FIPE) | E3 |
| 13 | **Crédito** | Score do personagem (paga em dia? tem dívida?) muda juros e limite do empréstimo | E2 |
| 14 | **Notícias e eventos** | Staff ou sorteio dispara eventos: greve de caminhoneiros, safra ruim, apagão, feirão | E3 |
| 15 | **Importação** | Carros importados dependem do "Dólar Capital" (índice que oscila devagar) | E4 |
| 16 | **Decisões do governo** | Subsídio, tabelamento temporário, isenção de imposto, multa por preço abusivo | E2 |

**Fórmula (resumo):** `preço = base × custo × procura × transporte × risco × época` + imposto,
sempre entre **piso e teto** do produto (ex.: 50%–200% da base), mudando no máximo **±10% por hora**.
Os números ficam num arquivo de configuração e na tabela `economy_products`; nada é decidido pelo cliente.

## 3. Quem manda em quê (cargos do governo — fictícios)

| Órgão | Cargos | Pode fazer (sempre dentro dos limites) |
|-------|--------|----------------------------------------|
| **Prefeitura da Capital** | Prefeito, Vice | Aprova o orçamento, sanciona/veta decisões, nomeia secretários |
| **Secretaria da Fazenda** | Secretário, Fiscais da Receita | Impostos: ICMS 0–25%, IR (faixas), IPVA/IPTU ±50% da tabela; fiscaliza empresas |
| **Banco Central da Capital** | Presidente, Diretores (Copom) | Selic da Capital 0,5–5% ao mês (reunião semanal, votação) |
| **Agência de Abastecimento** | Diretor, Analistas | Compra/solta estoque de emergência, subsídio de até 30% num produto por até 7 dias |
| **Procon Capital** | Fiscais | Multa preço abusivo de empresa de jogador (acima de 3× o preço âncora) |

Regras de segurança:
- **Toda decisão** vira um registro com quem decidiu, valor antigo/novo, motivo e data; aparece no log e no
  jornal da cidade. Vale só depois de **aviso público** (Fazenda e BC: 24 h; emergência: na hora, por até 72 h).
- **Limites duros** no servidor (tabela acima). Fora disso, nem o prefeito consegue.
- **O governo não imprime dinheiro.** Gasta só o que está no cofre (`GOV_TREASURY`). O cofre nunca fica
  negativo. Imposto entra no cofre; salário de servidor e subsídio saem dele.
- **Staff pode vetar** qualquer decisão (ex.: sabotagem) e congelar a economia em caso de bug/exploit.
- Cargos dados pela staff (cargo no Discord + grupo no jogo). Eleições ficam para a spec da Prefeitura.

## 4. Sistema de mercado do governo ("Capital Gov", no tablet/computador)

Só para quem tem cargo no governo. Telas:
1. **Painel** — inflação (dia/semana/mês), Selic, dinheiro em circulação por jogador, desemprego (quem está
   trabalhando × online), saldo do cofre, razão dreno/fonte, Gini. Verde/amarelo/vermelho contra as metas do 05-economia.
2. **Mercado** — cotação ao vivo de cada produto (preço, estoque, procura), gráfico de 24 h/7 dias, por bairro.
3. **Cesta Capital** — o "IPCA" da cidade: lanche, combustível, aluguel, reparo, carro popular usado.
4. **Orçamento** — receitas (cada imposto) e despesas (salários, subsídios, contratos), previsão da semana.
5. **Decisões** — propor mudança (imposto, juros, subsídio, tabelamento), simulação do efeito, assinatura dos
   responsáveis, contagem até entrar em vigor, histórico.
6. **Fiscalização** — alertas automáticos (empresa faturando 10× a média, PIX em cadeia, preço abusivo) para a
   Receita/Procon investigarem por RP. Nada é punido automaticamente.
7. **Contratos** — o governo contrata empresas de jogadores (ex.: limpeza, transporte) pagando do cofre.
8. **Relatórios** — boletim semanal automático publicado no jornal e no Discord (#economia).

O **povo** vê uma versão resumida no celular (app "Capital Hoje": preços da cesta, Selic, notícias da economia).

## 5. Etapas de entrega (uma de cada vez)

| Etapa | Entrega | Depende de |
|-------|---------|-----------|
| **E1 — Motor de preços** | Tabela de produtos com estoque/procura, preço dinâmico nas lojas NPC (comida, bebida, combustível, ferramentas), ICMS no preço, cofre do governo, índice de inflação, painel de leitura para staff | Lojas (Etapa 6 do plano) |
| **E2 — Governo** | Cargos, app Capital Gov (painel, mercado, decisões, orçamento), Selic com poupança e empréstimo, score de crédito, Procon | Celular/tablet (Etapa 3) |
| **E3 — Cidade viva** | Insumos e cadeia de produção ligada aos empregos, reabastecimento por caminhoneiro, salários por escassez, eventos, risco por bairro, Tabela Capital de usados | Empregos (Etapa 6) |
| **E4 — Extremos** | Dólar Capital e importados, bolsa de valores das empresas de jogador, leilões do governo | E1–E3 |

## 6. Dados (novas tabelas, rascunho)
- `economy_products` (id, nome, categoria, preço base, piso, teto, estoque alvo, estoque atual, procura/h, imposto)
- `economy_prices` (produto, bairro, preço, horário) — histórico para gráfico (guardar 30 dias)
- `economy_indicators` (data, inflação, selic, m2_por_jogador, gini, razão dreno/fonte)
- `gov_decisions` (id, órgão, tipo, alvo, valor antigo, valor novo, motivo, autor, aprovado por, vale a partir de, expira)
- `gov_roles` (personagem, órgão, cargo, nomeado por, desde)
- Conta do ledger `GOV_TREASURY` (real, não é MINT) e `SINK_TAX` já existente para o que for destruído.

## 7. Critérios de aceite (E1)
1. Comprar muito de um produto numa loja faz o preço subir aos poucos; parar de comprar faz voltar ao normal.
2. O preço nunca passa do teto nem do piso, nem muda mais de 10% numa hora.
3. O imposto da venda vai para o cofre do governo e aparece no extrato do cofre.
4. A staff vê inflação, cesta e cofre num painel; os números batem com o ledger.
5. Mandar preço pelo cliente não muda nada (o servidor calcula tudo).

## 8. Decisões do dono (2026-12-06)
1. Órgãos/cargos da §3 aprovados como estão.
2. Começar já, na ordem E1 → E2 → E3 → E4, criando junto o que faltar (lojas, cofre, etc.).
3. Limites da §3 mantidos.

## 9. E1 em detalhe (`spc_economy` + `spc_shops`)

### 9.1 Produtos (preço base sem imposto, em centavos no código)
| Item | Base | Categoria de imposto | Venda normal/h | Estoque alvo (cidade) | Reposição/h | Cesta |
|------|------|----------------------|----------------|-----------------------|-------------|-------|
| Água mineral `water` | R$ 8 | alimento | 40 | 400 | 60 | peso 2 |
| Refrigerante `soda` | R$ 12 | alimento | 30 | 300 | 45 | peso 1 |
| Café coado `coffee` | R$ 9 | alimento | 25 | 250 | 40 | peso 1 |
| Misto-quente `sandwich` | R$ 35 | alimento | 25 | 250 | 35 | peso 3 |
| Pastel de feira `pastel` | R$ 18 | alimento | 20 | 200 | 30 | peso 1 |
| Cerveja long neck `beer` | R$ 10 | bebida (25%) | 20 | 200 | 30 | — |
| Dose de cachaça `cachaca` | R$ 15 | bebida (25%) | 10 | 120 | 15 | — |
| Atadura `bandage` | R$ 25 | geral | 10 | 120 | 15 | — |
| Kit de primeiros socorros `medkit` | R$ 600 | geral | 3 | 40 | 5 | — |
| Kit de reparo `repairkit` | R$ 1.800 | geral | 3 | 40 | 4 | peso 1 |
| Galão de combustível `fuelcan` | R$ 450 | combustível | 4 | 50 | 6 | peso 2 |
| Celular `phone` | R$ 1.500 | eletrônico | 2 | 30 | 3 | — |
| Rádio `radio` | R$ 2.500 | eletrônico | 1 | 20 | 2 | — |

Piso 50% e teto 200% da base para todos (E1).

### 9.2 Preço
- `fator_estoque = 1 + 0,6 × (1 − estoque/alvo)`, limitado a 0,7–1,6 (sem estoque → +60%; sobrando → até −30%).
- `fator_procura = 1 + 0,25 × (vendas_última_hora/normal − 1)`, limitado a 0,85–1,4.
- `alvo = base × fator_estoque × fator_procura × fator_evento` (evento = 1 na E1), entre piso e teto.
- O preço anda em direção ao alvo no máximo **10% por hora** (proporcional ao tempo, calculado a cada minuto).
- **Preço final = preço + imposto da categoria**, arredondado para centavos.
- Estoque: cada compra tira do estoque da cidade; a reposição automática (fornecedor NPC) devolve devagar.
  Sem estoque, a loja avisa "em falta". Na E3 a reposição passa a depender de caminhoneiros.

### 9.3 Impostos (ICMS da Capital, configurável pela staff na E1 e pela Fazenda na E2)
alimento 7% · geral 18% · eletrônico 20% · combustível 25% (limites 0–25%). Guardados em `economy_settings`.

### 9.4 Pagamento (servidor)
- Cartão (débito na conta) ou dinheiro em espécie (item `money`, só reais inteiros: arredonda para cima).
- Uma transação do ledger: cliente → `SINK_SHOP` (valor sem imposto, `shop.purchase`) + cliente → conta do
  Governo `0001-000001` (imposto, `tax.icms`). Em espécie: o item sai antes, depois `CASH_VAULT` → mesmo destino;
  se o ledger falhar, as notas voltam. Item entregue depois do pagamento; se não couber, estorno completo.
- O servidor confere: loja existe, jogador a até 4 m do balcão, quantidade 1–20, estoque, limite de 1 compra/s.

### 9.5 Lojas (atendente NPC local + ox_target; menu ox_lib com preço, seta ▲▼ e estoque)
- **Conveniência 24 h** (10 unidades do mapa): água, refrigerante, café, misto, pastel, atadura, galão.
- **Ferramentas** (Senora): kit de reparo, galão, kit de primeiros socorros, atadura.
- **Eletrônicos** (Mirror Park): celular, rádio.
Coordenadas dos balcões em `spc_shops/shared/config.lua` (calibrar em jogo).
As lojas padrão do `ox_inventory` ficam **desligadas** (`game/overlays/ox_inventory/data/shops.lua` = `{}`): elas
cobravam o item `money` com preço fixo, fora do ledger. Toda venda da cidade passa por `spc_shops` → `spc_economy`.

### 9.6 Painel da staff (`/economia`, permissão `economy.read`)
Inflação 24 h, índice da Cesta Capital (base 100), cofre do governo, emissão × destruição nas últimas 24 h,
dinheiro em conta por personagem ativo (7 dias), impostos atuais e cotação de cada produto (preço, alvo, estoque).
`/imposto <categoria> <porcentagem>` (permissão `economy.manage`, owner/dev/head) muda o ICMS dentro de 0–25% e
registra em `economy_settings` e no log.

### 9.7 Dados (migração 0006)
`economy_products` (item, preço atual, estoque), `economy_settings` (chave/valor), `economy_sales` (cada venda),
`economy_prices` (foto por hora, 30 dias), `economy_indicators` (foto por hora).

### 9.8 Implementação (v1.1)
- `spc_economy`: `shared/config.lua` (produtos, ICMS, fatores), `shared/economy_core.lua` (lógica pura, testada em
  `tests/lua/test_economy.lua`), `server/main.lua` (relógio de 1 min, foto de hora em hora, venda, `/economia`,
  `/imposto`), `client/main.lua` (painel em menu ox_lib).
- Exports: `Quote(item)`, `GetQuotes(items)`, `Sell(src, shopId, item, qty, method)`, `GetTaxes()`.
- Categorias no código sem acento: `alimento`, `geral`, `eletronico`, `combustivel` (o `/imposto` aceita com acento).
- Em espécie, a sobra do arredondamento para reais inteiros entra na parte sem imposto (`SINK_SHOP`).
- O estoque é reservado antes do débito e devolvido se o pagamento ou a entrega falhar.
- Permissão nova `economy.manage` (head, dev, owner).
- 12 lojas: 10 conveniências 24 h, Ferramentas (Senora) e Eletrônicos (Mirror Park). Atendente só aparece com o
  jogador a até 60 m.
