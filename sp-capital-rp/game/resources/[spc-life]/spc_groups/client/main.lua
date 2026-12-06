-- Cliente dos grupos: ponto de serviço com ox_target e blip. Quem decide é o servidor.
local G = SPCGroups
CreateThread(function()
    local seen = {}
    for name, g in pairs(G.GROUPS) do
        local key = ('%.0f,%.0f'):format(g.point.x, g.point.y)
        if not seen[key] then
            seen[key] = true
            exports.ox_target:addSphereZone({ coords = vec3(g.point.x, g.point.y, g.point.z), radius = 1.5, options = {
                { name = 'spc_duty_' .. name, icon = 'fa-solid fa-id-badge', label = 'Entrar/sair de serviço', distance = 2.5,
                    canInteract = function()
                        local mine = LocalPlayer.state.groups
                        return type(mine) == 'table' and next(mine) ~= nil
                    end,
                    onSelect = function() TriggerServerEvent('spc_groups:toggleDuty') end },
            } })
        end
    end
end)
