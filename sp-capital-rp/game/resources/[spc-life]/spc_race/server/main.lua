-- Servidor das corridas legais v1: salas, largada, pontos conferidos, tempo, prêmio e recordes. Spec: specs/corrida.md
local R = SPCRace
local core = exports.spc_core
local races, playerRace, lobbies, editing = {}, {}, {}, {}
local nextId = 0
local tracks = {}

local function log(action, data, level) pcall(function() exports.spc_logs:Log('race', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Clube de Corrida', description = msg, type = kind or 'inform' }) end
local function char(src) local p = core:GetPlayer(src) return p and p.character end
local function nearClub(src) return #(GetEntityCoords(GetPlayerPed(src)) - vector3(R.CLUB.x, R.CLUB.y, R.CLUB.z)) <= R.CLUB_RADIUS end
local function moneyErr(e) return e == 'insufficient_funds' and 'Saldo insuficiente no banco.' or 'Pagamento não concluído.' end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- ===== pistas =====
local function loadTracks()
    tracks = {}
    for k, t in pairs(R.DEFAULT_TRACKS) do tracks[k] = t end
    local ok, saved = pcall(json.decode, GetResourceKvpString('tracks') or '{}')
    if ok and type(saved) == 'table' then
        for k, t in pairs(saved) do if t == false then tracks[k] = nil elseif R.validTrack(t) then tracks[k] = t end end
    end
end
local function saveTrack(key, t)
    local ok, saved = pcall(json.decode, GetResourceKvpString('tracks') or '{}')
    saved = ok and type(saved) == 'table' and saved or {}
    saved[key] = t
    SetResourceKvp('tracks', json.encode(saved))
    loadTracks()
end
loadTracks()

local function ranking(key)
    local ok, l = pcall(json.decode, GetResourceKvpString('rank:' .. key) or '[]')
    return ok and type(l) == 'table' and l or {}
end

-- ===== jogador na corrida =====
local function release(r, src)
    local p = r.players[src]
    if not p or p.released then return end
    p.released = true
    playerRace[src] = nil
    if p.veh and DoesEntityExist(p.veh) then DeleteEntity(p.veh) end
    if GetPlayerPing(src) > 0 then
        SetPlayerRoutingBucket(src, 0)
        SetEntityCoords(GetPlayerPed(src), R.CLUB.x, R.CLUB.y - 2.0, R.CLUB.z, false, false, false, false)
        TriggerClientEvent('spc_race:stop', src)
    end
end

local function running(r)
    for _, p in pairs(r.players) do if not p.finishMs and not p.dnf then return true end end
    return false
end

local function endRace(r)
    if r.state == 'done' then return end
    r.state = 'done'
    for src, p in pairs(r.players) do
        if not p.finishMs and not p.dnf then p.dnf = true log('dnf', { id = r.id, src = src, reason = 'time' }) end
        release(r, src)
    end
    local lines = {}
    if r.mode == 'paid' then
        local prizes = R.prizes(R.ENTRY_FEE * r.starters, r.starters)
        for place, src in ipairs(r.finishers) do
            local cents = prizes[place]
            if cents and cents > 0 then
                local ok = core:Pay(src, cents, 'MINT_EVENT', 'race.prize', { type = 'race', id = tostring(r.id) })
                log('prize', { id = r.id, src = src, place = place, cents = cents, ok = ok })
                if ok then notify(src, ('%dº lugar! Prêmio de R$ %d no banco.'):format(place, cents // 100), 'success') end
            end
        end
    end
    for place, src in ipairs(r.finishers) do
        lines[#lines + 1] = ('%dº %s — %s'):format(place, r.players[src].name, R.fmt(r.players[src].finishMs))
    end
    local text = #lines > 0 and table.concat(lines, ' · ') or 'Ninguém completou.'
    for src in pairs(r.players) do if GetPlayerPing(src) > 0 then notify(src, 'Resultado: ' .. text) end end
    races[r.id] = nil
end

local function dnf(r, src, reason)
    local p = r.players[src]
    if not p or p.finishMs or p.dnf then return end
    p.dnf = true
    log('dnf', { id = r.id, src = src, reason = reason })
    if GetPlayerPing(src) > 0 then notify(src, 'Você não completou a corrida.', 'error') end
    release(r, src)
    if not running(r) then endRace(r) end
end

local function finish(r, src)
    local p = r.players[src]
    p.finishMs = GetGameTimer() - r.startAt
    r.finishers[#r.finishers + 1] = src
    if not r.firstAt then r.firstAt = os.time() end
    local list, pos = R.addRanking(ranking(r.key), p.cid, p.name, p.finishMs)
    SetResourceKvp('rank:' .. r.key, json.encode(list))
    log('finish', { id = r.id, src = src, ms = p.finishMs, place = #r.finishers, rank = pos })
    notify(src, ('Chegada! %dº lugar em %s.'):format(#r.finishers, R.fmt(p.finishMs)), 'success')
    if pos == 1 then
        for _, s in ipairs(GetPlayers()) do
            s = tonumber(s)
            if nearClub(s) or r.players[s] then notify(s, ('🏁 Novo recorde na pista %s: %s (%s)!'):format(r.t.label, p.name, R.fmt(p.finishMs)), 'success') end
        end
    end
    release(r, src)
    if not running(r) then endRace(r) end
end

-- ===== largada =====
local function spawnCar(slot)
    for _, model in ipairs(R.MODELS) do
        local veh = CreateVehicleServerSetter(joaat(model), 'automobile', slot.x, slot.y, slot.z + 0.5, slot.h)
        local t = GetGameTimer() + 3000
        while not DoesEntityExist(veh) and GetGameTimer() < t do Wait(0) end
        if DoesEntityExist(veh) then return veh end
    end
end

local function startRace(r)
    r.state = 'starting'
    lobbies[r.key] = nil
    local list = {}
    for src in pairs(r.players) do list[#list + 1] = src end
    if r.mode == 'paid' then
        if #list < R.MIN_PLAYERS then
            for _, src in ipairs(list) do playerRace[src] = nil notify(src, 'Sala cancelada: precisa de pelo menos 2 pilotos. Nada foi cobrado.', 'error') end
            races[r.id] = nil
            return
        end
        local paid = {}
        for _, src in ipairs(list) do
            local ok, res = core:Charge(src, R.ENTRY_FEE, 'SINK_FEE', 'race.entry', { type = 'race', id = tostring(r.id) })
            if ok then paid[#paid + 1] = { src = src, txId = res.txId } r.players[src].txId = res.txId else
                r.players[src] = nil playerRace[src] = nil
                notify(src, 'Inscrição não paga: ' .. moneyErr(res), 'error')
            end
        end
        if #paid < R.MIN_PLAYERS then
            for _, e in ipairs(paid) do
                local src = e.src
                local ok, err = core:Pay(src, R.ENTRY_FEE, 'SINK_FEE', 'race.refund', { type = 'tx', id = e.txId })
                if not ok then log('refund_failed', { id = r.id, src = src, txId = e.txId, err = err }, 'error') end
                r.players[src] = nil playerRace[src] = nil
                notify(src, 'Corrida cancelada: faltaram pilotos. Inscrição devolvida.', 'error')
            end
            races[r.id] = nil
            return
        end
        list = paid
    end
    r.starters = #list
    local bucket = SPC.Buckets.race(r.id)
    SetRoutingBucketPopulationEnabled(bucket, false)
    for i, src in ipairs(list) do
        local slot = R.gridSlot(r.t.start, i)
        local ped = GetPlayerPed(src)
        SetPlayerRoutingBucket(src, bucket)
        SetEntityCoords(ped, slot.x, slot.y, slot.z, false, false, false, false)
        local veh = spawnCar(slot)
        local p = r.players[src]
        if not veh then
            p.dnf = true release(r, src)
            -- sem carro não houve corrida: a inscrição (ou o treino) volta
            local fee = r.mode == 'paid' and R.ENTRY_FEE or R.PRACTICE_FEE
            local back = p.txId and core:Pay(src, fee, 'SINK_FEE', 'race.refund', { type = 'tx', id = p.txId })
            if not back then log('refund_failed', { id = r.id, src = src, txId = p.txId }, 'error') end
            notify(src, back and 'Não foi possível criar o carro. O valor pago voltou para sua conta.' or 'Não foi possível criar o carro. Chame a staff.', 'error')
        else
            SetEntityRoutingBucket(veh, bucket)
            SetVehicleNumberPlateText(veh, ('CLUBE%02d'):format(i))
            core:SetEntityState(veh, 'keys', { [p.cid] = true })
            core:SetEntityState(veh, 'fuel', 100.0)
            Wait(300)
            TaskWarpPedIntoVehicle(ped, veh, -1)
            p.veh = veh
        end
    end
    r.startAt = GetGameTimer() + R.COUNTDOWN_MS
    r.startedOs = os.time()
    r.state = 'run'
    for src, p in pairs(r.players) do
        if not p.dnf then
            p.progress, p.lastAt, p.lastPos = 0, r.startAt, vector3(r.t.start.x, r.t.start.y, r.t.start.z)
            TriggerClientEvent('spc_race:start', src, { id = r.id, label = r.t.label, laps = r.t.laps, cps = r.t.cps,
                countdown = R.COUNTDOWN_MS, netId = p.veh and NetworkGetNetworkIdFromEntity(p.veh) })
        end
    end
    log('start', { id = r.id, track = r.key, mode = r.mode, n = r.starters })
    if not running(r) then endRace(r) end
end

local function newRace(key, mode)
    nextId = nextId + 1
    local r = { id = nextId, key = key, t = tracks[key], mode = mode, state = 'lobby', opens = os.time(), players = {}, finishers = {} }
    races[r.id] = r
    return r
end

local function addPlayer(r, src, c)
    r.players[src] = { cid = c.citizenid, name = c.firstName .. ' ' .. c.lastName }
    playerRace[src] = r.id
end

-- ===== menu =====
lib.callback.register('spc_race:menu', function(src)
    local list = {}
    for k, t in pairs(tracks) do
        local lob = lobbies[k] and races[lobbies[k]]
        list[#list + 1] = { key = k, label = t.label, laps = t.laps, cps = #t.cps, lobby = lob and count(lob.players) or 0 }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return { tracks = list, inRace = playerRace[src] ~= nil, practiceFee = R.PRACTICE_FEE, entryFee = R.ENTRY_FEE }
end)

lib.callback.register('spc_race:practice', function(src, key)
    local c = char(src)
    if not c or not tracks[key] or playerRace[src] then return { ok = false, error = 'Você já está numa corrida.' } end
    if not nearClub(src) then return { ok = false, error = 'Vá até o Clube de Corrida.' } end
    local ok, err = core:Charge(src, R.PRACTICE_FEE, 'SINK_FEE', 'race.practice', { type = 'track', id = key })
    if not ok then return { ok = false, error = moneyErr(err) } end
    local r = newRace(key, 'practice')
    addPlayer(r, src, c)
    r.players[src].txId = err and err.txId
    CreateThread(function() startRace(r) end)
    return { ok = true }
end)

lib.callback.register('spc_race:join', function(src, key)
    local c = char(src)
    if not c or not tracks[key] then return { ok = false } end
    if playerRace[src] then return { ok = false, error = 'Você já está numa sala ou corrida.' } end
    if not nearClub(src) then return { ok = false, error = 'Vá até o Clube de Corrida.' } end
    local r = lobbies[key] and races[lobbies[key]]
    if not r then r = newRace(key, 'paid') lobbies[key] = r.id end
    addPlayer(r, src, c)
    local n = count(r.players)
    for s in pairs(r.players) do notify(s, ('Sala %s: %d piloto(s). Largada em até %d s.'):format(r.t.label, n, math.max(0, R.LOBBY_S - (os.time() - r.opens)))) end
    if n >= R.MAX_PLAYERS then CreateThread(function() startRace(r) end) end
    return { ok = true }
end)

lib.callback.register('spc_race:leaveLobby', function(src)
    local r = playerRace[src] and races[playerRace[src]]
    if not r or r.state ~= 'lobby' then return { ok = false } end
    r.players[src] = nil
    playerRace[src] = nil
    if count(r.players) == 0 then races[r.id] = nil lobbies[r.key] = nil end
    return { ok = true }
end)

lib.callback.register('spc_race:records', function(_, key)
    if not tracks[key] then return nil end
    local out = {}
    for i, e in ipairs(ranking(key)) do out[i] = { name = e.name, time = R.fmt(e.ms) } end
    return { label = tracks[key].label, list = out }
end)

-- ===== pontos =====
RegisterNetEvent('spc_race:cp', function(id, progress)
    local src = source
    local r = races[tonumber(id) or -1]
    if not r or r.state ~= 'run' or playerRace[src] ~= r.id then return end
    local p = r.players[src]
    if not p or p.finishMs or p.dnf or tonumber(progress) ~= p.progress + 1 then return end
    local now = GetGameTimer()
    if now < r.startAt then return end
    local cp = r.t.cps[R.target(r.t, p.progress)]
    local v = vector3(cp.x, cp.y, cp.z)
    local pos = GetEntityCoords(GetPlayerPed(src))
    if #(pos - v) > R.CP_RADIUS then return log('reject', { id = r.id, src = src, why = 'far', dist = #(pos - v) }, 'warn') end
    if not R.plausible(#(v - p.lastPos), now - p.lastAt) then
        return log('reject', { id = r.id, src = src, why = 'too_fast', dist = #(v - p.lastPos), dt = now - p.lastAt }, 'warn')
    end
    p.progress, p.lastAt, p.lastPos = p.progress + 1, now, v
    if p.progress >= R.total(r.t) then finish(r, src) else TriggerClientEvent('spc_race:next', src, p.progress) end
end)

-- ===== vigia: salas, tempo, fora do carro =====
CreateThread(function()
    while true do
        Wait(1000)
        for _, r in pairs(races) do
            if r.state == 'lobby' and os.time() - r.opens >= R.LOBBY_S then
                CreateThread(function() startRace(r) end)
                r.state = 'starting'
            elseif r.state == 'run' then
                if os.time() - r.startedOs > R.MAX_RACE_S or (r.firstAt and os.time() - r.firstAt > R.AFTER_FIRST_S) then
                    endRace(r)
                else
                    for src, p in pairs(r.players) do
                        if not p.finishMs and not p.dnf then
                            local ped = GetPlayerPed(src)
                            if ped == 0 or not p.veh or not DoesEntityExist(p.veh) then dnf(r, src, 'gone')
                            elseif GetVehiclePedIsIn(ped, false) ~= p.veh then
                                p.outSince = p.outSince or os.time()
                                if os.time() - p.outSince > 15 then dnf(r, src, 'left_vehicle') end
                            else p.outSince = nil end
                        end
                    end
                end
            end
        end
    end
end)

local function quit(src, reason)
    local r = playerRace[src] and races[playerRace[src]]
    if not r then return end
    if r.state == 'lobby' then
        r.players[src] = nil playerRace[src] = nil
        if count(r.players) == 0 then races[r.id] = nil lobbies[r.key] = nil end
    elseif r.state == 'run' then dnf(r, src, reason) end
end
AddEventHandler('playerDropped', function() quit(source, 'dropped') end)
lib.addCommand('abandonar', { help = 'Sai da corrida ou da sala' }, function(src) quit(src, 'quit') end)

-- ===== staff: pistas =====
lib.addCommand('pista', {
    help = 'Pistas de corrida (staff): nova <nome> <voltas> · ponto · salvar · cancelar · remover <nome> · lista',
    params = { { name = 'acao', type = 'string' }, { name = 'nome', type = 'string', optional = true }, { name = 'voltas', type = 'number', optional = true } },
}, function(src, args)
    if not core:HasPermission(src, 'server.announce') then return notify(src, 'Sem permissão.', 'error') end
    local ped = GetPlayerPed(src)
    local v = GetEntityCoords(ped)
    local a = args.acao
    if a == 'nova' then
        local key = R.slug(args.nome)
        if not key then return notify(src, 'Nome inválido (2 a 20 letras/números).', 'error') end
        editing[src] = { key = key, t = { label = args.nome, laps = math.max(1, math.min(5, math.floor(args.voltas or 1))),
            start = { x = v.x, y = v.y, z = v.z, h = GetEntityHeading(ped) }, cps = {} } }
        notify(src, 'Largada marcada aqui. Vá até cada ponto e use /pista ponto. No fim, /pista salvar.')
    elseif a == 'ponto' then
        local e = editing[src]
        if not e then return notify(src, 'Comece com /pista nova.', 'error') end
        if #e.t.cps >= 30 then return notify(src, 'Máximo de 30 pontos.', 'error') end
        e.t.cps[#e.t.cps + 1] = { x = v.x, y = v.y, z = v.z }
        notify(src, ('Ponto %d marcado.'):format(#e.t.cps))
    elseif a == 'salvar' then
        local e = editing[src]
        if not e or not R.validTrack(e.t) then return notify(src, 'Precisa de pelo menos 3 pontos.', 'error') end
        saveTrack(e.key, e.t)
        editing[src] = nil
        log('track_saved', { src = src, key = e.key, cps = #e.t.cps, laps = e.t.laps })
        pcall(function() exports.spc_admin:Audit(src, 'race_track_saved', e.key, nil, { cps = #e.t.cps, laps = e.t.laps }) end)
        notify(src, ('Pista "%s" salva (%d pontos, %d volta(s)).'):format(e.t.label, #e.t.cps, e.t.laps), 'success')
    elseif a == 'cancelar' then
        editing[src] = nil
        notify(src, 'Edição cancelada.')
    elseif a == 'remover' then
        local key = R.slug(args.nome)
        if not key or not tracks[key] then return notify(src, 'Pista não encontrada.', 'error') end
        saveTrack(key, false)
        log('track_removed', { src = src, key = key })
        pcall(function() exports.spc_admin:Audit(src, 'race_track_removed', key, nil, nil) end)
        notify(src, 'Pista removida.', 'success')
    elseif a == 'lista' then
        local names = {}
        for k, t in pairs(tracks) do names[#names + 1] = ('%s (%s, %d pts)'):format(t.label, k, #t.cps) end
        notify(src, #names > 0 and table.concat(names, ' · ') or 'Nenhuma pista.')
    else
        notify(src, 'Use: nova, ponto, salvar, cancelar, remover, lista.', 'error')
    end
end)
