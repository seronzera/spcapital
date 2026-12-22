-- Partições mensais do ledger (lógica pura, testada em tests/lua/test_partitions.lua). Spec: specs/ledger.md §8
SPC = SPC or {}
SPC.Partitions = {}
local M = SPC.Partitions

M.AHEAD = 3   -- quantos meses à frente do atual precisam existir

local function add(y, m, n)
    local t = y * 12 + (m - 1) + n
    return t // 12, t % 12 + 1
end

--- Partições que faltam, em ordem. existing = { ['p2027_03'] = true, ... }
--- Só cria depois da última que existe: o MariaDB não aceita encaixar um mês no meio.
function M.missing(existing, year, month, ahead)
    local last
    for name in pairs(existing) do
        local y, m = tostring(name):match('^p(%d%d%d%d)_(%d%d)$')
        if y then last = math.max(last or 0, tonumber(y) * 12 + tonumber(m) - 1) end
    end
    local target = year * 12 + month - 1 + (ahead or M.AHEAD)
    local from = last and last + 1 or year * 12 + month - 1
    local out = {}
    for t = from, target do
        local y, m = t // 12, t % 12 + 1
        local ny, nm = add(y, m, 1)
        out[#out + 1] = { name = ('p%04d_%02d'):format(y, m), before = ('%04d-%02d-01'):format(ny, nm) }
    end
    return out
end

--- SQL que divide a pmax (os nomes e datas são gerados aqui, nunca vêm de fora)
function M.sql(list)
    local parts = {}
    for _, p in ipairs(list) do parts[#parts + 1] = ("PARTITION %s VALUES LESS THAN ('%s')"):format(p.name, p.before) end
    parts[#parts + 1] = 'PARTITION pmax VALUES LESS THAN (MAXVALUE)'
    return 'ALTER TABLE ledger_entries REORGANIZE PARTITION pmax INTO (' .. table.concat(parts, ', ') .. ')'
end
