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

---------------------------------------------------------------------------
-- v2: área restrita, visita, isenção, sobrevoo, invasão, prisão, NPCs, líderes, interrogatório
---------------------------------------------------------------------------

--- Ponto dentro do polígono (só X/Y). `poly` = lista de {x, y}.
function Z.inPolygon(pos, poly)
    local inside, j = false, #poly
    for i = 1, #poly do
        local a, b = poly[i], poly[j]
        if ((a.y > pos.y) ~= (b.y > pos.y)) and (pos.x < (b.x - a.x) * (pos.y - a.y) / (b.y - a.y) + a.x) then
            inside = not inside
        end
        j = i
    end
    return inside
end

--- Dentro da área restrita (polígono e abaixo do teto do espaço aéreo).
function Z.inRestricted(pos, area)
    return Z.inPolygon(pos, area.Polygon) and (pos.z or 0) <= area.Ceiling
end

--- Polícia, SAMU ou bombeiro em serviço?
function Z.isExempt(duty, exempt)
    if type(duty) ~= 'string' then return false end
    for _, g in ipairs(exempt) do if g == duty then return true end end
    return false
end

--- Visita vale? `visit` = { expiresAt (segundos), status }.
function Z.visitValid(visit, nowSec)
    return visit ~= nil and visit.status == 'active' and nowSec < visit.expiresAt
end

--- Máquina do aviso: `st` = nil | { since, stage }. Retorna novo estado e evento: nil | 'warn' | 'engage' | 'clear'.
--- Usada para o intruso na superfície (aviso → perseguição) e para o sobrevoo (aviso → caças).
function Z.warnStep(st, inside, nowMs, warnMs)
    if not inside then
        if st then return nil, 'clear' end
        return nil, nil
    end
    if not st then return { since = nowMs, stage = 'warned' }, 'warn' end
    if st.stage == 'warned' and nowMs - st.since >= warnMs then
        return { since = st.since, stage = 'engaged' }, 'engage'
    end
    return st, nil
end

--- Artigos e pena para quem foi levado pelo Exército.
--- kind = 'intrusion' (invasão) | 'assault' (visitante que agrediu soldado).
function Z.charges(kind, cfg)
    if kind == 'assault' then return { articles = cfg.AssaultArticles, reason = cfg.AssaultReason } end
    return { articles = cfg.IntrusionArticles, reason = cfg.IntrusionReason }
end

--- Pode capturar? Retorna nil se pode, ou o motivo do bloqueio.
--- st = { downed, handcuffed, jailed, carriedBy, inTrunk } (spc_core:GetState), bucket, joinedEvent.
function Z.captureBlocked(st, bucket, joinedEvent)
    st = st or {}
    if st.downed then return 'downed' end
    if st.handcuffed then return 'handcuffed' end
    if st.jailed then return 'jailed' end
    if st.carriedBy then return 'carried' end
    if st.inTrunk then return 'in_trunk' end
    if (bucket or 0) ~= 0 then return 'instance' end
    if joinedEvent then return 'event' end
    return nil
end

--- Resistência dos alienígenas: morre com N tiros na cabeça OU ~M no corpo (cada tiro na cabeça vale M/N do corpo).
--- Retorna o novo "dano" acumulado (em tiros de corpo) e se morreu.
function Z.alienHit(acc, isHead, kind, cfg, instantKill)
    local r = cfg[kind] -- { Head = 2, Body = 8 }
    if instantKill then return r.Body, true end
    local add = isHead and (r.Body / r.Head) or 1
    acc = (acc or 0) + add
    return acc, acc >= r.Body - 1e-9
end

--- Renascimento dos alienígenas comuns: só sem nenhuma perseguição ativa do subsolo.
function Z.canRespawnAliens(undergroundChases) return (undergroundChases or 0) == 0 end

--- Cerimônias depois de líderes mortos: funeral dos mortos e, em seguida, nomeação dos novos.
--- leaders = { [slot] = { status = 'alive'|'dead'|... } }. Retorna lista de slots mortos (ordenada).
function Z.deadLeaderSlots(leaders)
    local out = {}
    for slot, l in pairs(leaders) do if l.status == 'dead' then out[#out + 1] = slot end end
    table.sort(out)
    return out
end

--- Fase do interrogatório dentro da noite: 'scene' nos primeiros SceneMs, depois 'torture'.
function Z.nightPhase(nightStartedAt, now, cfg)
    if now - nightStartedAt < cfg.SceneMs then return 'scene' end
    return 'torture'
end

--- Interrogador: alienígena se o captor foi alienígena (ou nave), humano se foi o Exército.
function Z.interrogator(by) return by == 'army' and 'human' or 'alien' end

--- Perguntas da cena da noite (rodízio para não repetir a mesma ordem).
function Z.questionsFor(night, questions, perNight)
    local out, n = {}, #questions
    for k = 0, perNight - 1 do out[#out + 1] = questions[((night - 1) * perNight + k) % n + 1] end
    return out
end

SPCZ.Core = Z
return Z
