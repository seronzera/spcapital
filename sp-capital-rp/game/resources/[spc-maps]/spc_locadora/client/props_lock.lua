-- Prende no lugar todos os móveis/objetos do GTA que o prédio usa (lista gerada em props_data.lua).
-- Sem isso, um esbarrão derruba bebedouro, cadeira, planta... e o objeto fica jogado no chão.
-- Visual/local: cada cliente congela a própria cópia do objeto; nenhuma regra de jogo.
local L = SPCLocadora
local LIST = SPCLocadoraProps or {}

-- modelo → lista de índices (para achar o "dono" de cada objeto que aparece no jogo)
local byModel = {}
for i, p in ipairs(LIST) do
    local h = joaat(p[1])
    byModel[h] = byModel[h] or {}
    table.insert(byModel[h], i)
end

local claimed = {}   -- índice da lista → entidade
local owner = {}     -- entidade → índice

local function lock(ent, i)
    local p = LIST[i]
    local pos = GetEntityCoords(ent)
    local dx, dy, dz = pos.x - p[2], pos.y - p[3], pos.z - p[4]
    local dh = math.abs(((GetEntityHeading(ent) - p[5]) + 180.0) % 360.0 - 180.0)
    if dx * dx + dy * dy + dz * dz > 0.0004 or dh > 0.5 then
        SetEntityCoordsNoOffset(ent, p[2], p[3], p[4], false, false, false)
        SetEntityHeading(ent, p[5])
    end
    FreezeEntityPosition(ent, true)
    SetEntityCanBeDamaged(ent, false)
    SetDisableFragDamage(ent, true)
    SetEntityInvincible(ent, true)
end

local function nearestFree(ent, model)
    local idx = byModel[model]
    if not idx then return nil end
    local pos = GetEntityCoords(ent)
    local best, bestD = nil, 9.0          -- até 3 m (objeto já derrubado antes de prender)
    for _, i in ipairs(idx) do
        local c = claimed[i]
        if not c or not DoesEntityExist(c) then
            local p = LIST[i]
            local dx, dy, dz = pos.x - p[2], pos.y - p[3], pos.z - p[4]
            local d = dx * dx + dy * dy + dz * dz
            if d < bestD then best, bestD = i, d end
        end
    end
    return best
end

CreateThread(function()
    if #LIST == 0 then return end
    local cx, cy, cz = L.toWorld(0.0, -10.0, 4.0)
    local center = vector3(cx, cy, cz)
    while true do
        if #(GetEntityCoords(PlayerPedId()) - center) < 90.0 then
            for _, ent in ipairs(GetGamePool('CObject')) do
                local i = owner[ent]
                if i and claimed[i] == ent then
                    if not IsEntityPositionFrozen(ent) then lock(ent, i) end
                elseif #(GetEntityCoords(ent) - center) < 75.0 then
                    local model = GetEntityModel(ent)
                    if byModel[model] then
                        i = nearestFree(ent, model)
                        if i then
                            claimed[i] = ent; owner[ent] = i
                            lock(ent, i)
                        end
                    end
                end
            end
            -- solta referências de objetos que saíram do jogo (streaming)
            for e, i in pairs(owner) do
                if not DoesEntityExist(e) then owner[e] = nil; if claimed[i] == e then claimed[i] = nil end end
            end
            Wait(250)
        else
            Wait(2000)
        end
    end
end)
