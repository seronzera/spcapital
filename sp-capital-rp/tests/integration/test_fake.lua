-- Testes do próprio simulador (fivem_fake.lua): threads, relógio, exports por recurso, vector3, inventário.
local results = { passed = 0, failed = 0, failures = {} }
local function it(name, fn)
    local ok, err = pcall(fn)
    if ok then results.passed = results.passed + 1
    else results.failed = results.failed + 1; table.insert(results.failures, name .. ': ' .. tostring(err)) end
end
local function eq(a, b, msg) if a ~= b then error((msg or '') .. ' esperado ' .. tostring(b) .. ', obtido ' .. tostring(a), 2) end end

it('thread só roda no advance e Wait respeita o relógio', function()
    local log = {}
    CreateThread(function()
        log[#log + 1] = 'a'
        Wait(1000)
        log[#log + 1] = 'b'
        Wait(500)
        log[#log + 1] = 'c'
    end)
    eq(#log, 0, 'antes do advance')
    Fake.advance(0); eq(#log, 1)
    Fake.advance(999); eq(#log, 1)
    Fake.advance(1); eq(#log, 2)
    Fake.advance(10000); eq(#log, 3)
end)

it('duas threads intercalam pela ordem do relógio', function()
    local log = {}
    CreateThread(function() Wait(300); log[#log + 1] = 'x300' end)
    CreateThread(function() Wait(100); log[#log + 1] = 'y100'; Wait(400); log[#log + 1] = 'y500' end)
    Fake.advance(1000)
    eq(table.concat(log, ','), 'y100,x300,y500')
end)

it('await do banco dentro de thread funciona', function()
    local got
    CreateThread(function()
        Wait(10)
        got = SPC.DB.int(SPC.DB.scalar('SELECT 41 + 1'))
    end)
    Fake.advance(20)
    eq(got, 42)
end)

it('SetTimeout e os.time andam com o relógio', function()
    local t0 = os.time()
    local fired = false
    SetTimeout(5000, function() fired = true end)
    Fake.advance(4999); eq(fired, false)
    Fake.advance(1); eq(fired, true)
    eq(os.time() - t0 >= 4, true, 'os.time andou')
end)

it('erro em thread é registrado e não derruba o resto', function()
    local before = #Fake.threadErrors
    CreateThread(function() error('boom') end)
    Fake.advance(1)
    eq(#Fake.threadErrors, before + 1)
end)

it('exports por recurso e fallback', function()
    Fake.setExport('spc_police', 'Arrest', function(src, data) return src == 7 and data.articles[1] == 606 end)
    eq(exports.spc_police:Arrest(7, { articles = { 606 } }), true)
    eq(pcall(function() return exports.spc_nada:Coisa() end), false, 'export inexistente falha')
    eq(GetResourceState('spc_core'), 'started')
    eq(GetResourceState('spc_police'), 'missing')
end)

it('vector3: distância, operações e coordenadas', function()
    local a, b = vector3(0, 0, 0), vector3(3, 4, 0)
    eq(#(b - a), 5.0)
    eq((a + b).x, 3.0)
    eq((b * 2).y, 8.0)
    SetEntityCoords(900, 1.0, 2.0, 3.0)
    eq(#(GetEntityCoords(900) - vector3(1.0, 2.0, 3.0)), 0.0)
end)

it('AddItem falha só para o item marcado', function()
    Fake.failAdd = { ammo_plasma = true }
    eq(exports.ox_inventory:AddItem(901, 'ammo_plasma', 1), false)
    eq(exports.ox_inventory:AddItem(901, 'water', 1), true)
    Fake.failAdd = false
end)

return results
