-- Regras puras da Pistola Xeno (testadas em tests/lua/test_xeno.lua)
SPCX = SPCX or {}
local X = {}

X.Weapon = 'WEAPON_XENOPISTOL'
X.Label = 'Pistola Xeno'
X.Config = {
    Color = { r = 60, g = 170, b = 255 }, -- raio e aura azuis
    BeamMs = 350,
    Range = 80.0,
    LevitateMs = 2500,   -- tempo flutuando por acerto (acertos seguidos renovam)
    LiftHeight = 2.6,    -- altura máxima da levitação (m)
    LiftSpeed = 2.4,     -- velocidade de subida (m/s)
    HoverSpeed = 0.15,   -- leve oscilação no topo
    TickDamage = 3,      -- dano extra por pulso enquanto levita
    TickMs = 500,
    RelayRadius = 200.0, -- quem está a essa distância vê o raio de outro jogador/NPC
    ShooterRadius = 150.0,
    MaxShotsPerSecond = 3,
}

local function dist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
X.distance = dist

local function isVec(v) return type(v) == 'table' or type(v) == 'vector3' or (type(v) == 'userdata') end

--- Valida um raio relatado pelo cliente: origem perto de quem enviou e alcance da arma.
function X.validBeam(senderPos, from, to, cfg)
    if not isVec(from) or not isVec(to) then return false end
    if type(from.x) ~= 'number' or type(to.x) ~= 'number' then return false end
    if dist(senderPos, from) > cfg.ShooterRadius then return false end
    return dist(from, to) <= cfg.Range + 5.0
end

--- Velocidade vertical da levitação: sobe até a altura máxima e depois flutua.
function X.liftVelocity(z, startZ, elapsedMs, cfg)
    if z < startZ + cfg.LiftHeight - 0.2 then return cfg.LiftSpeed end
    return cfg.HoverSpeed * math.sin(elapsedMs / 180)
end

--- Pulsos de dano já devidos desde o início da levitação.
function X.ticksDue(elapsedMs, done, cfg)
    return math.max(0, math.floor(elapsedMs / cfg.TickMs) - done)
end

--- Limite de disparos por segundo (janela deslizante simples).
function X.allowShot(history, now, cfg)
    local recent = {}
    for _, t in ipairs(history) do if now - t < 1000 then recent[#recent + 1] = t end end
    if #recent >= cfg.MaxShotsPerSecond then return false, recent end
    recent[#recent + 1] = now
    return true, recent
end

SPCX.Core = X
return X
