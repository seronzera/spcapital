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
