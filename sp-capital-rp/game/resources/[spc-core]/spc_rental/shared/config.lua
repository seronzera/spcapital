-- Configuração da locadora. Spec: docs/sp-capital-rp/specs/locadora.md
SPCRental = SPCRental or {}

SPCRental.Config = {
    -- Balcão dentro do prédio da Locadora Capital (térreo), recurso spc_locadora.
    -- z = piso + 1,0 (o ped nasce em z - 1). Valores saem de SPCLocadora.toWorld(0, -4.6, 1.2).
    Counter = { x = -1006.73, y = -2678.81, z = 13.98, h = 150.0 },
    ClerkModel = 'a_f_y_business_02',
    MaxDistance = 5.0,          -- metros do balcão para alugar/devolver
    CooldownMs = 1500,

    -- Vagas de retirada no estacionamento à direita do prédio (a primeira livre é usada)
    Spots = {
        { x = -987.72, y = -2709.88, z = 13.40, h = 60.0 },
        { x = -986.12, y = -2707.11, z = 13.40, h = 60.0 },
        { x = -984.52, y = -2704.34, z = 13.40, h = 60.0 },
        { x = -982.92, y = -2701.57, z = 13.40, h = 60.0 },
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
