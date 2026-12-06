-- Ao entrar: aplica a aparência salva; personagem novo abre o editor (sem botão de sair) e salva.
local IA = 'illenium-appearance'

local function newCharacterConfig()
    return {
        ped = false, headBlend = true, faceFeatures = true, headOverlays = true, components = true,
        props = true, tattoos = false, enableExit = false, allowExit = false,
    }
end

local function openCreator()
    exports[IA]:startPlayerCustomization(function(app)
        if not app then return end
        local ok = lib.callback.await('spc_appearance:saveNew', false, app)
        lib.notify({ description = ok and 'Visual salvo. Bem-vindo à SP Capital!' or 'Não deu para salvar o visual.', type = ok and 'success' or 'error' })
    end, newCharacterConfig())
end

AddEventHandler('spc_core:client:spawned', function(data)
    if GetResourceState(IA) ~= 'started' then return end
    if data and type(data.appearance) == 'table' and data.appearance.model then
        exports[IA]:setPlayerAppearance(data.appearance)
        return
    end
    if lib.callback.await('spc_appearance:needsCreation', false) then
        Wait(1500)
        openCreator()
    end
end)
