-- Geometria do prédio da Locadora Capital: converte coordenadas locais do projeto para o mundo.
-- Local: X = largura (+X lado do estacionamento), Y = comprimento (-Y fachada para o terminal), Z = altura.
-- Precisa bater com tools/mapgen/locadora.py (ORIGIN e YAW).
SPCLocadora = SPCLocadora or {}
local L = SPCLocadora

L.Origin = { x = -1004.43, y = -2674.83, z = 12.78 }
L.Yaw = -30.0          -- graus; local +Y aponta para heading 330
L.FloorGround = 0.20   -- piso do térreo (local)
L.FloorUpper = 6.55    -- piso do 1º andar (local)

local rad = math.rad(L.Yaw)
local c, s = math.cos(rad), math.sin(rad)

--- Local → mundo. Devolve x, y, z.
function L.toWorld(lx, ly, lz)
    local o = L.Origin
    return o.x + lx * c - ly * s, o.y + lx * s + ly * c, o.z + (lz or 0.0)
end

--- Heading do GTA para quem olha na direção local (dx, dy).
function L.heading(dx, dy)
    local wx, wy = dx * c - dy * s, dx * s + dy * c
    local h = math.deg(math.atan(-wx, wy))
    return (h % 360.0 + 360.0) % 360.0
end

-- Pontos de uso (locais)
L.Points = {
    clerk = { -2.7, -4.6, L.FloorGround },             -- atendente atrás da metade oeste do balcão
    showroom = { 0.0, -16.5, L.FloorGround + 0.23 },   -- pódio do carro em exposição
    elevatorGround = { 0.0, 22.9, L.FloorGround },     -- na frente da porta do elevador
    elevatorUpper = { 0.0, 22.9, L.FloorUpper },
}

-- Objetos do jogo escondidos (posições lidas dos ymaps do aeroporto)
L.Hide = {
    { model = 'ap1_03_towr69', x = -1004.41, y = -2674.80, z = 18.27, radius = 3.0 },          -- toldo no lugar do prédio
    { model = 'prop_streetlight_03', x = -1020.95, y = -2703.59, z = 12.72, radius = 2.0 },    -- poste embaixo da passarela
    { model = 'prop_sign_road_05a', x = -1024.63, y = -2701.80, z = 12.75, radius = 2.0 },     -- placa ao lado da escada
    { model = 'ap1_01_b_ivy03', x = -1051.53, y = -2698.08, z = 18.27, radius = 2.0 },         -- hera atravessando a passarela
    { model = 'ap1_01_b_ivy08_noshadb', x = -1040.97, y = -2712.06, z = 17.80, radius = 2.0 }, -- hera atravessando a passarela
    { model = 'ap1_03_hedge_cut_02', x = -977.22, y = -2634.09, z = 13.89, radius = 2.0 },     -- cerca-viva colada nas portas laterais
    { model = 'ap1_03_nuhedges08', x = -977.22, y = -2634.09, z = 13.57, radius = 2.0 },       -- (sem colisão no jogo; só visual)
}

return L
