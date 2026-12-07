-- Recebe as fotos do passeio de câmera e grava em shots/<nome>.jpg.
-- Como pedir: comando /fotos_locadora [hora] [ponto] no jogo, ou um arquivo shots/pedido.txt com
-- "hora [ponto]" (o servidor confere a cada 2 s e usa o primeiro jogador conectado).
local RES = GetCurrentResourceName()
local ENABLED = GetConvar('spc_devcam', 'false') == 'true'
local active = {}   -- token → src

local B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local DEC = {}
for i = 1, #B64 do DEC[B64:byte(i)] = i - 1 end

local function b64decode(s)
    s = s:gsub('[^%w%+/=]', '')
    local out, n = {}, 0
    for i = 1, #s, 4 do
        local a, b, c, d = s:byte(i, i + 3)
        local A, B = DEC[a] or 0, DEC[b] or 0
        local C, D = c and DEC[c], d and DEC[d]
        local v = A * 262144 + B * 4096 + (C or 0) * 64 + (D or 0)
        n = n + 1; out[n] = string.char(v >> 16)
        if C then n = n + 1; out[n] = string.char((v >> 8) & 255) end
        if D then n = n + 1; out[n] = string.char(v & 255) end
    end
    return table.concat(out)
end

local function start(src, hour, only, mode)
    if not ENABLED then print('[spc_devcam] desligado (set spc_devcam true no server.cfg local)'); return end
    local token = ('%08x%08x'):format(math.random(0, 0x7fffffff), math.random(0, 0x7fffffff))
    active[token] = tonumber(src)
    print(('[spc_devcam] passeio de câmera com o jogador %s (hora %d%s)'):format(src, hour, only and (', ponto ' .. only) or ''))
    TriggerClientEvent('spc_devcam:start', src, token, hour, only, mode)
end

RegisterNetEvent('spc_devcam:save', function(token, name, img)
    local src = source
    if not ENABLED or active[token] ~= src then return end
    if type(name) ~= 'string' or not name:match('^[%w_]+$') or #name > 40 then return end
    if type(img) ~= 'string' or #img > 6000000 then return end
    local bin = b64decode(img)
    SaveResourceFile(RES, 'shots/' .. name .. '.jpg', bin, #bin)
end)

-- modo "janela": o cliente só avisa qual ponto está na tela; quem tira a foto é tools/devcam_janela.py (Windows)
RegisterNetEvent('spc_devcam:frame', function(token, name)
    local src = source
    if not ENABLED or active[token] ~= src then return end
    if type(name) ~= 'string' or not name:match('^[%w_]+$') then return end
    SaveResourceFile(RES, 'shots/agora.txt', name, -1)
end)

RegisterNetEvent('spc_devcam:diag', function(token, txt)
    local src = source
    if not ENABLED or active[token] ~= src or type(txt) ~= 'string' then return end
    local line = ('%s telas=%s'):format(txt:sub(1, 300), tostring(Player(src).state.spc_telas))
    SaveResourceFile(RES, 'shots/diag.txt', line, -1)
    print('[spc_devcam] diag: ' .. line)
end)

RegisterNetEvent('spc_devcam:done', function(token, n)
    local src = source
    if active[token] ~= src then return end
    active[token] = nil
    SaveResourceFile(RES, 'shots/agora.txt', 'fim', -1)
    SaveResourceFile(RES, 'shots/pronto.txt', ('%s fotos=%s'):format(os.date('%Y-%m-%d %H:%M:%S'), tostring(n)), -1)
    print(('[spc_devcam] pronto: %s fotos em shots/'):format(tostring(n)))
end)

RegisterCommand('fotos_locadora', function(src, args)
    if src == 0 then src = tonumber(GetPlayers()[1]) end
    if not src then print('[spc_devcam] ninguém conectado'); return end
    local mode = (args[3] == 'janela' or args[2] == 'janela') and 'janela' or nil
    local only = args[2] ~= 'janela' and args[2] or nil
    start(src, tonumber(args[1]) or 13, only, mode)
end, false)

CreateThread(function()
    while true do
        Wait(2000)
        if ENABLED then
            local req = LoadResourceFile(RES, 'shots/pedido.txt')
            if req and req:match('%S') then
                SaveResourceFile(RES, 'shots/pedido.txt', '', 0)
                local res = req:match('^%s*reiniciar%s+([%w_]+)')
                if res then                    -- recarrega só um recurso nosso, sem derrubar ninguém
                    if res:match('^spc_') and res ~= RES then
                        ExecuteCommand('restart ' .. res)
                        SaveResourceFile(RES, 'shots/pronto.txt', os.date('%Y-%m-%d %H:%M:%S') .. ' reiniciado ' .. res, -1)
                    end
                    goto skip
                end
                local first = GetPlayers()[1]
                if first then
                    local h, only, mode = nil, nil, nil
                    for w in req:gmatch('[%w_]+') do
                        if not h and w:match('^%d+$') then h = tonumber(w)
                        elseif w == 'janela' then mode = 'janela'
                        else only = w end
                    end
                    start(first, h or 13, only, mode)
                else
                    SaveResourceFile(RES, 'shots/agora.txt', 'fim', -1)
                    SaveResourceFile(RES, 'shots/pronto.txt', os.date('%Y-%m-%d %H:%M:%S') .. ' sem_jogador', -1)
                end
            end
            ::skip::
        end
    end
end)

-- /pos do cliente: grava no log do servidor para o Claude ler
RegisterNetEvent('spc_devcam:pos', function(s)
    if type(s) ~= 'string' or #s > 80 then return end
    print(('[pos] jogador %d: %s'):format(source, s))
end)
