-- Cliente do lazer v1: peixaria, pescar com a vara, academia. Spec: specs/lazer-v1.md
local L = SPCLeisure
local function notify(msg, kind) lib.notify({ title = 'Lazer', description = msg, type = kind or 'inform' }) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end
local busy = false

local FISH_LABEL = {
    fish_sardinha = 'Sardinha', fish_robalo = 'Robalo', fish_garoupa = 'Garoupa', fish_dourado = 'Dourado',
    fish_tilapia = 'Tilápia', fish_tucunare = 'Tucunaré', fish_pintado = 'Pintado', fish_pirarucu = 'Pirarucu', fish_boot = 'Bota velha',
}

-- ===== peixaria =====
local function shopMenu()
    lib.registerContext({ id = 'spc_leisure_shop', title = 'Peixaria', options = {
        { title = ('Vara de pesca — %s'):format(brl(L.ROD_PRICE)), icon = 'fish', onSelect = function()
            local r = lib.callback.await('spc_leisure:shopBuy', false, 'rod')
            if r and r.ok then notify('Comprou uma vara. Use-a no inventário perto da água.', 'success') else notify(r and r.error or 'Não deu.', 'error') end
        end },
        { title = ('Isca — %s o pacote com %d'):format(brl(L.BAIT_PACK_PRICE), L.BAIT_PACK), icon = 'worm', onSelect = function()
            local i = lib.inputDialog('Isca', { { type = 'number', label = 'Pacotes (1 a 10)', min = 1, max = 10, default = 1, required = true } })
            if not i then return end
            local r = lib.callback.await('spc_leisure:shopBuy', false, 'bait', i[1])
            if r and r.ok then notify('Isca comprada.', 'success') else notify(r and r.error or 'Não deu.', 'error') end
        end },
        { title = 'Vender todos os peixes', icon = 'hand-holding-dollar', description = ('Até %s por dia'):format(brl(L.SALE_DAY_MAX)), onSelect = function()
            local r = lib.callback.await('spc_leisure:shopSell', false)
            if r and r.ok then notify(('Vendido: %s no banco.'):format(brl(r.cents)), 'success') else notify(r and r.error or 'Não deu.', 'error') end
        end },
    } })
    lib.showContext('spc_leisure_shop')
end

CreateThread(function()
    local model = joaat('s_m_m_migrant_01')
    lib.requestModel(model)
    for _, s in ipairs(L.SHOPS) do
        local ped = CreatePed(4, model, s.x, s.y, s.z - 1.0, s.h, false, true)
        SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
        exports.ox_target:addLocalEntity(ped, { { name = 'spc_leisure_shop_' .. s.id, icon = 'fa-solid fa-fish', label = s.label, distance = 2.5, onSelect = shopMenu } })
        local b = AddBlipForCoord(s.x, s.y, s.z)
        SetBlipSprite(b, 68); SetBlipColour(b, 3); SetBlipScale(b, 0.7); SetBlipAsShortRange(b, true)
        BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(s.label); EndTextCommandSetBlipName(b)
    end
    SetModelAsNoLongerNeeded(model)
    local g = AddBlipForCoord(L.GYM.x, L.GYM.y, L.GYM.z)
    SetBlipSprite(g, 311); SetBlipColour(g, 7); SetBlipScale(g, 0.7); SetBlipAsShortRange(g, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Academia'); EndTextCommandSetBlipName(g)
end)

-- ===== pesca (usar a vara no inventário) =====
local function fish()
    if busy then return end
    if IsPedInAnyVehicle(cache.ped, false) or IsPedSwimming(cache.ped) then return notify('Pesque a pé, na beira.', 'error') end
    busy = true
    local r = lib.callback.await('spc_leisure:cast', false)
    if not r or not r.ok then busy = false return notify(r and r.error or 'Não deu.', 'error') end
    local rod = 'prop_fishing_rod_01'
    lib.requestModel(joaat(rod))
    local prop = CreateObject(joaat(rod), 0.0, 0.0, 0.0, true, true, false)
    AttachEntityToEntity(prop, cache.ped, GetPedBoneIndex(cache.ped, 18905), 0.1, 0.05, 0.0, 80.0, 120.0, 160.0, true, true, false, true, 1, true)
    lib.requestAnimDict('amb@world_human_stand_fishing@idle_a')
    TaskPlayAnim(cache.ped, 'amb@world_human_stand_fishing@idle_a', 'idle_c', 8.0, -8.0, -1, 1, 0, false, false, false)
    local waited = lib.progressBar({ duration = r.wait * 1000, label = 'Esperando fisgar...', canCancel = true,
        disable = { move = true, car = true, combat = true } })
    local ok = false
    if waited then
        notify('Fisgou! Puxe!', 'warning')
        ok = lib.skillCheck({ 'easy', 'medium' }, { 'e' }) == true
    end
    ClearPedTasks(cache.ped)
    DeleteEntity(prop)
    if waited then
        local x = lib.callback.await('spc_leisure:reel', false, ok)
        if x and x.caught then notify(('Pegou: %s!'):format(FISH_LABEL[x.item] or x.item), 'success')
        elseif x and x.broke then notify('A vara quebrou!', 'error')
        elseif x and x.full then notify('Mochila cheia: o peixe escapou.', 'error')
        elseif x and x.ok then notify('O peixe escapou (perdeu a isca).', 'error') end
    else
        lib.callback.await('spc_leisure:reel', false, false)
    end
    busy = false
end
exports('useRod', function() fish() end)
RegisterCommand('pescar', fish, false)

-- ===== academia =====
local function workout(w)
    if busy then return end
    busy = true
    local r = lib.callback.await('spc_leisure:trainStart', false)
    if not r or not r.ok then busy = false return notify(r and r.error or 'Não deu.', 'error') end
    if w.scenario then TaskStartScenarioInPlace(cache.ped, w.scenario, 0, true) end
    local done = lib.progressBar({ duration = r.secs * 1000, label = w.label .. '...', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = w.dict and { dict = w.dict, clip = w.clip, flag = 1 } or nil })
    ClearPedTasks(cache.ped)
    local x = lib.callback.await('spc_leisure:trainDone', false)
    if done and x and x.ok then notify(('Condicionamento %d/100 · faltam %d treinos hoje.'):format(x.fit, x.left), 'success')
    elseif done then notify('O treino não contou.', 'error') end
    busy = false
end

local gym = lib.points.new({ coords = vector3(L.GYM.x, L.GYM.y, L.GYM.z), distance = L.GYM.r })
function gym:onEnter() lib.showTextUI('[E] Treinar') end
function gym:onExit() lib.hideTextUI() end
function gym:nearby()
    if IsControlJustReleased(0, 38) and not busy and not IsPedInAnyVehicle(cache.ped, false) then
        local opts = {}
        for _, w in ipairs(L.WORKOUTS) do opts[#opts + 1] = { title = w.label, icon = 'dumbbell', onSelect = function() workout(w) end } end
        lib.registerContext({ id = 'spc_leisure_gym', title = 'Academia', options = opts })
        lib.showContext('spc_leisure_gym')
    end
end

-- condicionamento vira estamina e força do GTA
RegisterNetEvent('spc_leisure:fitness', function(fit)
    fit = math.max(0, math.min(100, tonumber(fit) or 0))
    for _, s in ipairs({ 'MP0_STAMINA', 'MP0_STRENGTH', 'MP1_STAMINA', 'MP1_STRENGTH' }) do StatSetInt(joaat(s), fit, true) end
end)

-- ===== caça (v1.1) =====
local function lodgeMenu()
    local opts = {
        { title = ('Licença de caça — %s (%d dias)'):format(brl(L.LICENSE_PRICE), L.LICENSE_DAYS), icon = 'id-card', onSelect = function()
            local r = lib.callback.await('spc_leisure:lodgeBuy', false, 'license')
            if r and r.ok then notify('Licença no inventário. Respeite a área de caça.', 'success') else notify(r and r.error or 'Não deu.', 'error') end
        end },
    }
    for _, key in ipairs({ 'musket', 'ammo', 'knife' }) do
        local s = L.HUNT_SHOP[key]
        opts[#opts + 1] = { title = ('%s — %s'):format(s.label, brl(s.price)), description = s.license and 'Exige licença de caça' or nil,
            icon = key == 'knife' and 'utensils' or 'crosshairs', onSelect = function()
                local r = lib.callback.await('spc_leisure:lodgeBuy', false, key)
                if r and r.ok then notify('Comprado.', 'success') else notify(r and r.error or 'Não deu.', 'error') end
            end }
    end
    opts[#opts + 1] = { title = 'Vender carne e couro', icon = 'hand-holding-dollar', description = ('Até %s por dia'):format(brl(L.HUNT_SALE_DAY_MAX)), onSelect = function()
        local r = lib.callback.await('spc_leisure:lodgeSell', false)
        if r and r.ok then notify(('Vendido: %s no banco.'):format(brl(r.cents)), 'success') else notify(r and r.error or 'Não deu.', 'error') end
    end }
    lib.registerContext({ id = 'spc_leisure_lodge', title = 'Loja de Caça', options = opts })
    lib.showContext('spc_leisure_lodge')
end

CreateThread(function()
    local p = L.LODGE
    local m = joaat('ig_hunter')
    lib.requestModel(m)
    local ped = CreatePed(4, m, p.x, p.y, p.z - 1.0, p.h, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(m)
    exports.ox_target:addLocalEntity(ped, { { name = 'spc_leisure_lodge', icon = 'fa-solid fa-paw', label = 'Loja de Caça', distance = 2.5, onSelect = lodgeMenu } })
    local b = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(b, 141); SetBlipColour(b, 21); SetBlipScale(b, 0.8); SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Loja de Caça'); EndTextCommandSetBlipName(b)
    local z = AddBlipForRadius(L.HUNT_ZONE.x, L.HUNT_ZONE.y, L.HUNT_ZONE.z, L.HUNT_ZONE.r)
    SetBlipColour(z, 21); SetBlipAlpha(z, 60)
end)

-- animais aparecem perto de quem está na área de caça (entidades de rede, para o servidor conferir)
local animals = {}
CreateThread(function()
    while true do
        Wait(5000)
        local me = GetEntityCoords(cache.ped)
        for i = #animals, 1, -1 do
            local a = animals[i]
            if not DoesEntityExist(a) or #(GetEntityCoords(a) - me) > 300.0 then
                if DoesEntityExist(a) and not IsEntityDead(a) then DeleteEntity(a) else SetEntityAsNoLongerNeeded(a) end
                table.remove(animals, i)
            end
        end
        local alive = 0
        for _, a in ipairs(animals) do if not IsEntityDead(a) then alive = alive + 1 end end
        if L.inHunt(me) and not IsPedInAnyVehicle(cache.ped, false) and alive < L.HUNT_MAX_ANIMALS then
            local ang = math.random() * 2 * math.pi
            local d = math.random(70, 140)
            local x, y = me.x + math.cos(ang) * d, me.y + math.sin(ang) * d
            local ok, gz = GetGroundZFor_3dCoord(x, y, me.z + 80.0, false)
            if ok and L.inHunt({ x = x, y = y, z = gz }) then
                local name = L.rollAnimal(math.random)
                local m = joaat(name)
                lib.requestModel(m)
                local a = CreatePed(28, m, x, y, gz, math.random(0, 359) + 0.0, true, true)
                SetModelAsNoLongerNeeded(m)
                if a ~= 0 then
                    TaskWanderStandard(a, 10.0, 10)
                    animals[#animals + 1] = a
                end
            end
        end
    end
end)

local animalModels = {}
for name in pairs(L.ANIMALS) do animalModels[#animalModels + 1] = name end
exports.ox_target:addModel(animalModels, { {
    name = 'spc_leisure_skin', icon = 'fa-solid fa-paw', label = 'Esfolar', distance = 2.0,
    canInteract = function(ent) return IsEntityDead(ent) end,
    onSelect = function(data)
        if busy then return end
        local ent = data.entity
        if not NetworkGetEntityIsNetworked(ent) then return notify('Esse animal não vale.', 'error') end
        busy = true
        local done = lib.progressBar({ duration = 6000, label = 'Esfolando...', canCancel = true,
            disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@medic@standing@kneel@base', clip = 'base', flag = 1 } })
        if done then
            local r = lib.callback.await('spc_leisure:harvest', false, NetworkGetNetworkIdFromEntity(ent))
            if r and r.ok then notify(('%s: carne e couro na mochila.'):format(r.label), 'success') else notify(r and r.error or 'Não deu.', 'error') end
        end
        busy = false
    end,
} })

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, a in ipairs(animals) do if DoesEntityExist(a) then DeleteEntity(a) end end
end)
