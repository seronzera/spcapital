-- Painel da staff (F5) e /report (F7). Cada botão chama o comando; o servidor confere tudo. Spec: spc_admin.md §4–5
local function cmd(c) ExecuteCommand(c) end

local function ask(title, fields)
    local r = lib.inputDialog(title, fields)
    return r
end

local function withReason(title, base)
    local r = ask(title, { { type = 'input', label = 'Motivo (mín. 5 letras)', required = true, min = 5, max = 255 } })
    if r then cmd(base .. ' ' .. r[1]) end
end

local function playerMenu(p, perms)
    local o = {}
    local function add(perm, title, icon, fn, desc) if perm == true or perms[perm] then o[#o + 1] = { title = title, icon = icon, onSelect = fn, description = desc } end end
    add('players.teleport', 'Ir até', 'location-arrow', function() cmd('tp ' .. p.id) end, 'Precisa do modo staff')
    add('players.teleport', 'Trazer', 'hand-point-down', function() cmd('bring ' .. p.id) end, 'Precisa do modo staff')
    add('players.spectate', 'Espectar', 'eye', function() cmd('spec ' .. p.id) end, '/spec sem ID para sair')
    add('players.revive', 'Reviver', 'heart-pulse', function() cmd('reviver ' .. p.id) end)
    add('players.revive', 'Curar', 'kit-medical', function() cmd('curar ' .. p.id) end)
    add('players.freeze', p.frozen and 'Descongelar' or 'Congelar', 'snowflake', function() cmd('congelar ' .. p.id) end)
    add('inventory.read', 'Ver inventário', 'box-open', function() cmd('inventario ' .. p.id) end)
    add('items.give', 'Dar item', 'gift', function()
        local r = ask('Dar item', { { type = 'input', label = 'Nome do item (ex.: bandage)', required = true },
            { type = 'number', label = 'Quantidade', required = true, min = 1, max = 1000, default = 1 },
            { type = 'input', label = 'Motivo', required = true, min = 5 } })
        if r then cmd(('daritem %d %s %d %s'):format(p.id, r[1], r[2], r[3])) end
    end)
    add('economy.manage', 'Dar dinheiro (banco)', 'money-bill', function()
        local r = ask('Dar dinheiro', { { type = 'number', label = 'Valor em reais', required = true, min = 1, max = 1000000 },
            { type = 'input', label = 'Motivo', required = true, min = 5 } })
        if r then cmd(('dardinheiro %d %d %s'):format(p.id, r[1], r[2])) end
    end)
    add('warnings.write', 'Advertir', 'triangle-exclamation', function()
        local r = ask('Advertência', { { type = 'select', label = 'Pontos', required = true, default = '1',
            options = { { value = '1', label = '1' }, { value = '2', label = '2' }, { value = '3', label = '3' } } },
            { type = 'input', label = 'Motivo', required = true, min = 5 } })
        if r then cmd(('warn %d %s %s'):format(p.id, r[1], r[2])) end
    end)
    add('players.kick', 'Kick', 'door-open', function() withReason('Kick', 'kick ' .. p.id) end)
    if perms['bans.temp'] or perms['bans.write'] then
        o[#o + 1] = { title = 'Ban', icon = 'gavel', onSelect = function()
            local r = ask('Ban', { { type = 'input', label = 'Horas (1–8760) ou "perm"', required = true, default = '24' },
                { type = 'input', label = 'Motivo', required = true, min = 5 } })
            if r then
                local ok = lib.alertDialog({ header = 'Confirmar ban', content = ('Banir **%s** (ID %d) por %s?'):format(p.char or p.name, p.id, r[1]), centered = true, cancel = true })
                if ok == 'confirm' then cmd(('ban %d %s %s'):format(p.id, r[1], r[2])) end
            end
        end }
    end
    lib.registerContext({ id = 'spc_admin_player', title = ('%d · %s'):format(p.id, p.char or p.name), menu = 'spc_admin_panel', options = o })
    lib.showContext('spc_admin_player')
end

local function reportsMenu()
    local list = lib.callback.await('spc_admin:reports', false)
    if not list then return lib.notify({ title = 'Staff', description = 'Sem permissão.', type = 'error' }) end
    local o = {}
    for _, r in ipairs(list) do
        o[#o + 1] = { title = ('#%d · ID %d · %s'):format(r.id, r.src, r.char), description = r.text .. (r.by and (' — atendendo: ' .. r.by) or '') .. ' · ' .. r.at,
            onSelect = function()
                lib.registerContext({ id = 'spc_admin_report', title = 'Report #' .. r.id, menu = 'spc_admin_reports', options = {
                    { title = 'Atender (e ir até, se em modo staff)', icon = 'headset', onSelect = function() lib.callback.await('spc_admin:reportAction', false, r.id, 'take') end },
                    { title = 'Fechar', icon = 'check', onSelect = function() lib.callback.await('spc_admin:reportAction', false, r.id, 'close') end },
                } })
                lib.showContext('spc_admin_report')
            end }
    end
    if #o == 0 then o[1] = { title = 'Nenhum report aberto.', readOnly = true } end
    lib.registerContext({ id = 'spc_admin_reports', title = 'Reports abertos', menu = 'spc_admin_panel', options = o })
    lib.showContext('spc_admin_reports')
end

local function openPanel()
    local d = lib.callback.await('spc_admin:panel', false)
    if not d then return end   -- não é staff: tecla não faz nada
    local perms = d.perms or {}
    local o = {
        { title = d.staffMode and 'Modo staff: LIGADO' or 'Modo staff: desligado', icon = 'user-shield', onSelect = function() cmd('staff') end },
    }
    if perms['players.teleport'] then
        o[#o + 1] = { title = 'Noclip', icon = 'feather', onSelect = function() cmd('noclip') end }
        o[#o + 1] = { title = 'Ir ao marcador do mapa', icon = 'map-pin', onSelect = function() cmd('tpm') end }
    end
    if perms['tickets.handle'] then o[#o + 1] = { title = 'Reports abertos', icon = 'flag', arrow = true, onSelect = reportsMenu } end
    if perms['server.announce'] then
        o[#o + 1] = { title = 'Anúncio para a cidade', icon = 'bullhorn', onSelect = function()
            local r = lib.inputDialog('Anúncio', { { type = 'textarea', label = 'Texto (5 a 200 letras)', required = true, min = 5, max = 200 } })
            if r then cmd('anuncio ' .. r[1]:gsub('\n', ' ')) end
        end }
    end
    o[#o + 1] = { title = ('Jogadores online: %d'):format(#d.players), readOnly = true, icon = 'users' }
    for _, p in ipairs(d.players) do
        local tags = (p.staff and ' [STAFF]' or '') .. (p.downed and ' [caído]' or '') .. (p.frozen and ' [congelado]' or '')
        o[#o + 1] = { title = ('%d · %s%s'):format(p.id, p.char or '(sem personagem)', tags), description = ('%s · ping %d'):format(p.name, p.ping),
            arrow = true, onSelect = function() playerMenu(p, perms) end }
    end
    lib.registerContext({ id = 'spc_admin_panel', title = 'Painel da staff', options = o })
    lib.showContext('spc_admin_panel')
end

RegisterCommand('painel', openPanel, false)
RegisterKeyMapping('painel', 'Painel da staff', 'keyboard', 'F5')

RegisterCommand('ajudastaff', function()
    local r = lib.inputDialog('Chamar a staff', { { type = 'textarea', label = 'O que aconteceu? (5 a 200 letras)', required = true, min = 5, max = 200 } })
    if r then cmd('report ' .. r[1]:gsub('\n', ' ')) end
end, false)
RegisterKeyMapping('ajudastaff', 'Chamar a staff (/report)', 'keyboard', 'F7')

-- curar (staff)
RegisterNetEvent('spc_admin:client:heal', function()
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    SetPedArmour(ped, 100)
    ClearPedBloodDamage(ped)
    TriggerEvent('spc_ems:healed')
end)

-- anúncio para a cidade
RegisterNetEvent('spc_admin:client:announce', function(text)
    PlaySoundFrontend(-1, 'CHECKPOINT_PERFECT', 'HUD_MINI_GAME_SOUNDSET', true)
    lib.notify({ title = 'Prefeitura · Aviso oficial', description = text, type = 'warning', duration = 10000, position = 'top' })
end)

-- etiqueta STAFF sobre quem está em modo staff (até 25 m)
CreateThread(function()
    while true do
        local sleep = 1000
        local me = GetEntityCoords(PlayerPedId())
        for _, pl in ipairs(GetActivePlayers()) do
            local sid = GetPlayerServerId(pl)
            if Player(sid).state.staffMode then
                local ped = GetPlayerPed(pl)
                local c = GetEntityCoords(ped)
                if #(me - c) < 25.0 and IsEntityVisible(ped) then
                    sleep = 0
                    local on, x, y = World3dToScreen2d(c.x, c.y, c.z + 1.1)
                    if on then
                        SetTextFont(4); SetTextScale(0.4, 0.4); SetTextColour(255, 80, 80, 230); SetTextCentre(true); SetTextOutline()
                        BeginTextCommandDisplayText('STRING'); AddTextComponentSubstringPlayerName('STAFF'); EndTextCommandDisplayText(x, y)
                    end
                end
            end
        end
        Wait(sleep)
    end
end)
