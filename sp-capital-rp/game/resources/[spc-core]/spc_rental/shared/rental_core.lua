-- Regras puras da locadora (testadas em tests/lua/test_rental.lua). Valores em centavos.
SPCRental = SPCRental or {}
local R = {}

--- Preço total em centavos para o carro `carIdx` no pacote `pkgIdx`, ou nil, erro.
function R.price(cfg, carIdx, pkgIdx)
    if math.type(carIdx) ~= 'integer' or math.type(pkgIdx) ~= 'integer' then return nil, 'invalid_option' end
    local car, pkg = cfg.Cars[carIdx], cfg.Packages[pkgIdx]
    if not car or not pkg then return nil, 'invalid_option' end
    return car.perHour * pkg.hours * (100 - pkg.discount) // 100
end

--- Tabela completa de preços para a tela: prices[car][pkg]
function R.priceTable(cfg)
    local t = {}
    for c = 1, #cfg.Cars do
        t[c] = {}
        for p = 1, #cfg.Packages do t[c][p] = R.price(cfg, c, p) end
    end
    return t
end

--- Placa "LOC" + 5 dígitos. `rand(a, b)` injetável para teste.
function R.plate(rand)
    return ('LOC%05d'):format(rand(0, 99999))
end

local function dist2(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return dx * dx + dy * dy + dz * dz
end

function R.near(pos, point, maxDist) return dist2(pos, point) <= maxDist * maxDist end

--- Primeira vaga sem veículo num raio `clear`. `occupied` = lista de posições de veículos próximos.
function R.freeSpot(spots, occupied, clear)
    for i, s in ipairs(spots) do
        local free = true
        for _, v in ipairs(occupied) do
            if dist2(s, v) <= clear * clear then free = false; break end
        end
        if free then return s, i end
    end
end

--- O que fazer com um aluguel agora. `now`/`endsAt` em segundos; `warned` = { [min] = true }.
--- Retorna 'ok' | 'warn', minutos | 'collect' | 'wait'
function R.step(now, endsAt, occupied, warned, cfg)
    local left = endsAt - now
    if left > 0 then
        for _, m in ipairs(cfg.WarnAtMinutes) do
            if left <= m * 60 and not warned[m] then return 'warn', m end
        end
        return 'ok'
    end
    if not occupied then return 'collect' end
    if -left >= cfg.GraceMinutes * 60 then return 'collect' end
    return 'wait'
end

SPCRental.Core = R
return R
