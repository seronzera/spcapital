-- Servidor da polícia: todas as ações conferidas aqui. Spec: specs/policia-mdt.md §6
local P = SPCPolice
local core = exports.spc_core
local CODE = json.decode(LoadResourceFile(GetCurrentResourceName(), 'data/penal-code.json'))
local IDX = P.index(CODE)
local jailed = {}            -- src → minutos restantes
local cuffedLeft = {}        -- citizenid → true (saiu algemado)

local function log(action, data, level) pcall(function() exports.spc_logs:Log('police', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Polícia', description = msg, type = kind or 'inform' }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function onDuty(src) return P.isPolice(core:GetState(src, 'duty')) end
local function dist(a, b) return #(GetEntityCoords(GetPlayerPed(a)) - GetEntityCoords(GetPlayerPed(b))) end
local function valid(src, target, maxDist)
    target = tonumber(target)
    if not target or target == src or not GetPlayerName(target) or not char(target) then return nil end
    if not onDuty(src) then notify(src, 'Você não está em serviço.', 'error') return nil end
    if dist(src, target) > maxDist then notify(src, 'Chegue mais perto.', 'error') return nil end
    return target
end
local function nameOf(c) return c.firstName .. ' ' .. c.lastName end

-- ===== algemas / escolta / veículo =====
RegisterNetEvent('spc_police:cuff', function(target)
    local src = source
    target = valid(src, target, P.CUFF_DIST); if not target then return end
    local now = not core:GetState(target, 'handcuffed')
    core:SetState(target, 'handcuffed', now)
    if not now then core:SetState(target, 'escortedBy', nil) end
    TriggerClientEvent('spc_police:cuffed', target, now, src)
    log(now and 'cuff' or 'uncuff', { src = target, actor = src })
end)

RegisterNetEvent('spc_police:escort', function(target)
    local src = source
    target = valid(src, target, P.CUFF_DIST); if not target then return end
    if not core:GetState(target, 'handcuffed') then return notify(src, 'Algeme primeiro.', 'error') end
    core:SetState(target, 'escortedBy', not core:GetState(target, 'escortedBy') and src or nil)
end)

RegisterNetEvent('spc_police:seat', function(target, netId, out)
    local src = source
    target = valid(src, target, out and 8.0 or P.VEHICLE_DIST); if not target then return end
    if not core:GetState(target, 'handcuffed') then return notify(src, 'Algeme primeiro.', 'error') end
    core:SetState(target, 'escortedBy', nil)
    if out then return TriggerClientEvent('spc_police:unseat', target) end
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh == 0 or not DoesEntityExist(veh) or #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 8.0 then
        return notify(src, 'Nenhum veículo perto.', 'error')
    end
    TriggerClientEvent('spc_police:seat', target, netId)
end)

RegisterNetEvent('spc_police:search', function(target)
    local src = source
    target = valid(src, target, P.CUFF_DIST); if not target then return end
    local st = core:GetStates(target)
    if not st.handcuffed and not st.downed then return notify(src, 'Só dá para revistar alguém algemado ou caído.', 'error') end
    log('search', { src = target, actor = src })
    exports.ox_inventory:forceOpenInventory(src, 'player', target)
end)

-- ===== multa =====
local function issueFine(target, amount, reason, issuerCid, plate)
    local c = char(target)
    -- grava a multa primeiro (em aberto) e só então cobra: nunca há cobrança sem multa registrada.
    -- placa e autor podem ser nil: sem o bindNulls os valores seguintes trocam de coluna
    local id = MySQL.insert.await(SPC.Util.bindNulls('INSERT INTO fines (citizenid, plate, reason, amount, issuer_cid) VALUES (?, ?, ?, ?, ?)',
        { c.citizenid, plate, reason, amount, issuerCid }))
    if not id then log('fine_failed', { citizenid = c.citizenid, amount = amount }, 'error') return false end
    local ok = core:Charge(target, amount, 'SINK_FINE', 'fine.pay', { type = 'fine', id = tostring(id) })
    if ok then MySQL.update.await('UPDATE fines SET paid_at = NOW() WHERE id = ?', { id }) end
    return ok
end
exports('IssueFine', issueFine)

lib.callback.register('spc_police:fine', function(src, target, reais, reason)
    target = valid(src, target, 5.0); if not target then return { ok = false } end
    local amount = P.fineAmount(reais)
    if not amount then return { ok = false, error = 'Valor entre R$ 100 e R$ 50.000.' } end
    reason = type(reason) == 'string' and reason:gsub('[%c]', ' '):sub(1, 120) or ''
    if #reason < 5 then return { ok = false, error = 'Escreva o motivo.' } end
    local paid = issueFine(target, amount, reason, char(src).citizenid)
    notify(target, ('Você foi multado em R$ %d: %s%s'):format(amount // 100, reason, paid and '' or ' (sem saldo: ficou em aberto)'), 'warning')
    log('fine', { src = target, actor = src, amount = amount, paid = paid })
    return { ok = true, paid = paid }
end)

-- ===== prisão =====
local jailWork = {}   -- src → { original, reduced, spot, startedAt }
local function sendToJail(src, minutes)
    jailed[src] = minutes
    -- a pena original e o que já foi reduzido sobrevivem a sair e voltar (KVP), para o teto de 50% valer
    local c0 = char(src)
    local saved = c0 and json.decode(GetResourceKvpString('jailwork:' .. c0.citizenid) or 'null')
    jailWork[src] = (type(saved) == 'table' and saved.original) and { original = saved.original, reduced = saved.reduced or 0 } or { original = minutes, reduced = 0 }
    if c0 then SetResourceKvp('jailwork:' .. c0.citizenid, json.encode(jailWork[src])) end
    core:SetState(src, 'jailed', true)
    local y = P.PRISON.yard
    SetEntityCoords(GetPlayerPed(src), y.x, y.y, y.z, false, false, false, false)
    TriggerClientEvent('spc_police:jailed', src, minutes)
end

local function release(src, msg)
    jailed[src] = nil
    jailWork[src] = nil
    core:SetState(src, 'jailed', nil)
    local c = char(src)
    if c then DeleteResourceKvp('jailwork:' .. c.citizenid) end
    if c then MySQL.update('UPDATE characters SET jail_minutes = 0 WHERE citizenid = ?', { c.citizenid }) end
    local r = P.PRISON.release
    SetEntityCoords(GetPlayerPed(src), r.x, r.y, r.z, false, false, false, false)
    TriggerClientEvent('spc_police:jailed', src, 0)
    notify(src, msg or 'Você cumpriu a pena e foi solto.', 'success')
    log('released', { src = src, why = msg and 'court' or 'served' })
end

-- Justiça (specs/justica.md): consulta e soltura por decisão judicial
exports('GetJailMinutes', function(src) return jailed[src] end)
exports('Release', function(src, msg)
    if not jailed[src] then return false end
    release(src, msg or 'Você foi solto por decisão judicial.')
    return true
end)

--- Condena: calcula a pena, cobra (ou deixa em aberto) a multa, grava a ficha e manda ao presídio.
--- o = { officerCid, months? (pena exata), reason? }. Devolve a sentença ou nil, erro.
local function convict(target, arts, mods, o)
    local c = char(target)
    -- automáticos: réu primário (sem condenação em 30 dias) e reincidência (mesmo artigo em 7 dias)
    local clean = {}
    for k in pairs(P.ATTENUANTS) do clean[k] = type(mods) == 'table' and mods[k] == true or nil end
    for k in pairs(P.AGGRAVANTS) do clean[k] = type(mods) == 'table' and mods[k] == true or nil end
    local recent = MySQL.query.await([[SELECT charges, created_at > NOW() - INTERVAL 7 DAY AS week FROM criminal_records
        WHERE citizenid = ? AND created_at > NOW() - INTERVAL 30 DAY]], { c.citizenid }) or {}
    clean.primary = #recent == 0
    local wanted = {}
    for _, n in ipairs(arts) do wanted[tonumber(n) or -1] = true end
    for _, r in ipairs(recent) do
        if tonumber(r.week) == 1 then
            for _, n in ipairs(json.decode(r.charges) or {}) do if wanted[n] then clean.recidivism = true end end
        end
    end
    local s, err = P.sentence(IDX, arts, clean, CODE.maxMonths)
    if not s then return nil, err end
    if o.months then s.months = o.months; clean.exact = true end
    if o.reason and #o.reason > 0 then clean.reason = o.reason end
    local paid = s.fine == 0 or core:Charge(target, s.fine, 'SINK_FINE', 'fine.pay', { type = 'sentence', id = c.citizenid })
    MySQL.insert.await([[INSERT INTO criminal_records (citizenid, charges, modifiers, sentence_months, fine, fine_paid, officer_cid)
        VALUES (?, ?, ?, ?, ?, ?, ?)]], { c.citizenid, json.encode(s.charges), json.encode(clean), s.months, s.fine, paid and 1 or 0, o.officerCid })
    local minutes = s.months * (CODE.monthToMinutes or 1)
    MySQL.update.await('UPDATE characters SET jail_minutes = ? WHERE citizenid = ?', { minutes, c.citizenid })
    core:SetState(target, 'handcuffed', false)
    core:SetState(target, 'escortedBy', nil)
    TriggerClientEvent('spc_police:cuffed', target, false, 0)
    SetPlayerRoutingBucket(target, 0)
    sendToJail(target, minutes)
    notify(target, ('Você foi condenado a %d meses (%d min) e multa de R$ %d%s.'):format(s.months, minutes, s.fine // 100,
        paid and '' or ' (em aberto)'), 'error')
    return s
end

lib.callback.register('spc_police:breath', function(src, target)
    target = tonumber(target)
    if not onDuty(src) or not target or GetPlayerPed(target) == 0 then return nil end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > 3.0 then return nil end
    local ok, mg, verdict = pcall(function() return exports.spc_needs:Breath(target) end)
    if not ok or not mg then return nil end
    TriggerClientEvent('ox_lib:notify', target, { title = 'Polícia', description = 'Você soprou o bafômetro.', type = 'inform' })
    log('breath', { src = src, target = target, mg = mg })
    return { mg = mg, verdict = verdict }
end)

lib.callback.register('spc_police:articles', function(src)
    if not onDuty(src) then return nil end
    local out = {}
    for _, a in ipairs(CODE.articles) do out[#out + 1] = { value = tostring(a.article), label = ('%d — %s (%d meses)'):format(a.article, a.crime, a.months) } end
    return { articles = out, attenuants = P.ATTENUANTS, aggravants = P.AGGRAVANTS }
end)

lib.callback.register('spc_police:jail', function(src, target, arts, mods)
    target = valid(src, target, P.JAIL_DIST); if not target then return { ok = false } end
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(P.STATION.x, P.STATION.y, P.STATION.z)) > P.STATION_RADIUS then
        return { ok = false, error = 'Leve o preso até o Batalhão.' }
    end
    if not core:GetState(target, 'handcuffed') then return { ok = false, error = 'O preso precisa estar algemado.' } end
    if type(arts) ~= 'table' then return { ok = false } end
    local s, err = convict(target, arts, mods, { officerCid = char(src).citizenid })
    if not s then return { ok = false, error = err == 'no_charges' and 'Escolha ao menos um artigo.' or err } end
    log('jail', { src = target, actor = src, charges = s.charges, months = s.months, fine = s.fine, att = s.attPct, agg = s.aggPct })
    return { ok = true, months = s.months, fine = s.fine, att = s.attPct, agg = s.aggPct }
end)

-- ===== prisão pedida por outro recurso (ex.: spc_zancudo). Spec: specs/policia-mdt.md §6.1 =====
local custody = {}           -- src → { cid, articles, reason, deadline }
local function countCops()
    local n = 0
    for _, id in ipairs(GetPlayers()) do if onDuty(tonumber(id)) then n = n + 1 end end
    return n
end

local function cleanCharges(opts)
    if type(opts) ~= 'table' or type(opts.articles) ~= 'table' then return nil end
    local out = {}
    for _, n in ipairs(opts.articles) do
        n = math.tointeger(tonumber(n))
        if n and IDX[n] then out[#out + 1] = n end
    end
    return #out > 0 and out or nil
end

local function clearCustody(src)
    local c = custody[src]
    custody[src] = nil
    if c then DeleteResourceKvp('custody:' .. c.cid) end
end

--- opts = { articles = {606}, reason = 'texto', months = n? (pena exata, no lugar da soma) }
local function arrest(src, opts)
    src = tonumber(src)
    local c, arts = src and char(src), cleanCharges(opts)
    if not c or not arts or jailed[src] or core:GetState(src, 'downed') then return false end
    local months
    if opts.months ~= nil then
        months = math.tointeger(tonumber(opts.months))
        if not months or months < 1 or months > P.MAX_MONTHS then return false end
    end
    local reason = tostring(opts.reason or ''):sub(1, 120)
    local s = convict(src, arts, {}, { officerCid = P.SYSTEM_OFFICER, months = months, reason = reason })
    if not s then return false end
    clearCustody(src)
    log('arrest_external', { src = src, citizenid = c.citizenid, charges = s.charges, months = s.months, fine = s.fine, reason = reason,
        resource = GetInvokingResource() })
    return true
end
exports('Arrest', arrest)
exports('CountOnDuty', countCops)
exports('GetStation', function() return { x = P.STATION.x, y = P.STATION.y, z = P.STATION.z } end)

--- Entrega o preso algemado na delegacia. Com policial jogador em serviço: avisa e espera; sem nenhum (ou se ninguém
--- atender no prazo): 15 meses na hora. Devolve 'custody', 'jailed' ou false. Nunca deixa o jogador no limbo.
exports('Deliver', function(src, opts)
    src = tonumber(src)
    local c, arts = src and char(src), cleanCharges(opts)
    if not c or not arts or jailed[src] or custody[src] or core:GetState(src, 'downed') then return false end
    local reason = tostring(opts.reason or ''):sub(1, 120)
    if countCops() == 0 then
        return arrest(src, { articles = arts, reason = reason, months = P.AUTO_MONTHS }) and 'jailed' or false
    end
    custody[src] = { cid = c.citizenid, articles = arts, reason = reason, deadline = os.time() + P.CUSTODY_WAIT_S }
    SetResourceKvp('custody:' .. c.citizenid, json.encode({ articles = arts, reason = reason }))
    SetPlayerRoutingBucket(src, 0)
    local st = P.STATION
    SetEntityCoords(GetPlayerPed(src), st.x, st.y, st.z, false, false, false, false)
    core:SetState(src, 'escortedBy', nil)
    core:SetState(src, 'handcuffed', true)
    TriggerClientEvent('spc_police:cuffed', src, true, 0)
    notify(src, 'Você foi entregue na delegacia. Aguarde a polícia.', 'warning')
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if onDuty(id) then
            notify(id, ('Preso entregue no Batalhão: %s. Artigos %s. %s'):format(nameOf(c), table.concat(arts, ', '), reason), 'warning')
        end
    end
    log('custody', { src = src, citizenid = c.citizenid, charges = arts, reason = reason })
    return 'custody'
end)

function SPCPoliceCustodyTick(now)
    for src, cu in pairs(custody) do
        if not char(src) then custody[src] = nil else
            local step = P.custodyStep(cu, now, countCops(), { jailed = jailed[src] ~= nil, handcuffed = core:GetState(src, 'handcuffed') })
            if step == 'done' then clearCustody(src)
            elseif step == 'auto' and not core:GetState(src, 'downed') then
                if not arrest(src, { articles = cu.articles, reason = cu.reason, months = P.AUTO_MONTHS }) then
                    -- não pode ficar algemado para sempre: solta e deixa o erro no log
                    clearCustody(src)
                    core:SetState(src, 'handcuffed', false)
                    TriggerClientEvent('spc_police:cuffed', src, false, 0)
                    log('custody_failed', { src = src, citizenid = cu.cid }, 'error')
                end
            end
        end
    end
end
CreateThread(function() while true do Wait(5000) SPCPoliceCustodyTick(os.time()) end end)

-- trabalho no presídio (reduz a pena)
lib.callback.register('spc_police:jailWorkStart', function(src)
    if not jailed[src] then return nil end
    local w = jailWork[src] or { original = jailed[src], reduced = 0 }
    jailWork[src] = w
    if not P.workReduce(jailed[src], w.original, w.reduced) then return { done = true } end
    w.spot = math.random(1, #P.WORK_SPOTS)
    w.startedAt = nil
    return { spot = w.spot }
end)
lib.callback.register('spc_police:jailWork', function(src, phase)
    local w = jailWork[src]
    if not jailed[src] or not w or not w.spot then return { ok = false } end
    local s = P.WORK_SPOTS[w.spot]
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(s.x, s.y, s.z)) > 3.0 then return { ok = false } end
    if phase == 'start' then w.startedAt = os.time() return { ok = true } end
    if not w.startedAt or os.time() - w.startedAt < P.WORK_SECS - 1 then return { ok = false } end
    w.startedAt, w.spot = nil, nil
    local left, reduced = P.workReduce(jailed[src], w.original, w.reduced)
    if not left then return { ok = false, done = true } end
    jailed[src], w.reduced = left, reduced
    local c = char(src)
    if c then SetResourceKvp('jailwork:' .. c.citizenid, json.encode({ original = w.original, reduced = w.reduced })) end
    if c then MySQL.update('UPDATE characters SET jail_minutes = ? WHERE citizenid = ?', { left, c.citizenid }) end
    TriggerClientEvent('spc_police:jailed', src, left)
    log('jail_work', { src = src, left = left, reduced = reduced })
    return { ok = true, left = left }
end)

CreateThread(function()
    while true do
        Wait(60000)
        for src, left in pairs(jailed) do
            local c = char(src)
            if not c then jailed[src] = nil else
                left = left - 1
                if left <= 0 then release(src) else
                    jailed[src] = left
                    MySQL.update('UPDATE characters SET jail_minutes = ? WHERE citizenid = ?', { left, c.citizenid })
                    TriggerClientEvent('spc_police:jailed', src, left)
                end
            end
        end
    end
end)

-- fuga
CreateThread(function()
    while true do
        Wait(5000)
        for src in pairs(jailed) do
            local ped = GetPlayerPed(src)
            if ped ~= 0 then
                local c = GetEntityCoords(ped)
                if P.escaped({ x = c.x, y = c.y }) then
                    local y = P.PRISON.yard
                    SetEntityCoords(ped, y.x, y.y, y.z, false, false, false, false)
                    notify(src, 'Você não pode sair do presídio.', 'error')
                    log('escape_attempt', { src = src }, 'warn')
                end
            end
        end
    end
end)

AddEventHandler('spc_core:server:characterLoaded', function(src, citizenid)
    CreateThread(function()
        Wait(4000)
        local m = tonumber(MySQL.scalar.await('SELECT jail_minutes FROM characters WHERE citizenid = ?', { citizenid })) or 0
        if m > 0 then sendToJail(src, m); notify(src, ('Você ainda tem %d min de pena.'):format(m), 'warning') end
        -- saiu do jogo esperando a polícia na delegacia: a prisão automática vale ao voltar
        local cu = json.decode(GetResourceKvpString('custody:' .. citizenid) or 'null')
        if type(cu) == 'table' and cu.articles then
            DeleteResourceKvp('custody:' .. citizenid)
            if m <= 0 then arrest(src, { articles = cu.articles, reason = cu.reason, months = P.AUTO_MONTHS }) end
        end
        if cuffedLeft[citizenid] then
            cuffedLeft[citizenid] = nil
            log('cuffed_disconnect', { src = src, citizenid = citizenid }, 'warn')
        end
    end)
end)

AddEventHandler('playerDropped', function()
    local src = source
    local c = char(src)
    if c and core:GetState(src, 'handcuffed') then cuffedLeft[c.citizenid] = true; log('cuffed_drop', { src = src, citizenid = c.citizenid }, 'warn') end
    jailed[src] = nil
    jailWork[src] = nil
    custody[src] = nil   -- o KVP fica: a prisão automática espera a volta
end)

-- ===== MDT =====
lib.callback.register('spc_police:mdtPerson', function(src, query)
    if not onDuty(src) or type(query) ~= 'string' or #query < 3 or #query > 40 then return nil end
    local like = '%' .. query:gsub('[%%_]', '') .. '%'
    local rows = MySQL.query.await([[SELECT citizenid, first_name, last_name, DATE_FORMAT(birthdate, '%d/%m/%Y') AS birth, rg, phone_number, jail_minutes
        FROM characters WHERE deleted_at IS NULL AND (CONCAT(first_name, ' ', last_name) LIKE ? OR rg = ? OR phone_number = ?) LIMIT 10]],
        { like, query, query }) or {}
    for _, r in ipairs(rows) do
        r.fines = MySQL.query.await([[SELECT reason, amount, DATE_FORMAT(created_at, '%d/%m %H:%i') AS at FROM fines
            WHERE citizenid = ? AND paid_at IS NULL ORDER BY id DESC LIMIT 10]], { r.citizenid }) or {}
        r.records = MySQL.query.await([[SELECT charges, sentence_months, DATE_FORMAT(created_at, '%d/%m/%Y') AS at FROM criminal_records
            WHERE citizenid = ? ORDER BY id DESC LIMIT 10]], { r.citizenid }) or {}
        r.vehicles = MySQL.query.await([[SELECT v.plate, v.model, v.state FROM vehicles v JOIN characters c ON v.owner_type = 'character' AND v.owner_id = c.id
            WHERE c.citizenid = ?]], { r.citizenid }) or {}
    end
    log('mdt_person', { actor = src, query = query })
    return rows
end)

lib.callback.register('spc_police:mdtPlate', function(src, plate)
    if not onDuty(src) or type(plate) ~= 'string' or #plate < 3 or #plate > 8 then return nil end
    log('mdt_plate', { actor = src, plate = plate })
    return MySQL.single.await([[SELECT v.plate, v.model, v.state, v.stolen, c.first_name, c.last_name, c.rg FROM vehicles v
        LEFT JOIN characters c ON v.owner_type = 'character' AND v.owner_id = c.id WHERE v.plate = ?]], { (plate:upper():gsub('%s', '')) })
end)
