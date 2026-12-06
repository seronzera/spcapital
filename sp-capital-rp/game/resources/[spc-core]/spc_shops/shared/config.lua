-- Lojas da cidade (E1). Preço, estoque e pagamento vêm do spc_economy.
-- Spec: docs/sp-capital-rp/specs/economia-inteligente.md §9.5
-- Coordenadas = posição do atendente (x, y, z do chão, h = para onde ele olha). Calibrar em jogo.
SPCShops = SPCShops or {}

SPCShops.Config = {
    MaxDistance = 4.0,   -- metros do atendente (conferido no servidor)

    Types = {
        convenience = {
            label = 'Conveniência 24 h', ped = 'mp_m_shopkeep_01', blip = { sprite = 52, colour = 2 },
            items = { 'water', 'soda', 'coffee', 'sandwich', 'pastel', 'beer', 'cachaca', 'bandage', 'fuelcan' },
        },
        tools = {
            label = 'Ferramentas', ped = 's_m_m_autoshop_02', blip = { sprite = 402, colour = 47 },
            items = { 'repairkit', 'fuelcan', 'medkit', 'bandage' },
        },
        electronics = {
            label = 'Eletrônicos', ped = 'a_m_y_business_02', blip = { sprite = 521, colour = 3 },
            items = { 'phone', 'radio' },
        },
    },

    Shops = {
        { id = 'conv_strawberry',  type = 'convenience', x = 24.47,    y = -1346.62, z = 29.50,  h = 271.66 },
        { id = 'conv_grove',       type = 'convenience', x = -47.02,   y = -1758.23, z = 29.42,  h = 45.05 },
        { id = 'conv_vinewood',    type = 'convenience', x = 372.66,   y = 326.98,   z = 103.57, h = 253.73 },
        { id = 'conv_tataviam',    type = 'convenience', x = 2556.66,  y = 380.84,   z = 108.62, h = 356.67 },
        { id = 'conv_chumash',     type = 'convenience', x = -3039.54, y = 584.38,   z = 7.91,   h = 17.27 },
        { id = 'conv_banham',      type = 'convenience', x = -3242.97, y = 1000.01,  z = 12.83,  h = 357.57 },
        { id = 'conv_harmony',     type = 'convenience', x = 549.13,   y = 2670.85,  z = 42.16,  h = 99.39 },
        { id = 'conv_sandy',       type = 'convenience', x = 1959.82,  y = 3740.48,  z = 32.34,  h = 301.57 },
        { id = 'conv_senora',      type = 'convenience', x = 2677.47,  y = 3279.76,  z = 55.24,  h = 335.08 },
        { id = 'conv_mountchiliad', type = 'convenience', x = 1728.07, y = 6416.63,  z = 35.04,  h = 247.62 },
        { id = 'tools_senora',     type = 'tools',       x = 2747.80,  y = 3472.90,  z = 55.67,  h = 245.0 },
        { id = 'elec_mirrorpark',  type = 'electronics', x = 1133.90,  y = -472.30,  z = 66.70,  h = 75.0 },
    },

    CooldownMs = 800,
}
