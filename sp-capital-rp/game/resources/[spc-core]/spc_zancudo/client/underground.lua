-- Subsolo: alienígenas treinando com instrutor humano, bilhar, fábrica de armas, vagando, guardas;
-- detecção (avistar → rádio → alarme). Spec §3 e §6.
local U, Cfg = SPCZC.U, SPCZ.Config
local peds, props = {}, {}
local active = false
local radioing = false
local seen = {} -- índice → ms acumulados de visão

local function setupInterior()
    RequestIpl('gr_grdlc_interior_placement_interaction')
    local i = Cfg.Underground.Interior
    local interior = GetInteriorAtCoords(i.x, i.y, i.z)
    if interior ~= 0 then
        for _, set in ipairs(Cfg.Underground.EntitySets) do ActivateInteriorEntitySet(interior, set) end
        RefreshInterior(interior)
    end
end

local POOL = { dict = 'mini@repair', anim = 'fixing_a_ped' } -- aproximação de tacada (validar no staging)

local function spawnProps()
    local t = SPCZ.PoolTable
    local h = U.loadModel(t.model)
    if h then props[#props + 1] = CreateObject(h, t.coords.x, t.coords.y, t.coords.z - 1.0, false, false, false) end
    local b = SPCZ.WeaponBench
    local bh = U.loadModel(b.model)
    if bh then props[#props + 1] = CreateObject(bh, b.coords.x, b.coords.y, b.coords.z - 1.0, false, false, false) end
    -- Pistola Xeno sobre a bancada
    local w = GetHashKey('WEAPON_XENOPISTOL')
    RequestWeaponAsset(w, 31, 0)
    local timeout = GetGameTimer() + 3000
    while not HasWeaponAssetLoaded(w) and GetGameTimer() < timeout do Wait(0) end
    if HasWeaponAssetLoaded(w) then
        props[#props + 1] = CreateWeaponObject(w, 0, b.coords.x, b.coords.y, b.coords.z + 0.1, true, 1.0, 0)
    end
end

local function spawn()
    active = true
    setupInterior()
    spawnProps()
    for i, a in ipairs(SPCZ.Aliens) do
        local ped = U.spawnPed(a.model, a.coords)
        if ped then
            peds[i] = ped
            SetPedRelationshipGroupHash(ped, GetHashKey(a.model == 's_m_m_movalien_01' and 'SPCZ_ALIEN' or 'SPCZ_ARMY'))
            U.giveWeapon(ped, a.weapon)
            if a.weapon == 'WEAPON_XENOPISTOL' and GetResourceState('spc_xeno') == 'started' then exports.spc_xeno:Track(ped) end
            if a.scenario then
                TaskStartScenarioInPlace(ped, a.scenario, 0, true)
            elseif a.role == 'wander' then
                TaskWanderInArea(ped, a.coords.x, a.coords.y, a.coords.z, 12.0, 2.0, 3.0)
            end
        end
    end
end

local function despawn()
    active, radioing = false, false
    for i, ped in pairs(peds) do U.delete(ped); peds[i] = nil end
    for _, p in ipairs(props) do U.delete(p) end
    props, seen = {}, {}
end

-- Bilhar: os dois alternam a "tacada"
CreateThread(function()
    local turn = 0
    while true do
        if active and U.loadDict(POOL.dict) then
            for i, a in ipairs(SPCZ.Aliens) do
                local ped = peds[i]
                if a.role == 'pool' and ped and not IsEntityDead(ped) then
                    if a.slot == turn then
                        TaskPlayAnim(ped, POOL.dict, POOL.anim, 2.0, 2.0, 4000, 0, 0, false, false, false)
                    else
                        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
                    end
                end
            end
            turn = 1 - turn
            Wait(8000)
        else
            Wait(2000)
        end
    end
end)

-- Detecção: alienígena com linha de visão por SeeMs → rádio por RadioMs → alarme (se ele ainda estiver vivo)
local function radio(ped)
    radioing = true
    CreateThread(function()
        local me = PlayerPedId()
        ClearPedTasks(ped)
        TaskTurnPedToFaceEntity(ped, me, 1000)
        if U.loadDict('random@arrests') then
            TaskPlayAnim(ped, 'random@arrests', 'generic_radio_chatter', 2.0, 2.0, Cfg.Spot.RadioMs, 49, 0, false, false, false)
        end
        U.notify('Um alienígena te viu e está falando no rádio!', 'error')
        local t = GetGameTimer() + Cfg.Spot.RadioMs
        while GetGameTimer() < t do
            if IsEntityDead(ped) then
                U.notify('O rádio ficou em silêncio...', 'success')
                radioing = false
                return
            end
            Wait(100)
        end
        lib.callback.await('spc_zancudo:spotted', false)
        radioing = false
    end)
end

CreateThread(function()
    local STEP = 250
    while true do
        if active and not radioing and not LocalPlayer.state.zancudoChased and not LocalPlayer.state.zancudoCaptured then
            local me = PlayerPedId()
            local myPos = GetEntityCoords(me)
            for i, a in ipairs(SPCZ.Aliens) do
                local ped = peds[i]
                if a.model == 's_m_m_movalien_01' and ped and not IsEntityDead(ped) then
                    local canSee = U.dist(GetEntityCoords(ped), myPos) <= Cfg.Spot.Distance and HasEntityClearLosToEntityInFront(ped, me)
                    seen[i] = canSee and (seen[i] or 0) + STEP or 0
                    if seen[i] >= Cfg.Spot.SeeMs then
                        seen = {}
                        radio(ped)
                        break
                    end
                end
            end
            Wait(STEP)
        else
            Wait(1000)
        end
    end
end)

-- Escada de volta para a escotilha
CreateThread(function()
    local l = Cfg.Underground.Ladder
    exports.ox_target:addSphereZone({
        coords = vec3(l.x, l.y, l.z), radius = 1.2, debug = false,
        options = { { name = 'spcz_ladder', icon = 'fa-solid fa-stairs', label = 'Subir a escada',
            onSelect = function()
                DoScreenFadeOut(500); Wait(600)
                lib.callback.await('spc_zancudo:exitLadder', false)
                Wait(500); DoScreenFadeIn(500)
            end } },
    })
end)

AddStateBagChangeHandler('zancudoUnder', ('player:%s'):format(GetPlayerServerId(PlayerId())), function(_, _, value)
    if value and not active then spawn() elseif not value and active then despawn() end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then despawn() end end)
