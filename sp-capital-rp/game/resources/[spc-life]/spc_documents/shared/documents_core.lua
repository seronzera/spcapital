-- Lógica pura (testada em tests/lua/test_documents.lua)
SPCDocuments = {}
local D = SPCDocuments
D.SHOW_RANGE = 3.0
D.COOLDOWN_MS = 5000

function D.formatDate(iso)
    local y, m, d = tostring(iso or ''):match('^(%d%d%d%d)%-(%d%d)%-(%d%d)')
    if not y then return '—' end
    return ('%s/%s/%s'):format(d, m, y)
end

function D.genderLabel(g)
    g = tostring(g or ''):lower()
    if g == 'm' or g == 'male' or g == 'masculino' then return 'Masculino' end
    if g == 'f' or g == 'female' or g == 'feminino' then return 'Feminino' end
    return 'Não informado'
end

-- monta o RG a partir do snapshot do spc_core (CPF = ID da cidade, decisão do dono)
function D.buildId(snap)
    local c = snap and snap.character
    if not c then return nil end
    return {
        kind = 'rg',
        name = (c.firstName or '') .. ' ' .. (c.lastName or ''),
        birth = D.formatDate(c.birthdate),
        gender = D.genderLabel(c.gender),
        rg = c.rg or '—',
        cpf = tostring(snap.accountId or '—'),
        citizenid = c.citizenid,
    }
end

-- quem recebe: o próprio + quem estiver a ≤ SHOW_RANGE. players = { {id=, pos=vec} }, origem = pos do dono
function D.recipients(selfId, origin, players)
    local out = { selfId }
    for _, p in ipairs(players) do
        if p.id ~= selfId then
            local dx, dy, dz = p.pos.x - origin.x, p.pos.y - origin.y, p.pos.z - origin.z
            if math.sqrt(dx * dx + dy * dy + dz * dz) <= D.SHOW_RANGE then out[#out + 1] = p.id end
        end
    end
    return out
end
