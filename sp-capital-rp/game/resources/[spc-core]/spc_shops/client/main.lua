-- Lojas: atendente local + ox_target + menu ox_lib. Nenhuma regra aqui: preço e pagamento no servidor.
local Cfg = SPCShops.Config
local peds = {}

local ERRORS = {
    too_far = 'Chegue mais perto do balcão.', rate_limited = 'Aguarde um instante.', invalid_item = 'Produto inválido.',
    invalid_qty = 'Quantidade inválida (1 a 20).', out_of_stock = 'Produto em falta na cidade. Volte mais tarde.',
    inventory_full = 'Não cabe na sua mochila.', not_enough_cash = 'Dinheiro em espécie insuficiente.',
    insufficient_funds = 'Saldo insuficiente na conta.', account_frozen = 'Sua conta está bloqueada.',
    not_loaded = 'Personagem ainda carregando.', unavailable = 'Loja fechada no momento.',
}

local function brl(c)
    c = math.tointeger(c) or 0
    local reais = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')
    return ('R$ %s,%02d'):format(reais, c % 100)
end

local function notify(text, kind)
    lib.notify({ title = 'Loja', description = text, type = kind or 'inform' })
end

local ARROW = { [1] = '▲ subindo', [-1] = '▼ caindo', [0] = 'estável' }

local openShop

local function buy(shopId, q, data)
    local input = lib.inputDialog(q.label, {
        { type = 'number', label = 'Quantidade', default = 1, min = 1, max = 20, required = true },
        { type = 'select', label = 'Pagamento', required = true, default = 'card', options = {
            { value = 'card', label = ('Cartão (saldo %s)'):format(brl(data.balance)) },
            { value = 'cash', label = ('Dinheiro (você tem R$ %d)'):format(data.cash) },
        } },
    })
    if not input then return openShop(shopId) end
    local r = lib.callback.await('spc_shops:buy', false, shopId, q.item, math.tointeger(input[1]) or 0, input[2])
    if r and r.ok then
        notify(('Você comprou %dx %s por %s (ICMS %s).'):format(r.qty, q.label, brl(r.total), brl(r.tax)), 'success')
    else
        notify(ERRORS[r and r.error] or 'Não foi possível comprar.', 'error')
    end
end

openShop = function(shopId)
    local d = lib.callback.await('spc_shops:open', false, shopId)
    if not d or not d.ok then return notify(ERRORS[d and d.error] or 'Loja indisponível.', 'error') end
    local options = {}
    for _, q in ipairs(d.items) do
        local out = q.stock <= 0
        options[#options + 1] = {
            title = ('%s — %s'):format(q.label, brl(q.final)),
            description = out and 'EM FALTA' or ('Preço %s · estoque da cidade: %d · inclui ICMS %d%%'):format(ARROW[q.trend] or '', q.stock, q.pct),
            icon = q.trend == 1 and 'arrow-trend-up' or q.trend == -1 and 'arrow-trend-down' or 'tag',
            disabled = out,
            onSelect = function() buy(shopId, q, d) end,
        }
    end
    lib.registerContext({ id = 'spc_shop_menu', title = d.label, options = options })
    lib.showContext('spc_shop_menu')
end

local function spawnClerk(shop, t)
    local model = joaat(t.ped)
    RequestModel(model)
    local timeout = GetGameTimer() + 10000
    while not HasModelLoaded(model) and GetGameTimer() < timeout do Wait(50) end
    if not HasModelLoaded(model) then return end
    local ped = CreatePed(4, model, shop.x, shop.y, shop.z - 1.0, shop.h, false, true)
    SetModelAsNoLongerNeeded(model)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    exports.ox_target:addLocalEntity(ped, {
        { name = 'spc_shop_' .. shop.id, icon = 'fa-solid fa-basket-shopping', label = 'Comprar', distance = 2.5,
            onSelect = function() openShop(shop.id) end },
    })
    peds[shop.id] = ped
end

CreateThread(function()
    for _, shop in ipairs(Cfg.Shops) do
        local t = Cfg.Types[shop.type]
        local blip = AddBlipForCoord(shop.x, shop.y, shop.z)
        SetBlipSprite(blip, t.blip.sprite); SetBlipColour(blip, t.blip.colour); SetBlipScale(blip, 0.7); SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING'); AddTextComponentString(t.label); EndTextCommandSetBlipName(blip)
    end
    -- atendentes só quando o jogador está perto (economiza entidades)
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for _, shop in ipairs(Cfg.Shops) do
            local near = #(pos - vector3(shop.x, shop.y, shop.z)) < 60.0
            local ped = peds[shop.id]
            if near and not (ped and DoesEntityExist(ped)) then
                spawnClerk(shop, Cfg.Types[shop.type])
            elseif not near and ped then
                if DoesEntityExist(ped) then DeleteEntity(ped) end
                peds[shop.id] = nil
            end
        end
        Wait(1500)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, ped in pairs(peds) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
end)
