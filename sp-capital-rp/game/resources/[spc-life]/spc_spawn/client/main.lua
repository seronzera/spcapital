-- Cliente da escolha de spawn: menu logo depois de entrar. O servidor valida e teleporta.
local shown = false
AddEventHandler('spc_core:client:spawned', function(data)
    if shown then return end
    -- personagem novo vai para o editor de visual: não mostra o menu
    if not (data and type(data.appearance) == 'table' and data.appearance.model) then shown = true return end
    shown = true
    SetTimeout(1500, function()
        local opts = lib.callback.await('spc_spawn:options', false)
        if not opts or #opts <= 1 then return end
        local items = {}
        for _, o in ipairs(opts) do
            items[#items + 1] = { title = o.label, icon = o.id == 'last' and 'location-dot' or (o.id:find('^home') and 'house' or 'bus'),
                onSelect = function()
                    DoScreenFadeOut(300); Wait(350)
                    lib.callback.await('spc_spawn:choose', false, o.id)
                    Wait(600); DoScreenFadeIn(400)
                end }
        end
        lib.registerContext({ id = 'spc_spawn', title = 'Onde você quer aparecer?', canClose = true, options = items })
        lib.showContext('spc_spawn')
    end)
end)
