-- Regras puras do Projeto ET (testadas em tests/lua/test_zancudo.lua)
SPCZ = SPCZ or {}
local Z = {}

local function dist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0) - (b.z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
Z.distance = dist

function Z.near(pos, point, radius) return dist(pos, point) <= radius end

--- Alarme: pode tocar se passou o cooldown desde o último.
function Z.canAlarm(now, lastAlarmAt, cooldownMs)
    return lastAlarmAt == nil or now - lastAlarmAt >= cooldownMs
end

--- Fuga: acumula tempo longe da base. Retorna novo acumulado e se escapou.
function Z.escapeProgress(pos, base, cfg, heldMs, deltaMs)
    if dist(pos, base) > cfg.EscapeDistance then
        heldMs = heldMs + deltaMs
    else
        heldMs = 0
    end
    return heldMs, heldMs >= cfg.EscapeHoldMs
end

--- Perseguição terminou por tempo?
function Z.chaseExpired(startedAt, now, cfg) return now - startedAt >= cfg.MaxMs end

function Z.validCaptor(by) return by == 'alien' or by == 'army' end

--- Estado inicial do interrogatório.
function Z.startInterrogation(now, cfg, night)
    return { night = night or 1, endsAt = now + cfg.NightMinutes * 60000, status = 'active' }
end

--- Avança o interrogatório se a noite acabou. Retorna estado novo e o que aconteceu: nil | 'night' | 'died'.
function Z.advance(state, now, cfg)
    if state.status ~= 'active' or now < state.endsAt then return state, nil end
    if state.night >= cfg.Nights then
        return { night = state.night, endsAt = state.endsAt, status = 'died' }, 'died'
    end
    return { night = state.night + 1, endsAt = now + cfg.NightMinutes * 60000, status = 'active' }, 'night'
end

--- Sessão de tortura da noite (alterna entre as definidas).
function Z.sessionFor(night, sessions) return sessions[((night - 1) % #sessions) + 1] end

function Z.ransomCents(cfg) return cfg.RansomReais * 100 end

--- Dica mais alta liberada para a quantidade de pistas encontradas.
function Z.hintFor(count, hints)
    local best, bestAt = nil, -1
    for at, text in pairs(hints) do
        if count >= at and at > bestAt then best, bestAt = text, at end
    end
    return best
end

--- Uma nova dica foi liberada ao passar de `before` para `after` pistas?
function Z.newHint(before, after, hints)
    local a, b = Z.hintFor(before, hints), Z.hintFor(after, hints)
    if b and b ~= a then return b end
end

SPCZ.Core = Z
return Z
