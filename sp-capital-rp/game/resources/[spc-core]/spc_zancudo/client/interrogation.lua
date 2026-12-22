-- Interrogatório (spec §13). Cada noite: 1) CENA visível com o interrogador (humano se o Exército capturou,
-- alienígena se foram eles) e perguntas em legenda; o jogador fica calado. 2) TORTURA em tela preta, só áudio,
-- com a legenda única "(tortura)". O resgate (segurar E por 2 s) vale o tempo todo.
-- Textos com natives do jogo; o áudio sai pela NUI (html/) e, se ela falhar, pelo plano B com sons nativos.
local U, Cfg = SPCZC.U, SPCZ.Config
local IC = Cfg.Interrogation
local room = nil          -- payload da noite atual (nil = fora da sala)
local phase = nil         -- 'scene' | 'torture'
local interrogator = nil
local actRunning = false
local nuiOk = nil         -- nil = página ainda não avisou; true = pronta; false = plano B
local noticeUntil = 0
local feedback, feedbackUntil = nil, 0

local SCREAMS, GROANS = { 6, 7, 8 }, { 1, 4, 5 } -- ids de dor do GTA (validar no jogo, spec §17)
local function rnd(a, b) return a + math.random() * (b - a) end
local function brl(v) return ('R$ %s'):format(tostring(v):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')) end
local function scream(list) PlayPain(PlayerPedId(), list[math.random(#list)], 0.0, 0) end
local function setHud(v) if GetResourceState('spc_hud') == 'started' then exports.spc_hud:SetVisible(v) end end

---------------------------------------------------------------------------
-- Áudio: NUI ou plano B
---------------------------------------------------------------------------
-- A página avisa 'ready' (insistindo até responder). Antes disso, nada é enviado à NUI; se ela não ficar
-- pronta em 20 s desde o início do recurso, o áudio vai pelo plano B (sons nativos).
RegisterNUICallback('ready', function(_, cb) nuiOk = true; cb(true) end)
local startedAt = GetGameTimer()
local function checkNui()
    if nuiOk == nil and GetGameTimer() - startedAt > 20000 then nuiOk = false end
end
local NATIVE = { -- plano B: sons do próprio jogo (aproximação)
    door = { 'Bed', 'WastedSounds' }, chain = { 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET' },
    crack = { 'Hit_1', 'LONG_PLAYER_SWITCH_SOUNDS' }, crack_heavy = { 'Hit_1', 'LONG_PLAYER_SWITCH_SOUNDS' },
    punch = { 'Hit_1', 'LONG_PLAYER_SWITCH_SOUNDS' }, heart = { 'TextHit', 'WastedSounds' }, drip = { 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET' },
}
local function play(s, v, r)
    checkNui()
    if nuiOk ~= true then
        local n = NATIVE[s]
        if n then PlaySoundFrontend(-1, n[1], n[2], true) end
    else
        SendNUIMessage({ t = 'play', s = s, v = v or 1.0, r = r or 1.0 })
    end
end
local function loop(s, v) if nuiOk == true then SendNUIMessage({ t = 'loop', s = s, v = v }) end end
local function stop(s) if nuiOk == true then SendNUIMessage({ t = 'stop', s = s }) end end
local function stopAll() if nuiOk == true then SendNUIMessage({ t = 'stopAll' }) end end

local function wait(sec)
    local t = GetGameTimer() + math.floor(sec * 1000)
    while room and phase == 'torture' and GetGameTimer() < t do Wait(50) end
    return room ~= nil and phase == 'torture'
end

---------------------------------------------------------------------------
-- Transporte (saco na cabeça) e cena
---------------------------------------------------------------------------
local function bagScene(by)
    DoScreenFadeOut(300); Wait(400)
    if by == 'alien' then loop('beam_up', 0.9); Wait(4000); stop('beam_up') else loop('truck', 0.8) end
    loop('breath_bag', 0.7)
    Wait(7000)
    stop('truck'); stop('breath_bag')
    play('door', 1.0)
    Wait(1500)
end

local function deleteInterrogator() if interrogator then U.delete(interrogator); interrogator = nil end end

local function scene(data)
    phase = 'scene'
    stopAll()
    deleteInterrogator()
    local r = IC.Room
    -- o interrogador fica à frente da cadeira (ped local: a sala é uma instância só desse jogador)
    local c = { x = r.x + math.sin(math.rad(-r.h)) * 1.6, y = r.y + math.cos(math.rad(-r.h)) * 1.6, z = r.z, h = (r.h + 180.0) % 360.0 }
    interrogator = U.spawnPed(data.model, c)
    if interrogator then
        FreezeEntityPosition(interrogator, true)
        TaskStartScenarioInPlace(interrogator, data.interrogator == 'alien' and 'WORLD_HUMAN_STAND_IMPATIENT' or 'WORLD_HUMAN_CLIPBOARD', 0, true)
        TaskLookAtEntity(interrogator, PlayerPedId(), -1, 2048, 3)
    end
    loop('hum', 0.2)
    DoScreenFadeIn(1200)
    local me = data
    CreateThread(function()
        Wait(2500)
        for _, q in ipairs(data.questions or {}) do
            if room ~= me or phase ~= 'scene' then return end
            U.subtitle((data.interrogator == 'alien' and '~g~Alienígena:~s~ ' or '~b~Interrogador:~s~ ') .. q, data.questionMs or IC.QuestionMs)
            local t = GetGameTimer() + (data.questionMs or IC.QuestionMs)
            while room == me and phase == 'scene' and GetGameTimer() < t do Wait(100) end
        end
        if room == me and phase == 'scene' then U.subtitle('~c~(você fica calado)', 3000) end
    end)
end

---------------------------------------------------------------------------
-- Tortura (só áudio, tela preta)
---------------------------------------------------------------------------
local ACTS = {
    braco = function()
        play('door', 0.9); if not wait(1.6) then return end
        play('chain', 0.6); if not wait(rnd(1.5, 2.5)) then return end
        play('crack', 1.0); Wait(120); scream(SCREAMS)
        loop('breath_fast', 0.8); wait(6); stop('breath_fast')
    end,
    perna = function()
        play('door', 0.9); if not wait(2.0) then return end
        play('crack_heavy', 1.0); Wait(150); scream(SCREAMS)
        if not wait(rnd(1.2, 1.8)) then return end
        play('crack_heavy', 1.0, 0.92); Wait(150); scream(SCREAMS)
        loop('breath_fast', 0.9); wait(7); stop('breath_fast')
    end,
    socos = function()
        play('chain', 0.5); if not wait(1.5) then return end
        for _ = 1, math.random(3, 5) do
            play('punch', rnd(0.8, 1.0), rnd(0.9, 1.1)); Wait(90); scream(GROANS)
            if not wait(rnd(0.7, 1.3)) then return end
        end
        loop('breath_fast', 0.7); wait(5); stop('breath_fast')
    end,
}
local ACT_NAMES = { 'braco', 'perna', 'socos' }

local function torture()
    phase = 'torture'
    DoScreenFadeOut(800)
    Wait(900)
    deleteInterrogator()
    stopAll()
    loop('hum', room and room.session == 'drip' and 0.25 or 0.75)
    local me = room
    CreateThread(function()
        local nextAct = GetGameTimer() + 6000
        local nextDrip, nextHeart, nextBang = 0, 0, 0
        while room == me and phase == 'torture' do
            local now = GetGameTimer()
            if not actRunning then
                if me.session == 'drip' then
                    if now >= nextDrip then play('drip', rnd(0.7, 1.0)); nextDrip = now + math.floor(rnd(2.5, 5.0) * 1000) end
                    if now >= nextHeart then play('heart', 0.7); nextHeart = now + math.floor(rnd(6, 11) * 1000) end
                elseif now >= nextBang then
                    play(math.random() < 0.7 and 'door' or 'chain', rnd(0.6, 1.0)); nextBang = now + math.floor(rnd(5, 14) * 1000)
                end
                if now >= nextAct then
                    actRunning = true
                    CreateThread(function() ACTS[ACT_NAMES[math.random(#ACT_NAMES)]](); actRunning = false end)
                    nextAct = now + math.floor(rnd(35, 55) * 1000)
                end
            end
            Wait(200)
        end
    end)
end

---------------------------------------------------------------------------
-- Laço da sala: controles, legendas e resgate (segurar E 2 s)
---------------------------------------------------------------------------
local function roomLoop()
    while room do
        local ped = PlayerPedId()
        if phase == 'torture' and not IsScreenFadedOut() and not IsScreenFadingOut() then DoScreenFadeOut(0) end
        HideHudAndRadarThisFrame()
        DisableAllControlActions(0)
        EnableControlAction(0, 38, true)   -- E (resgate)
        EnableControlAction(0, 245, true)  -- chat
        EnableControlAction(0, 1, true); EnableControlAction(0, 2, true) -- olhar em volta na cena
        if actRunning then U.centerText('(tortura)', 0.88, 0.5, 200, 200, 200) end
        local t = GetGameTimer()
        if t < noticeUntil then
            U.centerText(('Segure ~b~E~s~ para pagar %s e ser solto'):format(brl(room.ransom)), 0.93, 0.38, 210, 210, 210)
        end
        if feedback and t < feedbackUntil then U.centerText(feedback, 0.80, 0.45, 255, 120, 120) end
        if IsControlPressed(0, 38) and t >= noticeUntil then noticeUntil = t + 100 end -- mostra o texto enquanto segura
        if U.hold(38, IC.RansomHoldMs, ('Pagando %s...'):format(brl(room.ransom))) then
            local r = lib.callback.await('spc_zancudo:payRansom', false)
            if not r or not r.ok then
                feedback = (r and r.error == 'insufficient_funds') and 'Saldo insuficiente' or 'Não foi possível pagar agora'
                feedbackUntil = GetGameTimer() + 4000
            end
        end
        FreezeEntityPosition(ped, true)
        Wait(0)
    end
end

local function enter(data)
    local first = room == nil
    room = data
    noticeUntil = GetGameTimer() + (data.ransomNoticeMs or IC.RansomNoticeMs)
    if first then
        checkNui()
        setHud(false); DisplayRadar(false)
        NetworkOverrideClockTime(2, 0, 0)
        if data.fresh then bagScene(data.by) else DoScreenFadeOut(0) end
        CreateThread(roomLoop)
    end
    if data.phase == 'torture' then torture() else scene(data) end
end

RegisterNetEvent('spc_zancudo:client:interrogation', function(data) enter(data) end)
RegisterNetEvent('spc_zancudo:client:night', function(data)
    play('door', 1.0)
    DoScreenFadeOut(500); Wait(600)
    enter(data)
end)
RegisterNetEvent('spc_zancudo:client:torture', function(data)
    if room then room.session = data.session; torture() end
end)

--- Saída (paga, morte, staff): SEMPRE limpa tela, áudio e controles primeiro (spec §13).
RegisterNetEvent('spc_zancudo:client:interrogationEnd', function(status)
    room, phase, actRunning = nil, nil, false
    stopAll()
    deleteInterrogator()
    NetworkClearClockTimeOverride()
    FreezeEntityPosition(PlayerPedId(), false)
    setHud(true); DisplayRadar(true)
    if status == 'died' then
        -- o spc_ems assume (estado caído) logo em seguida; a tela volta para ele mostrar a própria interface
        DoScreenFadeIn(1500)
        return
    end
    play('door', 0.8)
    Wait(1500)
    DoScreenFadeIn(1500)
end)

-- Sem o spc_ems: acorda com pouca vida (não é morte permanente)
RegisterNetEvent('spc_zancudo:client:wakeHospital', function()
    Wait(4000)
    SetEntityHealth(PlayerPedId(), 110)
    setHud(true)
    DoScreenFadeIn(2000)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not room then return end
    room = nil
    deleteInterrogator()
    FreezeEntityPosition(PlayerPedId(), false)
    DoScreenFadeIn(0)
end)
