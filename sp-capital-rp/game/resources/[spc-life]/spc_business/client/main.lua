-- Cliente das empresas v1: ponto no mapa, painel, cobrança e pedido de pagamento. Spec: specs/empresas.md
local B = SPCBusiness
local function notify(msg, kind) lib.notify({ title = 'Empresa', description = msg, type = kind or 'inform' }) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end
local function res(r, okMsg)
    if r and r.ok then if okMsg then notify(okMsg, 'success') end else notify(r and r.error or 'Não foi possível.', 'error') end
end
local pts, blips = {}, {}

local function nearbyPlayers(radius)
    local out = {}
    local me = GetEntityCoords(cache.ped)
    for _, pid in ipairs(GetActivePlayers()) do
        if pid ~= PlayerId() and #(GetEntityCoords(GetPlayerPed(pid)) - me) <= radius then
            out[#out + 1] = { value = GetPlayerServerId(pid), label = ('Pessoa à sua frente (ID %d)'):format(GetPlayerServerId(pid)) }
        end
    end
    return out
end

local function chargeDialog()
    local list = nearbyPlayers(B.CHARGE_RADIUS)
    if #list == 0 then return notify('Nenhum cliente perto de você.', 'error') end
    local r = lib.inputDialog('Cobrar cliente', {
        { type = 'select', label = 'Cliente', options = list, required = true },
        { type = 'number', label = 'Valor (R$)', min = 1, max = 50000, required = true },
        { type = 'input', label = 'Descrição', placeholder = 'Ex.: 2 pastéis e um caldo', max = 60 },
    })
    if not r then return end
    notify('Aguardando o cliente aceitar...')
    local x = lib.callback.await('spc_business:charge', false, r[1], math.floor(r[2] * 100), r[3])
    if x and x.ok then notify(('Recebido! %s para a empresa (imposto %s).'):format(brl(x.net), brl(x.tax)), 'success') else res(x) end
end
RegisterCommand('cobrar', function()
    if not LocalPlayer.state.bizDuty then return notify('Bata o ponto na sua empresa para cobrar.', 'error') end
    chargeDialog()
end, false)

local function membersMenu(info)
    local opts = {}
    for _, p in ipairs(info.near or {}) do
        opts[#opts + 1] = { title = 'Contratar ' .. p.name, icon = 'user-plus', onSelect = function()
            local grades = {}
            for g = 0, math.min(info.grade - 1, 2) do grades[#grades + 1] = { value = g, label = B.GRADES[g] } end
            local r = lib.inputDialog('Contratar ' .. p.name, { { type = 'select', label = 'Cargo', options = grades, required = true } })
            if r then res(lib.callback.await('spc_business:hire', false, info.id, p.src, r[1]), 'Contratado.') end
        end }
    end
    for _, m in ipairs(info.members or {}) do
        opts[#opts + 1] = { title = m.name, description = B.GRADES[m.grade], icon = 'user', onSelect = function()
            local choices = { { value = 'fire', label = 'Demitir' } }
            if info.grade >= B.OWNER then
                for g = 0, 2 do choices[#choices + 1] = { value = tostring(g), label = 'Mudar para ' .. B.GRADES[g] } end
            end
            local r = lib.inputDialog(m.name, { { type = 'select', label = 'Ação', options = choices, required = true } })
            if r then
                res(lib.callback.await('spc_business:setGrade', false, info.id, m.citizenid, r[1] == 'fire' and 'fire' or tonumber(r[1])), 'Feito.')
            end
        end }
    end
    if #opts == 0 then opts[1] = { title = 'Ninguém na equipe nem por perto', description = 'Para contratar, a pessoa fica a até 5 m de você.', disabled = true } end
    lib.registerContext({ id = 'spc_business_members', title = 'Equipe', menu = 'spc_business_panel', options = opts })
    lib.showContext('spc_business_members')
end

local function moneyOptions(opts, info, id)
    opts[#opts + 1] = { title = ('Saldo da empresa: %s'):format(brl(info.balance)), icon = 'building-columns', disabled = true }
    opts[#opts + 1] = { title = 'Depositar na empresa', icon = 'arrow-down', onSelect = function()
        local r = lib.inputDialog('Depositar', { { type = 'number', label = 'Valor (R$)', min = 1, required = true } })
        if r then res(lib.callback.await('spc_business:move', false, id, 'deposit', r[1]), 'Depositado.') end
    end }
    if B.can(info.grade, 'withdraw') then
        opts[#opts + 1] = { title = 'Sacar para minha conta', icon = 'arrow-up', onSelect = function()
            local r = lib.inputDialog('Sacar', { { type = 'number', label = 'Valor (R$)', min = 1, required = true } })
            if r then res(lib.callback.await('spc_business:move', false, id, 'withdraw', r[1]), 'Sacado.') end
        end }
        opts[#opts + 1] = { title = 'Salários por hora', icon = 'money-check',
            description = ('Estagiário %s · Funcionário %s · Gerente %s'):format(brl(info.wages[0]), brl(info.wages[1]), brl(info.wages[2])),
            onSelect = function()
                local grades = {}
                for g = 0, 3 do grades[#grades + 1] = { value = g, label = B.GRADES[g] } end
                local r = lib.inputDialog('Salário por hora', { { type = 'select', label = 'Cargo', options = grades, required = true },
                    { type = 'number', label = 'R$ por hora (3.000 a 20.000, ou 0)', min = 0, max = 20000, required = true } })
                if r then res(lib.callback.await('spc_business:setWage', false, id, r[1], r[2]), 'Salário salvo.') end
            end }
    end
    opts[#opts + 1] = { title = 'Equipe', icon = 'users', arrow = true, onSelect = function() membersMenu(info) end }
end

local function panel(id)
    local info = lib.callback.await('spc_business:info', false, id)
    if not info then return end
    local opts = {}
    if info.status == 'pending' then
        if info.license then
            opts[#opts + 1] = { title = ('Pagar licença — %s'):format(brl(info.license)), icon = 'file-signature', onSelect = function()
                local ok = lib.alertDialog({ header = info.name, content = ('Pagar a licença de %s do banco e abrir a empresa?'):format(brl(info.license)), centered = true, cancel = true })
                if ok == 'confirm' then res(lib.callback.await('spc_business:activate', false, id), 'Empresa aberta! Ela tem conta própria agora.') end
            end }
        else
            opts[#opts + 1] = { title = 'Empresa ainda não aberta', disabled = true }
        end
    elseif info.grade == nil then
        opts[#opts + 1] = { title = info.typeLabel, description = 'Você não trabalha aqui.', disabled = true }
    else
        opts[#opts + 1] = { title = info.onDuty and 'Sair do ponto' or 'Bater ponto', icon = 'clock', description = 'Cargo: ' .. B.GRADES[info.grade], onSelect = function()
            local r = lib.callback.await('spc_business:duty', false, id)
            if r and r.ok then notify(r.on and ('Em serviço. Salário: %s/h, pago a cada 30 min.'):format(brl(r.wage)) or 'Fora de serviço.', 'success') end
        end }
        if info.onDuty then opts[#opts + 1] = { title = 'Cobrar cliente', description = 'Também por /cobrar', icon = 'cash-register', onSelect = chargeDialog } end
        if B.can(info.grade, 'stash') then
            opts[#opts + 1] = { title = 'Estoque', icon = 'boxes-stacked', onSelect = function() lib.callback.await('spc_business:stash', false, id) end }
        end
        if info.balance then moneyOptions(opts, info, id) end
    end
    lib.registerContext({ id = 'spc_business_panel', title = info.name, options = opts })
    lib.showContext('spc_business_panel')
end

local function build(list)
    for _, p in pairs(pts) do p:remove() end
    for _, b in pairs(blips) do RemoveBlip(b) end
    pts, blips = {}, {}
    for _, b in ipairs(list or {}) do
        local pt = lib.points.new({ coords = vector3(b.x, b.y, b.z), distance = 2.0 })
        function pt:onEnter() lib.showTextUI('[E] ' .. b.name) end
        function pt:onExit() lib.hideTextUI() end
        function pt:nearby() if IsControlJustReleased(0, 38) then panel(b.id) end end
        pts[#pts + 1] = pt
        local bl = AddBlipForCoord(b.x, b.y, b.z)
        SetBlipSprite(bl, 475); SetBlipColour(bl, 2); SetBlipScale(bl, 0.7); SetBlipAsShortRange(bl, true)
        BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(b.name); EndTextCommandSetBlipName(bl)
        blips[#blips + 1] = bl
    end
end
RegisterNetEvent('spc_business:points', build)
CreateThread(function() build(lib.callback.await('spc_business:points', false)) end)

-- cliente: pedido de pagamento (o servidor espera a resposta; fecha sozinho em 20 s)
lib.callback.register('spc_business:askPay', function(name, cents, desc)
    local answer = nil
    SetTimeout(20000, function() if answer == nil then lib.closeAlertDialog() end end)
    answer = lib.alertDialog({ header = name, content = ('Pagar **%s** pelo banco?  \n%s'):format(brl(cents), desc or ''),
        centered = true, cancel = true, labels = { confirm = 'Pagar', cancel = 'Recusar' } }) == 'confirm'
    return answer
end)
