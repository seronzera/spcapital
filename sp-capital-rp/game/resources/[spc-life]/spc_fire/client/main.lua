-- Cliente dos bombeiros v1: acende os mesmos focos para todos e avisa o servidor quando um foco apaga.
-- Spec: specs/bombeiros.md
local F = SPCFire
local LOCKER = vector3(199.8, -1643.8, 29.8)
local state = nil          -- { id, points, label }
local fires = {}           -- idx → handle do fogo local
local sent = {}            -- idx → true (já avisado)
local alertBlip = nil

local function notify(msg, kind) lib.notify({ title = 'Bombeiros', description = msg, type = kind or 'inform' }) end

local function groundZ(p)
    local ok, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + 5.0, false)
    return ok and z or p.z
end

local function clearAll()
    for idx, h in pairs(fires) do RemoveScriptFire(h) fires[idx] = nil end
    if state then for _, p in ipairs(state.points) do StopFireInRange(p.x, p.y, p.z, 3.0) end end
end

RegisterNetEvent('spc_fire:state', function(s)
    if not s or (state and s.id ~= state.id) then clearAll() sent = {} end
    state = s
    if s then
        for idx, p in ipairs(s.points) do
            if p.out and fires[idx] then RemoveScriptFire(fires[idx]) fires[idx] = nil StopFireInRange(p.x, p.y, p.z, 3.0) end
        end
    end
end)
CreateThread(function() TriggerEvent('spc_fire:state', lib.callback.await('spc_fire:state', false)) end)

-- mantém os focos acesos para quem está perto; bombeiro em serviço informa os apagados
CreateThread(function()
    local quietSince = {}
    while true do
        Wait(1000)
        if state then
            local me = GetEntityCoords(cache.ped)
            local fire = LocalPlayer.state.duty == 'fire'
            for idx, p in ipairs(state.points) do
                local v = vector3(p.x, p.y, p.z)
                local d = #(me - v)
                if not p.out and d <= F.SHOW_RADIUS then
                    if not p.gz then p.gz = groundZ(p) end
                    local burning = GetNumberOfFiresInRange(p.x, p.y, p.gz, 2.5) > 0
                    if fire and d <= F.OUT_RADIUS - 2.0 and fires[idx] and not burning then
                        quietSince[idx] = quietSince[idx] or GetGameTimer()
                        if GetGameTimer() - quietSince[idx] >= 3000 and not sent[idx] then
                            sent[idx] = true
                            TriggerServerEvent('spc_fire:out', state.id, idx)
                        end
                    else
                        quietSince[idx] = nil
                        -- reacende quem não está apagando
                        if not burning and not fire then
                            if fires[idx] then RemoveScriptFire(fires[idx]) end
                            fires[idx] = StartScriptFire(p.x, p.y, p.gz, 25, false)
                        elseif not fires[idx] then
                            fires[idx] = StartScriptFire(p.x, p.y, p.gz, 25, false)
                        end
                    end
                elseif fires[idx] and (p.out or d > F.SHOW_RADIUS + 50.0) then
                    RemoveScriptFire(fires[idx]) fires[idx] = nil
                    StopFireInRange(p.x, p.y, p.gz or p.z, 3.0)
                end
            end
        end
    end
end)

RegisterNetEvent('spc_fire:alert', function(p, label)
    notify(('🔥 %s — marcado no mapa.'):format(label), 'warning')
    PlaySoundFrontend(-1, 'Lose_1st', 'GTAO_FM_Events_Soundset', false)
    if alertBlip then RemoveBlip(alertBlip) end
    alertBlip = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(alertBlip, 436); SetBlipColour(alertBlip, 1); SetBlipFlashes(alertBlip, true); SetBlipRoute(alertBlip, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Incêndio'); EndTextCommandSetBlipName(alertBlip)
    SetTimeout(180000, function() if alertBlip then RemoveBlip(alertBlip) alertBlip = nil end end)
end)

-- armário do quartel
local locker = lib.points.new({ coords = LOCKER, distance = 2.0 })
function locker:onEnter() if LocalPlayer.state.duty == 'fire' then lib.showTextUI('[E] Armário: pegar extintor') end end
function locker:onExit() lib.hideTextUI() end
function locker:nearby()
    if LocalPlayer.state.duty == 'fire' and IsControlJustReleased(0, 38) then
        local r = lib.callback.await('spc_fire:locker', false)
        if r and r.ok then notify('Extintor no inventário.', 'success') elseif r and r.error then notify(r.error, 'error') end
    end
end

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then clearAll() end end)
