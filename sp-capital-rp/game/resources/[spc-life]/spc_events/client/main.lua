-- Cliente dos eventos da staff v1: aviso e blip do evento aberto. Spec: specs/eventos.md
local blip = nil

local function setEvent(ev)
    if blip then RemoveBlip(blip) blip = nil end
    if not ev then return end
    blip = AddBlipForCoord(ev.x, ev.y, ev.z)
    SetBlipSprite(blip, 304); SetBlipColour(blip, 83); SetBlipScale(blip, 1.0)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Evento: ' .. ev.name); EndTextCommandSetBlipName(blip)
end

RegisterNetEvent('spc_events:update', setEvent)
RegisterNetEvent('spc_events:announce', function(name)
    PlaySoundFrontend(-1, 'Event_Start_Text', 'GTAO_FM_Events_Soundset', false)
    lib.notify({ title = '🎉 Evento da cidade', description = ('"%s" começou! Veja o blip no mapa e digite /participar.'):format(name),
        type = 'inform', duration = 15000 })
end)

CreateThread(function() setEvent(lib.callback.await('spc_events:current', false)) end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() and blip then RemoveBlip(blip) end end)
