-- Servidor do celular: dono de todos os dados, chamadas e cobranças. Spec: specs/celular.md
local P = SPCPhone
local core = exports.spc_core
local inv = exports.ox_inventory
local bySrc, byNumber = {}, {}      -- src → { number, citizenid, name } ; number → src
local calls, inCall = {}, {}        -- callId → call ; src → callId
local nextCallId = 0
local rate = {}

local function log(action, data, level) pcall(function() exports.spc_logs:Log('phone', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Celular', description = msg, type = kind or 'inform' }) end

local function register(src)
    local p = core:GetPlayer(src)
    if not p or not p.character or not p.character.phone then return end
    local old = bySrc[src]
    if old then byNumber[old.number] = nil end
    bySrc[src] = { number = p.character.phone, citizenid = p.character.citizenid,
        name = p.character.firstName .. ' ' .. p.character.lastName }
    byNumber[p.character.phone] = src
end

AddEventHandler('spc_core:server:characterLoaded', function(src) register(src) end)
CreateThread(function() for _, id in ipairs(GetPlayers()) do register(tonumber(id)) end end)

local function hasPhone(src) return (inv:GetItemCount(src, 'phone') or 0) > 0 end
local function canUse(src)
    local me = bySrc[src]
    if not me or not hasPhone(src) then return nil end
    local st = core:GetStates(src)
    if st.downed or st.handcuffed then return nil end
    return me
end
local function limited(src, key, seconds)
    local now = GetGameTimer()
    rate[src] = rate[src] or {}
    if rate[src][key] and now - rate[src][key] < seconds * 1000 then return true end
    rate[src][key] = now
    return false
end
local function reachable(number)
    local s = byNumber[number]
    if s and hasPhone(s) and not core:GetState(s, 'downed') then return s end
end

-- ===== abrir / contatos =====
local function contactsOf(cid)
    return MySQL.query.await('SELECT id, name, number FROM phone_contacts WHERE citizenid = ? ORDER BY name', { cid }) or {}
end

lib.callback.register('spc_phone:open', function(src)
    local me = canUse(src)
    if not me then return { ok = false, error = hasPhone(src) and 'blocked' or 'no_phone' } end
    local unread = MySQL.scalar.await('SELECT COUNT(*) FROM phone_messages WHERE receiver = ? AND read_at IS NULL', { me.number })
    return { ok = true, number = me.number, name = me.name, contacts = contactsOf(me.citizenid), unread = tonumber(unread) or 0 }
end)

lib.callback.register('spc_phone:saveContact', function(src, name, number, id)
    local me = canUse(src); if not me then return { ok = false } end
    name, number = P.cleanText(name, P.CONTACT_NAME_MAX), P.normalize(number)
    if not name or not number then return { ok = false, error = 'Nome ou número inválido.' } end
    if tonumber(id) then
        MySQL.update.await('UPDATE phone_contacts SET name = ?, number = ? WHERE id = ? AND citizenid = ?', { name, number, tonumber(id), me.citizenid })
    else
        local n = MySQL.scalar.await('SELECT COUNT(*) FROM phone_contacts WHERE citizenid = ?', { me.citizenid })
        if (tonumber(n) or 0) >= P.CONTACTS_MAX then return { ok = false, error = 'Agenda cheia.' } end
        MySQL.insert.await('INSERT INTO phone_contacts (citizenid, name, number) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)',
            { me.citizenid, name, number })
    end
    return { ok = true, contacts = contactsOf(me.citizenid) }
end)

lib.callback.register('spc_phone:deleteContact', function(src, id)
    local me = canUse(src); if not me then return { ok = false } end
    MySQL.update.await('DELETE FROM phone_contacts WHERE id = ? AND citizenid = ?', { tonumber(id) or 0, me.citizenid })
    return { ok = true, contacts = contactsOf(me.citizenid) }
end)

-- ===== mensagens =====
lib.callback.register('spc_phone:conversations', function(src)
    local me = canUse(src); if not me then return { ok = false } end
    local rows = MySQL.query.await([[SELECT sender, receiver, body, read_at, DATE_FORMAT(created_at, '%d/%m %H:%i') AS created_at
        FROM phone_messages WHERE (sender = ? OR receiver = ?) AND created_at > NOW() - INTERVAL 90 DAY
        ORDER BY id DESC LIMIT 400]], { me.number, me.number }) or {}
    return { ok = true, list = P.conversations(rows, me.number) }
end)

lib.callback.register('spc_phone:thread', function(src, number)
    local me = canUse(src); number = P.normalize(number)
    if not me or not number then return { ok = false } end
    local rows = MySQL.query.await([[SELECT id, sender, body, DATE_FORMAT(created_at, '%d/%m %H:%i') AS at FROM phone_messages
        WHERE (sender = ? AND receiver = ?) OR (sender = ? AND receiver = ?) ORDER BY id DESC LIMIT 60]],
        { me.number, number, number, me.number }) or {}
    MySQL.update('UPDATE phone_messages SET read_at = NOW() WHERE receiver = ? AND sender = ? AND read_at IS NULL', { me.number, number })
    local out = {}
    for i = #rows, 1, -1 do out[#out + 1] = { mine = rows[i].sender == me.number, body = rows[i].body, at = rows[i].at } end
    return { ok = true, messages = out }
end)

lib.callback.register('spc_phone:send', function(src, number, body)
    local me = canUse(src); number = P.normalize(number); body = P.cleanText(body, P.MSG_MAX)
    if not me then return { ok = false } end
    if not number or not body then return { ok = false, error = 'Mensagem ou número inválido.' } end
    if limited(src, 'msg', 1) then return { ok = false, error = 'Calma, uma por vez.' } end
    if number == me.number then return { ok = false, error = 'Esse é o seu número.' } end
    local exists = MySQL.scalar.await('SELECT 1 FROM characters WHERE phone_number = ? AND deleted_at IS NULL', { number })
    if not exists then return { ok = false, error = 'Número não existe.' } end
    MySQL.insert.await('INSERT INTO phone_messages (sender, receiver, body) VALUES (?, ?, ?)', { me.number, number, body })
    log('message', { from = me.number, to = number, len = utf8.len(body) })
    local dst = byNumber[number]
    if dst and hasPhone(dst) then TriggerClientEvent('spc_phone:message', dst, me.number, body) end
    return { ok = true }
end)

-- ===== chamadas =====
local function endCall(id, reason)
    local c = calls[id]; if not c then return end
    calls[id] = nil
    for _, s in ipairs({ c.a, c.b }) do
        if inCall[s] == id then inCall[s] = nil end
        if c.state == 'active' then pcall(function() exports['pma-voice']:setPlayerCall(s, 0) end) end
        TriggerClientEvent('spc_phone:callEnded', s, reason)
    end
    local dur = c.state == 'active' and (os.time() - c.answeredAt) or 0
    MySQL.insert('INSERT INTO phone_calls (caller, callee, answered, duration_s) VALUES (?, ?, ?, ?)',
        { c.aNum, c.bNum, c.state == 'active' and 1 or 0, dur })
    log('call', { from = c.aNum, to = c.bNum, answered = c.state == 'active', duration = dur })
end

lib.callback.register('spc_phone:call', function(src, number)
    local me = canUse(src); number = P.normalize(number)
    if not me then return { ok = false } end
    if not number then return { ok = false, error = 'Número inválido.' } end
    if inCall[src] then return { ok = false, error = 'Você já está em uma chamada.' } end
    if number == me.number then return { ok = false, error = 'Esse é o seu número.' } end
    if limited(src, 'call', 3) then return { ok = false, error = 'Aguarde um instante.' } end
    local dst = reachable(number)
    if not dst then
        MySQL.insert('INSERT INTO phone_calls (caller, callee, answered, duration_s) VALUES (?, ?, 0, 0)', { me.number, number })
        return { ok = false, error = 'Fora de área ou desligado.' }
    end
    if inCall[dst] then return { ok = false, error = 'Ocupado.' } end
    nextCallId = nextCallId + 1
    local id = nextCallId
    calls[id] = { id = id, a = src, b = dst, aNum = me.number, bNum = number, state = 'ringing', channel = P.newChannel(math.random) }
    inCall[src], inCall[dst] = id, id
    TriggerClientEvent('spc_phone:incoming', dst, me.number)
    SetTimeout(P.RING_SECONDS * 1000, function()
        local c = calls[id]
        if c and c.state == 'ringing' then endCall(id, 'Não atendeu.') end
    end)
    return { ok = true }
end)

RegisterNetEvent('spc_phone:answer', function()
    local src = source
    local id = inCall[src]; local c = id and calls[id]
    if not c or c.b ~= src or c.state ~= 'ringing' or not canUse(src) then return end
    c.state, c.answeredAt = 'active', os.time()
    exports['pma-voice']:setPlayerCall(c.a, c.channel)
    exports['pma-voice']:setPlayerCall(c.b, c.channel)
    TriggerClientEvent('spc_phone:callActive', c.a, c.bNum)
    TriggerClientEvent('spc_phone:callActive', c.b, c.aNum)
end)

RegisterNetEvent('spc_phone:hangup', function()
    local src = source
    local id = inCall[src]
    if id then endCall(id, calls[id] and calls[id].state == 'ringing' and (calls[id].b == src and 'Recusada.' or 'Cancelada.') or 'Chamada encerrada.') end
end)

lib.callback.register('spc_phone:recents', function(src)
    local me = canUse(src); if not me then return { ok = false } end
    local rows = MySQL.query.await([[SELECT caller, callee, answered, duration_s, DATE_FORMAT(created_at, '%d/%m %H:%i') AS at
        FROM phone_calls WHERE caller = ? OR callee = ? ORDER BY id DESC LIMIT 30]], { me.number, me.number }) or {}
    local out = {}
    for _, r in ipairs(rows) do
        local out_ = r.caller == me.number
        out[#out + 1] = { number = out_ and r.callee or r.caller, outgoing = out_, answered = r.answered == 1 or r.answered == true,
            duration = P.duration(r.duration_s), at = r.at }
    end
    return { ok = true, list = out }
end)

-- anti-escuta: o pma-voice aceita este evento de qualquer cliente. Se o canal pedido não é o da chamada
-- que o servidor abriu, tira o jogador na hora (não dá para confiar no state bag, que o cliente escreve)
RegisterNetEvent('pma-voice:setPlayerCall', function(channel)
    local src = source
    local id = inCall[src]; local c = id and calls[id]
    local allowed = c and c.state == 'active' and c.channel or 0
    channel = tonumber(channel) or 0
    if channel == allowed then return end
    SetTimeout(0, function() pcall(function() exports['pma-voice']:setPlayerCall(src, allowed) end) end)
    log('call_channel_mismatch', { src = src, channel = channel }, 'warn')
end)

-- queda/perda do celular
CreateThread(function()
    while true do
        Wait(5000)
        for _, sid in ipairs(GetPlayers()) do
            local s = tonumber(sid)
            local id = inCall[s]; local c = id and calls[id]
            if c and (not hasPhone(s) or core:GetState(s, 'downed')) then endCall(id, 'A ligação caiu.') end
        end
    end
end)

-- ===== emergência =====
lib.callback.register('spc_phone:emergency', function(src, code, text)
    local me = canUse(src); local e = P.EMERGENCY[tostring(code)]; text = P.cleanText(text, P.EMERGENCY_MAX)
    if not me or not e then return { ok = false } end
    if not text then return { ok = false, error = 'Descreva o que está acontecendo.' } end
    if limited(src, 'emergency', 60) then return { ok = false, error = 'Você já fez um chamado. Aguarde 1 minuto.' } end
    local c = GetEntityCoords(GetPlayerPed(src))
    local pos = P.fuzz({ x = c.x, y = c.y, z = c.z }, math.random)
    local n = 0
    for _, sid in ipairs(GetPlayers()) do
        local s = tonumber(sid)
        local d = core:GetState(s, 'duty')        -- só quem está em serviço (spc_groups)
        if d and e.groups[d] then
            n = n + 1
            TriggerClientEvent('spc_phone:dispatch', s, { label = e.label, text = text, number = me.number, pos = pos })
        end
    end
    log('emergency', { src = src, code = code, receivers = n })
    if n == 0 then
        return { ok = false, error = 'Ninguém disponível agora.' .. (code == '192' and ' Vá ao hospital: o Dr. Plantão atende na recepção.' or '') }
    end
    return { ok = true, count = n }
end)

-- ===== banco =====
lib.callback.register('spc_phone:garage', function(src)
    if not canUse(src) then return { ok = false } end
    local ok, list = pcall(function() return exports.spc_vehicles:MyVehicles(src) end)
    return { ok = ok, list = ok and list or {} }
end)
lib.callback.register('spc_phone:docs', function(src)
    if not canUse(src) then return { ok = false } end
    local p = exports.spc_core:GetPlayer(src); local c = p and p.character
    if not c then return { ok = false } end
    local okL, lic = pcall(function() return exports.spc_detran:GetLicenses(c.citizenid) end)
    local okF, fines = pcall(function() return exports.spc_detran:GetOpenFines(c.citizenid) end)
    return { ok = true, licenses = okL and lic or {}, fines = okF and fines or {} }
end)
lib.callback.register('spc_phone:bank', function(src)
    if not canUse(src) then return { ok = false } end
    return exports.spc_bank:Info(src)
end)
lib.callback.register('spc_phone:pix', function(src, number, amount)
    if not canUse(src) then return { ok = false } end
    if limited(src, 'pix', 2) then return { ok = false, error = 'rate_limited' } end
    return exports.spc_bank:Pix(src, number, amount)
end)

-- ===== Desapega =====
lib.callback.register('spc_phone:ads', function(src)
    local me = canUse(src); if not me then return { ok = false } end
    local rows = MySQL.query.await([[SELECT id, citizenid, number, author, title, body, price, DATE_FORMAT(created_at, '%d/%m %H:%i') AS at
        FROM phone_ads WHERE expires_at > NOW() ORDER BY id DESC LIMIT 100]]) or {}
    for _, r in ipairs(rows) do r.mine = r.citizenid == me.citizenid; r.citizenid = nil end
    return { ok = true, list = rows, fee = P.AD_FEE }
end)

lib.callback.register('spc_phone:postAd', function(src, title, body, price)
    local me = canUse(src); if not me then return { ok = false } end
    title, body = P.cleanText(title, P.AD_TITLE_MAX), P.cleanText(body, P.AD_BODY_MAX)
    local cents = P.adPrice(price)
    if not title or not body or cents == false then return { ok = false, error = 'Preencha título, texto e um valor válido.' } end
    if limited(src, 'ad', 10) then return { ok = false, error = 'Aguarde um instante.' } end
    local n = MySQL.scalar.await('SELECT COUNT(*) FROM phone_ads WHERE citizenid = ? AND expires_at > NOW()', { me.citizenid })
    if (tonumber(n) or 0) >= P.AD_MAX then return { ok = false, error = 'Você já tem 3 anúncios ativos.' } end
    local ok, err = core:Charge(src, P.AD_FEE, 'SINK_FEE', 'phone.ad', { type = 'character', id = me.citizenid })
    if not ok then return { ok = false, error = err == 'insufficient_funds' and 'Saldo insuficiente (R$ 50).' or 'Pagamento não concluído.' } end
    MySQL.insert.await('INSERT INTO phone_ads (citizenid, number, author, title, body, price, expires_at) VALUES (?, ?, ?, ?, ?, ?, NOW() + INTERVAL ? DAY)',
        { me.citizenid, me.number, me.name, title, body, cents, P.AD_DAYS })
    log('ad', { citizenid = me.citizenid, title = title })
    return { ok = true }
end)

lib.callback.register('spc_phone:deleteAd', function(src, id)
    local me = canUse(src); if not me then return { ok = false } end
    MySQL.update.await('DELETE FROM phone_ads WHERE id = ? AND citizenid = ?', { tonumber(id) or 0, me.citizenid })
    return { ok = true }
end)

-- limpeza diária
CreateThread(function()
    while true do
        MySQL.update('DELETE FROM phone_messages WHERE created_at < NOW() - INTERVAL 90 DAY')
        MySQL.update('DELETE FROM phone_ads WHERE expires_at < NOW() - INTERVAL 7 DAY')
        Wait(24 * 3600 * 1000)
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    if inCall[src] then endCall(inCall[src], 'A ligação caiu.') end
    local me = bySrc[src]
    if me and byNumber[me.number] == src then byNumber[me.number] = nil end
    bySrc[src], rate[src] = nil, nil
end)
