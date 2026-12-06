-- ox_target: médico reanima/examina; NPC Dr. Plantão na recepção dos hospitais
local E = SPCEms

local function isMedic()
    local g = LocalPlayer.state.groups
    return type(g) == 'table' and g.ems ~= nil
end

exports.ox_target:addGlobalPlayer({
    {
        name = 'spc_ems_revive', icon = 'fa-solid fa-heart-pulse', label = 'Reanimar', distance = E.REVIVE_RANGE,
        canInteract = function(entity)
            if not isMedic() then return false end
            local id = GetPlayerServerId(NetworkGetPlayerIndexFromPed(entity))
            return Player(id).state.downed == true
        end,
        onSelect = function(data)
            local id = GetPlayerServerId(NetworkGetPlayerIndexFromPed(data.entity))
            if lib.progressBar({ duration = 8000, label = 'Reanimando', canCancel = true, disable = { move = true, combat = true },
                anim = { dict = 'mini@cpr@char_a@cpr_str', clip = 'cpr_pumpchest' } }) then
                TriggerServerEvent('spc_ems:revive', id)
            end
        end,
    },
    {
        name = 'spc_ems_check', icon = 'fa-solid fa-stethoscope', label = 'Ver ferimentos', distance = E.REVIVE_RANGE,
        canInteract = function() return isMedic() end,
        onSelect = function(data)
            local id = GetPlayerServerId(NetworkGetPlayerIndexFromPed(data.entity))
            local r = lib.callback.await('spc_ems:injuriesOf', false, id)
            if not r then return lib.notify({ title = 'Hospital', description = 'Só médicos em serviço podem examinar.', type = 'error' }) end
            local lines = {}
            for part, v in pairs(r.injuries) do
                lines[#lines + 1] = ('%s: %s (%dx)%s'):format(E.PART_LABEL[part] or part, E.KIND_LABEL[v.kind] or v.kind, v.count,
                    E.bleeds(v.kind) and ' — sangrando' or '')
            end
            if #lines == 0 then lines[1] = 'Nenhum ferimento visível.' end
            if r.downed then table.insert(lines, 1, '**Inconsciente**') end
            lib.alertDialog({ header = 'Exame', content = table.concat(lines, '  \n'), centered = true })
        end,
    },
})

-- NPC da recepção
local MODEL = GetHashKey('s_m_m_doctor_01')
local peds = {}
CreateThread(function()
    RequestModel(MODEL)
    local t = GetGameTimer() + 10000
    while not HasModelLoaded(MODEL) and GetGameTimer() < t do Wait(50) end
    for i, h in ipairs(E.HOSPITALS) do
        local ped = CreatePed(4, MODEL, h.desk.x, h.desk.y, h.desk.z - 1.0, (h.spawn.h + 180.0) % 360.0, false, true)
        SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
        peds[#peds + 1] = ped
        exports.ox_target:addLocalEntity(ped, {
            {
                name = 'spc_ems_npc' .. i, icon = 'fa-solid fa-user-doctor', label = 'Dr. Plantão: tratamento (R$ 800)', distance = 2.5,
                onSelect = function()
                    if lib.progressBar({ duration = 6000, label = 'Sendo atendido', canCancel = true, disable = { move = true, combat = true } }) then
                        local r = lib.callback.await('spc_ems:npcTreat', false, i)
                        if not r.ok then lib.notify({ title = 'Hospital', description = r.error or 'Não foi possível.', type = 'error' }) end
                    end
                end,
            },
        })
        local blip = AddBlipForCoord(h.spawn.x, h.spawn.y, h.spawn.z)
        SetBlipSprite(blip, 61); SetBlipColour(blip, 1); SetBlipScale(blip, 0.8); SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(h.name); EndTextCommandSetBlipName(blip)
    end
    SetModelAsNoLongerNeeded(MODEL)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, p in ipairs(peds) do DeleteEntity(p) end
end)
