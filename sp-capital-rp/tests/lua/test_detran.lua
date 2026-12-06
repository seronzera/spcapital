-- Testes do DETRAN (specs/detran-sistema.md §6)
dofile('game/resources/[spc-life]/spc_detran/shared/detran_core.lua')
dofile('game/resources/[spc-life]/spc_detran/server/questions.lua')
local D, Q = SPCDetran, SPCDetranQuestions

describe('spc_detran', function()
    it('banco com 60+ perguntas válidas e sem repetição', function()
        truthy(#Q >= 60, 'perguntas: ' .. #Q)
        local seen = {}
        for i, q in ipairs(Q) do
            truthy(type(q.q) == 'string' and #q.o == 4, 'pergunta ' .. i)
            truthy(q.a >= 1 and q.a <= #q.o, 'gabarito ' .. i)
            truthy(not seen[q.q], 'repetida ' .. i); seen[q.q] = true
        end
    end)
    it('sorteio sem repetir e permutação completa', function()
        local seed = 9
        local function rnd(a, b) seed = (seed * 1103515245 + 12345) % 2147483648; return a + seed % (b - a + 1) end
        local p = D.pick(20, #Q, rnd)
        eq(#p, 20)
        local s = {}; for _, i in ipairs(p) do truthy(not s[i]); s[i] = true end
        local perm = D.perm(4, rnd); local s2 = {}; for _, v in ipairs(perm) do s2[v] = true end
        truthy(s2[1] and s2[2] and s2[3] and s2[4])
    end)
    it('correção usa a ordem embaralhada', function()
        local bank = { { a = 2 }, { a = 1 } }
        local items = { { qi = 1, perm = { 3, 2, 1, 4 } }, { qi = 2, perm = { 4, 3, 2, 1 } } }
        eq(D.grade(bank, items, { 2, 4 }), 2)          -- mostrada 2 → original 2; mostrada 4 → original 1
        eq(D.grade(bank, items, { 1, 1 }), 0)
        eq(D.grade(bank, items, 'lixo'), 0)
    end)
    it('prática: até 3 leves e nenhuma grave', function()
        truthy(D.practicalPassed({}))
        truthy(D.practicalPassed({ {}, {}, {} }))
        truthy(not D.practicalPassed({ {}, {}, {}, {} }))
        truthy(not D.practicalPassed({ { grave = true } }))
    end)
    it('velocidade, taxas e categoria', function()
        eq(D.speedFault(70), nil); eq(D.speedFault(90).grave, false); eq(D.speedFault(130).grave, true)
        eq(D.retryFee('B'), 105000); eq(math.type(D.CATEGORIES.A.fee), 'integer')
        eq(D.categoryFor('bike'), 'A'); eq(D.categoryFor('automobile'), 'B')
        eq(#D.licenseNumber(function(a, b) return b end), 11)
    end)
end)
