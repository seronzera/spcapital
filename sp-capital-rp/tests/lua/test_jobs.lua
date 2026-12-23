-- Testes dos empregos (specs/empregos.md)
dofile('game/resources/[spc-life]/spc_jobs/shared/jobs_core.lua')
local J = SPCJobs

describe('spc_jobs', function()
    it('nível pelo XP, com teto 10', function()
        eq(J.level(0), 1); eq(J.level(199), 1); eq(J.level(200), 2); eq(J.level(1800), 10); eq(J.level(99999), 10)
    end)
    it('pagamento cresce 8% por nível e é inteiro', function()
        eq(J.pay('delivery', 0, 0), 35000)
        eq(J.pay('delivery', 1800, 0), 60200)       -- +72 %
        eq(J.pay('garbage', 200, 0), 32400)
        eq(math.type(J.pay('garbage', 333, 0)), 'integer')
        eq(J.pay('nada', 0, 0), 0)
    end)
    it('cansaço depois de 3 h e 5 h', function()
        eq(J.fatiguePct(2 * 3600), 0); eq(J.fatiguePct(3 * 3600), 20); eq(J.fatiguePct(6 * 3600), 40)
        eq(J.pay('delivery', 0, 4 * 3600), 28000)
    end)
    it('intervalo mínimo entre tarefas', function()
        truthy(J.gapOk('delivery', nil, 100)); truthy(not J.gapOk('delivery', 100, 120)); truthy(J.gapOk('delivery', 100, 140))
        truthy(not J.gapOk('xyz', nil, 1))
    end)
    it('próximo ponto nunca repete', function()
        for prev = 1, #J.POINTS do
            local i = J.nextPoint(prev, function() return prev end)
            truthy(i ~= prev and J.POINTS[i])
        end
    end)
    it('sessão zera após 30 min parado', function()
        eq(J.session(nil, nil, 1000), 1000)
        eq(J.session(500, 900, 1000), 500)
        eq(J.session(500, 900, 900 + 1801), 2701)
    end)
end)

describe('J.reason', function()
    it('o motivo de cada emprego passa na validação do ledger', function()
        for id in pairs(J.JOBS) do
            local ok, e = SPC.LedgerCore.validate({ legs = { { from = { system = 'MINT_SALARY' }, to = { id = 1 },
                amount = 100, reason = J.reason(id) } } }, SPC.Config.Ledger)
            eq(tostring(ok) .. ' ' .. tostring(e), 'true nil')
        end
    end)
end)
