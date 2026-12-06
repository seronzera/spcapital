-- Cliente da mecânica v1: kit de reparo, opções da oficina no veículo e autopeças. Spec: specs/mecanica.md
local M = SPCMechanic
local busy, isMechanic = false, false
local function notify(msg, kind) lib.notify({ title = 'Mecânica', description = msg, type = kind or 'inform' }) end

local LABEL = { kit = 'Usando o kit de reparo...', repair = 'Consertando o veículo...', wash = 'Lavando o veículo...' }

local function work(kind, veh)
    if busy or not veh or veh == 0 then return end
    busy = true
    local r = lib.callback.await('spc_mechanic:start', false, kind, NetworkGetNetworkIdFromEntity(veh))
    if not r or not r.ok then busy = false return notify(r and r.error or 'Não deu.', 'error') end
    TaskTurnPedToFaceEntity(cache.ped, veh, 1000)
    Wait(800)
    local done = lib.progressBar({ duration = r.secs * 1000, label = LABEL[kind], canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = kind == 'wash' and { scenario = 'WORLD_HUMAN_MAID_CLEAN' } or { dict = 'mini@repair', clip = 'fixing_a_player', flag = 1 } })
    ClearPedTasks(cache.ped)
    local x = lib.callback.await('spc_mechanic:finish', false, done == true)
    if done and x and x.ok then
        notify(kind == 'kit' and 'Deu para rodar. Leve a uma oficina.' or (kind == 'wash' and 'Veículo limpo.' or 'Veículo consertado.'), 'success')
    elseif done then notify(x and x.error or 'Não deu.', 'error') end
    busy = false
end

-- o kit vira item usável (items.lua: client.export = 'spc_mechanic.useKit')
exports('useKit', function()
    if IsPedInAnyVehicle(cache.ped, false) then return notify('Saia do veículo.', 'error') end
    local veh = lib.getClosestVehicle(GetEntityCoords(cache.ped), 3.0, false)
    if not veh then return notify('Nenhum veículo perto.', 'error') end
    work('kit', veh)
end)

-- quem tem o veículo aplica o conserto (o servidor escolhe)
RegisterNetEvent('spc_mechanic:apply', function(netId, kind, kitEngine)
    if not NetworkDoesNetworkIdExist(netId) then return end
    local veh = NetToVeh(netId)
    if veh == 0 or not DoesEntityExist(veh) then return end
    if kind == 'kit' then
        if GetVehicleEngineHealth(veh) < kitEngine then SetVehicleEngineHealth(veh, kitEngine + 0.0) end
        if GetVehiclePetrolTankHealth(veh) < kitEngine then SetVehiclePetrolTankHealth(veh, kitEngine + 0.0) end
        SetVehicleUndriveable(veh, false)
    elseif kind == 'repair' then
        SetVehicleFixed(veh); SetVehicleDeformationFixed(veh)
        SetVehicleEngineHealth(veh, 1000.0); SetVehicleBodyHealth(veh, 1000.0); SetVehiclePetrolTankHealth(veh, 1000.0)
        for i = 0, 7 do SetVehicleTyreFixed(veh, i) end
        SetVehicleUndriveable(veh, false)
    elseif kind == 'wash' then
        SetVehicleDirtLevel(veh, 0.0); WashDecalsFromVehicle(veh, 1.0)
    end
end)

-- oficina: opções no veículo só para mecânico em serviço perto da oficina
CreateThread(function()
    while true do
        isMechanic = lib.callback.await('spc_mechanic:isMechanic', false) == true
        Wait(isMechanic and 15000 or 30000)
    end
end)

exports.ox_target:addGlobalVehicle({
    { name = 'spc_mechanic_repair', icon = 'fa-solid fa-wrench', label = 'Reparo completo (1 peça)', distance = 3.0,
        canInteract = function() return isMechanic and not busy and not IsPedInAnyVehicle(cache.ped, false) end,
        onSelect = function(data) work('repair', data.entity) end },
    { name = 'spc_mechanic_wash', icon = 'fa-solid fa-soap', label = 'Lavar', distance = 3.0,
        canInteract = function() return isMechanic and not busy and not IsPedInAnyVehicle(cache.ped, false) end,
        onSelect = function(data) work('wash', data.entity) end },
})

-- autopeças
CreateThread(function()
    local p = M.PARTS_SHOP
    local m = joaat('s_m_y_xmech_02')
    lib.requestModel(m)
    local ped = CreatePed(4, m, p.x, p.y, p.z - 1.0, p.h, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(m)
    exports.ox_target:addLocalEntity(ped, { { name = 'spc_mechanic_parts', icon = 'fa-solid fa-gears', label = 'Autopeças', distance = 2.5,
        onSelect = function()
            local i = lib.inputDialog(('Peças automotivas — R$ %d cada'):format(M.PARTS_PRICE // 100),
                { { type = 'number', label = ('Quantas (1 a %d)'):format(M.PARTS_MAX), min = 1, max = M.PARTS_MAX, default = 1, required = true } })
            if not i then return end
            local r = lib.callback.await('spc_mechanic:buyParts', false, i[1])
            if r and r.ok then notify('Peças compradas.', 'success') else notify(r and r.error or 'Não deu.', 'error') end
        end } })
    local b = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(b, 446); SetBlipColour(b, 47); SetBlipScale(b, 0.7); SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Autopeças'); EndTextCommandSetBlipName(b)
end)
