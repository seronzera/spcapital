-- Subsolo (spec §7, §8, §11): interior, objetos locais (bilhar com física, bancada, laboratório, tronos),
-- coroa e capa nos líderes, cerimônias (funeral e nomeação) e a escada de saída.
-- Os NPCs são de REDE (client/netnpcs.lua); aqui só fica o que é decoração local ou interação.
local U, Cfg = SPCZC.U, SPCZ.Config
local active = false
local props, balls, attached = {}, {}, {}
local ceremony = nil
local ALIEN = GetHashKey('s_m_m_movalien_01')

--- Primeiro modelo da lista que existe no jogo (os nossos, de tools/zancudo-props, vêm antes do substituto).
local function firstModel(list)
    for _, m in ipairs(list) do if IsModelInCdimage(GetHashKey(m)) then return m end end
end
local MODELS = {
    throne = { SPCZ.ThroneProps.throne, 'apa_mp_h_stn_chairarm_12', 'prop_armchair_01' },
    crown = { SPCZ.ThroneProps.crown },
    cape = { SPCZ.ThroneProps.cape },
}

local function obj(model, c, h, z)
    local hash = U.loadModel(model)
    if not hash then return nil end
    local o = CreateObject(hash, c.x, c.y, (z or c.z) + 0.0, false, false, false)
    SetEntityHeading(o, h or c.h or 0.0)
    FreezeEntityPosition(o, true)
    SetModelAsNoLongerNeeded(hash)
    props[#props + 1] = o
    return o
end

---------------------------------------------------------------------------
-- Sala do trono: 3 tronos lado a lado; o lugar do líder é a frente do trono
---------------------------------------------------------------------------
local function seatOf(slot)
    local c = SPCZ.ThroneRoom.center
    return { x = c.x + 3.0, y = c.y + (slot - 2) * 2.4, z = c.z, h = 90.0 }
end
SPCZC.throneSeat = seatOf

local function spawnThrones()
    local m = firstModel(MODELS.throne)
    if not m then return end
    for slot = 1, 3 do
        local s = seatOf(slot)
        local o = obj(m, s, s.h + 180.0, s.z - 1.0)
        if o then PlaceObjectOnGroundProperly(o) end
    end
end

--- Coroa e capa: todo cliente prende nos líderes que ele enxerga (é só visual).
CreateThread(function()
    local crownM, capeM = firstModel(MODELS.crown), firstModel(MODELS.cape)
    while true do
        if active then
            for _, ped in ipairs(SPCZC.knownEntities()) do
                local d = IsEntityAPed(ped) and Entity(ped).state.spcz
                if d and d.role == 'leader' and not d.dead and not attached[ped] and GetEntityModel(ped) == ALIEN then
                    local list = {}
                    if crownM then
                        local h = U.loadModel(crownM)
                        local o = CreateObject(h, 0.0, 0.0, 0.0, false, false, false)
                        AttachEntityToEntity(o, ped, GetPedBoneIndex(ped, 31086), 0.12, 0.0, 0.0, 0.0, 90.0, 0.0, false, false, false, false, 2, true)
                        list[#list + 1] = o
                    end
                    if capeM then
                        local h = U.loadModel(capeM)
                        local o = CreateObject(h, 0.0, 0.0, 0.0, false, false, false)
                        AttachEntityToEntity(o, ped, GetPedBoneIndex(ped, 24818), 0.0, -0.12, 0.0, 0.0, 90.0, 180.0, false, false, false, false, 2, true)
                        list[#list + 1] = o
                    end
                    attached[ped] = list
                end
            end
            for ped, list in pairs(attached) do
                local d = DoesEntityExist(ped) and Entity(ped).state.spcz
                if not d or d.dead or IsEntityDead(ped) then
                    for _, o in ipairs(list) do U.delete(o) end
                    attached[ped] = nil
                end
            end
        end
        Wait(1000)
    end
end)

---------------------------------------------------------------------------
-- Bilhar de verdade: bolas com física; a tacada sai na vez de cada alienígena (8 s, como em netnpcs.lua)
---------------------------------------------------------------------------
local TOP = 0.95   -- altura do pano acima do pé da mesa (validar no jogo, spec §17)
local function rack()
    for _, b in ipairs(balls) do U.delete(b) end
    balls = {}
    local t = SPCZ.PoolTable.coords
    local cue = U.loadModel('prop_poolball_cue')
    if cue then
        local o = CreateObject(cue, t.x - 0.6, t.y, t.z + TOP, false, false, false)
        balls[1] = o
    end
    local n = 1
    for row = 0, 4 do
        for k = 0, row do
            local h = U.loadModel('prop_poolball_' .. n)
            if h then
                local o = CreateObject(h, t.x + 0.5 + row * 0.055, t.y + (k - row / 2) * 0.06, t.z + TOP, false, false, false)
                balls[#balls + 1] = o
            end
            n = n + 1
        end
    end
    for _, b in ipairs(balls) do ActivatePhysics(b); SetEntityDynamic(b, true) end
end

local function shot()
    local cue = balls[1]
    if not cue or not DoesEntityExist(cue) then return rack() end
    local t = SPCZ.PoolTable.coords
    local c = GetEntityCoords(cue)
    -- bola branca caiu da mesa ou foi parar numa caçapa: arruma de novo
    if c.z < t.z + TOP - 0.25 or #(vector2(c.x, c.y) - vector2(t.x, t.y)) > 1.6 then return rack() end
    local target = balls[math.random(2, math.max(2, #balls))]
    local tp = target and DoesEntityExist(target) and GetEntityCoords(target) or vector3(t.x + 0.5, t.y, c.z)
    local dir = tp - c
    local len = #dir
    if len < 0.01 then return end
    local f = 2.2 + math.random() * 1.6
    ApplyForceToEntity(cue, 1, dir.x / len * f, dir.y / len * f, 0.0, 0.0, 0.0, 0.0, 0, false, true, true, false, true)
    PlaySoundFromEntity(-1, 'Click', cue, 'DLC_HEIST_HACKING_SNAKE_SOUNDS', false, 0)
end

CreateThread(function()
    local lastTurn, shots = -1, 0
    while true do
        if active then
            local turn = GetGameTimer() // 8000
            if turn ~= lastTurn then
                lastTurn = turn
                Wait(1800) -- o tempo da animação até a tacada
                if active then
                    shot()
                    shots = shots + 1
                    if shots >= 14 then shots = 0; Wait(4000); rack() end -- fim da partida
                end
            end
            Wait(250)
        else
            Wait(1500)
        end
    end
end)

---------------------------------------------------------------------------
-- Montagem do subsolo
---------------------------------------------------------------------------
local function setupInterior()
    RequestIpl('gr_grdlc_interior_placement_interaction')
    local i = Cfg.Underground.Interior
    local interior = GetInteriorAtCoords(i.x, i.y, i.z)
    if interior ~= 0 then
        for _, set in ipairs(Cfg.Underground.EntitySets) do ActivateInteriorEntitySet(interior, set) end
        RefreshInterior(interior)
    end
end

local function spawnProps()
    obj(SPCZ.PoolTable.model, SPCZ.PoolTable.coords, 0.0, SPCZ.PoolTable.coords.z - 1.0)
    obj(SPCZ.WeaponBench.model, SPCZ.WeaponBench.coords, 0.0, SPCZ.WeaponBench.coords.z - 1.0)
    -- Xeno de exposição na bancada (objeto de arma, não é item: não dá para pegar)
    local w = GetHashKey('WEAPON_XENOPISTOL')
    RequestWeaponAsset(w, 31, 0)
    local t = GetGameTimer() + 3000
    while not HasWeaponAssetLoaded(w) and GetGameTimer() < t do Wait(0) end
    if HasWeaponAssetLoaded(w) then
        local b = SPCZ.WeaponBench.coords
        local o = CreateWeaponObject(w, 0, b.x, b.y, b.z + 0.1, true, 1.0, 0)
        FreezeEntityPosition(o, true)
        props[#props + 1] = o
    end
    -- Laboratório de munição
    local l = SPCZ.Lab.coords
    for k, m in ipairs(SPCZ.Lab.props) do
        obj(m, { x = l.x + (k - 2) * 1.2, y = l.y, z = l.z }, 0.0, l.z - 1.0)
    end
    spawnThrones()
    rack()
end

local function spawn()
    active = true
    setupInterior()
    spawnProps()
    local c = lib.callback.await('spc_zancudo:ceremony', false)
    if c then TriggerEvent('spc_zancudo:client:ceremony', c) end
end

local function despawn()
    active, ceremony = false, nil
    for _, p in ipairs(props) do U.delete(p) end
    for _, b in ipairs(balls) do U.delete(b) end
    for _, list in pairs(attached) do for _, o in ipairs(list) do U.delete(o) end end
    props, balls, attached = {}, {}, {}
end

---------------------------------------------------------------------------
-- Laboratório: pegar munição (servidor decide estoque e se alguém viu)
---------------------------------------------------------------------------
CreateThread(function()
    local l = SPCZ.Lab.coords
    exports.ox_target:addSphereZone({
        coords = vec3(l.x, l.y, l.z), radius = 1.6, debug = false,
        options = { { name = 'spcz_lab', icon = 'fa-solid fa-flask', label = 'Pegar células de plasma', distance = 2.0,
            canInteract = function() return LocalPlayer.state.zancudoUnder == true end,
            onSelect = function()
                local ok = lib.progressBar({ duration = Cfg.Lab.GrabMs, label = 'Pegando células de plasma...', canCancel = true,
                    disable = { move = true, combat = true }, anim = { dict = 'mp_common', clip = 'givetake1_a' } })
                if not ok then return end
                local r = lib.callback.await('spc_zancudo:labGrab', false)
                if r and r.ok then U.notify(('+%d células de plasma (restam %d pegas).'):format(r.amount, r.stock), 'success')
                else U.notify(r and r.error == 'empty' and 'O laboratório está vazio.' or 'Não deu para pegar agora.', 'error') end
            end } },
    })
    -- Escada de volta para a escotilha
    local ld = Cfg.Underground.Ladder
    exports.ox_target:addSphereZone({
        coords = vec3(ld.x, ld.y, ld.z), radius = 1.2, debug = false,
        options = { { name = 'spcz_ladder', icon = 'fa-solid fa-stairs', label = 'Subir a escada',
            onSelect = function()
                DoScreenFadeOut(500); Wait(600)
                lib.callback.await('spc_zancudo:exitLadder', false)
                Wait(500); DoScreenFadeIn(500)
            end } },
    })
end)

---------------------------------------------------------------------------
-- Cerimônias dos líderes (A4): funeral → nomeação. Visual local + legendas para quem está no subsolo.
---------------------------------------------------------------------------
local function ceremonyProps(phase, slots)
    local out = {}
    if phase == 'funeral' then
        local h = U.loadModel('prop_coffin_02b')
        for _, slot in ipairs(slots) do
            local s = seatOf(slot)
            if h then
                local o = CreateObject(h, s.x - 2.0, s.y, s.z - 1.0, false, false, false)
                SetEntityHeading(o, 90.0); FreezeEntityPosition(o, true); PlaceObjectOnGroundProperly(o)
                out[#out + 1] = o
            end
        end
    end
    return out
end

RegisterNetEvent('spc_zancudo:client:ceremony', function(c)
    if not active or type(c) ~= 'table' then return end
    if ceremony then for _, o in ipairs(ceremony.props) do U.delete(o) end end
    ceremony = nil
    if c.phase == 'done' then
        U.subtitle(#c.slots > 1 and 'Os novos líderes assumiram os tronos.' or 'O novo líder assumiu o trono.', 6000)
        return
    end
    ceremony = { phase = c.phase, props = ceremonyProps(c.phase, c.slots), untilT = GetGameTimer() + (c.ms or 0) }
    if c.phase == 'funeral' then
        U.subtitle(#c.slots > 1 and ('~p~Funeral de %d líderes.~s~ Os alienígenas se curvam em silêncio.'):format(#c.slots)
            or '~p~Funeral do líder.~s~ Os alienígenas se curvam em silêncio.', 8000)
    else
        U.subtitle(#c.slots > 1 and '~y~Cerimônia de nomeação dos novos líderes.' or '~y~Cerimônia de nomeação do novo líder.', 8000)
    end
    CreateThread(function()
        local me = ceremony
        while ceremony == me and active and GetGameTimer() < me.untilT do
            local s = SPCZ.ThroneRoom.center
            DrawLightWithRange(s.x, s.y, s.z + 2.0, me.phase == 'funeral' and 120 or 255, me.phase == 'funeral' and 60 or 200, me.phase == 'funeral' and 200 or 80, 12.0, 3.0)
            Wait(0)
        end
        if ceremony == me then for _, o in ipairs(me.props) do U.delete(o) end; ceremony = nil end
    end)
end)

AddStateBagChangeHandler('zancudoUnder', ('player:%s'):format(GetPlayerServerId(PlayerId())), function(_, _, value)
    if value and not active then CreateThread(spawn) elseif not value and active then despawn() end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then despawn() end end)
