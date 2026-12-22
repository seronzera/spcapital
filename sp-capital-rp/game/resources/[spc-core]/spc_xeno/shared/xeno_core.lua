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
    MaxShotsPerSecond = 8,  -- por cliente; inclui os NPCs que ele controla (o raio é só visual)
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

---------------------------------------------------------------------------
-- v2: duas armas (comum e do Líder), cada uma em versão de jogador e de NPC
---------------------------------------------------------------------------
X.Weapons = {
    WEAPON_XENOPISTOL          = { kind = 'common', holder = 'player', label = 'Pistola Xeno' },
    WEAPON_XENOPISTOL_LEADER   = { kind = 'leader', holder = 'player', label = 'Pistola Xeno do Líder' },
    WEAPON_XENOPISTOL_ALIEN    = { kind = 'common', holder = 'npc',    label = 'Pistola Xeno' },
    WEAPON_XENOPISTOL_THRONE   = { kind = 'leader', holder = 'npc',    label = 'Pistola Xeno do Líder' },
}
X.Item = { common = 'WEAPON_XENOPISTOL', leader = 'WEAPON_XENOPISTOL_LEADER' }   -- o que cai no chão
X.NpcWeapon = { common = 'WEAPON_XENOPISTOL_ALIEN', leader = 'WEAPON_XENOPISTOL_THRONE' }
X.Rules = {
    MaxCommon = 10,          -- Pistolas Xeno comuns em circulação na cidade (C5)
    LeaderCount = 3,         -- Xeno do Líder: só 3 por season, sem reposição (D2)
    CommonAmmo = 30,         -- células que vêm na arma quando ela cai (C6)
    UsableHp = 100,          -- vida útil do jogador no GTA (200 → 100 = caído)
    CommonDamage = 20,       -- 1/5 da vida: 5 tiros derrubam (mão de alienígena ou de jogador)
    LeaderNpcDamage = 40,    -- na mão do líder alienígena: 2,5 tiros (o 3º derruba)
    GroundMaxSec = 30 * 60,  -- arma largada no chão sem dono por 30 min vai para o cofre (E1)
    KnockbackSpeed = 14.0,   -- "joga longe": velocidade horizontal aplicada no alvo (m/s)
    KnockbackLift = 5.0,
}

--- Perfil da arma pelo nome (ou nil se não é Xeno).
function X.profile(weaponName) return X.Weapons[weaponName] end

--- Dano em jogador, calculado no servidor. hp = vida útil (0–100), armor = colete (0–100).
--- Retorna nova vida, novo colete e se derrubou.
function X.playerDamage(p, hp, armor, rules)
    rules = rules or X.Rules
    if p.kind == 'leader' and p.holder == 'player' then return 0, armor, true end -- 1 tiro, ignora colete
    local dmg = p.kind == 'leader' and rules.LeaderNpcDamage or rules.CommonDamage
    local absorbed = math.min(armor, dmg)
    armor, hp = armor - absorbed, hp - (dmg - absorbed)
    if hp <= 0 then return 0, armor, true end
    return hp, armor, false
end

--- Joga o alvo para longe (só a comum): velocidade a partir da direção do tiro.
function X.knockback(p, from, target, rules)
    rules = rules or X.Rules
    if p.kind ~= 'common' then return nil end
    local dx, dy = target.x - from.x, target.y - from.y
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.01 then dx, dy, len = 1.0, 0.0, 1.0 end
    return { x = dx / len * rules.KnockbackSpeed, y = dy / len * rules.KnockbackSpeed, z = rules.KnockbackLift }
end

--- Pode surgir mais uma arma deste tipo? counts = { common = n em circulação (inclui apreendidas), leaderFree = n }.
function X.canDrop(kind, counts, rules)
    rules = rules or X.Rules
    if kind == 'common' then return (counts.common or 0) < rules.MaxCommon end
    return true -- a do líder já existe (é uma das 3); cair não cria arma nova
end

function X.serial(kind, n) return (kind == 'leader' and 'XL-' or 'XC-') .. ('%05d'):format(n) end

--- Arma que saiu do controle: o que fazer (E1).
--- row = { kind, state, stateSinceSec }, ctx = { exists = bool|nil, vehicleState = string|nil, banned = bool }.
--- Retorna nil (nada) | 'return_leader' | 'destroyed' | 'seized'.
function X.lostOutcome(row, nowSec, ctx, rules)
    rules = rules or X.Rules
    ctx = ctx or {}
    local ceased
    if row.state == 'on_ground' then
        if ctx.exists == false then ceased = true
        elseif nowSec - row.stateSinceSec >= rules.GroundMaxSec then return 'seized' end
    elseif row.state == 'in_vehicle' then
        if ctx.exists == false then ceased = true
        elseif ctx.vehicleState == 'impound' or ctx.vehicleState == 'seized' or ctx.vehicleState == 'destroyed' then return 'seized' end
    elseif row.state == 'in_stash' or row.state == 'with_player' then
        if ctx.exists == false then ceased = true
        elseif ctx.banned then return 'seized' end
    end
    if not ceased then return nil end
    return row.kind == 'leader' and 'return_leader' or 'destroyed'
end

SPCX.Core = X
return X
