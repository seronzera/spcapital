-- Transporte (saco na cabeça), sala de interrogatório, 3 noites, resgate de R$ 100.000. Spec §7.
-- As "torturas" são representadas só por efeitos de tela, som e texto (sem conteúdo gráfico).
local U, Cfg = SPCZC.U, SPCZ.Config
local inRoom = false
local session = nil

local function brl(v) return ('R$ %s'):format(tostring(v):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')) end

local function bagScene(by)
    DoScreenFadeOut(300)
    Wait(400)
    if by == 'alien' then
        lib.showTextUI('Uma luz verde... depois, um saco na sua cabeça. Você ouve um zumbido metálico.', { position = 'top-center' })
    else
        lib.showTextUI('Algemas. Um saco na cabeça. O motor de um caminhão militar...', { position = 'top-center' })
    end
    Wait(6000)
    lib.hideTextUI()
end

local function stopEffects()
    AnimpostfxStopAll()
    StopGameplayCamShaking(true)
end

local function sessionLoop()
    local lines = Cfg.Texts.Interrogator
    local tick = 0
    while inRoom do
        tick = tick + 1
        if session == 'drip' then
            -- gota na testa: pulso na tela e na câmera em intervalos
            ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.03)
            PlaySoundFrontend(-1, 'CONFIRM_BEEP', 'HUD_MINI_GAME_SOUNDSET', true)
            if tick % 4 == 0 then lib.notify({ title = 'Plic.', description = 'Mais uma gota na sua testa.', type = 'inform' }) end
        elseif session == 'room' then
            -- sala apertada, luz piscando, impossível dormir
            if tick % 2 == 0 then AnimpostfxPlay('DrugsMichaelAliensFight', 1500, false) end
            if tick % 4 == 0 then lib.notify({ title = 'Sem dormir', description = 'A luz pisca. Toda vez que você fecha o olho, batem na porta.', type = 'warning' }) end
        end
        if tick % 10 == 0 then
            lib.notify({ title = 'Interrogador', description = lines[math.random(#lines)], type = 'error' })
        end
        Wait(3000)
    end
end

local function ui(night, nights)
    lib.showTextUI(('Interrogatório · Noite %d de %d  —  [E] Pagar %s para ser liberado'):format(night, nights, brl(Cfg.RansomReais)), { position = 'right-center' })
end

local function startRoom(data)
    inRoom = true
    session = data.session
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    NetworkOverrideClockTime(2, 0, 0)
    DoScreenFadeIn(800)
    ui(data.night, data.nights)
    lib.notify({ title = 'Interrogatório', description = ('Você vai passar %d noites aqui. Ou paga, ou aguenta.'):format(data.nights), type = 'error' })
    CreateThread(sessionLoop)
    CreateThread(function()
        while inRoom do
            DisableAllControlActions(0)
            EnableControlAction(0, 38, true) -- E
            EnableControlAction(0, 1, true); EnableControlAction(0, 2, true) -- olhar
            EnableControlAction(0, 245, true) -- chat
            if IsControlJustPressed(0, 38) then
                local ok = lib.alertDialog({ header = 'Pagar o resgate?', centered = true, cancel = true,
                    content = ('%s sairão da sua conta bancária e você será solto, sem lembrar de nada.'):format(brl(Cfg.RansomReais)) })
                if ok == 'confirm' then
                    local r = lib.callback.await('spc_zancudo:payRansom', false)
                    if not r or not r.ok then
                        lib.notify({ title = 'Interrogador', description = r and r.error == 'insufficient_funds' and 'Você não tem esse dinheiro. Então vai ficar.' or 'Não deu. Tenta de novo.', type = 'error' })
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
    stopEffects()
    ui(data.night, data.nights)
    lib.notify({ title = ('Noite %d'):format(data.night), description = 'Trocaram você de sala. Ninguém disse por quê.', type = 'error' })
end)

RegisterNetEvent('spc_zancudo:client:interrogationEnd', function(status)
    inRoom = false
    stopEffects()
    lib.hideTextUI()
    NetworkClearClockTimeOverride()
    FreezeEntityPosition(PlayerPedId(), false)
    if status == 'died' then
        DoScreenFadeOut(500)
        lib.notify({ title = 'Fort Zancudo', description = 'Você não resistiu à terceira noite.', type = 'error' })
    end
end)

-- Até o spc_ems existir: acorda no Hospital Central com pouca vida (não é morte permanente)
RegisterNetEvent('spc_zancudo:client:wakeHospital', function()
    Wait(3000)
    local ped = PlayerPedId()
    SetEntityHealth(ped, 110)
    DoScreenFadeIn(1500)
    lib.notify({ title = 'Hospital Central', description = 'Você acordou numa maca. Não lembra como chegou aqui.', type = 'inform' })
end)
