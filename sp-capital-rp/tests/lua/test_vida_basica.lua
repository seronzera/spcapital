-- Testes da Vida básica (specs/vida-basica.md)
dofile('game/resources/[spc-life]/spc_world/shared/world_core.lua')
dofile('game/resources/[spc-life]/spc_vehicles/shared/vehicles_core.lua')
dofile('game/resources/[spc-life]/spc_interact/shared/interact_core.lua')
dofile('game/resources/[spc-life]/spc_emotes/shared/emotes_data.lua')
dofile('game/resources/[spc-life]/spc_documents/shared/documents_core.lua')
local W, V, I, E, D = SPCWorld, SPCVehicles, SPCInteract, SPCEmotes, SPCDocuments

describe('spc_world', function()
    it('hora anda 1 min a cada 2 s e dá a volta no dia', function()
        local clock = { base = 23 * 60 + 59, at = 1000 }
        eq(W.minuteOfDay(clock, 1000), 1439)
        eq(W.minuteOfDay(clock, 1002), 0)
        eq(W.minuteOfDay(clock, 1000 + 2 * 61), 60)
    end)
    it('hora congelada não anda', function()
        eq(W.minuteOfDay({ base = 600, at = 0, frozen = true }, 99999), 600)
    end)
    it('relógio do cliente atrasado não volta a hora', function()
        eq(W.minuteOfDay({ base = 600, at = 1000 }, 900), 600)
    end)
    it('clima sorteado é sempre válido e respeita bloqueios', function()
        local seed = 7
        local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n + 1 end
        local cur = 'EXTRASUNNY'
        for _ = 1, 2000 do
            local nxt = W.nextWeather(cur, rnd)
            truthy(W.VALID[nxt], 'inválido ' .. tostring(nxt))
            truthy(not (W.BLOCKED[cur] and W.BLOCKED[cur][nxt]), cur .. ' -> ' .. nxt)
            cur = nxt
        end
    end)
    it('extremos do sorteio', function()
        truthy(W.VALID[W.nextWeather('CLOUDS', function() return 1 end)])
        truthy(W.VALID[W.nextWeather('CLOUDS', function(n) return n end)])
    end)
    it('parseTime', function()
        eq(W.parseTime('7', '30'), 450); eq(W.parseTime('0'), 0)
        eq(W.parseTime('24'), nil); eq(W.parseTime('5', '60'), nil); eq(W.parseTime('x'), nil); eq(W.parseTime('5.5'), nil)
    end)
end)

describe('spc_vehicles', function()
    it('acesso pelas chaves', function()
        truthy(V.hasAccess(nil, 'ABC'), 'carro sem dono = GTA')
        truthy(V.hasAccess({ ABC = true }, 'ABC'))
        truthy(not V.hasAccess({ ABC = true }, 'XYZ'))
        truthy(not V.hasAccess({ ABC = true }, nil))
        truthy(not V.hasAccess('lixo', 'ABC'))
    end)
    it('ejeção só sem cinto, rápido e com batida', function()
        truthy(V.shouldEject(25, 5, false))
        truthy(not V.shouldEject(25, 5, true), 'com cinto')
        truthy(not V.shouldEject(15, 0, false), 'devagar')
        truthy(not V.shouldEject(25, 20, false), 'freada normal')
    end)
    it('pisca liga, troca e desliga', function()
        eq(V.toggleIndicator(0, 1), 1); eq(V.toggleIndicator(1, 1), 0); eq(V.toggleIndicator(1, 2), 2); eq(V.toggleIndicator(3, 3), 0)
    end)
end)

describe('spc_interact', function()
    it('limpa texto do /me', function()
        eq(I.cleanText('  ~r~olá   mundo^1 <b> '), 'olá mundo b')
        eq(I.cleanText('   '), nil); eq(I.cleanText(nil), nil)
        eq(#I.cleanText(string.rep('a', 300)), I.ME_MAX)
    end)
end)

describe('spc_interact carregar', function()
    it('carregar: ocupado, caído/algemado sem pedir, resto pede', function()
        eq(I.carryCheck({}, { downed = true }), 'ok')
        eq(I.carryCheck({}, { handcuffed = true }), 'ok')
        eq(I.carryCheck({}, {}), 'ask')
        eq(select(2, I.carryCheck({ carrying = 3 }, {})), 'busy')
        eq(select(2, I.carryCheck({}, { carriedBy = 4 })), 'target_busy')
        eq(select(2, I.carryCheck({}, { escortedBy = 4 })), 'target_busy')
    end)
    it('sair do porta-malas', function()
        truthy(I.canLeaveTrunk({}, false))
        truthy(not I.canLeaveTrunk({ handcuffed = true }, false))
        truthy(not I.canLeaveTrunk({}, true))
    end)
end)

describe('spc_emotes', function()
    it('nomes únicos, minúsculos e categorias válidas', function()
        local seen, cats = {}, {}
        for _, c in ipairs(E.CATEGORIES) do cats[c] = true end
        for _, e in ipairs(E.LIST) do
            truthy(not seen[e.name], 'repetido: ' .. e.name); seen[e.name] = true
            truthy(e.name:match('^[a-z0-9]+$'), 'nome inválido: ' .. e.name)
            truthy(cats[e.cat], 'categoria: ' .. e.name)
            truthy(e.scenario or (e.dict and e.anim), 'sem animação: ' .. e.name)
            if e.prop then eq(#e.prop, 8, 'prop ' .. e.name) end
            truthy(e.name ~= 'c' and e.name ~= 'cancelar', 'nome reservado')
        end
        truthy(#E.LIST >= 60, 'pelo menos 60 emotes')
    end)
end)

describe('spc_documents', function()
    local snap = { accountId = 42, character = { firstName = 'Ana', lastName = 'Souza', birthdate = '1995-03-07', gender = 'f', rg = '12.345.678-9', citizenid = 'C1' } }
    it('RG usa o ID da cidade como CPF', function()
        local d = D.buildId(snap)
        eq(d.cpf, '42'); eq(d.name, 'Ana Souza'); eq(d.birth, '07/03/1995'); eq(d.gender, 'Feminino')
        eq(D.buildId({ accountId = 1 }), nil)
        eq(D.formatDate('lixo'), '—')
    end)
    it('só quem está perto recebe', function()
        local r = D.recipients(1, { x = 0, y = 0, z = 0 }, {
            { id = 1, pos = { x = 0, y = 0, z = 0 } }, { id = 2, pos = { x = 2, y = 2, z = 0 } }, { id = 3, pos = { x = 3, y = 0.5, z = 0 } },
        })
        eq(#r, 2); eq(r[1], 1); eq(r[2], 2)
    end)
end)

dofile('game/resources/[spc-life]/spc_appearance/shared/appearance_core.lua')
describe('spc_appearance', function()
    local A = SPCAppearance
    it('aceita aparência válida e recusa lixo', function()
        truthy(A.validate({ model = 'mp_f_freemode_01', components = {}, props = {} }, 500))
        eq(select(2, A.validate('x', 1)), 'not_table')
        eq(select(2, A.validate({ model = 'a_c_chimp' }, 10)), 'bad_model')
        eq(select(2, A.validate({ model = 'mp_m_freemode_01' }, 999999)), 'too_big')
        eq(select(2, A.validate({ model = 'mp_m_freemode_01', props = 'x' }, 10)), 'bad_props')
    end)
end)

dofile('game/resources/[spc-life]/spc_spawn/shared/spawn_core.lua')
describe('spc_spawn', function()
    local S = SPCSpawn
    it('valida a escolha de onde aparecer', function()
        local homes = { { id = 3, x = 1, y = 2, z = 3 } }
        eq(S.resolve('last', homes, {}, 100, 110), nil)
        eq(S.resolve('bus', homes, {}, 100, 110).x, S.POINTS.bus.x)
        eq(S.resolve('home:3', homes, {}, 100, 110).id, 3)
        eq(select(2, S.resolve('home:4', homes, {}, 100, 110)), 'not_yours')
        eq(select(2, S.resolve('bus', homes, { jailed = true }, 100, 110)), 'blocked')
        eq(select(2, S.resolve('bus', homes, {}, 100, 100 + S.WINDOW_S + 1)), 'late')
        eq(select(2, S.resolve('marte', homes, {}, 100, 110)), 'invalid')
    end)
end)
