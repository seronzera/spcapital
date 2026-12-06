-- Configuração da locadora. Spec: docs/sp-capital-rp/specs/locadora.md
SPCRental = SPCRental or {}

SPCRental.Config = {
    -- Balcão na frente do desembarque do aeroporto (calibrar em jogo com /coords)
    Counter = { x = -1035.6, y = -2734.6, z = 20.17, h = 150.0 },
    ClerkModel = 'a_f_y_business_02',
    MaxDistance = 5.0,          -- metros do balcão para alugar/devolver
    CooldownMs = 1500,

    -- Vagas de retirada (a primeira livre é usada)
    Spots = {
        { x = -1027.6, y = -2729.2, z = 19.65, h = 240.0 },
        { x = -1031.2, y = -2723.4, z = 19.65, h = 240.0 },
        { x = -1024.0, y = -2735.0, z = 19.65, h = 240.0 },
        { x = -1020.4, y = -2740.8, z = 19.65, h = 240.0 },
    },
    SpotClearRadius = 3.0,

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
