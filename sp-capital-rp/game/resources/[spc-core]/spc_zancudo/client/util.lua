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

---------------------------------------------------------------------------
-- UI com natives do jogo (sem NUI no essencial — spec §2, robustez)
---------------------------------------------------------------------------
--- Legenda na parte de baixo da tela (como as falas do modo história).
function U.subtitle(text, ms)
    BeginTextCommandPrint('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandPrint(ms or 4000, true)
end

--- Texto de ajuda no canto (ex.: "~INPUT_CONTEXT~ pagar o resgate").
function U.help(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, false, -1)
end

--- Texto centralizado (chamar a cada frame).
function U.centerText(text, y, scale, r, g, b)
    SetTextFont(4); SetTextScale(scale or 0.6, scale or 0.6); SetTextCentre(true)
    SetTextColour(r or 255, g or 255, b or 255, 255); SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.5, y or 0.8)
end

--- Barra de progresso de "segurar a tecla" (chamar a cada frame). frac 0–1.
function U.holdBar(frac, label)
    DrawRect(0.5, 0.88, 0.22, 0.022, 0, 0, 0, 170)
    DrawRect(0.5 - 0.11 + 0.11 * frac, 0.88, 0.22 * frac, 0.018, 60, 170, 255, 230)
    if label then U.centerText(label, 0.85, 0.42) end
end

--- Segurar uma tecla por `ms` (padrão 2 s, spec: "segurar E 2 s"). Chamar a cada frame; devolve true ao completar.
local held = {}
function U.hold(control, ms, label)
    ms = ms or 2000
    if IsControlPressed(0, control) or IsDisabledControlPressed(0, control) then
        held[control] = held[control] or GetGameTimer()
        local frac = math.min(1.0, (GetGameTimer() - held[control]) / ms)
        U.holdBar(frac, label)
        if frac >= 1.0 then held[control] = nil; return true end
    else
        held[control] = nil
    end
    return false
end

function U.beep(name, set) PlaySoundFrontend(-1, name or 'TIMER_STOP', set or 'HUD_MINI_GAME_SOUNDSET', true) end
