-- Interrogatório (spec §13): individual, 3 noites de 4 min. Cada noite: cena visível com o interrogador
-- (alienígena ou humano, conforme o captor) e as perguntas em legenda; depois, tortura em tela preta só com áudio.
-- Resgate de R$ 100.000 a qualquer momento. Sem pagar, morre no fim da 3ª noite (não é permanente).
local Z, Cfg, S = SPCZ.Core, SPCZ.Config, SPCZ.S
local state = SPCZ.State
local core = exports.spc_core
local IC = Cfg.Interrogation

local I = {}

-- Instância da sala: tabela única do spc_core (SPC.Buckets, specs/spc_core.md §8.1); sem ela, a mesma faixa 400000 + src
function I.bucketOf(src)
    if SPC and SPC.Buckets and SPC.Buckets.zancudo then return SPC.Buckets.zancudo(src) end
    return IC.BucketBase + src
end
SPCZ.Interrogation = I

local function payload(cap, fresh)
    local t = S.now()
    return {
        by = cap.by, interrogator = Z.interrogator(cap.by), model = IC.Interrogators[Z.interrogator(cap.by)],
        night = cap.night, nights = Cfg.Nights, fresh = fresh,
        phase = Z.nightPhase(cap.nightStartedAt, t, IC),
        sceneMsLeft = math.max(0, IC.SceneMs - (t - cap.nightStartedAt)),
        questions = Z.questionsFor(cap.night, IC.Questions, IC.QuestionsPerNight), questionMs = IC.QuestionMs,
        session = Z.sessionFor(cap.night, Cfg.Texts.Sessions),
        msLeft = math.max(0, cap.endsAt - t), ransom = Cfg.RansomReais,
        ransomNoticeMs = IC.RansomNoticeMs, ransomHoldMs = IC.RansomHoldMs,
    }
end

local function enterRoom(src, cap, fresh)
    S.savePosition(src, Cfg.ReleasePoint) -- sala: grava a estrada fora do portão (a captura é retomada pelo banco)
    SetPlayerRoutingBucket(src, I.bucketOf(src))
    S.teleport(src, IC.Room)
    Player(src).state:set('zancudoCaptured', true, true)
    TriggerClientEvent('spc_zancudo:client:interrogation', src, payload(cap, fresh))
end

function I.start(src, by)
    local c = S.character(src)
    if not c then return { ok = false, error = 'not_loaded' } end
    if state.captures[src] then return { ok = false, error = 'busy' } end
    local id = S.db(MySQL.insert.await, 'INSERT INTO zancudo_captures (character_id, captured_by, night_started_at) VALUES (?, ?, NOW())', { c.id, by })
    local t = S.now()
    local st = Z.startInterrogation(t, Cfg, 1)
    local cap = { id = id, characterId = c.id, by = by, night = st.night, endsAt = st.endsAt, nightStartedAt = t, status = 'active' }
    state.captures[src] = cap
    S.log('captured', { src = src, by = by, captureId = id }, 'warn')
    enterRoom(src, cap, true)
    return { ok = true }
end

--- Encerra no banco e devolve o jogador ao mundo, SEMPRE limpando tela, áudio e controles antes de qualquer outra coisa.
function I.finish(src, status, destination)
    local cap = state.captures[src]
    if not cap then return false end
    state.captures[src] = nil
    S.db(MySQL.update.await, 'UPDATE zancudo_captures SET status = ?, night = ?, ended_at = NOW() WHERE id = ?', { status, cap.night, cap.id })
    SetPlayerRoutingBucket(src, 0)
    S.teleport(src, destination)
    S.leaveInterior(src, destination) -- já está fora: grava o destino agora e limpa a posição de saída
    Player(src).state:set('zancudoCaptured', false, true)
    TriggerClientEvent('spc_zancudo:client:interrogationEnd', src, status)
    S.log('capture_end', { src = src, captureId = cap.id, status = status, night = cap.night }, status == 'died' and 'warn' or 'info')
    return true
end

function I.payRansom(src)
    local cap = state.captures[src]
    if not cap or not S.character(src) then return { ok = false, error = 'not_captured' } end
    local ok, res = core:Charge(src, Z.ransomCents(Cfg), 'SINK_FEE', 'zancudo.ransom', { type = 'zancudo_capture', id = cap.id })
    if not ok then return { ok = false, error = res } end
    I.finish(src, 'paid', Cfg.ReleasePoint)
    S.notify(src, 'Tiraram o saco da sua cabeça. Você está na estrada e não lembra de nada.', 'inform')
    return { ok = true, txId = res.txId }
end

--- Morte ao fim da 3ª noite: encerra → instância 0 → fora da base → tela limpa (no finish) → estado caído do spc_ems.
function I.died(src)
    if not I.finish(src, 'died', Cfg.ReleasePoint) then return end
    if S.started('spc_ems') then
        local ok, r = pcall(function() return exports.spc_ems:Down(src, 'zancudo') end)
        if not ok or not r then S.log('down_failed', { src = src }, 'warn') end
    else
        TriggerClientEvent('spc_zancudo:client:wakeHospital', src)
    end
end

function I.tick()
    local t = S.now()
    for src, cap in pairs(state.captures) do
        local phase = Z.nightPhase(cap.nightStartedAt, t, IC)
        if phase ~= cap.phase then
            cap.phase = phase
            S.db(MySQL.update.await, 'UPDATE zancudo_captures SET phase = ? WHERE id = ?', { phase, cap.id })
            if phase == 'torture' then TriggerClientEvent('spc_zancudo:client:torture', src, payload(cap, false)) end
        end
        local st, event = Z.advance(cap, t, Cfg)
        if event == 'night' then
            cap.night, cap.endsAt, cap.nightStartedAt, cap.phase = st.night, st.endsAt, t, 'scene'
            S.db(MySQL.update.await, "UPDATE zancudo_captures SET night = ?, night_started_at = NOW(), phase = 'scene' WHERE id = ?", { cap.night, cap.id })
            TriggerClientEvent('spc_zancudo:client:night', src, payload(cap, false))
            if S.started('spc_needs') then exports.spc_needs:AddStress(src, 30, 'zancudo_night') end
        elseif event == 'died' then
            I.died(src)
        end
    end
end

--- Reentrada: quem desconectou capturado volta para a sala na noite em que parou (a noite recomeça com a cena).
function I.resume(src, characterId)
    local row = S.db(MySQL.single.await, "SELECT id, captured_by, night FROM zancudo_captures WHERE character_id = ? AND status = 'active' ORDER BY id DESC LIMIT 1", { characterId })
    if not row then return false end
    local t = S.now()
    local st = Z.startInterrogation(t, Cfg, tonumber(row.night))
    local cap = { id = tonumber(row.id), characterId = characterId, by = row.captured_by, night = st.night, endsAt = st.endsAt,
        nightStartedAt = t, phase = 'scene', status = 'active' }
    state.captures[src] = cap
    S.db(MySQL.update.await, "UPDATE zancudo_captures SET night_started_at = NOW(), phase = 'scene' WHERE id = ?", { cap.id })
    S.log('capture_resume', { src = src, captureId = cap.id, night = cap.night })
    enterRoom(src, cap, false)
    return true
end
