RegisterCommand('documentos', function()
    if IsEntityDead(PlayerPedId()) or LocalPlayer.state.handcuffed then return end
    TriggerServerEvent('spc_documents:show')
end, false)
RegisterKeyMapping('documentos', 'Mostrar documentos (carteira)', 'keyboard', 'F9')

RegisterNetEvent('spc_documents:card', function(doc, fromOther)
    if fromOther then lib.notify({ description = doc.name .. ' mostrou o documento.', type = 'inform' }) end
    SendNUIMessage({ action = 'show', doc = doc, other = fromOther })
end)
