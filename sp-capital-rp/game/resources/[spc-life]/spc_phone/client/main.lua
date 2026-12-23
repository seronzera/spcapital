-- Cliente do celular: só mostra a tela e repassa pedidos ao servidor. Spec: specs/celular.md
-- A página avisa quando carregou; até lá as mensagens ficam guardadas (senão se perdem logo depois de iniciar)
local pageReady, pending = false, {}
RegisterNUICallback('ready', function(_, cb)
    pageReady = true
    cb({ ok = true })
    for _, m in ipairs(pending) do SendNUIMessage(m) end
    pending = {}
end)
local function nui(m) if pageReady then SendNUIMessage(m) else pending[#pending + 1] = m end end

local P = SPCPhone
local open = false
local call = nil            -- { state = 'ringing_in'|'ringing_out'|'active', number = }
local prop

local ERR = { no_phone = 'Você não tem um celular.', blocked = 'Agora você não consegue usar o celular.' }

local function anim(on)
    local ped = PlayerPedId()
    if on then
        lib.requestAnimDict('cellphone@')
        lib.requestModel(GetHashKey("prop_npc_phone_02"))
        if not IsPedInAnyVehicle(ped, false) then TaskPlayAnim(ped, 'cellphone@', 'cellphone_text_read_base', 3.0, 3.0, -1, 49, 0, false, false, false) end
        if not prop then
            prop = CreateObject(GetHashKey("prop_npc_phone_02"), 0.0, 0.0, 0.0, true, true, false)
            AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
        end
    else
        StopAnimTask(ped, 'cellphone@', 'cellphone_text_read_base', 2.0)
        if prop then DeleteEntity(prop); prop = nil end
    end
end

local function close()
    if not open then return end
    open = false
    SetNuiFocus(false, false)
    nui({ action = 'close' })
    if not (call and call.state == 'active') then anim(false) end
end

local function openPhone()
    if open then return close() end
    if IsPauseMenuActive() or LocalPlayer.state.downed then return end
    local r = lib.callback.await('spc_phone:open', false)
    if not r or not r.ok then return lib.notify({ title = 'Celular', description = ERR[r and r.error] or 'Indisponível.', type = 'error' }) end
    open = true
    r.call = call
    r.gps = P.GPS
    r.adFee = P.AD_FEE
    nui({ action = 'open', data = r })
    SetNuiFocus(true, true)
    anim(true)
end

RegisterCommand('celular', openPhone, false)
RegisterKeyMapping('celular', 'Abrir o celular', 'keyboard', 'K')
exports('Open', openPhone)

-- pedidos da tela → servidor (lista fechada de nomes)
local ALLOWED = {
    saveContact = true, deleteContact = true, conversations = true, thread = true, send = true, call = true,
    recents = true, emergency = true, bank = true, pix = true, ads = true, postAd = true, deleteAd = true,
    garage = true, docs = true,
}
RegisterNUICallback('req', function(d, cb)
    if type(d) ~= 'table' or not ALLOWED[d.name] then return cb({ ok = false }) end
    local args = type(d.args) == 'table' and d.args or {}
    local r = lib.callback.await('spc_phone:' .. d.name, false, args[1], args[2], args[3])
    if d.name == 'call' and r and r.ok then
        call = { state = 'ringing_out', number = P.normalize(args[1]) }
    end
    cb(r or { ok = false })
end)
RegisterNUICallback('close', function(_, cb) close(); cb(1) end)
RegisterNUICallback('answer', function(_, cb) TriggerServerEvent('spc_phone:answer'); cb(1) end)
RegisterNUICallback('hangup', function(_, cb) TriggerServerEvent('spc_phone:hangup'); cb(1) end)
RegisterNUICallback('gps', function(d, cb)
    if type(d) == 'table' and tonumber(d.x) and tonumber(d.y) then
        SetNewWaypoint(tonumber(d.x) + 0.0, tonumber(d.y) + 0.0)
        lib.notify({ title = 'GPS', description = 'Destino marcado no mapa.', type = 'success' })
    end
    cb(1)
end)

-- chamadas
CreateThread(function()
    while true do
        if call and (call.state == 'ringing_in' or call.state == 'ringing_out') then
            if call.state == 'ringing_in' then PlaySoundFrontend(-1, 'Remote_Ring', 'Phone_SoundSet_Michael', true)
            else PlaySoundFrontend(-1, 'Dial_and_Remote_Ring', 'Phone_SoundSet_Default', true) end
            Wait(2500)
        else
            Wait(500)
        end
    end
end)

RegisterNetEvent('spc_phone:incoming', function(number)
    call = { state = 'ringing_in', number = number }
    nui({ action = 'call', data = call })
    if not open then lib.notify({ title = 'Celular', description = ('Ligação de %s — aperte K para atender.'):format(number), type = 'inform', duration = 8000 }) end
end)
RegisterNetEvent('spc_phone:callActive', function(number)
    call = { state = 'active', number = number, since = GetGameTimer() }
    nui({ action = 'call', data = call })
    anim(true)
end)
RegisterNetEvent('spc_phone:callEnded', function(reason)
    call = nil
    nui({ action = 'call', data = false, reason = reason })
    if not open then anim(false); lib.notify({ title = 'Celular', description = reason or 'Chamada encerrada.', type = 'inform' }) end
end)

-- mensagens
RegisterNetEvent('spc_phone:message', function(from, body)
    PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
    nui({ action = 'message', from = from, body = body })
    if not open then lib.notify({ title = 'Zap', description = ('%s: %s'):format(from, body:sub(1, 80)), type = 'inform' }) end
end)

-- despacho (190/192/193)
RegisterNetEvent('spc_phone:dispatch', function(d)
    lib.notify({ title = d.label, description = ('%s — %s'):format(d.number, d.text), type = 'warning', duration = 12000 })
    PlaySoundFrontend(-1, 'Event_Start_Text', 'GTAO_FM_Events_Soundset', true)
    local blip = AddBlipForCoord(d.pos.x, d.pos.y, d.pos.z)
    SetBlipSprite(blip, 280); SetBlipColour(blip, 1); SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(d.label); EndTextCommandSetBlipName(blip)
    SetTimeout(5 * 60 * 1000, function() RemoveBlip(blip) end)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and prop then DeleteEntity(prop) end
end)
