-- Mantém as partições mensais do ledger criadas com antecedência. Spec: specs/ledger.md §8
local M = SPC.Partitions

--- Devolve quantas criou (0 = nada a fazer) ou nil, erro. year/month só para testes.
function M.ensure(year, month)
    year, month = year or tonumber(os.date('!%Y')), month or tonumber(os.date('!%m'))
    local rows = MySQL.query.await([[SELECT PARTITION_NAME AS name FROM information_schema.PARTITIONS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'ledger_entries' AND PARTITION_NAME IS NOT NULL]]) or {}
    local existing = {}
    for _, r in ipairs(rows) do existing[r.name] = true end
    if not existing.pmax then return nil, 'no_pmax' end
    local list = M.missing(existing, year, month)
    if #list == 0 then return 0 end
    MySQL.query.await(M.sql(list))
    return #list
end

CreateThread(function()
    Wait(30000)
    while true do
        local ok, n, err = pcall(M.ensure)
        if not ok or not n then print(('[spc_core] ^1partições do ledger: %s^0'):format(tostring(ok and err or n)))
        elseif n > 0 then print(('[spc_core] ledger: %d partição(ões) mensal(is) criada(s)'):format(n)) end
        Wait(24 * 3600 * 1000)
    end
end)
