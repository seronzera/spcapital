-- Cliente do cassino v1: caixa e crupiê com menus. Resultado vem do servidor. Spec: specs/cassino.md
local C = SPCCasino
local function notify(msg, kind) lib.notify({ title = 'Cassino Capital', description = msg, type = kind or 'inform' }) end
local SYM = { cherry = '🍒', lemon = '🍋', bell = '🔔', star = '⭐', seven = '7️⃣' }
local CARD = { 'A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K' }
local function cards(h) local t = {} for i, v in ipairs(h) do t[i] = CARD[v] end return table.concat(t, ' ') end

local function askBet(title)
    local r = lib.inputDialog(title, { { type = 'number', label = ('Fichas (%d a %d)'):format(C.BET_MIN, C.BET_MAX), min = C.BET_MIN, max = C.BET_MAX, required = true } })
    return r and r[1]
end

local function cashier()
    local info = lib.callback.await('spc_casino:info', false)
    if not info then return end
    lib.registerContext({ id = 'spc_casino_cashier', title = 'Caixa — você tem ' .. info.chips .. ' fichas', options = {
        { title = 'Comprar fichas', description = ('1 ficha = R$ 1 · hoje ainda pode comprar %d'):format(info.left), icon = 'coins', onSelect = function()
            local r = lib.inputDialog('Comprar fichas', { { type = 'number', label = 'Quantas fichas', min = C.BET_MIN, max = math.max(C.BET_MIN, info.left), required = true } })
            if not r then return end
            local x = lib.callback.await('spc_casino:buy', false, r[1])
            if x and x.ok then notify('Fichas compradas.', 'success') else notify(x and x.error or 'Não deu.', 'error') end
        end },
        { title = 'Trocar fichas por dinheiro', description = 'Cai no banco', icon = 'money-bill', onSelect = function()
            local r = lib.inputDialog('Trocar fichas', { { type = 'number', label = 'Quantas fichas', min = 1, max = math.max(1, info.chips), default = info.chips, required = true } })
            if not r then return end
            local x = lib.callback.await('spc_casino:sell', false, r[1])
            if x and x.ok then notify('Trocado. O dinheiro está no banco.', 'success') else notify(x and x.error or 'Não deu.', 'error') end
        end },
    } })
    lib.showContext('spc_casino_cashier')
end

local function roulette()
    local kinds = {
        { value = 'red', label = 'Vermelho (1:1)' }, { value = 'black', label = 'Preto (1:1)' }, { value = 'even', label = 'Par (1:1)' },
        { value = 'odd', label = 'Ímpar (1:1)' }, { value = 'low', label = '1–18 (1:1)' }, { value = 'high', label = '19–36 (1:1)' },
        { value = 'dozen', label = 'Dúzia (2:1)' }, { value = 'number', label = 'Número (35:1)' },
    }
    local r = lib.inputDialog('Roleta', {
        { type = 'select', label = 'Aposta', options = kinds, required = true },
        { type = 'number', label = 'Dúzia (1, 2 ou 3) ou número (0 a 36) — se for o caso', min = 0, max = 36 },
        { type = 'number', label = ('Fichas (%d a %d)'):format(C.BET_MIN, C.BET_MAX), min = C.BET_MIN, max = C.BET_MAX, required = true },
    })
    if not r then return end
    local x = lib.callback.await('spc_casino:roulette', false, { kind = r[1], value = r[2] }, r[3])
    if not x or not x.ok then return notify(x and x.error or 'Não deu.', 'error') end
    local color = x.result == 0 and 'verde' or (x.red and 'vermelho' or 'preto')
    if x.prize > 0 then notify(('Deu %d (%s). Você ganhou %d fichas!'):format(x.result, color, x.prize), 'success')
    else notify(('Deu %d (%s). Não foi dessa vez.'):format(x.result, color), 'error') end
end

local function slot()
    local bet = askBet('Caça-níquel')
    if not bet then return end
    local x = lib.callback.await('spc_casino:slot', false, bet)
    if not x or not x.ok then return notify(x and x.error or 'Não deu.', 'error') end
    local line = ('%s %s %s'):format(SYM[x.reels[1]], SYM[x.reels[2]], SYM[x.reels[3]])
    if x.prize > 0 then notify(line .. (' — ganhou %d fichas!'):format(x.prize), 'success') else notify(line .. ' — nada.', 'error') end
end

local function bjShow(x)
    if not x or not x.ok then return notify(x and x.error or 'Não deu.', 'error') end
    if x.done then
        local msg = ({ win = 'Você venceu!', natural = 'Vinte-e-um! Paga 3:2!', push = 'Empate: aposta devolvida.', lose = 'A banca venceu.' })[x.outcome] or ''
        lib.alertDialog({ header = 'Vinte-e-um', centered = true, content = ('Você: %s (%d)  \nBanca: %s (%d)  \n\n**%s** %s'):format(
            cards(x.player), x.playerValue, cards(x.dealer), x.dealerValue, msg, x.prize > 0 and ('Recebeu %d fichas.'):format(x.prize) or '') })
        return
    end
    local a = lib.alertDialog({ header = 'Vinte-e-um', centered = true, cancel = true,
        content = ('Você: %s (%d)  \nBanca: %s ?'):format(cards(x.player), x.playerValue, cards(x.dealer)),
        labels = { confirm = 'Pedir carta', cancel = 'Parar' } })
    bjShow(lib.callback.await('spc_casino:bjAction', false, a == 'confirm' and 'hit' or 'stand'))
end

local function blackjack()
    local bet = askBet('Vinte-e-um')
    if not bet then return end
    bjShow(lib.callback.await('spc_casino:bjStart', false, bet))
end

local function dealer()
    lib.registerContext({ id = 'spc_casino_games', title = 'Mesas', options = {
        { title = 'Roleta', icon = 'circle-dot', onSelect = roulette },
        { title = 'Caça-níquel', icon = 'dice', onSelect = slot },
        { title = 'Vinte-e-um', icon = 'clone', onSelect = blackjack },
    } })
    lib.showContext('spc_casino_games')
end

CreateThread(function()
    local function spawn(p, model, label, fn, icon)
        local m = joaat(model)
        lib.requestModel(m)
        local ped = CreatePed(4, m, p.x, p.y, p.z - 1.0, p.h, false, true)
        SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
        SetModelAsNoLongerNeeded(m)
        exports.ox_target:addLocalEntity(ped, { { name = 'spc_casino_' .. model, icon = icon, label = label, distance = 2.5, onSelect = fn } })
    end
    spawn(C.CASHIER, 's_f_y_casino_01', 'Caixa do cassino', cashier, 'fa-solid fa-coins')
    spawn(C.DEALER, 's_m_y_casino_01', 'Mesas de jogo', dealer, 'fa-solid fa-dice')
    local b = AddBlipForCoord(C.CASHIER.x, C.CASHIER.y, C.CASHIER.z)
    SetBlipSprite(b, 679); SetBlipColour(b, 5); SetBlipScale(b, 0.8); SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Cassino Capital'); EndTextCommandSetBlipName(b)
end)
