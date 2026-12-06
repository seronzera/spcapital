-- Cliente dos imóveis v1: portas no mapa, menu da porta, menu de dentro (/casa) e campainha.
-- O servidor confere chave, dinheiro, instância e baú. Spec: specs/imoveis.md
local H = SPCHousing
local function notify(msg, kind) lib.notify({ title = 'Imóvel', description = msg, type = kind or 'inform' }) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end
local current = nil      -- { id, label, tier, owner } quando dentro
local points = {}

-- ===== porta =====
local STATUS = { free = 'Livre', taken = 'Ocupado', mine = 'Seu', mine_expired = 'Seu — aluguel vencido' }

local function unitMenu(u)
    local opts = {}
    if u.canEnter then opts[#opts + 1] = { title = 'Entrar', icon = 'door-open', onSelect = function()
        local r = lib.callback.await('spc_housing:enter', false, u.id)
        if not r or not r.ok then notify(r and r.error or 'Não foi possível.', 'error') end
    end } end
    if u.status == 'free' then
        opts[#opts + 1] = { title = ('Comprar — %s'):format(brl(u.price)), icon = 'house', onSelect = function()
            if lib.alertDialog({ header = u.label, content = ('Comprar por %s (débito no banco)?'):format(brl(u.price)), centered = true, cancel = true }) ~= 'confirm' then return end
            local r = lib.callback.await('spc_housing:buy', false, u.id, 'owned')
            if r and r.ok then notify('Imóvel comprado! A chave é sua.', 'success') else notify(r and r.error or 'Não foi possível.', 'error') end
        end }
        opts[#opts + 1] = { title = ('Alugar 7 dias — %s'):format(brl(u.rent)), icon = 'key', onSelect = function()
            local r = lib.callback.await('spc_housing:buy', false, u.id, 'rented')
            if r and r.ok then notify('Imóvel alugado por 7 dias.', 'success') else notify(r and r.error or 'Não foi possível.', 'error') end
        end }
    elseif u.status == 'mine' or u.status == 'mine_expired' then
        if u.mode == 'rented' then
            opts[#opts + 1] = { title = ('Renovar aluguel +7 dias — %s'):format(brl(u.rent)), icon = 'rotate',
                description = u.rentedUntil and ('Pago até %s'):format(os.date('%d/%m %H:%M', u.rentedUntil)) or nil,
                onSelect = function()
                    local r = lib.callback.await('spc_housing:renew', false, u.id)
                    if r and r.ok then notify('Aluguel renovado.', 'success') else notify(r and r.error or 'Não foi possível.', 'error') end
                end }
        else
            opts[#opts + 1] = { title = ('Vender ao governo — %s'):format(brl(u.sellBack)), icon = 'hand-holding-dollar', onSelect = function()
                if lib.alertDialog({ header = 'Vender ' .. u.label, content = ('Você recebe %s e perde o imóvel. O baú precisa estar vazio.'):format(brl(u.sellBack)), centered = true, cancel = true }) ~= 'confirm' then return end
                local r = lib.callback.await('spc_housing:sell', false, u.id)
                if r and r.ok then notify('Imóvel vendido.', 'success') else notify(r and r.error or 'Não foi possível.', 'error') end
            end }
        end
    end
    if u.status == 'taken' or (u.status ~= 'free' and not u.canEnter) then
        opts[#opts + 1] = { title = 'Tocar a campainha', icon = 'bell', onSelect = function()
            notify('Tocando...')
            local r = lib.callback.await('spc_housing:ring', false, u.id)
            if not r or not r.ok then notify(r and r.error or 'Ninguém atendeu.', 'error') end
        end }
        local duty = LocalPlayer.state.duty
        if duty == 'pmc' or duty == 'pciv' then
            opts[#opts + 1] = { title = 'Arrombar (polícia)', icon = 'hammer', onSelect = function()
                if lib.alertDialog({ header = 'Arrombar', content = 'Fica registrado com o seu nome. Tem mandado?', centered = true, cancel = true }) ~= 'confirm' then return end
                local r = lib.callback.await('spc_housing:breach', false, u.id)
                if not r or not r.ok then notify(r and r.error or 'Não foi possível.', 'error') end
            end }
        end
    end
    lib.registerContext({ id = 'spc_housing_unit', title = u.label, menu = 'spc_housing_door', options = opts })
    lib.showContext('spc_housing_unit')
end

local function doorMenu()
    local list = lib.callback.await('spc_housing:list', false)
    if not list or #list == 0 then return end
    local opts = {}
    for _, u in ipairs(list) do
        opts[#opts + 1] = { title = u.label, description = ('%s · %s'):format(u.tierLabel, STATUS[u.status] or u.status),
            icon = u.status == 'free' and 'house-circle-check' or 'house-lock', arrow = true, onSelect = function() unitMenu(u) end }
    end
    lib.registerContext({ id = 'spc_housing_door', title = 'Imóveis', options = opts })
    lib.showContext('spc_housing_door')
end

local function buildDoors(list)
    for _, pt in pairs(points) do pt:remove() end
    points = {}
    local seen = {}
    for _, d in ipairs(list or {}) do
        local k = ('%d:%d:%d'):format(math.floor(d.x), math.floor(d.y), math.floor(d.z))
        if not seen[k] then
            seen[k] = true
            local pt = lib.points.new({ coords = vector3(d.x, d.y, d.z), distance = H.DOOR_RADIUS })
            function pt:onEnter() if not current then lib.showTextUI('[E] Imóveis') end end
            function pt:onExit() lib.hideTextUI() end
            function pt:nearby() if not current and IsControlJustReleased(0, 38) then doorMenu() end end
            points[#points + 1] = pt
        end
    end
end
RegisterNetEvent('spc_housing:doors', buildDoors)
CreateThread(function() buildDoors(lib.callback.await('spc_housing:doors', false)) end)

-- ===== dentro =====
local exitPoint = nil
local function keysMenu()
    local k = lib.callback.await('spc_housing:keys', false)
    if not k then return notify('Só o dono mexe nas chaves.', 'error') end
    local opts = {}
    for _, p in ipairs(k.near) do
        opts[#opts + 1] = { title = 'Dar chave para ' .. p.name, icon = 'key', onSelect = function()
            local r = lib.callback.await('spc_housing:giveKey', false, p.src)
            if r and r.ok then notify('Chave entregue.', 'success') else notify(r and r.error or 'Não foi possível.', 'error') end
        end }
    end
    for _, p in ipairs(k.keys) do
        opts[#opts + 1] = { title = 'Tirar a chave de ' .. p.name, icon = 'user-minus', onSelect = function()
            local r = lib.callback.await('spc_housing:takeKey', false, p.citizenid)
            if r and r.ok then notify('Chave retirada.', 'success') end
        end }
    end
    if #opts == 0 then opts[1] = { title = 'Ninguém por perto e nenhuma chave dada', description = ('Máximo %d chaves. A pessoa precisa estar aqui dentro, perto de você.'):format(k.max), disabled = true } end
    lib.registerContext({ id = 'spc_housing_keys', title = 'Chaves', menu = 'spc_housing_inside', options = opts })
    lib.showContext('spc_housing_keys')
end

local function insideMenu()
    if not current then return notify('Você não está em um imóvel.', 'error') end
    lib.registerContext({ id = 'spc_housing_inside', title = current.label, options = {
        { title = 'Baú', icon = 'box-open', onSelect = function() lib.callback.await('spc_housing:stash', false) end },
        { title = 'Chaves', icon = 'key', onSelect = keysMenu },
        { title = 'Sair (vá até a porta)', icon = 'door-open', onSelect = function()
            if not lib.callback.await('spc_housing:exit', false) then notify('Vá até a porta para sair.', 'error') end
        end },
    } })
    lib.showContext('spc_housing_inside')
end
RegisterCommand('casa', insideMenu, false)
exports('OpenMenu', insideMenu)

RegisterNetEvent('spc_housing:entered', function(info)
    current = info
    lib.hideTextUI()
    local e = H.TIERS[info.tier].entry
    if exitPoint then exitPoint:remove() end
    exitPoint = lib.points.new({ coords = vector3(e.x, e.y, e.z), distance = 1.8 })
    function exitPoint:onEnter() lib.showTextUI('[E] Sair · /casa: baú e chaves') end
    function exitPoint:onExit() lib.hideTextUI() end
    function exitPoint:nearby() if IsControlJustReleased(0, 38) then lib.callback.await('spc_housing:exit', false) end end
    notify(('Você entrou em %s. /casa abre o baú e as chaves.'):format(info.label), 'success')
end)

RegisterNetEvent('spc_housing:left', function()
    current = nil
    if exitPoint then exitPoint:remove(); exitPoint = nil end
    lib.hideTextUI()
end)

-- campainha: alguém pede para entrar (o servidor espera até 15 s)
lib.callback.register('spc_housing:askEntry', function(name)
    local answer = nil
    SetTimeout(15000, function() if answer == nil then lib.closeAlertDialog() end end)
    answer = lib.alertDialog({ header = 'Campainha', content = ('Deixar %s entrar?'):format(name), centered = true, cancel = true,
        labels = { confirm = 'Abrir', cancel = 'Não' } }) == 'confirm'
    return answer
end)
