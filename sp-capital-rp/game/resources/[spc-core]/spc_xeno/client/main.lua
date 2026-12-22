-- Pistola Xeno: raio azul (estilo filme de alienígena), aura e levitação de quem é atingido.
-- O dano base vem do weapons.meta; aqui ficam o visual, a levitação e o dano extra enquanto flutua.
local X = SPCX.Core
local Cfg = X.Config
local XENO = GetHashKey(X.Weapon)
local C = Cfg.Color
local FX = 'scr_rcbarry1' -- efeitos alienígenas do jogo base (raio, carga, impacto)
local tracked = {}        -- NPCs armados com a Xeno controlados por este cliente
local levitating = {}     -- ped → { untilT, startZ, startT, ticks, fx }

AddTextEntry('WT_XENOPISTOL', X.Label)

local function loadFx()
    RequestNamedPtfxAsset(FX)
    local t = GetGameTimer() + 3000
    while not HasNamedPtfxAssetLoaded(FX) and GetGameTimer() < t do Wait(0) end
    return HasNamedPtfxAssetLoaded(FX)
end

local function burst(name, pos, scale)
    if not loadFx() then return end
    UseParticleFxAssetNextCall(FX)
    SetParticleFxNonLoopedColour(C.r / 255, C.g / 255, C.b / 255)
    StartParticleFxNonLoopedAtCoord(name, pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, scale, false, false, false)
end

--- Desenha o raio azul de `from` até `to` por alguns instantes.
local function beam(from, to)
    burst('scr_alien_impact_bul', from, 0.5)
    burst('scr_alien_impact', to, 1.0)
    CreateThread(function()
        local endT = GetGameTimer() + Cfg.BeamMs
        while GetGameTimer() < endT do
            for k = -1, 1 do
                local o = k * 0.012
                DrawLine(from.x, from.y + o, from.z + o, to.x, to.y + o, to.z + o, C.r, C.g, C.b, 230)
            end
            DrawLine(from.x, from.y, from.z, to.x, to.y, to.z, 210, 240, 255, 255) -- núcleo claro do raio
            DrawLightWithRange(to.x, to.y, to.z, C.r, C.g, C.b, 4.0, 6.0)
            DrawLightWithRange(from.x, from.y, from.z, C.r, C.g, C.b, 2.0, 4.0)
            Wait(0)
        end
    end)
end

RegisterNetEvent('spc_xeno:client:beam', function(from, to) beam(from, to) end)

local function muzzleOf(ped)
    local w = GetCurrentPedWeaponEntityIndex(ped)
    if w and w ~= 0 then return GetOffsetFromEntityInWorldCoords(w, 0.30, 0.0, 0.04) end
    return GetPedBoneCoords(ped, 57005, 0.15, 0.0, 0.0) -- mão direita
end

local function aimEnd(from)
    local camRot = GetGameplayCamRot(2)
    local p, y = math.rad(camRot.x), math.rad(camRot.z)
    local dir = vector3(-math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p))
    return from + dir * Cfg.Range
end

local function fire(from, to)
    beam(from, to)
    TriggerServerEvent('spc_xeno:server:beam', from, to)
end

-- Disparos do próprio jogador
CreateThread(function()
    while true do
        local ped = PlayerPedId()
        if GetSelectedPedWeapon(ped) == XENO then
            if IsPedShooting(ped) then
                local from = muzzleOf(ped)
                local hit, impact = GetPedLastWeaponImpactCoord(ped)
                fire(from, hit and impact or aimEnd(from))
            end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

-- Disparos de NPCs (alienígenas) controlados por este cliente
exports('Track', function(ped) tracked[ped] = true end)
CreateThread(function()
    while true do
        local any = false
        for ped in pairs(tracked) do
            if not DoesEntityExist(ped) or IsEntityDead(ped) then
                tracked[ped] = nil
            else
                any = true
                if IsPedShooting(ped) then
                    local from = muzzleOf(ped)
                    local target = GetEntityCoords(PlayerPedId())
                    local to = #(target - from) <= Cfg.Range and target + vector3(0.0, 0.0, 0.3) or from + GetEntityForwardVector(ped) * Cfg.Range
                    fire(from, to)
                end
            end
        end
        Wait(any and 0 or 500)
    end
end)

---------------------------------------------------------------------------
-- Levitação de quem é atingido (aplicada por quem controla o ped atingido)
---------------------------------------------------------------------------
local function levitate(ped)
    local now = GetGameTimer()
    local l = levitating[ped]
    if l then l.untilT = now + Cfg.LevitateMs return end
    l = { untilT = now + Cfg.LevitateMs, startZ = GetEntityCoords(ped).z, startT = now, ticks = 0 }
    levitating[ped] = l
    CreateThread(function()
        if loadFx() then
            UseParticleFxAssetNextCall(FX)
            l.fx = StartParticleFxLoopedOnEntity('scr_alien_charging', ped, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.3, false, false, false)
            SetParticleFxLoopedColour(l.fx, C.r / 255, C.g / 255, C.b / 255, false)
        end
        SetPedToRagdoll(ped, Cfg.LevitateMs + 1500, Cfg.LevitateMs + 1500, 0, false, false, false)
        while GetGameTimer() < l.untilT and DoesEntityExist(ped) and not IsEntityDead(ped) do
            local t = GetGameTimer()
            local pos = GetEntityCoords(ped)
            SetPedToRagdoll(ped, 1000, 1000, 0, false, false, false)
            SetEntityVelocity(ped, 0.0, 0.0, X.liftVelocity(pos.z, l.startZ, t - l.startT, Cfg))
            DrawLightWithRange(pos.x, pos.y, pos.z, C.r, C.g, C.b, 3.0, 5.0) -- aura azul
            local due = X.ticksDue(t - l.startT, l.ticks, Cfg)
            if due > 0 then
                l.ticks = l.ticks + due
                ApplyDamageToPed(ped, Cfg.TickDamage * due, false)
            end
            Wait(0)
        end
        if l.fx then StopParticleFxLooped(l.fx, false) end
        levitating[ped] = nil -- a gravidade faz o resto
    end)
end

AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' then return end
    local victim, weapon = args[1], args[7]
    if weapon ~= XENO or not DoesEntityExist(victim) or not IsEntityAPed(victim) or IsEntityDead(victim) then return end
    if victim == PlayerPedId() or NetworkHasControlOfEntity(victim) then levitate(victim) end
end)

exports('IsXeno', function(hash) return hash == XENO end)
