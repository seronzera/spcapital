# Spec: Economia inteligente e Governo econômico (`spc_economy`)

**Status:** RASCUNHO — aguardando aprovação do dono · **Versão:** 0.1 · **Fase:** F3 · **Prioridade:** P1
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

## 8. Decisões pendentes do dono
1. Aprovar a lista de órgãos/cargos da §3 (ou trocar nomes).
2. Ordem: seguir o plano (E1 junto com as lojas na Etapa 6) **ou** adiantar a E1 agora.
3. Os limites da §3 (ex.: ICMS até 25%, Selic até 5% ao mês) estão bons?
