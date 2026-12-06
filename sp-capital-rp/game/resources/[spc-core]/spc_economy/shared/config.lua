-- Configuração da economia (E1). Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9
SPCEconomy = SPCEconomy or {}

SPCEconomy.Config = {
    -- Produtos: base = preço sem imposto (centavos); normal = vendas/h normais; target = estoque alvo da cidade;
    -- restock = reposição/h do fornecedor NPC; basket = peso na Cesta Capital (nil = fora da cesta)
    Products = {
        water     = { label = 'Água mineral',              base = 800,    category = 'alimento',    normal = 40, target = 400, restock = 60, basket = 2 },
        soda      = { label = 'Refrigerante',              base = 1200,   category = 'alimento',    normal = 30, target = 300, restock = 45, basket = 1 },
        coffee    = { label = 'Café coado',                base = 900,    category = 'alimento',    normal = 25, target = 250, restock = 40, basket = 1 },
        sandwich  = { label = 'Misto-quente',              base = 3500,   category = 'alimento',    normal = 25, target = 250, restock = 35, basket = 3 },
        pastel    = { label = 'Pastel de feira',           base = 1800,   category = 'alimento',    normal = 20, target = 200, restock = 30, basket = 1 },
        beer      = { label = 'Cerveja long neck',         base = 1000,   category = 'bebida',      normal = 20, target = 200, restock = 30 },
        cachaca   = { label = 'Dose de cachaça',           base = 1500,   category = 'bebida',      normal = 10, target = 120, restock = 15 },
        bandage   = { label = 'Atadura',                   base = 2500,   category = 'geral',       normal = 10, target = 120, restock = 15 },
        medkit    = { label = 'Kit de primeiros socorros', base = 60000,  category = 'geral',       normal = 3,  target = 40,  restock = 5 },
        repairkit = { label = 'Kit de reparo',             base = 180000, category = 'geral',       normal = 3,  target = 40,  restock = 4,  basket = 1 },
        fuelcan   = { label = 'Galão de combustível',      base = 45000,  category = 'combustivel', normal = 4,  target = 50,  restock = 6,  basket = 2 },
        phone     = { label = 'Celular',                   base = 150000, category = 'eletronico',  normal = 2,  target = 30,  restock = 3 },
        radio     = { label = 'Rádio',                     base = 250000, category = 'eletronico',  normal = 1,  target = 20,  restock = 2 },
    },

    -- ICMS da Capital (%), padrão e limites
    Taxes = { alimento = 7, geral = 18, eletronico = 20, combustivel = 25, bebida = 25 },
    TaxMin = 0, TaxMax = 25,
    CategoryLabels = { alimento = 'Alimentos', geral = 'Geral', eletronico = 'Eletrônicos', combustivel = 'Combustível', bebida = 'Bebida alcoólica' },

    -- Preço
    Floor = 0.5, Ceiling = 2.0,               -- piso/teto em relação à base
    StockWeight = 0.6, StockMin = 0.7, StockMax = 1.6,
    DemandWeight = 0.25, DemandMin = 0.85, DemandMax = 1.4,
    MaxMovePerHour = 0.10,                    -- o preço anda no máximo 10%/h em direção ao alvo

    -- Venda
    MaxQty = 20,
    SaleCooldownMs = 1000,

    -- Relógio
    TickSeconds = 60,
    SnapshotSeconds = 3600,
    PriceHistoryDays = 30,
    ActiveDays = 7,                           -- personagem "ativo" = entrou nos últimos 7 dias

    GovernmentAccount = '0001-000001',
    GovernmentFloor = 10000000, -- R$ 100.000: abaixo disso salário de servidor vira mint (05-economia.md §4)
}
