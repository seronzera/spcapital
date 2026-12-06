-- Painel da staff (/economia). Só mostra o que o servidor manda; nada é decidido aqui.
local function brl(c)
    c = math.tointeger(c) or 0
    local neg = c < 0
    c = math.abs(c)
    local reais = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')
    return ('%sR$ %s,%02d'):format(neg and '-' or '', reais, c % 100)
end

local ARROW = { [1] = '▲', [-1] = '▼', [0] = '•' }

RegisterNetEvent('spc_economy:client:openPanel', function()
    local d = lib.callback.await('spc_economy:panel', false)
    if not d or not d.ok then
        return lib.notify({ title = 'Economia', description = 'Painel indisponível.', type = 'error' })
    end
    local i = d.indicators
    local options = {
        { title = ('Cesta Capital: %.2f'):format(i.basketIndex), icon = 'basket-shopping',
            description = i.inflation24h and ('Inflação 24 h: %+.2f%%'):format(i.inflation24h) or 'Inflação 24 h: sem dado ainda' },
        { title = 'Cofre do governo: ' .. brl(i.treasury), icon = 'landmark' },
        { title = 'Emissão × destruição (24 h)', icon = 'scale-balanced',
            description = ('Criado %s · destruído %s · saldo %s'):format(brl(i.mint24h), brl(i.sink24h), brl(i.mint24h - i.sink24h)) },
        { title = ('Dinheiro em conta por jogador ativo: %s'):format(brl(i.m2PerPlayer)), icon = 'users',
            description = ('%d personagens ativos (7 dias)'):format(i.activePlayers) },
    }
    local taxLine = {}
    for _, t in ipairs(d.taxes) do taxLine[#taxLine + 1] = ('%s %d%%'):format(t.label, t.pct) end
    options[#options + 1] = { title = 'ICMS', icon = 'percent', description = table.concat(taxLine, ' · ') .. '  (mudar: /imposto)' }
    for _, p in ipairs(d.products) do
        options[#options + 1] = {
            title = ('%s %s  %s'):format(ARROW[p.trend] or '•', p.label, brl(p.final)),
            description = ('sem imposto %s (base %s, alvo %s) · estoque %d/%d · vendas 1 h: %d')
                :format(brl(p.net), brl(p.base), brl(p.target), p.stock, p.stockTarget, p.sales1h),
        }
    end
    lib.registerContext({ id = 'spc_economy_panel', title = 'Economia da Capital', options = options })
    lib.showContext('spc_economy_panel')
end)
