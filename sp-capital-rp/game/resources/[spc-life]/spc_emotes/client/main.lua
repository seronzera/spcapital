-- Emotes: F3 abre o menu, /e nome faz direto, /e c (ou Y) cancela, /emotes lista no chat.
local E = SPCEmotes
local prop, playing = nil, nil

local function clearProp()
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    prop = nil
end

local function cancel()
    local ped = PlayerPedId()
    if playing then
        if playing.scenario then ClearPedTasks(ped) else StopAnimTask(ped, playing.dict, playing.anim, 1.0) end
    end
    clearProp()
    playing = nil
end

local function blocked(e)
    local ped = PlayerPedId()
    if IsEntityDead(ped) or LocalPlayer.state.handcuffed or LocalPlayer.state.handsUp then return 'Agora não dá.' end
    if IsPedInAnyVehicle(ped, false) and not e.car then return 'Esse emote não dá para fazer no veículo.' end
    if IsPedSwimming(ped) or IsPedFalling(ped) or IsPedRagdoll(ped) then return 'Agora não dá.' end
end

local function play(name)
    local e = E.BY_NAME[name]
    if not e then return lib.notify({ description = 'Emote não existe. Use /emotes ou F3.', type = 'error' }) end
    local why = blocked(e)
    if why then return lib.notify({ description = why, type = 'error' }) end
    cancel()
    local ped = PlayerPedId()
    if e.scenario then
        TaskStartScenarioInPlace(ped, e.scenario, 0, true)
    else
        lib.requestAnimDict(e.dict, 3000)
        TaskPlayAnim(ped, e.dict, e.anim, 4.0, 4.0, -1, e.flag or 1, 0, false, false, false)
        if e.prop then
            local p = e.prop
            local model = lib.requestModel(p[1], 3000)
            local c = GetEntityCoords(ped)
            prop = CreateObject(model, c.x, c.y, c.z + 0.2, true, true, false)
            AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, p[2]), p[3], p[4], p[5], p[6], p[7], p[8], true, true, false, true, 1, true)
            SetModelAsNoLongerNeeded(model)
        end
    end
    playing = e
end

RegisterCommand('e', function(_, args)
    local n = args[1] and args[1]:lower()
    if not n or n == 'c' or n == 'cancelar' then return cancel() end
    play(n)
end, false)
TriggerEvent('chat:addSuggestion', '/e', 'Fazer um emote', { { name = 'nome', help = 'ex.: acenar, sentar, danca1 (c = cancelar)' } })

RegisterCommand('emotes', function()
    local names = {}
    for _, e in ipairs(E.LIST) do names[#names + 1] = e.name end
    TriggerEvent('chat:addMessage', { args = { 'Emotes', table.concat(names, ', ') } })
end, false)

RegisterCommand('cancelaremote', cancel, false)
RegisterKeyMapping('cancelaremote', 'Emotes: cancelar animação', 'keyboard', 'Y')

-- Menu (F3): categorias → emotes, mais uma busca
local function openCategory(cat)
    local opts = {}
    for _, e in ipairs(E.LIST) do
        if e.cat == cat then
            opts[#opts + 1] = { title = e.label, description = '/e ' .. e.name, onSelect = function() play(e.name) end }
        end
    end
    lib.registerContext({ id = 'spc_emotes_cat', title = cat, menu = 'spc_emotes', options = opts })
    lib.showContext('spc_emotes_cat')
end

local function search()
    local input = lib.inputDialog('Procurar emote', { { type = 'input', label = 'Nome ou parte do nome', required = true } })
    if not input or not input[1] then return end
    local q, opts = input[1]:lower(), {}
    for _, e in ipairs(E.LIST) do
        if e.name:find(q, 1, true) or e.label:lower():find(q, 1, true) then
            opts[#opts + 1] = { title = e.label, description = '/e ' .. e.name, onSelect = function() play(e.name) end }
        end
    end
    if #opts == 0 then return lib.notify({ description = 'Nada encontrado.', type = 'error' }) end
    lib.registerContext({ id = 'spc_emotes_search', title = 'Resultado', menu = 'spc_emotes', options = opts })
    lib.showContext('spc_emotes_search')
end

function OpenEmoteMenu()
    local opts = {
        { title = 'Procurar…', icon = 'magnifying-glass', onSelect = search },
        { title = 'Cancelar animação', icon = 'xmark', onSelect = cancel },
    }
    for _, cat in ipairs(E.CATEGORIES) do
        opts[#opts + 1] = { title = cat, arrow = true, onSelect = function() openCategory(cat) end }
    end
    lib.registerContext({ id = 'spc_emotes', title = 'Emotes', options = opts })
    lib.showContext('spc_emotes')
end

RegisterCommand('menuemotes', function() OpenEmoteMenu() end, false)
RegisterKeyMapping('menuemotes', 'Emotes: abrir menu', 'keyboard', 'F3')

-- Mover ou entrar em veículo cancela emote de cenário parado
CreateThread(function()
    while true do
        if playing then
            local ped = PlayerPedId()
            if IsEntityDead(ped) or (IsPedInAnyVehicle(ped, false) and not playing.car) then cancel() end
            if playing and not playing.scenario and playing.flag ~= 49 and playing.flag ~= 48
                and not IsEntityPlayingAnim(ped, playing.dict, playing.anim, 3) then clearProp(); playing = nil end
        end
        Wait(500)
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then cancel() end end)
exports('Play', play)
exports('Cancel', cancel)
exports('OpenMenu', function() OpenEmoteMenu() end)
