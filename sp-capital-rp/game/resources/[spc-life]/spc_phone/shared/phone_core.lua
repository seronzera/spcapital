-- Lógica pura do celular (testada em tests/lua/test_phone.lua). Spec: specs/celular.md
SPCPhone = {}
local P = SPCPhone

P.RING_SECONDS = 30
P.MSG_MAX, P.EMERGENCY_MAX = 500, 200
P.CONTACTS_MAX, P.CONTACT_NAME_MAX = 200, 32
P.AD_FEE, P.AD_DAYS, P.AD_MAX = 5000, 3, 3        -- R$ 50, 3 dias, 3 por pessoa
P.AD_TITLE_MAX, P.AD_BODY_MAX = 48, 300
P.CHANNEL_MIN, P.CHANNEL_MAX = 100000, 2000000000
P.FUZZ_METERS = 40
P.EMERGENCY = {
    ['190'] = { groups = { pmc = true, pciv = true, prc = true }, label = 'Polícia (190)' },
    ['192'] = { groups = { ems = true }, label = 'SAMU (192)' },
    ['193'] = { groups = { fire = true }, label = 'Bombeiros (193)' },
}

-- (11) 9XXXX-XXXX a partir de qualquer texto com os dígitos
function P.normalize(s)
    if type(s) ~= 'string' then return nil end
    local d = s:gsub('%D', '')
    if #d == 9 and d:sub(1, 1) == '9' then d = '11' .. d end
    if #d == 11 and d:sub(1, 3) == '119' then
        return ('(%s) %s-%s'):format(d:sub(1, 2), d:sub(3, 7), d:sub(8, 11))
    end
end

-- texto limpo: sem caracteres de controle, sem espaços nas pontas, dentro do limite (em caracteres UTF-8)
function P.cleanText(s, max)
    if type(s) ~= 'string' then return nil end
    s = s:gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    if s == '' then return nil end
    local len = utf8.len(s)
    if not len or len > max then return nil end
    return s
end

function P.newChannel(rnd) return rnd(P.CHANNEL_MIN, P.CHANNEL_MAX) end

-- local aproximado para chamados de emergência
function P.fuzz(pos, rnd)
    local f = P.FUZZ_METERS
    return { x = pos.x + rnd(-f, f), y = pos.y + rnd(-f, f), z = pos.z }
end

-- agrupa mensagens (ordenadas da mais nova para a mais velha) em conversas por número
function P.conversations(msgs, me)
    local list, byNum = {}, {}
    for _, m in ipairs(msgs) do
        local other = m.sender == me and m.receiver or m.sender
        local c = byNum[other]
        if not c then
            c = { number = other, last = m.body, at = m.created_at, unread = 0 }
            byNum[other] = c
            list[#list + 1] = c
        end
        if m.receiver == me and m.sender ~= me and not m.read_at then c.unread = c.unread + 1 end
    end
    return list
end

function P.duration(sec)
    sec = math.max(0, math.floor(sec or 0))
    return ('%d:%02d'):format(sec // 60, sec % 60)
end

-- valor opcional do anúncio em reais (texto) → centavos ou nil; false se inválido
function P.adPrice(v)
    if v == nil or v == '' then return nil end
    local n = tonumber(v)
    if not n or n < 0 or n > 100000000 or n ~= math.floor(n) then return false end
    return math.floor(n) * 100
end

P.GPS = {
    { label = 'Hospital Central', x = 298.6, y = -584.5 },
    { label = 'Locadora Capital (aeroporto)', x = -1009.07, y = -2677.46 },
    { label = 'Delegacia Central', x = 441.0, y = -982.0 },
    { label = 'Praça Central', x = 195.0, y = -933.0 },
    { label = 'Concessionária', x = -56.0, y = -1097.0 },
    { label = 'Oficina mecânica', x = -337.0, y = -136.0 },
    { label = 'Aeroporto', x = -1037.0, y = -2737.0 },
    { label = 'Posto Sandy Shores (saúde)', x = 1839.4, y = 3672.9 },
    { label = 'Posto Paleto Bay (saúde)', x = -247.8, y = 6331.5 },
}
