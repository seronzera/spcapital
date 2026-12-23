-- Servidor do DETRAN: provas, CNH e multas. O gabarito fica só aqui. Spec: specs/detran-sistema.md §6
local D, Q = SPCDetran, SPCDetranQuestions
local core = exports.spc_core
local inv = exports.ox_inventory
local theory, practical, lastFail = {}, {}, {}

local function log(action, data, level) pcall(function() exports.spc_logs:Log('detran', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'DETRAN', description = msg, type = kind or 'inform' }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function nearTotem(src)
    return #(GetEntityCoords(GetPlayerPed(src)) - vector3(D.TOTEM.x, D.TOTEM.y, D.TOTEM.z)) <= D.TOTEM_RADIUS
end
local function moneyErr(e) return e == 'insufficient_funds' and 'Saldo insuficiente no banco.' or 'Pagamento não concluído.' end

local function licenses(cid)
    local out = {}
    for _, r in ipairs(MySQL.query.await('SELECT category, status, number FROM licenses WHERE citizenid = ?', { cid }) or {}) do
        out[r.category] = { status = r.status, number = r.number }
    end
    return out
end

exports('GetLicenses', licenses)
exports('GetOpenFines', function(cid)
    return MySQL.query.await([[SELECT id, reason, amount, DATE_FORMAT(created_at, '%d/%m %H:%i') AS at FROM fines
        WHERE citizenid = ? AND paid_at IS NULL ORDER BY id]], { cid }) or {}
end)
exports('HasLicense', function(src, cat)
    local c = char(src); if not c then return false end
    local l = licenses(c.citizenid)[cat]
    return l ~= nil and l.status == 'valid'
end)

-- ===== totem =====
lib.callback.register('spc_detran:status', function(src)
    local c = char(src); if not c then return nil end
    local fines = MySQL.query.await([[SELECT id, reason, amount, DATE_FORMAT(created_at, '%d/%m %H:%i') AS at FROM fines
        WHERE citizenid = ? AND paid_at IS NULL ORDER BY id]], { c.citizenid }) or {}
    return { licenses = licenses(c.citizenid), fines = fines }
end)

lib.callback.register('spc_detran:payFine', function(src, id)
    local c = char(src); if not c or not nearTotem(src) then return { ok = false } end
    local f = MySQL.single.await('SELECT id, amount FROM fines WHERE id = ? AND citizenid = ? AND paid_at IS NULL', { tonumber(id) or 0, c.citizenid })
    if not f then return { ok = false, error = 'Multa não encontrada.' } end
    local changed = MySQL.update.await('UPDATE fines SET paid_at = NOW() WHERE id = ? AND paid_at IS NULL', { f.id })
    if changed ~= 1 then return { ok = false } end
    local ok, err = core:Charge(src, tonumber(f.amount), 'SINK_FINE', 'fine.pay', { type = 'fine', id = tostring(f.id) })
    if not ok then MySQL.update.await('UPDATE fines SET paid_at = NULL WHERE id = ?', { f.id }) return { ok = false, error = moneyErr(err) } end
    log('fine_paid', { src = src, id = f.id, amount = f.amount })
    return { ok = true }
end)

-- ===== teórica =====
lib.callback.register('spc_detran:theoryStart', function(src, cat)
    local c = char(src); local def = D.CATEGORIES[cat]
    if not c or not def then return { ok = false } end
    if not nearTotem(src) then return { ok = false, error = 'Use o totem do DETRAN.' } end
    local l = licenses(c.citizenid)[cat]
    if l and l.status == 'valid' then return { ok = false, error = 'Você já tem essa categoria.' } end
    if l and l.status == 'theory' then return { ok = false, error = 'Você já passou na teórica: faça a prática.' } end
    local key = c.citizenid .. cat
    local retry = lastFail[key] ~= nil
    if retry and os.time() - lastFail[key] < D.THEORY_RETRY_S then
        return { ok = false, error = ('Nova tentativa em %d min.'):format(math.ceil((D.THEORY_RETRY_S - (os.time() - lastFail[key])) / 60)) }
    end
    local fee = retry and D.retryFee(cat) or def.fee
    local ok, err = core:Charge(src, fee, 'SINK_FEE', 'detran.exam', { type = 'license', id = cat })
    if not ok then return { ok = false, error = moneyErr(err) } end
    local items, sent = {}, {}
    for i, qi in ipairs(D.pick(D.THEORY_N, #Q, math.random)) do
        local perm = D.perm(#Q[qi].o, math.random)
        items[i] = { qi = qi, perm = perm }
        local opts = {}
        for k, orig in ipairs(perm) do opts[k] = Q[qi].o[orig] end
        sent[i] = { q = Q[qi].q, o = opts }
    end
    theory[src] = { cat = cat, items = items, at = os.time(), cid = c.citizenid }
    log('theory_start', { src = src, cat = cat, fee = fee })
    return { ok = true, questions = sent, fee = fee }
end)

lib.callback.register('spc_detran:theorySubmit', function(src, answers)
    local s = theory[src]; theory[src] = nil
    if not s then return { ok = false } end
    local took = os.time() - s.at
    local score = D.grade(Q, s.items, answers)
    local passed = score >= D.THEORY_PASS and took >= D.THEORY_MIN_S and took <= D.THEORY_MAX_S
    MySQL.insert('INSERT INTO driving_exams (citizenid, category, kind, passed, score) VALUES (?, ?, ?, ?, ?)', { s.cid, s.cat, 'theory', passed and 1 or 0, score })
    if passed then
        MySQL.insert.await([[INSERT INTO licenses (citizenid, category, status) VALUES (?, ?, 'theory')
            ON DUPLICATE KEY UPDATE status = 'theory']], { s.cid, s.cat })
        lastFail[s.cid .. s.cat] = nil
    else
        lastFail[s.cid .. s.cat] = os.time()
    end
    log('theory_done', { src = src, cat = s.cat, score = score, took = took, passed = passed })
    local why = (took < D.THEORY_MIN_S and 'Rápido demais (mínimo 1 minuto).') or (took > D.THEORY_MAX_S and 'Tempo esgotado.') or nil
    return { ok = true, passed = passed, score = score, need = D.THEORY_PASS, total = #s.items, why = why }
end)

-- ===== prática =====
local function endPractical(src, passed, reason)
    local s = practical[src]; if not s then return end
    practical[src] = nil
    if s.veh and DoesEntityExist(s.veh) then DeleteEntity(s.veh) end
    SetPlayerRoutingBucket(src, 0)
    local t = D.TOTEM
    SetEntityCoords(GetPlayerPed(src), t.x, t.y - 2.0, t.z, false, false, false, false)
    MySQL.insert('INSERT INTO driving_exams (citizenid, category, kind, passed, faults) VALUES (?, ?, ?, ?, ?)',
        { s.cid, s.cat, 'practical', passed and 1 or 0, json.encode(s.faults) })
    if passed then
        local number = D.licenseNumber(math.random)
        MySQL.update.await("UPDATE licenses SET status = 'valid', number = COALESCE(number, ?), issued_at = NOW() WHERE citizenid = ? AND category = ?", { number, s.cid, s.cat })
        local all = licenses(s.cid)
        local cats = {}
        for k, v in pairs(all) do if v.status == 'valid' then cats[#cats + 1] = k end end
        table.sort(cats)
        local c = char(src)
        local old = inv:Search(src, 'slots', 'driver_license') or {}
        for _, it in ipairs(old) do inv:RemoveItem(src, 'driver_license', 1, nil, it.slot) end
        inv:AddItem(src, 'driver_license', 1, { name = c and (c.firstName .. ' ' .. c.lastName) or '?', categories = table.concat(cats, ' '),
            number = all[s.cat].number or number, description = ('CNH · categorias %s · nº %s'):format(table.concat(cats, ' '), all[s.cat].number or number) })
        lastFail[s.cid .. s.cat .. 'p'] = nil
    else
        lastFail[s.cid .. s.cat .. 'p'] = true
    end
    TriggerClientEvent('spc_detran:practicalEnd', src, passed, reason, s.faults)
    log('practical_done', { src = src, cat = s.cat, passed = passed, reason = reason, faults = #s.faults })
end

lib.callback.register('spc_detran:practicalStart', function(src, cat, spot)
    local c = char(src); local def = D.CATEGORIES[cat]
    if not c or not def or practical[src] then return { ok = false } end
    if not nearTotem(src) then return { ok = false, error = 'Use o totem do DETRAN.' } end
    local l = licenses(c.citizenid)[cat]
    if not l or l.status ~= 'theory' then return { ok = false, error = 'Passe na prova teórica primeiro.' } end
    if type(spot) ~= 'table' or not tonumber(spot.x) then return { ok = false, error = 'Sem vaga na rua agora.' } end
    local pos = vector3(spot.x + 0.0, spot.y + 0.0, spot.z + 0.0)
    if #(pos - vector3(D.TOTEM.x, D.TOTEM.y, D.TOTEM.z)) > 90.0 then return { ok = false, error = 'Vaga longe demais.' } end
    if lastFail[c.citizenid .. cat .. 'p'] then
        local ok, err = core:Charge(src, D.retryFee(cat), 'SINK_FEE', 'detran.exam', { type = 'license', id = cat })
        if not ok then return { ok = false, error = moneyErr(err) } end
    end
    local bucket = SPC.Buckets.detran(src)
    SetPlayerRoutingBucket(src, bucket)
    SetRoutingBucketPopulationEnabled(bucket, false)
    local veh = CreateVehicleServerSetter(joaat(def.vehicle), def.vtype, pos.x, pos.y, pos.z, tonumber(spot.h) or 0.0)
    local t = GetGameTimer() + 5000
    while not DoesEntityExist(veh) and GetGameTimer() < t do Wait(0) end
    if not DoesEntityExist(veh) then SetPlayerRoutingBucket(src, 0) return { ok = false, error = 'Tente de novo.' } end
    SetEntityRoutingBucket(veh, bucket)
    SetVehicleNumberPlateText(veh, 'DETRAN')
    core:SetEntityState(veh, 'keys', { [c.citizenid] = true })
    core:SetEntityState(veh, 'fuel', 100.0)
    TaskWarpPedIntoVehicle(GetPlayerPed(src), veh, -1)
    practical[src] = { cat = cat, cid = c.citizenid, veh = veh, next = 1, faults = {}, at = os.time(), outSince = nil, lastSpeedFault = 0 }
    log('practical_start', { src = src, cat = cat })
    return { ok = true, netId = NetworkGetNetworkIdFromEntity(veh), route = D.ROUTE }
end)

RegisterNetEvent('spc_detran:checkpoint', function(i)
    local src = source
    local s = practical[src]; if not s or tonumber(i) ~= s.next then return end
    local p = D.ROUTE[s.next]
    if #(GetEntityCoords(GetPlayerPed(src)) - vector3(p.x, p.y, p.z)) > D.ROUTE_TOLERANCE then return end
    s.next = s.next + 1
    if s.next > #D.ROUTE then
        local ok = D.practicalPassed(s.faults)
        endPractical(src, ok, ok and 'Aprovado!' or 'Faltas demais.')
    else
        TriggerClientEvent('spc_detran:nextCheckpoint', src, s.next)
    end
end)

RegisterNetEvent('spc_detran:fault', function(kind)
    local src = source
    local s = practical[src]; if not s then return end
    if kind ~= 'collision' and kind ~= 'no_belt' then return end
    s.lastFault = s.lastFault or {}
    if os.time() - (s.lastFault[kind] or 0) < 10 then return end
    s.lastFault[kind] = os.time()
    s.faults[#s.faults + 1] = { kind = kind, grave = false }
    TriggerClientEvent('spc_detran:faultAdded', src, kind, false, #s.faults)
    if not D.practicalPassed(s.faults) then endPractical(src, false, 'Faltas demais.') end
end)

-- conferência do servidor a cada 2 s: velocidade, fora do carro, tempo
CreateThread(function()
    while true do
        Wait(2000)
        for src, s in pairs(practical) do
            local ped = GetPlayerPed(src)
            if ped == 0 or not DoesEntityExist(s.veh) then endPractical(src, false, 'Prova interrompida.') else
                if os.time() - s.at > D.PRACTICAL_MAX_S then endPractical(src, false, 'Tempo esgotado.') goto continue end
                if GetVehiclePedIsIn(ped, false) ~= s.veh then
                    s.outSince = s.outSince or os.time()
                    if os.time() - s.outSince > 10 then
                        s.faults[#s.faults + 1] = { kind = 'left_vehicle', grave = true }
                        endPractical(src, false, 'Você saiu do veículo.') goto continue
                    end
                else s.outSince = nil end
                local v = GetEntityVelocity(s.veh)
                local kmh = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) * 3.6
                local f = D.speedFault(kmh)
                if f and (f.grave or os.time() - s.lastSpeedFault > 8) then
                    s.lastSpeedFault = os.time()
                    s.faults[#s.faults + 1] = f
                    TriggerClientEvent('spc_detran:faultAdded', src, 'speeding', f.grave, #s.faults)
                    if not D.practicalPassed(s.faults) then endPractical(src, false, f.grave and 'Velocidade muito acima do limite.' or 'Faltas demais.') end
                end
            end
            ::continue::
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    theory[src] = nil
    local s = practical[src]
    if s then
        practical[src] = nil
        if s.veh and DoesEntityExist(s.veh) then DeleteEntity(s.veh) end
    end
end)
