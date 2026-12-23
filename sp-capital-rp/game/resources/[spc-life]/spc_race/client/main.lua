-- Cliente das corridas legais v1: clube, contagem, pontos na tela e cronômetro. Quem decide é o servidor.
-- Spec: specs/corrida.md
local R = SPCRace
local race = nil        -- { id, label, laps, cps, progress, startAt, sentAt }
local cpBlip = nil

local function notify(msg, kind) lib.notify({ title = 'Clube de Corrida', description = msg, type = kind or 'inform' }) end
local function money(c) return ('R$ %d'):format(c // 100) end

local function clearBlip() if cpBlip then RemoveBlip(cpBlip) cpBlip = nil end end
local function total() return #race.cps * race.laps end
local function target() return race.cps[(race.progress % #race.cps) + 1] end

local function markNext()
    clearBlip()
    if not race then return end
    local p = target()
    cpBlip = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(cpBlip, race.progress + 1 == total() and 38 or 1)
    SetBlipColour(cpBlip, 5); SetBlipRoute(cpBlip, true)
end

local function drawText(text, x, y, scale)
    SetTextFont(4); SetTextScale(scale, scale); SetTextColour(255, 255, 255, 230); SetTextOutline()
    SetTextJustification(0)
    BeginTextCommandDisplayText('STRING'); AddTextComponentSubstringPlayerName(text); EndTextCommandDisplayText(x, y)
end

local function raceLoop()
    CreateThread(function()
        while race do
            local now = GetGameTimer()
            local veh = GetVehiclePedIsIn(cache.ped, false)
            if now < race.startAt then
                if veh ~= 0 then FreezeEntityPosition(veh, true) end
                drawText(tostring(math.ceil((race.startAt - now) / 1000)), 0.5, 0.4, 1.6)
            else
                if race.frozen and veh ~= 0 then FreezeEntityPosition(veh, false) race.frozen = false end
                local p = target()
                local lap = math.min(race.laps, race.progress // #race.cps + 1)
                drawText(('%s - volta %d/%d - ponto %d/%d - %s'):format(race.label, lap, race.laps, race.progress + 1, total(),
                    R.fmt(now - race.startAt)), 0.5, 0.03, 0.5)
                DrawMarker(4, p.x, p.y, p.z + 3.0, 0, 0, 0, 0, 0, 0, 4.0, 4.0, 4.0, 255, 200, 0, 160, false, true, 2, false, nil, nil, false)
                DrawMarker(1, p.x, p.y, p.z - 1.0, 0, 0, 0, 0, 0, 0, 12.0, 12.0, 2.0, 255, 200, 0, 80, false, false, 2, false, nil, nil, false)
                local me = GetEntityCoords(cache.ped)
                if #(vector2(me.x, me.y) - vector2(p.x, p.y)) < 12.0 and now - (race.sentAt or 0) > 1500 then
                    race.sentAt = now
                    TriggerServerEvent('spc_race:cp', race.id, race.progress + 1)
                end
            end
            Wait(0)
        end
    end)
end

RegisterNetEvent('spc_race:start', function(d)
    race = { id = d.id, label = d.label, laps = d.laps, cps = d.cps, progress = 0, startAt = GetGameTimer() + d.countdown, frozen = true }
    markNext()
    raceLoop()
    notify(('%s: %d volta(s), %d pontos. Prepare-se!'):format(d.label, d.laps, #d.cps))
end)

RegisterNetEvent('spc_race:next', function(progress)
    if not race then return end
    race.progress = progress
    race.sentAt = 0
    PlaySoundFrontend(-1, 'CHECKPOINT_NORMAL', 'HUD_MINI_GAME_SOUNDSET', false)
    markNext()
end)

RegisterNetEvent('spc_race:stop', function()
    if race then
        local veh = GetVehiclePedIsIn(cache.ped, false)
        if veh ~= 0 then FreezeEntityPosition(veh, false) end
    end
    race = nil
    clearBlip()
end)

-- ===== clube =====
local function records(key)
    local r = lib.callback.await('spc_race:records', false, key)
    if not r then return end
    local opts = {}
    for i, e in ipairs(r.list) do opts[#opts + 1] = { title = ('%dº %s'):format(i, e.name), description = e.time, icon = i == 1 and 'trophy' or 'stopwatch' } end
    if #opts == 0 then opts[1] = { title = 'Ainda sem tempos', disabled = true } end
    lib.registerContext({ id = 'spc_race_rec', title = 'Recordes — ' .. r.label, menu = 'spc_race_club', options = opts })
    lib.showContext('spc_race_rec')
end

local function club()
    local m = lib.callback.await('spc_race:menu', false)
    if not m then return end
    local opts = {}
    if m.inRace then
        opts[#opts + 1] = { title = 'Sair da sala', icon = 'door-open', onSelect = function()
            local r = lib.callback.await('spc_race:leaveLobby', false)
            notify(r and r.ok and 'Você saiu da sala.' or 'Não está numa sala.')
        end }
    end
    for _, t in ipairs(m.tracks) do
        opts[#opts + 1] = { title = ('%s — %d volta(s), %d pontos'):format(t.label, t.laps, t.cps),
            description = t.lobby > 0 and ('Sala aberta: %d piloto(s)'):format(t.lobby) or nil, icon = 'flag-checkered', arrow = true,
            onSelect = function()
                lib.registerContext({ id = 'spc_race_track', title = t.label, menu = 'spc_race_club', options = {
                    { title = 'Treino contra o relógio', description = money(m.practiceFee) .. ' · sozinho', icon = 'stopwatch', onSelect = function()
                        local r = lib.callback.await('spc_race:practice', false, t.key)
                        if not r or not r.ok then notify(r and r.error or 'Não deu.', 'error') end
                    end },
                    { title = t.lobby > 0 and 'Entrar na sala' or 'Abrir sala valendo prêmio',
                        description = ('Inscrição %s, cobrada na largada · prêmio para os 3 primeiros'):format(money(m.entryFee)), icon = 'trophy',
                        onSelect = function()
                            local r = lib.callback.await('spc_race:join', false, t.key)
                            if not r or not r.ok then notify(r and r.error or 'Não deu.', 'error') end
                        end },
                    { title = 'Recordes', icon = 'ranking-star', onSelect = function() records(t.key) end },
                } })
                lib.showContext('spc_race_track')
            end }
    end
    lib.registerContext({ id = 'spc_race_club', title = 'Clube de Corrida', options = opts })
    lib.showContext('spc_race_club')
end

CreateThread(function()
    local p = R.CLUB
    local m = joaat('a_m_y_motox_01')
    lib.requestModel(m)
    local ped = CreatePed(4, m, p.x, p.y, p.z - 1.0, p.h, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(m)
    exports.ox_target:addLocalEntity(ped, { { name = 'spc_race_club', icon = 'fa-solid fa-flag-checkered', label = 'Clube de Corrida', distance = 2.5, onSelect = club } })
    local b = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(b, 315); SetBlipColour(b, 5); SetBlipScale(b, 0.8); SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Clube de Corrida'); EndTextCommandSetBlipName(b)
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then clearBlip() end end)
