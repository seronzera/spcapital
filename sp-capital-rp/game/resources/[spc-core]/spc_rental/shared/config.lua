-- Configuração da locadora. Spec: docs/sp-capital-rp/specs/locadora.md
SPCRental = SPCRental or {}

SPCRental.Config = {
    -- Balcão dentro do prédio da Locadora Capital (térreo), recurso spc_locadora.
    -- z = piso + 1,0 (o ped nasce em z - 1). Valores saem de SPCLocadora.toWorld(-2.7, -4.6, 1.2).
    Counter = { x = -1009.07, y = -2677.46, z = 13.98, h = 150.0 },
    ClerkModel = 'a_f_y_business_02',
    MaxDistance = 5.0,          -- metros do balcão para alugar/devolver
    CooldownMs = 1500,

    -- Vagas de retirada no estacionamento à direita do prédio (a primeira livre é usada)
    -- Centro de cada vaga pintada do estacionamento (lido das faixas do próprio mapa), carro de frente para a pista
    Spots = {
        { x = -986.17, y = -2708.22, z = 13.40, h = 338.4 },
        { x = -983.09, y = -2709.45, z = 13.40, h = 343.7 },
        { x = -980.00, y = -2710.30, z = 13.40, h = 349.5 },
        { x = -976.77, y = -2710.83, z = 13.40, h = 355.5 },
        { x = -973.40, y = -2711.11, z = 13.40, h = 2.7 },
        { x = -970.05, y = -2711.19, z = 13.40, h = 8.9 },
    },
    SpotClearRadius = 2.2,     -- vagas ficam a ~3,3 m uma da outra

    -- perHour em centavos; stats 0–100 só para a tela
    Cars = {
        { model = 'asea', tier = 'Econômico', name = 'Declasse Asea', perHour = 15000,
          stats = { speed = 35, accel = 30, brake = 35 }, blurb = 'Simples e barato. Chega lá… uma hora.' },
        { model = 'premier', tier = 'Conforto', name = 'Declasse Premier', perHour = 25000,
          stats = { speed = 55, accel = 52, brake = 55 }, blurb = 'Sedã honesto para rodar a cidade.' },
        { model = 'tailgater', tier = 'Executivo', name = 'Obey Tailgater', perHour = 40000,
          stats = { speed = 76, accel = 72, brake = 70 }, blurb = 'Firme, rápido e confortável.' },
    },
    Packages = {
        { hours = 1, discount = 0 },
        { hours = 2, discount = 10 },
        { hours = 4, discount = 20 },
    },

    WarnAtMinutes = { 10, 2 },
    GraceMinutes = 5,           -- depois do fim, tempo máximo com gente dentro antes de recolher
    TickMs = 15000,
}
