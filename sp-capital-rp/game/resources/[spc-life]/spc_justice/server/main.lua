-- Servidor da justiça v1: fiança, soltura e carteira da OAB. Só juiz em serviço. Spec: specs/justica.md
local J = SPCJustice
local core = exports.spc_core
local inv = exports.ox_inventory
local lastOffer = {}   -- preso → os.time()

local function log(action, data, level) pcall(function() exports.spc_logs:Log('justice', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Tribunal', description = msg, type = kind or 'inform', duration = 8000 }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function judge(src)
    local grade = (core:GetGroups(src) or {})[J.GROUP]
    return J.isJudge(core:GetState(src, 'duty'), grade)
end
local function reais(s)
    s = tostring(s or ''):gsub('%s', ''):gsub('%.', ''):gsub(',', '.')
    local n = tonumber(s)
    return n and math.floor(n * 100 + 0.5) or nil
end
local function jailMinutes(src)
    local ok, m = pcall(function() return exports.spc_police:GetJailMinutes(src) end)
    return ok and m or nil
end
local function name(src) local c = char(src) return c and (c.firstName .. ' ' .. c.lastName) or ('#' .. src) end

lib.addCommand('fianca', { help = 'Oferece fiança a um preso (juiz em serviço)',
    params = { { name = 'id', type = 'playerId' }, { name = 'valor', type = 'string' } } }, function(src, args)
    if not judge(src) then return notify(src, 'Só juiz em serviço no tribunal.', 'error') end
    local target, cents = args.id, reais(args.valor)
    if not jailMinutes(target) then return notify(src, 'Essa pessoa não está presa.', 'error') end
    if not cents or not J.bailValid(cents) then
        return notify(src, ('Fiança entre R$ %d e R$ %d.'):format(J.BAIL_MIN // 100, J.BAIL_MAX // 100), 'error')
    end
    if os.time() - (lastOffer[target] or 0) < J.BAIL_COOLDOWN_S then return notify(src, 'Aguarde antes de oferecer de novo.', 'error') end
    lastOffer[target] = os.time()
    log('bail_offer', { judge = src, target = target, cents = cents })
    notify(src, ('Fiança de R$ %d oferecida a %s.'):format(cents // 100, name(target)))
    CreateThread(function()
        local accepted = lib.callback.await('spc_justice:confirmBail', target, cents, J.CONFIRM_S)
        if accepted ~= true or not jailMinutes(target) then
            log('bail_refused', { judge = src, target = target })
            return notify(src, ('%s não aceitou a fiança.'):format(name(target)), 'error')
        end
        local c = char(target)
        local ok, err = core:Charge(target, cents, 'SINK_FINE', 'justice.bail', { type = 'character', id = c and c.citizenid or tostring(target) })
        if not ok then
            notify(target, err == 'insufficient_funds' and 'Saldo insuficiente no banco para a fiança.' or 'Pagamento não concluído.', 'error')
            return notify(src, 'A fiança não foi paga.', 'error')
        end
        exports.spc_police:Release(target, ('Fiança paga (R$ %d). Você responde em liberdade.'):format(cents // 100))
        log('bail_paid', { judge = src, target = target, cents = cents })
        notify(src, ('%s pagou a fiança e foi solto.'):format(name(target)), 'success')
    end)
end)

lib.addCommand('soltar', { help = 'Alvará de soltura (juiz em serviço)',
    params = { { name = 'id', type = 'playerId' }, { name = 'motivo', type = 'longString' } } }, function(src, args)
    if not judge(src) then return notify(src, 'Só juiz em serviço no tribunal.', 'error') end
    local ok, why = J.reasonValid(args.motivo)
    if not ok then return notify(src, 'Escreva o motivo (5 a 200 letras).', 'error') end
    if not jailMinutes(args.id) then return notify(src, 'Essa pessoa não está presa.', 'error') end
    exports.spc_police:Release(args.id, 'Alvará de soltura: ' .. why)
    log('release', { judge = src, target = args.id, reason = why })
    notify(src, ('%s foi solto.'):format(name(args.id)), 'success')
end)

lib.addCommand('oab', { help = 'Entrega a carteira da OAB a alguém perto (juiz em serviço)',
    params = { { name = 'id', type = 'playerId' } } }, function(src, args)
    if not judge(src) then return notify(src, 'Só juiz em serviço no tribunal.', 'error') end
    local target = args.id
    if target == src then return notify(src, 'Você não pode dar a carteira a si mesmo.', 'error') end
    local c = char(target)
    if not c then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > J.OAB_DIST then
        return notify(src, 'A pessoa precisa estar perto.', 'error')
    end
    if (inv:GetItemCount(target, 'oab_card') or 0) > 0 then return notify(src, 'Essa pessoa já tem carteira da OAB.', 'error') end
    if not inv:CanCarryItem(target, 'oab_card', 1) then return notify(src, 'A mochila da pessoa está cheia.', 'error') end
    local number = J.oabNumber(math.random)
    local full = c.firstName .. ' ' .. c.lastName
    inv:AddItem(target, 'oab_card', 1, { name = full, number = number, description = ('Advogado(a) %s · OAB %s'):format(full, number) })
    log('oab', { judge = src, target = target, citizenid = c.citizenid, number = number })
    notify(target, ('Você recebeu a carteira da OAB (%s).'):format(number), 'success')
    notify(src, ('Carteira da OAB entregue a %s.'):format(full), 'success')
end)

AddEventHandler('playerDropped', function() lastOffer[source] = nil end)
