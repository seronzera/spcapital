-- Servidor do crime v1. Tudo validado aqui: lugar, item, chance, dinheiro. Spec: specs/crime-v1.md
local C = SPCCrime
local core = exports.spc_core
local inv = exports.ox_inventory
local POLICE = { pmc = true, pciv = true, prc = true }

local harvestLog = {}   -- citizenid → { hourStart, n }
local busy = {}         -- src → ação em curso { kind, until, ... }
local lastSale = {}     -- src → os.time()
local soldPeds = {}     -- netId → os.time()
local storeLast, playerRob = {}, {}   -- storeId → os.time(); citizenid → os.time()
local robbing = {}      -- src → { store, startPos, at }

local function log(action, data, level) pcall(function() exports.spc_logs:Log('crime', action, data, level) end) end
local function notify(src, msg, kind, title) TriggerClientEvent('ox_lib:notify', src, { title = title or 'Rua', description = msg, type = kind or 'inform' }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function pos(src) local v = GetEntityCoords(GetPlayerPed(src)) return { x = v.x, y = v.y, z = v.z } end
local function near(src, p, r) return C.dist(pos(src), p) <= r end
local function brl(r) local s = tostring(r):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end

local function copsOnDuty()
    local n = 0
    for _, id in ipairs(GetPlayers()) do if POLICE[core:GetState(tonumber(id), 'duty') or ''] then n = n + 1 end end
    return n
end

--- alerta para a polícia em serviço. p = {x,y,z}
local function dispatch(p, code, text, approx)
    local at = approx and C.approx(p, 40.0, math.random) or p
    local sent = 0
    for _, id in ipairs(GetPlayers()) do
        local s = tonumber(id)
        if POLICE[core:GetState(s, 'duty') or ''] then
            TriggerClientEvent('spc_crime:dispatch', s, { x = at.x, y = at.y, z = at.z }, code, text)
            sent = sent + 1
        end
    end
    log('dispatch', { code = code, text = text, x = math.floor(at.x), y = math.floor(at.y), sent = sent })
end
exports('Dispatch', function(coords, code, text, approx)
    if type(coords) ~= 'table' and type(coords) ~= 'vector3' then return end
    dispatch({ x = coords.x, y = coords.y, z = coords.z }, tostring(code or '10-90'), tostring(text or 'Ocorrência'), approx == true)
end)

local function giveDirty(src, reais, action, data)
    if not inv:CanCarryItem(src, 'dirty_money', reais) then return false end
    inv:AddItem(src, 'dirty_money', reais)
    data.amount = reais
    log(action, data)
    return true
end

-- ===== erva =====
-- ações com tempo: o cliente pede o início, espera a animação e confirma; o servidor confere o tempo e o lugar
local function startAction(src, kind, place, secs)
    if busy[src] then return false end
    if not near(src, place, place.r) then return false end
    busy[src] = { kind = kind, ready = os.time() + secs - 1, place = place }
    return true
end
local function finishAction(src, kind)
    local b = busy[src]; busy[src] = nil
    return b and b.kind == kind and os.time() >= b.ready and near(src, b.place, b.place.r + 3.0)
end

lib.callback.register('spc_crime:harvestStart', function(src)
    local c = char(src); if not c then return false end
    return startAction(src, 'harvest', C.FIELD, 8)
end)
lib.callback.register('spc_crime:harvestDone', function(src)
    local c = char(src); if not c or not finishAction(src, 'harvest') then return { ok = false } end
    local h = harvestLog[c.citizenid]
    if not h or os.time() - h.start >= 3600 then h = { start = os.time(), n = 0 } harvestLog[c.citizenid] = h end
    local n = C.harvestAmount(math.random, h.n)
    if n <= 0 then return { ok = false, error = 'As plantas boas já foram colhidas. Volte mais tarde.' } end
    if not inv:CanCarryItem(src, 'weed_leaf', n) then return { ok = false, error = 'Mochila cheia.' } end
    inv:AddItem(src, 'weed_leaf', n)
    h.n = h.n + n
    log('harvest', { src = src, citizenid = c.citizenid, n = n })
    return { ok = true, n = n }
end)

lib.callback.register('spc_crime:processStart', function(src)
    if (inv:GetItemCount(src, 'weed_leaf') or 0) < C.PROCESS_IN then return { ok = false, error = ('Precisa de %d folhas.'):format(C.PROCESS_IN) } end
    return { ok = startAction(src, 'process', C.LAB, 10) }
end)
lib.callback.register('spc_crime:processDone', function(src)
    local c = char(src); if not c or not finishAction(src, 'process') then return { ok = false } end
    if (inv:GetItemCount(src, 'weed_leaf') or 0) < C.PROCESS_IN then return { ok = false } end
    if not inv:RemoveItem(src, 'weed_leaf', C.PROCESS_IN) then return { ok = false } end
    if not inv:AddItem(src, 'weed_bag', C.PROCESS_OUT) then inv:AddItem(src, 'weed_leaf', C.PROCESS_IN) return { ok = false, error = 'Mochila cheia.' } end
    log('process', { src = src, citizenid = c.citizenid })
    return { ok = true }
end)

lib.callback.register('spc_crime:sell', function(src, netId)
    local c = char(src); if not c then return { ok = false } end
    local now = os.time()
    if lastSale[src] and now - lastSale[src] < C.SALE_COOLDOWN_S then return { ok = false, error = 'Calma, a rua está de olho.' } end
    local p = pos(src)
    if C.inSafeZone(p) then return { ok = false, error = 'Aqui não. Muito movimento.' } end
    netId = tonumber(netId) or 0
    local ped = NetworkGetEntityFromNetworkId(netId)
    if ped == 0 or not DoesEntityExist(ped) or GetEntityType(ped) ~= 1 or IsPedAPlayer(ped) then return { ok = false } end
    local pp = GetEntityCoords(ped)
    if C.dist(p, { x = pp.x, y = pp.y, z = pp.z }) > 4.0 then return { ok = false } end
    if soldPeds[netId] then return { ok = false, error = 'Essa pessoa já comprou.' } end
    local have = inv:GetItemCount(src, 'weed_bag') or 0
    if have < 1 then return { ok = false, error = 'Você não tem nada pra vender.' } end
    lastSale[src] = now
    soldPeds[netId] = now
    local s = C.sale(math.random, have)
    if s.refused then return { ok = true, refused = true } end
    local reais = s.cents // 100
    if not inv:CanCarryItem(src, 'dirty_money', reais) or not inv:RemoveItem(src, 'weed_bag', s.count) then return { ok = false } end
    giveDirty(src, reais, 'sale', { src = src, citizenid = c.citizenid, count = s.count, x = math.floor(p.x), y = math.floor(p.y) })
    if s.alert then
        SetTimeout(20000, function() dispatch(p, '10-13', 'Denúncia: venda de drogas na rua', true) end)
    end
    return { ok = true, count = s.count, reais = reais }
end)

-- ===== roubo a loja =====
lib.callback.register('spc_crime:robStart', function(src)
    local c = char(src); if not c or robbing[src] then return { ok = false } end
    local p = pos(src)
    local store = C.nearestStore(p, 20.0)
    if not store then return { ok = false } end
    if (inv:GetItemCount(src, 'lockpick') or 0) < 1 then return { ok = false, error = 'Precisa de um grampo.' } end
    local ok, why, left = C.canRob(os.time(), copsOnDuty(), storeLast[store.id], playerRob[c.citizenid])
    if not ok then
        local msg = why == 'cops' and 'Movimento fraco de polícia na cidade: não vale o risco agora.'
            or why == 'store_cd' and ('Esse caixa foi esvaziado há pouco (%d min).'):format(math.ceil(left / 60))
            or ('Você precisa esfriar a cabeça (%d min).'):format(math.ceil(left / 60))
        return { ok = false, error = msg }
    end
    storeLast[store.id] = os.time()
    playerRob[c.citizenid] = os.time()
    robbing[src] = { store = store, start = p, at = os.time(), stage = 'lockpick' }
    dispatch({ x = store.x, y = store.y, z = store.z }, '10-31', ('Alarme: roubo em andamento — %s'):format(store.label), false)
    log('robbery_start', { src = src, citizenid = c.citizenid, store = store.id })
    return { ok = true, label = store.label }
end)

lib.callback.register('spc_crime:robPick', function(src, success)
    local r = robbing[src]; if not r or r.stage ~= 'lockpick' then return { ok = false } end
    if success ~= true then
        robbing[src] = nil
        local broke = math.random(1, 100) <= C.LOCKPICK_BREAK_PCT
        if broke then inv:RemoveItem(src, 'lockpick', 1) end
        log('robbery_fail', { src = src, store = r.store.id, broke = broke })
        return { ok = false, broke = broke }
    end
    r.stage = 'empty'; r.at = os.time(); r.start = pos(src)
    return { ok = true, secs = C.ROB_TIME_S }
end)

lib.callback.register('spc_crime:robDone', function(src)
    local r = robbing[src]; robbing[src] = nil
    if not r or r.stage ~= 'empty' then return { ok = false } end
    if os.time() - r.at < C.ROB_TIME_S - 1 then return { ok = false } end
    if C.dist(pos(src), r.start) > C.ROB_MOVE_MAX + 1.0 then return { ok = false, error = 'Você se afastou do caixa.' } end
    local c = char(src)
    local reais = C.robPayout(math.random)
    if not giveDirty(src, reais, 'robbery_done', { src = src, citizenid = c and c.citizenid, store = r.store.id }) then
        -- o caixa já foi esvaziado (as esperas já contaram): o dinheiro cai no chão, não some
        inv:CustomDrop('Dinheiro', { { 'dirty_money', reais } }, GetEntityCoords(GetPlayerPed(src)), nil, nil, GetPlayerRoutingBucket(src))
        log('robbery_done', { src = src, citizenid = c and c.citizenid, store = r.store.id, amount = reais, dropped = true })
        return { ok = true, reais = reais, dropped = true }
    end
    return { ok = true, reais = reais }
end)

-- ===== doleiro =====
lib.callback.register('spc_crime:fenceInfo', function(src)
    local c = char(src); if not c or not near(src, C.FENCE, C.FENCE.r) then return nil end
    local used = (core:GetCreditedToday(c.bankAccountId, 'crime.launder') or 0) // 100
    -- o crédito é o líquido: converte de volta para o bruto lavado
    local gross = math.ceil(used * 100 / (100 - C.LAUNDER_FEE_PCT))
    return { dirty = inv:GetItemCount(src, 'dirty_money') or 0, left = math.max(0, C.LAUNDER_DAY_MAX - gross) }
end)

lib.callback.register('spc_crime:launder', function(src, amount)
    local c = char(src); if not c or not near(src, C.FENCE, C.FENCE.r) or busy[src] then return { ok = false } end
    amount = math.floor(tonumber(amount) or 0)
    local used = (core:GetCreditedToday(c.bankAccountId, 'crime.launder') or 0) // 100
    local gross = math.ceil(used * 100 / (100 - C.LAUNDER_FEE_PCT))
    local ok, net, fee = C.launder(amount, gross)
    if not ok then
        return { ok = false, error = net == 'min' and ('Mínimo %s.'):format(brl(C.LAUNDER_MIN)) or ('Hoje só dá mais %s.'):format(brl(math.max(0, fee or 0))) }
    end
    if (inv:GetItemCount(src, 'dirty_money') or 0) < amount then return { ok = false, error = 'Você não tem isso tudo.' } end
    busy[src] = { kind = 'launder' }
    if not inv:RemoveItem(src, 'dirty_money', amount) then busy[src] = nil return { ok = false } end
    local okPay, err = core:Pay(src, net * 100, 'MINT_CRIME', 'crime.launder', { type = 'character', id = c.citizenid })
    busy[src] = nil
    if not okPay then
        inv:AddItem(src, 'dirty_money', amount)
        log('launder_fail', { src = src, amount = amount, err = tostring(err) }, 'warn')
        return { ok = false, error = 'O contato não conseguiu agora.' }
    end
    log('launder', { src = src, citizenid = c.citizenid, amount = amount, net = net, fee = fee })
    if math.random(1, 100) <= C.LAUNDER_ALERT_PCT then
        SetTimeout(60000, function() dispatch({ x = C.FENCE.x, y = C.FENCE.y, z = C.FENCE.z }, '10-90', 'Denúncia: movimentação suspeita na zona portuária', true) end)
    end
    return { ok = true, net = net, fee = fee }
end)

lib.callback.register('spc_crime:buyLockpick', function(src)
    local c = char(src); if not c or not near(src, C.FENCE, C.FENCE.r) then return { ok = false } end
    if (inv:GetItemCount(src, 'money') or 0) < C.LOCKPICK_PRICE then return { ok = false, error = ('Custa %s em dinheiro vivo.'):format(brl(C.LOCKPICK_PRICE)) } end
    if not inv:CanCarryItem(src, 'lockpick', 1) then return { ok = false, error = 'Mochila cheia.' } end
    if not inv:RemoveItem(src, 'money', C.LOCKPICK_PRICE) then return { ok = false } end
    local ok, res = core:Execute({ legs = { { from = { system = 'CASH_VAULT' }, to = { system = 'SINK_SHOP' }, amount = C.LOCKPICK_PRICE * 100,
        reason = 'crime.lockpick', ref = { type = 'character', id = c.citizenid } } } }, 'char:' .. c.citizenid)
    if not ok then
        inv:AddItem(src, 'money', C.LOCKPICK_PRICE)
        return { ok = false, error = 'Pagamento não concluído.' }
    end
    inv:AddItem(src, 'lockpick', 1)
    log('lockpick_buy', { src = src, citizenid = c.citizenid, amount = C.LOCKPICK_PRICE, txId = res.txId })
    return { ok = true }
end)

-- usar a trouxinha alivia o estresse
AddEventHandler('ox_inventory:usedItem', function(src, name)
    if name == 'weed_bag' then pcall(function() exports.spc_needs:AddStress(src, -15, 'weed') end) TriggerClientEvent('spc_crime:high', src) end
end)

AddEventHandler('playerDropped', function()
    local src = source
    busy[src], lastSale[src], robbing[src] = nil, nil, nil
end)

-- limpa NPCs vendidos há mais de 1 h
CreateThread(function()
    while true do
        Wait(600000)
        local now = os.time()
        for k, t in pairs(soldPeds) do if now - t > 3600 then soldPeds[k] = nil end end
    end
end)
