-- Lógica pura (testada em tests/lua/test_interact.lua)
SPCInteract = {}
local I = SPCInteract
I.ME_RANGE = 15.0
I.ME_MAX = 120
I.ME_COOLDOWN_MS = 2000

-- limpa o texto: tira cores/tags do GTA (~r~, ^1), HTML e espaços extras; nil se vazio
function I.cleanText(s)
    if type(s) ~= 'string' then return nil end
    s = s:gsub('~.-~', ''):gsub('%^%d', ''):gsub('[<>]', ''):gsub('%s+', ' ')
    s = s:match('^%s*(.-)%s*$')
    if s == '' then return nil end
    if #s > I.ME_MAX then s = s:sub(1, I.ME_MAX) end
    return s
end

-- Carregar no ombro / porta-malas (specs/vida-basica.md §3b)
I.CARRY_DIST, I.TRUNK_DIST = 2.5, 4.0

--- pode carregar? me/them = statebags { carrying, carriedBy, handcuffed, downed, inTrunk }
--- devolve 'ok' (sem pedir), 'ask' (precisa aceitar) ou nil, motivo
function I.carryCheck(me, them)
    me, them = me or {}, them or {}
    if me.carrying or me.carriedBy or me.handcuffed or me.downed or me.inTrunk then return nil, 'busy' end
    if them.carriedBy or them.carrying or them.inTrunk or them.escortedBy then return nil, 'target_busy' end
    if them.downed or them.handcuffed then return 'ok' end
    return 'ask'
end

--- pode sair sozinho do porta-malas? (algemado não sai; trancado não sai)
function I.canLeaveTrunk(st, locked)
    st = st or {}
    return not st.handcuffed and not st.downed and not locked
end

