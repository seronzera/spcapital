-- A página avisa quando carregou; até lá as mensagens ficam guardadas (senão se perdem logo depois de iniciar)
local pageReady, pending = false, {}
RegisterNUICallback('ready', function(_, cb)
    pageReady = true
    cb({ ok = true })
    for _, m in ipairs(pending) do SendNUIMessage(m) end
    pending = {}
end)
local function nui(m) if pageReady then SendNUIMessage(m) else pending[#pending + 1] = m end end

RegisterCommand('documentos', function()
    if IsEntityDead(PlayerPedId()) or LocalPlayer.state.handcuffed then return end
    TriggerServerEvent('spc_documents:show')
end, false)
RegisterKeyMapping('documentos', 'Mostrar documentos (carteira)', 'keyboard', 'F9')

RegisterNetEvent('spc_documents:card', function(doc, fromOther)
    if fromOther then lib.notify({ description = doc.name .. ' mostrou o documento.', type = 'inform' }) end
    nui({ action = 'show', doc = doc, other = fromOther })
end)
