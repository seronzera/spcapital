-- Utilitários do cliente do Projeto ET
SPCZC = SPCZC or {}
local U = {}

function U.loadModel(name)
    local hash = type(name) == 'number' and name or GetHashKey(name)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local timeout = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(0) end
    return HasModelLoaded(hash) and hash or nil
end

function U.loadDict(dict)
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < timeout do Wait(0) end
    return HasAnimDictLoaded(dict)
end

--- Ped local (não sincronizado), usado nos NPCs ambientes. `networked` só para perseguidores.
function U.spawnPed(model, c, networked)
    local hash = U.loadModel(model)
    if not hash then return nil end
    local ped = CreatePed(4, hash, c.x, c.y, c.z - 1.0, c.h or 0.0, networked == true, true)
    SetModelAsNoLongerNeeded(hash)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedKeepTask(ped, true)
    SetPedCanRagdollFromPlayerImpact(ped, false)
    return ped
end

function U.giveWeapon(ped, weapon)
    if weapon then GiveWeaponToPed(ped, GetHashKey(weapon), 999, false, true) end
end

function U.delete(ent)
    if ent and DoesEntityExist(ent) then
        SetEntityAsMissionEntity(ent, true, true)
        DeleteEntity(ent)
    end
end

function U.playerPos() return GetEntityCoords(PlayerPedId()) end

function U.dist(a, b) return SPCZ.Core.distance({ x = a.x, y = a.y, z = a.z }, { x = b.x, y = b.y, z = b.z }) end

function U.notify(msg, kind) lib.notify({ title = 'Fort Zancudo', description = msg, type = kind or 'inform' }) end

function U.readText(title, text)
    lib.alertDialog({ header = title, content = text, centered = true, size = 'md' })
end

-- Grupos de relacionamento: neutros até o alarme
AddRelationshipGroup('SPCZ_ARMY')
AddRelationshipGroup('SPCZ_ALIEN')
function U.setHostile(hostile)
    local rel = hostile and 5 or 1 -- 5 = ódio, 1 = respeito
    for _, g in ipairs({ 'SPCZ_ARMY', 'SPCZ_ALIEN' }) do
        SetRelationshipBetweenGroups(rel, GetHashKey(g), GetHashKey('PLAYER'))
        SetRelationshipBetweenGroups(rel, GetHashKey('PLAYER'), GetHashKey(g))
    end
end
U.setHostile(false)

SPCZC.U = U
