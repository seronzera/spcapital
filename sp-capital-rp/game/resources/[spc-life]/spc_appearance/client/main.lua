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

-- Saída de emergência (F8 → sairvisual): se a tela do editor não aparecer, fecha o editor e salva o visual atual,
-- para o jogador não ficar preso. O visual pode ser trocado depois nas lojas.
local creating = false
local _open = openCreator
openCreator = function() creating = true _open() end
RegisterCommand('sairvisual', function()
    if not creating then return end
    creating = false
    SendNUIMessage({ type = 'appearance_hide', payload = {} })
    SetNuiFocus(false, false)
    RenderScriptCams(false, false, 0, true, true)
    ClearPedTasksImmediately(cache.ped)
    SetEntityInvincible(cache.ped, false)
    local app = exports[IA]:getPedAppearance(cache.ped)
    local ok = lib.callback.await('spc_appearance:saveNew', false, app)
    lib.notify({ description = ok and 'Editor fechado. Visual atual salvo (troque depois nas lojas).' or 'Editor fechado.', type = ok and 'success' or 'inform' })
end, false)
