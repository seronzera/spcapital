-- Passeio de câmera pelo prédio da locadora: para em cada ponto, espera o mapa carregar e manda a foto ao servidor.
-- Os pontos são os mesmos do verify_locadora.py (coordenadas locais do prédio: x, y, z / alvo / lente em mm).
local L = SPCLocadora

local VIEWS = {
    { 'salao', { -2.6, -25.4, 1.7 }, { 2, -8, 1.0 }, 16 },
    { 'balcao', { 0, -12, 1.7 }, { 0, -5, 1.0 }, 18 },
    { 'tv_balcao', { -3.3, -8.5, 1.7 }, { -3.3, -2.1, 1.7 }, 24 },
    { 'totem', { 4.6, -15.9, 1.5 }, { 7.3, -15.9, 1.2 }, 24 },
    { 'contratos1', { -2.3, -1.4, 1.7 }, { -5.5, 4.5, 0.8 }, 16 },
    { 'corredor', { 0, -1.0, 1.7 }, { 0, 20, 1.2 }, 22 },
    { 'copa', { 3.2, 9.0, 1.75 }, { 6, 15, 0.8 }, 16 },
    { 'vistoria', { 2.0, -1.5, 1.8 }, { 6.5, 6.0, 0.8 }, 16 },
    { 'deposito', { 2.0, 17.5, 1.8 }, { 6, 24, 0.8 }, 16 },
    { 'sanitario', { -2.0, 17.5, 1.8 }, { -7, 20.5, 0.6 }, 16 },
    { 'mictorio', { -3.6, 19.2, 1.55 }, { -4.8, 21.4, 0.85 }, 20 },
    { 'pia_masc', { -4.5, 19.6, 1.6 }, { -1.5, 20.6, 1.2 }, 20 },
    { 'lounge', { 6.5, -20.5, 8.2 }, { -2, -8, 7.0 }, 16 },
    { 'cafe', { 0, -14, 8.2 }, { 5.5, -8.5, 7.3 }, 18 },
    { 'diretoria', { -2.3, -5.4, 8.3 }, { -5.5, 3.5, 7.0 }, 16 },
    { 'reuniao', { -2.3, 6.8, 8.3 }, { -5, 14.5, 7.0 }, 16 },
    { 'vip', { 2.4, -5.3, 8.3 }, { 6.0, 2.5, 7.0 }, 16 },
    { 'descanso', { 2.4, 6.8, 8.3 }, { 6.0, 15.0, 7.0 }, 16 },
    { 'arquivo', { 2.4, 24.8, 8.3 }, { 6.0, 17.0, 7.0 }, 16 },
    { 'corredor1', { 0, -5.0, 8.2 }, { 0, 20, 7.6 }, 22 },
    { 'vidro_fora', { -14.0, 3.0, 1.8 }, { -8.0, 3.0, 1.8 }, 24 },
    { 'vidro_fora1', { 14.0, 0.0, 8.2 }, { 8.0, 0.0, 8.0 }, 24 },
    { 'fachada', { 15, -42, 3.0 }, { 0, -24, 4.0 }, 22 },
    { 'ponte_comeco', { 0, -60, 8.4 }, { 0, -45, 6.9 }, 20 },
    { 'ponte_topo', { 0, -40, 8.4 }, { 0, -27, 7.0 }, 20 },
    { 'escada_baixo', { 5.5, -36.5, 1.6 }, { 5, -30, 3.0 }, 18 },
    { 'escada_cima', { 3.0, -32.2, 8.3 }, { 7.0, -30.2, 4.0 }, 18 },
    { 'estacionamento', { 35, -55, 12 }, { 25, -35, 0 }, 22 },
}

local busy = false
local pendingShot = nil

RegisterNUICallback('shot', function(data, cb)
    pendingShot = data
    cb('ok')
end)

local function fovFromLens(mm)       -- lente do Blender (sensor 36 mm, horizontal) → FOV vertical do GTA em 16:9
    local h = 2.0 * math.atan(18.0 / mm)
    return math.deg(2.0 * math.atan(math.tan(h / 2.0) * 9.0 / 16.0))
end

local function tour(token, hour, only, mode)
    if busy then return end
    busy = true
    local ped = PlayerPedId()
    local back, backH = GetEntityCoords(ped), GetEntityHeading(ped)
    local bx, by, bz = L.toWorld(0.0, -10.0, 0.25)
    SetEntityVisible(ped, false, false); SetEntityInvincible(ped, true)
    SetEntityCoordsNoOffset(ped, bx, by, bz, false, false, false); FreezeEntityPosition(ped, true)
    NetworkOverrideClockTime(hour, 0, 0)
    SetWeatherTypeOvertimePersist('EXTRASUNNY', 1.0); SetOverrideWeather('EXTRASUNNY')
    local hide = true
    CreateThread(function()
        while hide do HideHudAndRadarThisFrame(); DisplayRadar(false); Wait(0) end
        DisplayRadar(true)
    end)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    RenderScriptCams(true, false, 0, true, false)
    local n = 0
    for _, v in ipairs(VIEWS) do
        if not only or only == v[1] then
            local ex, ey, ez = L.toWorld(v[2][1], v[2][2], v[2][3])
            local tx, ty, tz = L.toWorld(v[3][1], v[3][2], v[3][3])
            SetFocusPosAndVel(ex, ey, ez, 0.0, 0.0, 0.0)
            SetCamCoord(cam, ex, ey, ez)
            PointCamAtCoord(cam, tx, ty, tz)
            SetCamFov(cam, fovFromLens(v[4]))
            Wait(3500)                                   -- mapa, props e telas carregam
            if mode == 'janela' then                     -- foto tirada pelo Windows (funciona com DLSS)
                TriggerServerEvent('spc_devcam:frame', token, v[1])
                Wait(2200)
                n = n + 1
                goto continue
            end
            pendingShot = nil
            SendNUIMessage({ action = 'shot', name = v[1] })
            local t = GetGameTimer() + 5000
            while not pendingShot and GetGameTimer() < t do Wait(50) end
            if pendingShot and pendingShot.img then
                TriggerLatentServerEvent('spc_devcam:save', 400000, token, v[1], pendingShot.img)
                n = n + 1
                Wait(600)
            end
        end
        ::continue::
    end
    local r = GetTextureResolution('spc_locadora', 'spc_locadora_tvscreen')
    local d = GetTextureResolution('spc_locadora_dui', 'tv_1')
    TriggerServerEvent('spc_devcam:diag', token, ('tela_modelo=%dx%d tela_dui=%dx%d estado_locadora=%s'):format(
        math.floor(r.x), math.floor(r.y), math.floor(d.x), math.floor(d.y), GetResourceState('spc_locadora')))
    hide = false
    RenderScriptCams(false, false, 0, true, false); DestroyCam(cam, false); ClearFocus()
    NetworkClearClockTimeOverride(); ClearOverrideWeather(); ClearWeatherTypePersist()
    FreezeEntityPosition(ped, false)
    SetEntityCoordsNoOffset(ped, back.x, back.y, back.z, false, false, false); SetEntityHeading(ped, backH)
    SetEntityVisible(ped, true, false); SetEntityInvincible(ped, false)
    Wait(1500)
    TriggerServerEvent('spc_devcam:done', token, n)
    busy = false
end

RegisterNetEvent('spc_devcam:start', function(token, hour, only, mode)
    tour(token, hour or 13, only, mode)
end)

-- /pos: mostra e registra a posição (para o dono mandar onde está um problema no mapa). Ferramenta de desenvolvimento.
RegisterCommand('pos', function()
    local p, h = GetEntityCoords(PlayerPedId()), GetEntityHeading(PlayerPedId())
    local s = ('x = %.2f, y = %.2f, z = %.2f, h = %.1f'):format(p.x, p.y, p.z, h)
    print('[pos] ' .. s)
    TriggerServerEvent('spc_devcam:pos', s)
    BeginTextCommandThefeedPost('STRING'); AddTextComponentSubstringPlayerName('Posição: ' .. s); EndTextCommandThefeedPostTicker(false, true)
end, false)
