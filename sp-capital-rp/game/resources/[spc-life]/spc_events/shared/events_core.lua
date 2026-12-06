-- Lógica pura dos eventos da staff v1 (sem natives). Spec: docs/sp-capital-rp/specs/eventos.md
SPCEvents = {}
local E = SPCEvents

E.PRIZE_PER_PLAYER = 1000000   -- centavos (R$ 10.000)
E.PRIZE_TOTAL = 5000000        -- centavos (R$ 50.000)

--- confere um prêmio. ev = { paid = { [cid] = centavos }, total = centavos }
function E.canPrize(ev, cid, cents)
    if math.type(cents) ~= 'integer' or cents <= 0 then return false, 'Valor inválido.' end
    local mine = ev.paid[cid] or 0
    if mine + cents > E.PRIZE_PER_PLAYER then
        return false, ('Limite por jogador: falta R$ %d.'):format((E.PRIZE_PER_PLAYER - mine) // 100)
    end
    if ev.total + cents > E.PRIZE_TOTAL then
        return false, ('Limite do evento: falta R$ %d.'):format((E.PRIZE_TOTAL - ev.total) // 100)
    end
    return true
end

function E.addPrize(ev, cid, cents)
    ev.paid[cid] = (ev.paid[cid] or 0) + cents
    ev.total = ev.total + cents
end

--- reais digitados → centavos (aceita "1500", "1.500", "1500,50")
function E.parseReais(s)
    s = tostring(s or ''):gsub('%s', '')
    if s:find(',') then s = s:gsub('%.', ''):gsub(',', '.') else s = s:gsub('%.(%d%d%d)', '%1') end
    local n = tonumber(s)
    if not n or n <= 0 then return nil end
    return math.floor(n * 100 + 0.5)
end

--- pode participar / ser trazido? st = { jailed, cuffed, downed }
function E.canJoin(st)
    if st.jailed then return false, 'Você está preso.' end
    if st.cuffed then return false, 'Você está algemado.' end
    if st.downed then return false, 'Você está caído.' end
    return true
end

--- posição em círculo ao redor do ponto, para não empilhar gente
function E.spread(center, i)
    local ring = (i - 1) // 8
    local a = ((i - 1) % 8) * (math.pi / 4) + ring * 0.4
    local r = 3.0 + ring * 2.5
    return { x = center.x + math.cos(a) * r, y = center.y + math.sin(a) * r, z = center.z }
end
