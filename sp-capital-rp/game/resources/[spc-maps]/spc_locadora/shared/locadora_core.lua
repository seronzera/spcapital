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
    clerk = { 0.0, -4.6, L.FloorGround },              -- atendente atrás do balcão
    showroom = { 0.0, -16.5, L.FloorGround + 0.23 },   -- pódio do carro em exposição
    elevatorGround = { 0.0, 22.9, L.FloorGround },     -- na frente da porta do elevador
    elevatorUpper = { 0.0, 22.9, L.FloorUpper },
}

-- Modelo do jogo escondido (toldo que ficava no lugar do prédio)
L.Hide = {
    { model = 'ap1_03_towr69', x = -1004.41, y = -2674.80, z = 18.27, radius = 3.0 },
}

return L
