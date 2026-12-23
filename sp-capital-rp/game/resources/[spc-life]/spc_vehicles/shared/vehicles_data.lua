-- Dados dos veículos (spec veiculos.md §6). Coordenadas das vagas: conferir no jogo (TESTE-LOCAL).
SPCVehicles = SPCVehicles or {}
local D = {}

-- Catálogo: modelos do próprio GTA com as marcas fictícias do jogo. price em centavos.
D.CATALOG = {
    { model = 'faggio', type = 'bike', label = 'Pegassi Faggio (scooter)', price = 600000, cat = 'Motos' },
    { model = 'sanchez', type = 'bike', label = 'Maibatsu Sanchez', price = 1800000, cat = 'Motos' },
    { model = 'bati', type = 'bike', label = 'Pegassi Bati 801', price = 6500000, cat = 'Motos' },
    { model = 'panto', label = 'Benefactor Panto', price = 2200000, cat = 'Compactos' },
    { model = 'issi2', label = 'Weeny Issi', price = 2500000, cat = 'Compactos' },
    { model = 'blista', label = 'Dinka Blista', price = 2800000, cat = 'Compactos' },
    { model = 'asea', label = 'Declasse Asea', price = 3200000, cat = 'Sedãs' },
    { model = 'primo', label = 'Albany Primo', price = 3500000, cat = 'Sedãs' },
    { model = 'premier', label = 'Declasse Premier', price = 3800000, cat = 'Sedãs' },
    { model = 'stanier', label = 'Vapid Stanier', price = 4200000, cat = 'Sedãs' },
    { model = 'washington', label = 'Albany Washington', price = 4800000, cat = 'Sedãs' },
    { model = 'sultan', label = 'Karin Sultan', price = 8500000, cat = 'Esportivos' },
    { model = 'buffalo', label = 'Bravado Buffalo', price = 12000000, cat = 'Esportivos' },
    { model = 'f620', label = 'Ocelot F620', price = 26000000, cat = 'Esportivos' },
    { model = 'comet2', label = 'Pfister Comet', price = 38000000, cat = 'Esportivos' },
    { model = 'bison', label = 'Bravado Bison (picape)', price = 9500000, cat = 'Utilitários' },
    { model = 'speedo', label = 'Vapid Speedo (van)', price = 11000000, cat = 'Utilitários' },
    { model = 'granger', label = 'Declasse Granger', price = 15000000, cat = 'SUVs' },
    { model = 'baller', label = 'Gallivanter Baller', price = 18000000, cat = 'SUVs' },
}

D.COLORS = {
    { id = 0, label = 'Preto' }, { id = 111, label = 'Branco' }, { id = 4, label = 'Prata' }, { id = 6, label = 'Cinza' },
    { id = 27, label = 'Vermelho' }, { id = 64, label = 'Azul' }, { id = 55, label = 'Verde' }, { id = 88, label = 'Amarelo' },
    { id = 38, label = 'Laranja' }, { id = 96, label = 'Marrom' },
}

D.DEALER = { name = 'Capital Motors', npc = { x = -56.0, y = -1096.6, z = 26.42, h = 30.0 } }
D.DEFAULT_GARAGE = 'praca'

D.GARAGES = {
    praca = { label = 'Garagem da Praça', point = { x = 215.9, y = -809.7, z = 30.73 },
        spots = { { x = 229.7, y = -800.1, z = 30.57, h = 157.8 }, { x = 233.2, y = -801.6, z = 30.52, h = 157.8 },
                  { x = 236.7, y = -803.0, z = 30.45, h = 157.8 }, { x = 226.2, y = -798.6, z = 30.62, h = 157.8 } } },
    -- fileira de cima do estacionamento da locadora (a de baixo é da locadora); vagas medidas por foto aérea em 23/12
    aeroporto = { label = 'Garagem do Aeroporto', point = { x = -977.2, y = -2688.9, z = 13.9, h = 150.0 },
        spots = { { x = -975.87, y = -2692.45, z = 13.6, h = 150.0 }, { x = -973.08, y = -2694.03, z = 13.6, h = 150.0 },
                  { x = -970.25, y = -2695.66, z = 13.6, h = 150.0 }, { x = -967.48, y = -2697.26, z = 13.6, h = 150.0 },
                  { x = -964.69, y = -2698.86, z = 13.6, h = 150.0 }, { x = -961.86, y = -2700.43, z = 13.6, h = 150.0 } } },
    sandy = { label = 'Garagem de Sandy Shores', point = { x = 1737.6, y = 3710.2, z = 34.14 },
        spots = { { x = 1725.4, y = 3713.9, z = 34.2, h = 20.0 }, { x = 1721.6, y = 3712.4, z = 34.2, h = 20.0 } } },
    paleto = { label = 'Garagem de Paleto Bay', point = { x = 107.3, y = 6611.6, z = 31.98 },
        spots = { { x = 125.1, y = 6610.5, z = 31.85, h = 225.0 }, { x = 128.6, y = 6606.9, z = 31.85, h = 225.0 } } },
}

D.IMPOUND = { label = 'Pátio do DETRAN', point = { x = 409.0, y = -1623.0, z = 29.29 }, fee = 50000,
    spots = { { x = 401.0, y = -1631.6, z = 29.29, h = 230.0 }, { x = 397.6, y = -1634.9, z = 29.29, h = 230.0 } } }

D.TAKE_FEE = 5000                 -- R$ 50 por retirada
D.FUEL_PRICE_PER_POINT = 325      -- R$ 6,50/L, tanque 50 L → 1 % = R$ 3,25
D.STATION_RADIUS, D.PUMP_VEHICLE_DIST = 35.0, 8.0
D.PUMP_MODELS = { 'prop_gas_pump_1a', 'prop_gas_pump_1b', 'prop_gas_pump_1c', 'prop_gas_pump_1d', 'prop_vintage_pump',
    'prop_gas_pump_old2', 'prop_gas_pump_old3' }
D.STATIONS = {
    { x = 49.4, y = 2778.8 }, { x = 263.9, y = 2606.5 }, { x = 1040.0, y = 2671.1 }, { x = 1207.3, y = 2660.2 },
    { x = 2539.7, y = 2594.2 }, { x = 2679.9, y = 3263.9 }, { x = 2005.1, y = 3773.9 }, { x = 1687.2, y = 4929.4 },
    { x = 1701.3, y = 6416.0 }, { x = 179.9, y = 6602.8 }, { x = -94.5, y = 6419.6 }, { x = -2555.0, y = 2334.4 },
    { x = -1800.4, y = 803.7 }, { x = -1437.6, y = -276.7 }, { x = -2096.2, y = -320.3 }, { x = -724.6, y = -935.2 },
    { x = -526.0, y = -1211.0 }, { x = -70.2, y = -1761.8 }, { x = 265.6, y = -1261.3 }, { x = 819.7, y = -1028.8 },
    { x = 1209.0, y = -1402.6 }, { x = 1181.4, y = -330.8 }, { x = 620.8, y = 269.1 }, { x = 2581.3, y = 362.0 },
    { x = 176.6, y = -1562.0 }, { x = -319.3, y = -1471.7 }, { x = 1784.3, y = 3330.6 },
}

-- multiplicador de consumo por classe do GTA (0 compacto … 22)
D.CLASS_FUEL = { [0] = 0.8, [1] = 1.0, [2] = 1.3, [3] = 1.0, [4] = 1.2, [5] = 1.3, [6] = 1.4, [7] = 1.6, [8] = 0.5,
    [9] = 1.2, [10] = 1.5, [11] = 1.3, [12] = 1.2, [13] = 0.0, [17] = 1.1, [18] = 1.3, [20] = 1.6 }

SPCVehicles.Data = D
