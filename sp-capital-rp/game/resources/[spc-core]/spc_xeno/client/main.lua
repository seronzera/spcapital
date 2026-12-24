-- Armas Xeno (cliente): raio azul, aura, empurrão e aplicação do dano decidido pelo servidor.
-- O cliente NUNCA decide dano: o servidor cancela o dano do jogo (weaponDamageEvent) e manda
-- 'spc_xeno:client:hit' (para o jogador atingido) ou 'spc_xeno:client:hitPed' (para o dono do ped atingido).
-- Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §9
local X = SPCX.Core
local Cfg = X.Config
local C = Cfg.Color
local FX = 'scr_rcbarry1' -- efeitos alienígenas do jogo base (raio, carga, impacto)

local HASHES = {}        -- hash → perfil (4 armas)
for name, p in pairs(X.Weapons) do HASHES[GetHashKey(name)] = { name = name, kind = p.kind, holder = p.holder } end
local LEADER = GetHashKey(X.Item.leader)
local tracked = {}       -- peds (NPCs) vistos segurando uma Xeno: disparos deles também desenham o raio

AddTextEntry('WT_XENOPISTOL', X.Weapons.WEAPON_XENOPISTOL.label)
AddTextEntry('WT_XENOPISTOL_LDR', X.Weapons.WEAPON_XENOPISTOL_LEADER.label)

local function loadFx()
    if HasNamedPtfxAssetLoaded(FX) then return true end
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

--- Raio de `from` até `to`. O do Líder é mais grosso e dourado no núcleo.
local function beam(from, to, kind)
    local leader = kind == 'leader'
    burst('scr_alien_impact_bul', from, leader and 0.8 or 0.5)
    burst('scr_alien_impact', to, leader and 1.6 or 1.0)
    CreateThread(function()
        local endT = GetGameTimer() + Cfg.BeamMs
        local w = leader and 2 or 1
        while GetGameTimer() < endT do
            for k = -w, w do
                local o = k * 0.012
                DrawLine(from.x, from.y + o, from.z + o, to.x, to.y + o, to.z + o, C.r, C.g, C.b, 230)
            end
            if leader then DrawLine(from.x, from.y, from.z, to.x, to.y, to.z, 255, 215, 90, 255)
            else DrawLine(from.x, from.y, from.z, to.x, to.y, to.z, 210, 240, 255, 255) end
            DrawLightWithRange(to.x, to.y, to.z, C.r, C.g, C.b, leader and 6.0 or 4.0, 6.0)
            DrawLightWithRange(from.x, from.y, from.z, C.r, C.g, C.b, 2.0, 4.0)
            Wait(0)
        end
    end)
end

RegisterNetEvent('spc_xeno:client:beam', function(from, to, kind) beam(from, to, kind) end)

local function muzzleOf(ped)
    local w = GetCurrentPedWeaponEntityIndex(ped)
    if w and w ~= 0 then
        local bone = GetEntityBoneIndexByName(w, 'gun_muzzle') -- osso do nosso modelo (tools/xeno-pistol)
        if bone ~= -1 then return GetWorldPositionOfEntityBone(w, bone) end
        return GetOffsetFromEntityInWorldCoords(w, 0.13, 0.0, 0.027)
    end
    return GetPedBoneCoords(ped, 57005, 0.15, 0.0, 0.0) -- mão direita
end

local function aimEnd(from)
    local camRot = GetGameplayCamRot(2)
    local p, y = math.rad(camRot.x), math.rad(camRot.z)
    local dir = vector3(-math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p))
    return from + dir * Cfg.Range
end

local function fire(from, to, kind)
    beam(from, to, kind)
    TriggerServerEvent('spc_xeno:server:beam', from, to, kind)
end

-- Disparos do próprio jogador; a Xeno do Líder tem munição infinita (spec §9)
CreateThread(function()
    local infinite = false
    while true do
        local ped = PlayerPedId()
        local hash = GetSelectedPedWeapon(ped)
        local p = HASHES[hash]
        local wantInfinite = hash == LEADER
        if wantInfinite ~= infinite then
            infinite = wantInfinite
            SetPedInfiniteAmmoClip(ped, infinite)
            if infinite then SetPedInfiniteAmmo(ped, true, LEADER) else SetPedInfiniteAmmo(ped, false, LEADER) end
        end
        if p then
            if IsPedShooting(ped) then
                local from = muzzleOf(ped)
                local hit, impact = GetPedLastWeaponImpactCoord(ped)
                fire(from, hit and impact or aimEnd(from), p.kind)
            end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

-- NPCs com Xeno só existem no Projeto ET: a lista vem do spc_zancudo (só entidades dele; custo zero longe da base)
exports('Track', function(ped) tracked[ped] = true end)
CreateThread(function()
    while true do
        local me = GetEntityCoords(PlayerPedId())
        local list = GetResourceState('spc_zancudo') == 'started' and exports.spc_zancudo:KnownEntities() or {}
        for _, ped in ipairs(list) do
            if IsEntityAPed(ped) and not IsPedAPlayer(ped) and not tracked[ped] and #(GetEntityCoords(ped) - me) <= Cfg.RelayRadius
                and HASHES[GetSelectedPedWeapon(ped)] then
                tracked[ped] = true
            end
        end
        Wait(1500)
    end
end)
CreateThread(function()
    while true do
        local any = false
        for ped in pairs(tracked) do
            if not DoesEntityExist(ped) or IsEntityDead(ped) then
                tracked[ped] = nil
            else
                any = true
                -- só quem controla o NPC relata o raio aos outros; os demais recebem pelo servidor
                if NetworkHasControlOfEntity(ped) and IsPedShooting(ped) then
                    local p = HASHES[GetSelectedPedWeapon(ped)]
                    if p then
                        local from = muzzleOf(ped)
                        local hit, impact = GetPedLastWeaponImpactCoord(ped)
                        fire(from, hit and impact or (from + GetEntityForwardVector(ped) * Cfg.Range), p.kind)
                    end
                end
            end
        end
        Wait(any and 0 or 500)
    end
end)

---------------------------------------------------------------------------
-- Efeito do acerto: aura azul e "jogado longe" (comum); impacto dourado (Líder)
---------------------------------------------------------------------------
local function aura(ped, ms)
    CreateThread(function()
        local fx
        if loadFx() then
            UseParticleFxAssetNextCall(FX)
            fx = StartParticleFxLoopedOnEntity('scr_alien_charging', ped, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.3, false, false, false)
            SetParticleFxLoopedColour(fx, C.r / 255, C.g / 255, C.b / 255, false)
        end
        local endT = GetGameTimer() + ms
        while GetGameTimer() < endT and DoesEntityExist(ped) do
            local pos = GetEntityCoords(ped)
            DrawLightWithRange(pos.x, pos.y, pos.z, C.r, C.g, C.b, 3.0, 5.0)
            Wait(0)
        end
        if fx then StopParticleFxLooped(fx, false) end
    end)
end

local function push(ped, v)
    if not v then return end
    SetPedToRagdoll(ped, 2500, 2500, 0, false, false, false)
    CreateThread(function() -- o ragdoll precisa de 1 frame antes de aceitar a velocidade
        Wait(0)
        SetEntityVelocity(ped, v.x + 0.0, v.y + 0.0, v.z + 0.0)
    end)
end

--- Eu fui atingido: o servidor já decidiu vida, colete, queda e empurrão.
RegisterNetEvent('spc_xeno:client:hit', function(r)
    local ped = PlayerPedId()
    if type(r) ~= 'table' then return end
    -- avisa o spc_ems antes de mudar a vida por script: conta como ferimento de bala (sangra), não pancada
    TriggerEvent('spc_ems:client:damageHint', { kind = 'bullet', source = 'xeno' })
    SetPedArmour(ped, math.floor(r.armor or 0))
    aura(ped, 1500)
    if r.down then
        SetEntityHealth(ped, 0) -- o spc_ems trata a queda normalmente
    else
        SetEntityHealth(ped, 100 + math.floor(r.hp or 0))
        push(ped, r.push)
    end
end)

--- Um ped que eu controlo foi atingido (NPC comum da cidade, não do Projeto ET).
RegisterNetEvent('spc_xeno:client:hitPed', function(netId, kind, holder, from)
    local ped = NetworkGetEntityFromNetworkId(netId)
    if not ped or ped == 0 or not DoesEntityExist(ped) or not NetworkHasControlOfEntity(ped) then return end
    local p = { kind = kind, holder = holder }
    local hp = math.max(0, GetEntityHealth(ped) - 100)
    local newHp, newArmor, down = X.playerDamage(p, hp, GetPedArmour(ped))
    SetPedArmour(ped, newArmor)
    aura(ped, 1500)
    if down then SetEntityHealth(ped, 0) return end
    SetEntityHealth(ped, 100 + newHp)
    if from then push(ped, X.knockback(p, from, GetEntityCoords(ped))) end
end)

exports('IsXeno', function(hash) return HASHES[hash] ~= nil end)
