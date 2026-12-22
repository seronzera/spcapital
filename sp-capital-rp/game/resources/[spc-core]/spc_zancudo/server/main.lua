-- Servidor do Projeto ET: valida tudo o que vem do cliente e decide alarme, perseguição, captura,
-- interrogatório, resgate e pistas. Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md
local Z, Cfg = SPCZ.Core, SPCZ.Config
local core = exports.spc_core
local bind = SPC.Util.bindNulls

local state = {
    lastAlarmAt = nil,
    lastFuneralAt = nil,
    deadSoldiers = {}, -- índice → horário de volta
    chases = {},       -- src → { startedAt, heldMs, lastCheck }
    captures = {},     -- src → { id, characterId, by, night, endsAt, status }
    underground = {},  -- src → true
    lastReport = {},   -- src → último aviso de morte de soldado
}
SPCZ.State = state

local function now() return GetGameTimer() end
local function db(fn, sql, p) return fn(bind(sql, p)) end
local function log(action, data, level)
    if GetResourceState('spc_logs') == 'started' then exports.spc_logs:Log('zancudo', action, data, level) end
end
local function notify(src, msg, kind)
    TriggerClientEvent('ox_lib:notify', src, { title = 'Fort Zancudo', description = msg, type = kind or 'inform' })
end
local function posOf(src) return GetEntityCoords(GetPlayerPed(src)) end
local function character(src)
    local p = core:GetPlayer(src)
    return p and p.character or nil
end
local function teleport(src, c)
    SetEntityCoords(GetPlayerPed(src), c.x, c.y, c.z, false, false, false, false)
    if c.h then SetEntityHeading(GetPlayerPed(src), c.h) end
end
local function countChases()
    local n = 0
    for _ in pairs(state.chases) do n = n + 1 end
    return n
end

---------------------------------------------------------------------------
-- Pistas
---------------------------------------------------------------------------
function SPCZ.findClue(src, clueId)
    local c = character(src)
    if not c then return { ok = false, error = 'not_loaded' } end
    local clue = type(clueId) == 'string' and Cfg.Clues[clueId]
    if not clue then return { ok = false, error = 'invalid_clue' } end
    if not Z.near(posOf(src), clue.coords, 3.0) then return { ok = false, error = 'too_far' } end

    local before = tonumber(db(MySQL.scalar.await, 'SELECT COUNT(*) FROM zancudo_clues WHERE character_id = ?', { c.id })) or 0
    local added = db(MySQL.update.await, 'INSERT IGNORE INTO zancudo_clues (character_id, clue_id) VALUES (?, ?)', { c.id, clueId })
    local after = before + ((tonumber(added) or 0) > 0 and 1 or 0)
    local total = 0
    for _ in pairs(Cfg.Clues) do total = total + 1 end
    if after > before then log('clue', { src = src, clue = clueId, found = after }) end
    return { ok = true, title = clue.title, text = clue.text, found = after, total = total,
        hint = Z.newHint(before, after, Cfg.ClueHints) }
end

---------------------------------------------------------------------------
-- Escotilha / subsolo
---------------------------------------------------------------------------
function SPCZ.enterHatch(src)
    if not character(src) then return { ok = false, error = 'not_loaded' } end
    if state.captures[src] then return { ok = false, error = 'busy' } end
    if not Z.near(posOf(src), Cfg.Hatch, Cfg.HatchRadius + 1.0) then return { ok = false, error = 'too_far' } end
    state.underground[src] = true
    Player(src).state:set('zancudoUnder', true, true)
    teleport(src, Cfg.Underground.Arrival)
    log('enter', { src = src })
    return { ok = true }
end

function SPCZ.exitLadder(src)
    if not state.underground[src] then return { ok = false, error = 'not_underground' } end
    if not Z.near(posOf(src), Cfg.Underground.Ladder, 3.0) then return { ok = false, error = 'too_far' } end
    state.underground[src] = nil
    Player(src).state:set('zancudoUnder', false, true)
    teleport(src, Cfg.Underground.Exit)
    return { ok = true }
end

---------------------------------------------------------------------------
-- Avistamento → alarme → perseguição
---------------------------------------------------------------------------
function SPCZ.spotted(src)
    if not character(src) then return { ok = false, error = 'not_loaded' } end
    if state.captures[src] or state.chases[src] then return { ok = false, error = 'busy' } end
    if not state.underground[src] and not Z.near(posOf(src), Cfg.Base, Cfg.NearBaseRadius) then
        return { ok = false, error = 'too_far' }
    end
    local t = now()
    local alarm = Z.canAlarm(t, state.lastAlarmAt, Cfg.Alarm.CooldownMs)
    if alarm then
        state.lastAlarmAt = t
        TriggerClientEvent('spc_zancudo:client:alarm', -1, Cfg.Alarm.SirenMs)
    end
    if countChases() >= Cfg.Chase.MaxSimultaneous then
        log('spotted', { src = src, alarm = alarm, chase = false })
        return { ok = true, alarm = alarm, chase = false }
    end
    state.chases[src] = { startedAt = t, heldMs = 0, lastCheck = t }
    Player(src).state:set('zancudoChased', true, true)
    TriggerClientEvent('spc_zancudo:client:chase', src, { underground = state.underground[src] == true, stars = Cfg.Chase.Stars })
    log('spotted', { src = src, alarm = alarm, chase = true }, 'warn')
    return { ok = true, alarm = alarm, chase = true }
end

local function endChase(src, reason)
    if not state.chases[src] then return end
    state.chases[src] = nil
    Player(src).state:set('zancudoChased', false, true)
    TriggerClientEvent('spc_zancudo:client:chaseEnd', src, reason)
    log('chase_end', { src = src, reason = reason })
end
SPCZ.endChase = endChase

--- Verificação periódica (servidor): fuga por distância ou fim do tempo.
function SPCZ.checkChases(deltaMs)
    local t = now()
    for src, ch in pairs(state.chases) do
        local escaped = false
        if state.underground[src] then
            ch.heldMs = 0 -- o subsolo fica longe da base no mapa: lá embaixo não existe fuga por distância
        else
            ch.heldMs, escaped = Z.escapeProgress(posOf(src), Cfg.Base, Cfg.Chase, ch.heldMs, deltaMs)
        end
        if escaped then
            endChase(src, 'escaped')
            notify(src, 'Você despistou o Exército... por enquanto.', 'success')
        elseif Z.chaseExpired(ch.startedAt, t, Cfg.Chase) then
            endChase(src, 'timeout')
            notify(src, 'A perseguição perdeu o seu rastro.', 'inform')
        end
    end
end

---------------------------------------------------------------------------
-- Captura e interrogatório
---------------------------------------------------------------------------
local function enterRoom(src, cap, fresh)
    SetPlayerRoutingBucket(src, Cfg.Interrogation.BucketBase + src)
    teleport(src, Cfg.Interrogation.Room)
    Player(src).state:set('zancudoCaptured', true, true)
    TriggerClientEvent('spc_zancudo:client:interrogation', src, {
        by = cap.by, night = cap.night, nights = Cfg.Nights, fresh = fresh,
        session = Z.sessionFor(cap.night, Cfg.Texts.Sessions),
        msLeft = math.max(0, cap.endsAt - now()), ransom = Cfg.RansomReais,
    })
end

function SPCZ.capture(src, by)
    local c = character(src)
    if not c then return { ok = false, error = 'not_loaded' } end
    if not state.chases[src] then return { ok = false, error = 'not_chased' } end
    if not Z.validCaptor(by) then return { ok = false, error = 'invalid_captor' } end
    endChase(src, 'captured')
    state.underground[src] = nil
    Player(src).state:set('zancudoUnder', false, true)

    local id = db(MySQL.insert.await, 'INSERT INTO zancudo_captures (character_id, captured_by) VALUES (?, ?)', { c.id, by })
    local st = Z.startInterrogation(now(), Cfg, 1)
    local cap = { id = id, characterId = c.id, by = by, night = st.night, endsAt = st.endsAt, status = 'active' }
    state.captures[src] = cap
    log('captured', { src = src, by = by, captureId = id }, 'warn')
    enterRoom(src, cap, true)
    return { ok = true }
end

local function finish(src, status, destination)
    local cap = state.captures[src]
    if not cap then return end
    state.captures[src] = nil
    db(MySQL.update.await, 'UPDATE zancudo_captures SET status = ?, night = ?, ended_at = NOW() WHERE id = ?', { status, cap.night, cap.id })
    SetPlayerRoutingBucket(src, 0)
    Player(src).state:set('zancudoCaptured', false, true)
    teleport(src, destination)
    TriggerClientEvent('spc_zancudo:client:interrogationEnd', src, status)
    log('capture_end', { src = src, captureId = cap.id, status = status, night = cap.night }, status == 'died' and 'warn' or 'info')
end
SPCZ.finish = finish

function SPCZ.payRansom(src)
    local cap = state.captures[src]
    local c = character(src)
    if not cap or not c then return { ok = false, error = 'not_captured' } end
    local ok, res = core:Charge(src, Z.ransomCents(Cfg), 'SINK_FEE', 'zancudo.ransom', { type = 'zancudo_capture', id = cap.id })
    if not ok then return { ok = false, error = res } end
    finish(src, 'paid', Cfg.ReleasePoint)
    notify(src, 'Tiraram o saco da sua cabeça. Você está na estrada e não lembra de nada.', 'inform')
    return { ok = true, txId = res.txId }
end

local function died(src)
    finish(src, 'died', Cfg.HospitalPoint)
    if GetResourceState('spc_ems') == 'started' then
        exports.spc_ems:Kill(src, 'zancudo_interrogation')
    else
        TriggerClientEvent('spc_zancudo:client:wakeHospital', src)
    end
end

--- Verificação periódica do interrogatório (troca de noite e morte).
function SPCZ.checkCaptures()
    local t = now()
    for src, cap in pairs(state.captures) do
        local st, event = Z.advance(cap, t, Cfg)
        if event == 'night' then
            cap.night, cap.endsAt = st.night, st.endsAt
            db(MySQL.update.await, 'UPDATE zancudo_captures SET night = ? WHERE id = ?', { cap.night, cap.id })
            TriggerClientEvent('spc_zancudo:client:night', src, { night = cap.night, nights = Cfg.Nights,
                session = Z.sessionFor(cap.night, Cfg.Texts.Sessions), msLeft = cap.endsAt - t })
            if GetResourceState('spc_needs') == 'started' then exports.spc_needs:AddStress(src, 30, 'zancudo_night') end
        elseif event == 'died' then
            died(src)
        end
    end
end

-- Reentrada: quem desconectou capturado volta para a sala na noite em que parou
AddEventHandler('spc_core:server:characterLoaded', function(src)
    local c = character(src)
    if not c then return end
    local row = db(MySQL.single.await, "SELECT id, captured_by, night FROM zancudo_captures WHERE character_id = ? AND status = 'active' ORDER BY id DESC LIMIT 1", { c.id })
    if not row then return end
    local st = Z.startInterrogation(now(), Cfg, tonumber(row.night))
    local cap = { id = tonumber(row.id), characterId = c.id, by = row.captured_by, night = st.night, endsAt = st.endsAt, status = 'active' }
    state.captures[src] = cap
    log('capture_resume', { src = src, captureId = cap.id, night = cap.night })
    enterRoom(src, cap, false)
end)

---------------------------------------------------------------------------
-- Soldados mortos e funeral
---------------------------------------------------------------------------
function SPCZ.soldierKilled(src, index)
    index = math.tointeger(tonumber(index))
    if not index or index < 1 or index > #SPCZ.Soldiers then return { ok = false, error = 'invalid_soldier' } end
    local t = now()
    if state.lastReport[src] and t - state.lastReport[src] < Cfg.Funeral.ReportCooldownMs then return { ok = false, error = 'rate_limited' } end
    if not Z.near(posOf(src), Cfg.Base, Cfg.NearBaseRadius) then return { ok = false, error = 'too_far' } end
    if state.deadSoldiers[index] and state.deadSoldiers[index] > t then return { ok = false, error = 'already_dead' } end
    state.lastReport[src] = t
    state.deadSoldiers[index] = t + Cfg.Funeral.RespawnMs
    local funeral = Z.canAlarm(t, state.lastFuneralAt, Cfg.Funeral.CooldownMs)
    if funeral then state.lastFuneralAt = t end
    TriggerClientEvent('spc_zancudo:client:soldierDied', -1, index, funeral, Cfg.Funeral.RespawnMs)
    log('soldier_killed', { src = src, index = index, funeral = funeral })
    return { ok = true, funeral = funeral }
end

---------------------------------------------------------------------------
-- Callbacks, laços e staff
---------------------------------------------------------------------------
local limiter = SPC.RateLimit.new()
local function guarded(name, interval, fn)
    lib.callback.register('spc_zancudo:' .. name, function(src, ...)
        if not limiter:allow(src .. ':' .. name, interval, now()) then return { ok = false, error = 'rate_limited' } end
        return fn(src, ...)
    end)
end
guarded('clue', 1000, SPCZ.findClue)
guarded('enterHatch', 2000, SPCZ.enterHatch)
guarded('exitLadder', 2000, SPCZ.exitLadder)
guarded('spotted', 2000, SPCZ.spotted)
guarded('captured', 2000, SPCZ.capture)
guarded('payRansom', 3000, SPCZ.payRansom)
guarded('soldierKilled', 1000, SPCZ.soldierKilled)

-- Lista de soldados mortos para quem chega perto (sincroniza o estado local)
lib.callback.register('spc_zancudo:deadSoldiers', function()
    local t, out = now(), {}
    for idx, back in pairs(state.deadSoldiers) do if back > t then out[#out + 1] = idx end end
    return out
end)

CreateThread(function()
    local TICK = 2000
    while true do
        Wait(TICK)
        SPCZ.checkChases(TICK)
        SPCZ.checkCaptures()
    end
end)

RegisterCommand('zancudo', function(src, args)
    if args[1] ~= 'soltar' then return end
    if not core:HasPermission(src, 'players.revive') then return end
    local target = math.tointeger(tonumber(args[2]))
    if target and state.captures[target] then
        finish(target, 'escaped_staff', Cfg.ReleasePoint)
        log('staff_release', { src = target, actor = src })
    end
end, false)

AddEventHandler('playerDropped', function()
    local src = source
    state.chases[src], state.underground[src], state.lastReport[src] = nil, nil, nil
    state.captures[src] = nil -- a captura continua 'active' no banco e é retomada no próximo login
    limiter:clear(src .. ':')
end)
