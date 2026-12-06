-- Prédio da Locadora Capital: esconde o toldo antigo, carro em exposição girando e elevador.
-- Tudo aqui é visual/local (nenhuma regra de jogo, nenhum dinheiro).
local L = SPCLocadora

-- 1) toldo antigo do aeroporto some (o prédio ocupa o lugar dele)
CreateThread(function()
    for _, h in ipairs(L.Hide) do
        CreateModelHide(h.x, h.y, h.z, h.radius, joaat(h.model), true)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, h in ipairs(L.Hide) do
        RemoveModelHide(h.x, h.y, h.z, h.radius, joaat(h.model), false)
    end
end)

-- 2) carro em exposição no pódio (veículo local, não sincronizado)
local SHOW_MODEL = `tailgater`
local showVeh, showHeading = nil, L.heading(0.0, -1.0)

local function spawnShowroom()
    RequestModel(SHOW_MODEL)
    local t = GetGameTimer() + 10000
    while not HasModelLoaded(SHOW_MODEL) and GetGameTimer() < t do Wait(50) end
    if not HasModelLoaded(SHOW_MODEL) then return end
    local p = L.Points.showroom
    local x, y, z = L.toWorld(p[1], p[2], p[3])
    showVeh = CreateVehicle(SHOW_MODEL, x, y, z + 0.05, showHeading, false, false)
    SetModelAsNoLongerNeeded(SHOW_MODEL)
    SetEntityInvincible(showVeh, true)
    SetVehicleDoorsLocked(showVeh, 2)
    SetVehicleDirtLevel(showVeh, 0.0)
    SetVehicleNumberPlateText(showVeh, 'CAPITAL')
    SetVehicleColours(showVeh, 89, 89)          -- amarelo
    SetVehicleOnGroundProperly(showVeh)
    FreezeEntityPosition(showVeh, true)
    SetEntityCanBeDamaged(showVeh, false)
end

CreateThread(function()
    local sx, sy, sz = L.toWorld(L.Points.showroom[1], L.Points.showroom[2], L.Points.showroom[3])
    local spot = vector3(sx, sy, sz)
    while true do
        local dist = #(GetEntityCoords(PlayerPedId()) - spot)
        if dist < 120.0 then
            if not showVeh or not DoesEntityExist(showVeh) then spawnShowroom() end
            if showVeh and dist < 40.0 then
                showHeading = (showHeading + 0.15) % 360.0
                SetEntityHeading(showVeh, showHeading)
                Wait(0)
            else
                Wait(500)
            end
        else
            if showVeh and DoesEntityExist(showVeh) then DeleteEntity(showVeh) end
            showVeh = nil
            Wait(2000)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and showVeh and DoesEntityExist(showVeh) then DeleteEntity(showVeh) end
end)

-- 3) elevador (térreo ↔ 1º andar)
local function goTo(point)
    local ped = PlayerPedId()
    local x, y, z = L.toWorld(point[1], point[2], point[3])
    DoScreenFadeOut(350)
    while not IsScreenFadedOut() do Wait(10) end
    SetEntityCoords(ped, x, y, z + 0.95, false, false, false, false)
    SetEntityHeading(ped, L.heading(0.0, -1.0))
    Wait(400)
    DoScreenFadeIn(350)
end

CreateThread(function()
    local floors = {
        { from = L.Points.elevatorGround, to = L.Points.elevatorUpper, label = 'Subir para o 1º andar', icon = 'fa-solid fa-arrow-up' },
        { from = L.Points.elevatorUpper, to = L.Points.elevatorGround, label = 'Descer para o térreo', icon = 'fa-solid fa-arrow-down' },
    }
    for i, f in ipairs(floors) do
        local x, y, z = L.toWorld(f.from[1], f.from[2] + 0.5, f.from[3] + 1.1)
        exports.ox_target:addSphereZone({
            coords = vec3(x, y, z), radius = 0.9, debug = false,
            options = { {
                name = 'spc_locadora_elevador_' .. i, icon = f.icon, label = f.label, distance = 2.0,
                onSelect = function() goTo(f.to) end,
            } },
        })
    end
end)
