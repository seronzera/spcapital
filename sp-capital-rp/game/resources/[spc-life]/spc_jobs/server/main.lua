-- Servidor dos empregos: sorteia destinos, confere e paga pelo ledger. Spec: specs/empregos.md
local J = SPCJobs
local core = exports.spc_core
local work = {}   -- src → { job, point, lastTask, session, veh, cid }

local function log(action, data, level) pcall(function() exports.spc_logs:Log('jobs', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Trabalho', description = msg, type = kind or 'inform' }) end
local function cidOf(src) local p = core:GetPlayer(src) return p and p.character and p.character.citizenid end

local function progress(cid)
    local rows = MySQL.query.await('SELECT job, xp, tasks, earned FROM job_progress WHERE citizenid = ?', { cid }) or {}
    local out = {}
    for _, r in ipairs(rows) do out[r.job] = { xp = tonumber(r.xp), tasks = tonumber(r.tasks), earned = tonumber(r.earned) } end
    return out
end

local function removeVehicle(w)
    if w and w.veh and DoesEntityExist(w.veh) then DeleteEntity(w.veh) end
    if w then w.veh = nil end
end

local function sendPoint(src, w)
    local p = J.POINTS[w.point]
    TriggerClientEvent('spc_jobs:point', src, w.job, w.point, p)
end

lib.callback.register('spc_jobs:info', function(src)
    local cid = cidOf(src); if not cid then return nil end
    local prog = progress(cid)
    local list = {}
    for id, def in pairs(J.JOBS) do
        local xp = prog[id] and prog[id].xp or 0
        list[#list + 1] = { id = id, label = def.label, level = J.level(xp), pay = J.pay(id, xp, 0), tasks = prog[id] and prog[id].tasks or 0 }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return { jobs = list, current = work[src] and work[src].job or nil, hasVehicle = work[src] and work[src].veh ~= nil }
end)

local function nearAgency(src, r)
    return #(GetEntityCoords(GetPlayerPed(src)) - vector3(J.AGENCY.x, J.AGENCY.y, J.AGENCY.z)) <= (r or 15.0)
end

lib.callback.register('spc_jobs:start', function(src, job)
    local cid = cidOf(src); local def = J.JOBS[job]
    if not cid or not def then return { ok = false } end
    if not nearAgency(src) then return { ok = false, error = 'Vá até a Agência de Empregos.' } end
    if work[src] then removeVehicle(work[src]) end
    local w = { job = job, cid = cid, point = J.nextPoint(nil, math.random) }
    work[src] = w
    Player(src).state:set('job', job, true)
    sendPoint(src, w)
    log('start', { src = src, job = job })
    return { ok = true }
end)

lib.callback.register('spc_jobs:stop', function(src)
    local w = work[src]; if not w then return { ok = false } end
    removeVehicle(w)
    work[src] = nil
    Player(src).state:set('job', nil, true)
    TriggerClientEvent('spc_jobs:point', src, nil)
    log('stop', { src = src, job = w.job })
    return { ok = true }
end)

lib.callback.register('spc_jobs:vehicle', function(src, spot)
    local w = work[src]; if not w then return { ok = false, error = 'Comece um emprego primeiro.' } end
    if w.veh and DoesEntityExist(w.veh) then return { ok = false, error = 'Você já tem um veículo de trabalho.' } end
    if type(spot) ~= 'table' or not tonumber(spot.x) or not tonumber(spot.y) or not tonumber(spot.z) then return { ok = false } end
    if not nearAgency(src, 20.0) then return { ok = false, error = 'Vá até a Agência de Empregos.' } end
    local pos = vector3(spot.x + 0.0, spot.y + 0.0, spot.z + 0.0)
    if #(pos - vector3(J.AGENCY.x, J.AGENCY.y, J.AGENCY.z)) > J.SPAWN_RADIUS then return { ok = false, error = 'Vaga longe demais.' } end
    local def = J.JOBS[w.job]
    local veh = CreateVehicleServerSetter(joaat(def.vehicle), def.vtype, pos.x, pos.y, pos.z, tonumber(spot.h) or 0.0)
    local t = GetGameTimer() + 5000
    while not DoesEntityExist(veh) and GetGameTimer() < t do Wait(0) end
    if not DoesEntityExist(veh) then return { ok = false, error = 'Não foi possível. Tente de novo.' } end
    SetEntityOrphanMode(veh, 2)
    SetVehicleNumberPlateText(veh, ('TRAB%04d'):format(src % 10000))
    local st = Entity(veh).state
    core:SetEntityState(veh, 'keys', { [w.cid] = true })
    core:SetEntityState(veh, 'fuel', 100.0)
    st:set('jobVehicle', w.job, true)
    w.veh = veh
    log('vehicle', { src = src, job = w.job })
    return { ok = true, netId = NetworkGetNetworkIdFromEntity(veh) }
end)

lib.callback.register('spc_jobs:task', function(src)
    local w = work[src]; if not w then return { ok = false } end
    local def = J.JOBS[w.job]
    local ped = GetPlayerPed(src)
    local pos = GetEntityCoords(ped)
    local p = J.POINTS[w.point]
    if #(pos - vector3(p.x, p.y, p.z)) > J.TASK_RADIUS then return { ok = false, error = 'Você não está no destino.' } end
    if def.needFoot and GetVehiclePedIsIn(ped, false) ~= 0 then return { ok = false, error = 'Desça do veículo para entregar.' } end
    if def.nearVehicle then
        if not w.veh or not DoesEntityExist(w.veh) then return { ok = false, error = 'Você precisa do caminhão de lixo (peça na Agência).' } end
        if #(GetEntityCoords(w.veh) - pos) > def.nearVehicle then return { ok = false, error = 'Traga o caminhão para perto.' } end
    end
    local now = os.time()
    if not J.gapOk(w.job, w.lastTask, now) then
        log('too_fast', { src = src, job = w.job, gap = now - (w.lastTask or 0) }, 'warn')
        return { ok = false, error = 'Rápido demais. Aguarde um pouco.' }
    end
    w.session = J.session(w.session, w.lastTask, now)
    local prog = progress(w.cid)[w.job] or { xp = 0 }
    local amount = J.pay(w.job, prog.xp, now - w.session)
    local ok, res = core:Pay(src, amount, 'MINT_SALARY', 'job.' .. w.job .. '.task', { type = 'job', id = w.job })
    if not ok then log('pay_failed', { src = src, job = w.job, err = res }, 'error') return { ok = false, error = 'Falha no pagamento. Tente de novo.' } end
    w.lastTask = now
    MySQL.update.await([[INSERT INTO job_progress (citizenid, job, xp, tasks, earned) VALUES (?, ?, ?, 1, ?)
        ON DUPLICATE KEY UPDATE xp = xp + VALUES(xp), tasks = tasks + 1, earned = earned + VALUES(earned)]], { w.cid, w.job, J.XP_PER_TASK, amount })
    local before, after = J.level(prog.xp), J.level(prog.xp + J.XP_PER_TASK)
    w.point = J.nextPoint(w.point, math.random)
    sendPoint(src, w)
    log('task', { src = src, job = w.job, amount = amount, txId = res and res.txId })
    return { ok = true, amount = amount, levelUp = after > before and after or nil }
end)

AddEventHandler('playerDropped', function()
    local w = work[source]
    if w then removeVehicle(w) end
    work[source] = nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, w in pairs(work) do removeVehicle(w) end
end)
