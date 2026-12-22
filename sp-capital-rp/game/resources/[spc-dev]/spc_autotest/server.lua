-- Lê fila/pedido.json ({id, lado, codigo}), executa no servidor ou no cliente de teste e grava fila/resposta.json.
-- Spec: docs/sp-capital-rp/specs/teste-automatico.md
local RES = GetCurrentResourceName()
if GetConvar('spc_autotest', 'false') ~= 'true' then
    print('[spc_autotest] desligado (set spc_autotest true só no servidor de teste)')
    return
end

local last, pending = nil, {}

local function tester()
    for _, id in ipairs(GetPlayers()) do
        local ip = GetPlayerEndpoint(id) or ''
        if ip:match('^127%.0%.0%.1') or ip:match('^%[?::1') then return tonumber(id) end
    end
end

local function answer(id, ok, value)
    local good, text = pcall(json.encode, { id = id, ok = ok, valor = value })
    if not good then text = json.encode({ id = id, ok = ok, valor = tostring(value) }) end
    SaveResourceFile(RES, 'fila/resposta.json', text, -1)
end

local function run(id, code)
    local fn, err = load(code, '=roteiro', 't', setmetatable({ jogador = tester() }, { __index = _G }))
    if not fn then return answer(id, false, err) end
    CreateThread(function()
        local r = table.pack(xpcall(fn, debug.traceback))
        answer(id, r[1], r[2])
    end)
end

RegisterNetEvent('spc_autotest:resposta', function(id, ok, value)
    if source ~= pending[id] then return end
    pending[id] = nil
    answer(id, ok, value)
end)

CreateThread(function()
    local old = LoadResourceFile(RES, 'fila/pedido.json')
    last = old and old:match('"id":%s*"([^"]+)"')      -- pedido velho não roda de novo ao ligar
    while true do
        Wait(150)
        local raw = LoadResourceFile(RES, 'fila/pedido.json')
        local ok, req = pcall(json.decode, raw or 'null')
        if ok and type(req) == 'table' and req.id and req.id ~= last then
            last = req.id
            if req.lado == 'servidor' then run(req.id, req.codigo)
            else
                local src = tester()
                if not src then answer(req.id, false, 'sem_jogador')
                else
                    pending[req.id] = src
                    TriggerClientEvent('spc_autotest:pedido', src, req.id, req.codigo)
                end
            end
        end
    end
end)
print('[spc_autotest] LIGADO: servidor de teste')
