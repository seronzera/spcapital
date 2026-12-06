-- Cliente da polícia: menus e efeitos. Quem decide é o servidor. Spec: specs/policia-mdt.md §6
local P = SPCPolice
local function notify(msg, kind) lib.notify({ title = 'Polícia', description = msg, type = kind or 'inform' }) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end
local function cop() return P.isPolice(LocalPlayer.state.duty) end
local function sid(entity) return GetPlayerServerId(NetworkGetPlayerIndexFromPed(entity)) end
local function stOf(entity) return Player(sid(entity)).state end

local function closestVehicle()
    return lib.getClosestVehicle(GetEntityCoords(PlayerPedId()), P.VEHICLE_DIST, false)
end

local function jailMenu(target)
    local data = lib.callback.await('spc_police:articles', false)
    if not data then return end
    local fields = { { type = 'multi-select', label = 'Artigos do Código Penal', options = data.articles, required = true, searchable = true } }
    local keys = {}
    for k, label in pairs(data.attenuants) do fields[#fields + 1] = { type = 'checkbox', label = 'Atenuante: ' .. label }; keys[#keys + 1] = k end
    for k, label in pairs(data.aggravants) do fields[#fields + 1] = { type = 'checkbox', label = 'Agravante: ' .. label }; keys[#keys + 1] = k end
    local r = lib.inputDialog('Prender (réu primário e reincidência são automáticos)', fields)
    if not r then return end
    local mods = {}
    for i, k in ipairs(keys) do mods[k] = r[i + 1] == true end
    local res = lib.callback.await('spc_police:jail', false, target, r[1], mods)
    if res and res.ok then
        notify(('Preso: %d meses, multa %s (atenuantes −%d%%, agravantes +%d%%).'):format(res.months, brl(res.fine), res.att, res.agg), 'success')
    else notify(res and res.error or 'Não foi possível.', 'error') end
end

local function fineMenu(target)
    local r = lib.inputDialog('Multar', { { type = 'number', label = 'Valor em reais (100 a 50.000)', min = 100, max = 50000, required = true },
        { type = 'input', label = 'Motivo', required = true, min = 5, max = 120 } })
    if not r then return end
    local res = lib.callback.await('spc_police:fine', false, target, r[1], r[2])
    if res and res.ok then notify(res.paid and 'Multa paga na hora.' or 'Multa registrada em aberto (sem saldo).', 'success')
    else notify(res and res.error or 'Não foi possível.', 'error') end
end

exports.ox_target:addGlobalPlayer({
    { name = 'spc_police_cuff', icon = 'fa-solid fa-handcuffs', label = 'Algemar / desalgemar', distance = P.CUFF_DIST,
        canInteract = function() return cop() end,
        onSelect = function(d) TriggerServerEvent('spc_police:cuff', sid(d.entity)) end },
    { name = 'spc_police_escort', icon = 'fa-solid fa-people-pulling', label = 'Escoltar / soltar', distance = P.CUFF_DIST,
        canInteract = function(e) return cop() and stOf(e).handcuffed == true end,
        onSelect = function(d) TriggerServerEvent('spc_police:escort', sid(d.entity)) end },
    { name = 'spc_police_seat', icon = 'fa-solid fa-car-side', label = 'Colocar no veículo', distance = P.CUFF_DIST,
        canInteract = function(e) return cop() and stOf(e).handcuffed == true end,
        onSelect = function(d)
            local v = closestVehicle()
            if not v then return notify('Nenhum veículo perto.', 'error') end
            TriggerServerEvent('spc_police:seat', sid(d.entity), VehToNet(v), false)
        end },
    { name = 'spc_police_search', icon = 'fa-solid fa-magnifying-glass', label = 'Revistar', distance = P.CUFF_DIST,
        canInteract = function(e) local st = stOf(e) return cop() and (st.handcuffed == true or st.downed == true) end,
        onSelect = function(d) TriggerServerEvent('spc_police:search', sid(d.entity)) end },
    { name = 'spc_police_fine', icon = 'fa-solid fa-file-invoice-dollar', label = 'Multar', distance = 3.0,
        canInteract = function() return cop() end, onSelect = function(d) fineMenu(sid(d.entity)) end },
    { name = 'spc_police_breath', icon = 'fa-solid fa-wine-bottle', label = 'Bafômetro', distance = 2.0,
        canInteract = function() return cop() end,
        onSelect = function(d)
            local r = lib.callback.await('spc_police:breath', false, sid(d.entity))
            if not r then return end
            local txt = r.verdict == 'negative' and 'negativo' or (r.verdict == 'infraction' and 'infração (multa)' or 'CRIME (art. dirigir sob efeito de álcool)')
            notify(('Bafômetro: %.2f mg/L — %s.'):format(r.mg, txt), r.verdict == 'negative' and 'success' or 'warning')
        end },
    { name = 'spc_police_jail', icon = 'fa-solid fa-building-shield', label = 'Prender', distance = P.JAIL_DIST,
        canInteract = function(e) return cop() and stOf(e).handcuffed == true end, onSelect = function(d) jailMenu(sid(d.entity)) end },
})

-- tirar do veículo: olhando para o carro
exports.ox_target:addGlobalVehicle({
    { name = 'spc_police_unseat', icon = 'fa-solid fa-person-walking-arrow-right', label = 'Tirar preso do veículo', distance = 3.0,
        canInteract = function(veh)
            if not cop() then return false end
            for seat = -1, GetVehicleMaxNumberOfPassengers(veh) - 1 do
                local ped = GetPedInVehicleSeat(veh, seat)
                if ped ~= 0 and IsPedAPlayer(ped) and stOf(ped).handcuffed then return true end
            end
            return false
        end,
        onSelect = function(d)
            for seat = -1, GetVehicleMaxNumberOfPassengers(d.entity) - 1 do
                local ped = GetPedInVehicleSeat(d.entity, seat)
                if ped ~= 0 and IsPedAPlayer(ped) and stOf(ped).handcuffed then TriggerServerEvent('spc_police:seat', sid(ped), nil, true) end
            end
        end },
})

-- ===== efeitos no algemado =====
local cuffed = false
RegisterNetEvent('spc_police:cuffed', function(on)
    cuffed = on
    local ped = PlayerPedId()
    if on then
        lib.requestAnimDict('mp_arresting')
        TaskPlayAnim(ped, 'mp_arresting', 'idle', 8.0, -8.0, -1, 49, 0, false, false, false)
        SetEnableHandcuffs(ped, true)
        SetCurrentPedWeapon(ped, GetHashKey('WEAPON_UNARMED'), true)
        notify('Você foi algemado.', 'warning')
    else
        ClearPedTasks(ped)
        SetEnableHandcuffs(ped, false)
        DetachEntity(ped, true, false)
        notify('Você foi desalgemado.')
    end
end)

CreateThread(function()
    local attachedTo = nil
    while true do
        local sleep = 500
        if cuffed or LocalPlayer.state.handcuffed then
            sleep = 0
            local ped = PlayerPedId()
            for _, c in ipairs({ 21, 22, 23, 24, 25, 37, 44, 45, 140, 141, 142, 143, 257, 263, 264, 75 }) do DisableControlAction(0, c, true) end
            if not IsEntityPlayingAnim(ped, 'mp_arresting', 'idle', 3) and not IsPedInAnyVehicle(ped, false) and not IsPedRagdoll(ped) then
                TaskPlayAnim(ped, 'mp_arresting', 'idle', 8.0, -8.0, -1, 49, 0, false, false, false)
            end
            local by = LocalPlayer.state.escortedBy
            if by and by ~= attachedTo then
                local pl = GetPlayerFromServerId(by)
                if pl ~= -1 then
                    AttachEntityToEntity(ped, GetPlayerPed(pl), 11816, 0.38, 0.45, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
                    attachedTo = by
                end
            elseif not by and attachedTo then
                DetachEntity(ped, true, false); attachedTo = nil
            end
        elseif attachedTo then
            DetachEntity(PlayerPedId(), true, false); attachedTo = nil
        end
        Wait(sleep)
    end
end)

RegisterNetEvent('spc_police:seat', function(netId)
    local veh = NetToVeh(netId)
    if veh == 0 then return end
    local ped = PlayerPedId()
    DetachEntity(ped, true, false)
    for _, seat in ipairs({ 1, 2, 0 }) do
        if IsVehicleSeatFree(veh, seat) then TaskWarpPedIntoVehicle(ped, veh, seat) return end
    end
end)

RegisterNetEvent('spc_police:unseat', function()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then TaskLeaveVehicle(ped, veh, 16) end
end)

-- ===== presídio =====
local jailLeft = 0
RegisterNetEvent('spc_police:jailed', function(minutes) jailLeft = minutes or 0 end)

-- trabalho no presídio: marcador amarelo; E faz a tarefa (15 s) e tira 1 min da pena (até metade da pena)
CreateThread(function()
    local spot, working = nil, false
    while true do
        if jailLeft > 0 then
            if not spot and not working then
                local r = lib.callback.await('spc_police:jailWorkStart', false)
                if r and r.spot then spot = P.WORK_SPOTS[r.spot] elseif r and r.done then Wait(30000) end
            end
            if spot then
                local v = vector3(spot.x, spot.y, spot.z)
                DrawMarker(1, v.x, v.y, v.z - 1.0, 0, 0, 0, 0, 0, 0, 1.2, 1.2, 0.6, 255, 200, 0, 140, false, false, 2, false, nil, nil, false)
                if #(GetEntityCoords(cache.ped) - v) < 1.6 then
                    BeginTextCommandDisplayHelp('STRING'); AddTextComponentSubstringPlayerName('~INPUT_CONTEXT~ Varrer o pátio (reduz a pena)'); EndTextCommandDisplayHelp(0, false, true, -1)
                    if IsControlJustReleased(0, 38) and not working then
                        working = true
                        if lib.callback.await('spc_police:jailWork', false, 'start') then
                            TaskStartScenarioInPlace(cache.ped, 'WORLD_HUMAN_JANITOR', 0, true)
                            local ok = lib.progressBar({ duration = P.WORK_SECS * 1000, label = 'Varrendo...', canCancel = true, disable = { move = true, combat = true } })
                            ClearPedTasks(cache.ped)
                            if ok then
                                local r = lib.callback.await('spc_police:jailWork', false, 'done')
                                if r and r.ok then notify(('Tarefa feita. Faltam %d min.'):format(r.left), 'success') end
                                spot = nil
                            end
                        end
                        working = false
                    end
                end
                Wait(0)
            else Wait(1000) end
        else spot = nil Wait(2000) end
    end
end)
CreateThread(function()
    while true do
        if jailLeft > 0 then
            SetTextFont(4); SetTextScale(0.45, 0.45); SetTextColour(255, 200, 80, 230); SetTextOutline()
            BeginTextCommandDisplayText('STRING'); AddTextComponentSubstringPlayerName(('Presídio · faltam %d min (só conta online)'):format(jailLeft))
            EndTextCommandDisplayText(0.015, 0.75)
            Wait(0)
        else Wait(1000) end
    end
end)

-- ===== MDT =====
RegisterCommand('mdt', function()
    if not cop() then return notify('Só policiais em serviço.', 'error') end
    local r = lib.inputDialog('MDT — consulta', { { type = 'select', label = 'Buscar', options = { { value = 'p', label = 'Pessoa (nome, RG ou telefone)' },
        { value = 'v', label = 'Veículo (placa)' } }, default = 'p', required = true }, { type = 'input', label = 'Texto', required = true, min = 3 } })
    if not r then return end
    if r[1] == 'v' then
        local v = lib.callback.await('spc_police:mdtPlate', false, r[2])
        if not v then return notify('Placa não encontrada.', 'error') end
        return lib.alertDialog({ header = 'Veículo ' .. v.plate, centered = true, content = ('Modelo: %s  \nDono: %s  \nRG: %s  \nSituação: %s%s'):format(
            v.model, v.first_name and (v.first_name .. ' ' .. v.last_name) or '—', v.rg or '—', v.state, (v.stolen == 1 or v.stolen == true) and '  \n**ROUBADO**' or '') })
    end
    local list = lib.callback.await('spc_police:mdtPerson', false, r[2]) or {}
    if #list == 0 then return notify('Ninguém encontrado.', 'error') end
    local o = {}
    for _, p in ipairs(list) do
        o[#o + 1] = { title = p.first_name .. ' ' .. p.last_name, description = ('RG %s · %s · %d multas em aberto · %d registros'):format(p.rg, p.phone_number, #p.fines, #p.records),
            onSelect = function()
                local lines = { ('**Nascimento:** %s  \n**RG:** %s  \n**Telefone:** %s%s'):format(p.birth, p.rg, p.phone_number, p.jail_minutes > 0 and ('  \n**Preso:** %d min'):format(p.jail_minutes) or '') }
                lines[#lines + 1] = '\n**Multas em aberto**'
                for _, f in ipairs(p.fines) do lines[#lines + 1] = ('- %s — %s (%s)'):format(brl(f.amount), f.reason, f.at) end
                lines[#lines + 1] = '\n**Ficha criminal**'
                for _, c in ipairs(p.records) do lines[#lines + 1] = ('- %s — art. %s — %d meses'):format(c.at, table.concat(json.decode(c.charges) or {}, ', '), c.sentence_months) end
                lines[#lines + 1] = '\n**Veículos**'
                for _, v in ipairs(p.vehicles) do lines[#lines + 1] = ('- %s (%s) — %s'):format(v.plate, v.model, v.state) end
                lib.alertDialog({ header = p.first_name .. ' ' .. p.last_name, content = table.concat(lines, '\n'), centered = true, size = 'lg' })
            end }
    end
    lib.registerContext({ id = 'spc_mdt', title = 'MDT — resultados', options = o })
    lib.showContext('spc_mdt')
end, false)
