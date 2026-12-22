-- Captura e interrogatório (spec §7): TELA TOTALMENTE PRETA, só áudio. A única legenda é "(tortura)".
-- Sons sintetizados (html/sounds, gerados por tools/torture-audio) + gritos de dor do próprio personagem (PlayPain).
local U, Cfg = SPCZC.U, SPCZ.Config
local inRoom = false
local session = nil
local actRunning = false

-- IDs de dor/grito do GTA usados nos atos (validar no staging, spec §10)
local SCREAMS = { 6, 7, 8 }
local GROANS = { 1, 4, 5 }

local function nui(msg) SendNUIMessage(msg) end
local function play(s, v, r) nui({ t = 'play', s = s, v = v or 1.0, r = r or 1.0 }) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function wait(sec)
    local t = GetGameTimer() + math.floor(sec * 1000)
    while inRoom and GetGameTimer() < t do Wait(50) end
    return inRoom
end
local function scream(list) PlayPain(PlayerPedId(), list[math.random(#list)], 0.0, 0) end
local function brl(v) return ('R$ %s'):format(tostring(v):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')) end

local function setHud(v)
    if GetResourceState('spc_hud') == 'started' then exports.spc_hud:SetVisible(v) end
end

-- Transporte até a sala: saco na cabeça (só som)
local function bagScene(by)
    DoScreenFadeOut(300)
    Wait(400)
    if by == 'alien' then
        nui({ t = 'loop', s = 'beam_up', v = 0.9 })
        Wait(4000)
        nui({ t = 'stop', s = 'beam_up' })
    else
        nui({ t = 'loop', s = 'truck', v = 0.8 })
    end
    nui({ t = 'loop', s = 'breath_bag', v = 0.7 })
    Wait(7000)
    nui({ t = 'stop', s = 'truck' }); nui({ t = 'stop', s = 'breath_bag' })
    play('door', 1.0)
    Wait(1500)
end

-- Atos de tortura (só áudio)
local ACTS = {
    braco = function()
        play('door', 0.9); if not wait(1.6) then return end
        play('chain', 0.6); if not wait(rnd(1.5, 2.5)) then return end
        play('crack', 1.0); Wait(120); scream(SCREAMS)
        nui({ t = 'loop', s = 'breath_fast', v = 0.8 }); wait(6); nui({ t = 'stop', s = 'breath_fast' })
    end,
    perna = function()
        play('door', 0.9); if not wait(2.0) then return end
        play('crack_heavy', 1.0); Wait(150); scream(SCREAMS)
        if not wait(rnd(1.2, 1.8)) then return end
        play('crack_heavy', 1.0, 0.92); Wait(150); scream(SCREAMS)
        nui({ t = 'loop', s = 'breath_fast', v = 0.9 }); wait(7); nui({ t = 'stop', s = 'breath_fast' })
    end,
    socos = function()
        play('chain', 0.5); if not wait(1.5) then return end
        for _ = 1, math.random(3, 5) do
            play('punch', rnd(0.8, 1.0), rnd(0.9, 1.1)); Wait(90); scream(GROANS)
            if not wait(rnd(0.7, 1.3)) then return end
        end
        nui({ t = 'loop', s = 'breath_fast', v = 0.7 }); wait(5); nui({ t = 'stop', s = 'breath_fast' })
    end,
}
local ACT_NAMES = { 'braco', 'perna', 'socos' }

local function runAct()
    if actRunning or not inRoom then return end
    actRunning = true
    nui({ t = 'caption', on = true })
    ACTS[ACT_NAMES[math.random(#ACT_NAMES)]]()
    nui({ t = 'caption', on = false })
    actRunning = false
end

-- Ambiente da noite: "gota" (gota na testa + coração) ou "sala" (zumbido alto, portas batendo, sem dormir)
local function ambience()
    nui({ t = 'stopAll' })
    if session == 'drip' then
        nui({ t = 'loop', s = 'hum', v = 0.25 })
    else
        nui({ t = 'loop', s = 'hum', v = 0.75 })
    end
end

local function director()
    local nextAct = GetGameTimer() + 10000
    local nextDrip, nextHeart, nextBang = 0, 0, 0
    while inRoom do
        local now = GetGameTimer()
        if not actRunning then
            if session == 'drip' then
                if now >= nextDrip then play('drip', rnd(0.7, 1.0)); nextDrip = now + math.floor(rnd(2.5, 5.0) * 1000) end
                if now >= nextHeart then play('heart', 0.7); nextHeart = now + math.floor(rnd(6, 11) * 1000) end
            else
                if now >= nextBang then
                    play(math.random() < 0.7 and 'door' or 'chain', rnd(0.6, 1.0))
                    nextBang = now + math.floor(rnd(5, 14) * 1000)
                end
            end
            if now >= nextAct then
                CreateThread(runAct)
                nextAct = now + math.floor(rnd(35, 55) * 1000)
            end
        end
        Wait(200)
    end
end

local function showRansom(seconds)
    nui({ t = 'ransom', on = true, text = ('[E] pagar %s para ser solto'):format(brl(Cfg.RansomReais)) })
    SetTimeout(seconds * 1000, function() nui({ t = 'ransom', on = false }) end)
end

local function startRoom(data)
    inRoom = true
    session = data.session
    setHud(false)
    DisplayRadar(false)
    FreezeEntityPosition(PlayerPedId(), true)
    NetworkOverrideClockTime(2, 0, 0)
    DoScreenFadeOut(0)
    ambience()
    showRansom(10)
    CreateThread(director)
    CreateThread(function()
        while inRoom do
            if not IsScreenFadedOut() and not IsScreenFadingOut() then DoScreenFadeOut(0) end
            HideHudAndRadarThisFrame()
            DisableAllControlActions(0)
            EnableControlAction(0, 38, true)  -- E (resgate)
            EnableControlAction(0, 245, true) -- chat
            if IsControlJustPressed(0, 38) then
                showRansom(6)
                local ok = lib.alertDialog({ header = 'Resgate', centered = true, cancel = true,
                    content = ('Pagar %s da sua conta bancária para ser solto?'):format(brl(Cfg.RansomReais)) })
                if ok == 'confirm' then
                    local r = lib.callback.await('spc_zancudo:payRansom', false)
                    if not r or not r.ok then
                        nui({ t = 'feedback', text = (r and r.error == 'insufficient_funds') and 'saldo insuficiente' or 'não foi possível' })
                    end
                end
            end
            Wait(0)
        end
    end)
end

RegisterNetEvent('spc_zancudo:client:interrogation', function(data)
    if data.fresh then bagScene(data.by) end
    startRoom(data)
end)

RegisterNetEvent('spc_zancudo:client:night', function(data)
    session = data.session
    play('door', 1.0)
    ambience()
    showRansom(10)
end)

RegisterNetEvent('spc_zancudo:client:interrogationEnd', function(status)
    inRoom = false
    actRunning = false
    nui({ t = 'caption', on = false }); nui({ t = 'ransom', on = false })
    nui({ t = 'stopAll' })
    NetworkClearClockTimeOverride()
    FreezeEntityPosition(PlayerPedId(), false)
    if status == 'died' then
        play('heart', 0.8, 0.8) -- último batimento; continua tudo preto até acordar no hospital
        return
    end
    play('door', 0.8)
    Wait(1500)
    setHud(true)
    DoScreenFadeIn(1500)
end)

-- Até o spc_ems existir: acorda no Hospital Central com pouca vida (não é morte permanente)
RegisterNetEvent('spc_zancudo:client:wakeHospital', function()
    Wait(4000)
    SetEntityHealth(PlayerPedId(), 110)
    setHud(true)
    DoScreenFadeIn(2000)
end)
