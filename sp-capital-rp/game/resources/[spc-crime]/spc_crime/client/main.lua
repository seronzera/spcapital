-- Cliente do crime v1: plantação, galpão, venda a NPC, caixa de loja, doleiro e alertas da polícia.
-- O servidor decide tudo; aqui só animação, minigame e avisos. Spec: specs/crime-v1.md
local C = SPCCrime
local function notify(msg, kind) lib.notify({ title = 'Rua', description = msg, type = kind or 'inform' }) end
local function brl(r) local s = tostring(r):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end
local working = false

local function timed(label, ms, anim)
    return lib.progressBar({ duration = ms, label = label, useWhileDead = false, canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = anim })
end

-- ===== plantação e galpão (aperte E no lugar) =====
local function harvest()
    if working then return end
    working = true
    if lib.callback.await('spc_crime:harvestStart', false) then
        if timed('Colhendo...', 8000, { dict = 'amb@world_human_gardener_plant@male@base', clip = 'base', flag = 1 }) then
            local r = lib.callback.await('spc_crime:harvestDone', false)
            if r and r.ok then notify(('+%d folha(s).'):format(r.n), 'success') elseif r and r.error then notify(r.error, 'error') end
        else lib.callback.await('spc_crime:harvestDone', false) end
    end
    working = false
end

local function process()
    if working then return end
    working = true
    local r = lib.callback.await('spc_crime:processStart', false)
    if r and r.ok then
        if timed('Separando e embalando...', 10000, { dict = 'anim@amb@business@weed@weed_sorting_seated@', clip = 'sorter_right_sort_v3_sorter02', flag = 1 }) then
            local d = lib.callback.await('spc_crime:processDone', false)
            if d and d.ok then notify('+1 trouxinha.', 'success') elseif d and d.error then notify(d.error, 'error') end
        else lib.callback.await('spc_crime:processDone', false) end
    elseif r and r.error then notify(r.error, 'error') end
    working = false
end

local function placePoint(p, text, fn)
    local point = lib.points.new({ coords = vector3(p.x, p.y, p.z), distance = p.r })
    function point:onEnter() lib.showTextUI(text) end
    function point:onExit() lib.hideTextUI() end
    function point:nearby() if IsControlJustReleased(0, 38) and not IsPedInAnyVehicle(cache.ped, false) then fn() end end
end
placePoint(C.FIELD, '[E] Colher folhas', harvest)
placePoint(C.LAB, '[E] Processar (4 folhas → 1 trouxinha)', process)

-- ===== venda a NPC =====
exports.ox_target:addGlobalPed({
    {
        name = 'spc_crime_sell', icon = 'fa-solid fa-cannabis', label = 'Oferecer erva', distance = 2.0, items = 'weed_bag',
        canInteract = function(ent)
            return not IsPedAPlayer(ent) and not IsPedDeadOrDying(ent, true) and not IsPedInAnyVehicle(ent, false)
                and not IsPedInAnyVehicle(cache.ped, false) and NetworkGetEntityIsNetworked(ent)
        end,
        onSelect = function(data)
            if working then return end
            working = true
            local ped = data.entity
            ClearPedTasks(ped)
            TaskTurnPedToFaceEntity(ped, cache.ped, 1500)
            local r = lib.callback.await('spc_crime:sell', false, NetworkGetNetworkIdFromEntity(ped))
            if r and r.ok and r.refused then
                notify('"Tá maluco? Sai fora!"', 'error')
                TaskSmartFleePed(ped, cache.ped, 60.0, 8000, false, false)
            elseif r and r.ok then
                lib.requestAnimDict('mp_common')
                TaskPlayAnim(cache.ped, 'mp_common', 'givetake1_a', 8.0, -8.0, 2000, 0, 0, false, false, false)
                TaskPlayAnim(ped, 'mp_common', 'givetake1_b', 8.0, -8.0, 2000, 0, 0, false, false, false)
                notify(('Vendeu %d por %s (sujo).'):format(r.count, brl(r.reais)), 'success')
                SetTimeout(2200, function() if DoesEntityExist(ped) then TaskWanderStandard(ped, 10.0, 10) end end)
            elseif r and r.error then notify(r.error, 'error') end
            working = false
        end,
    },
})

-- ===== roubo a loja =====
exports.ox_target:addModel({ 'prop_till_01', 'prop_till_02', 'prop_till_03' }, {
    {
        name = 'spc_crime_rob', icon = 'fa-solid fa-cash-register', label = 'Arrombar caixa', distance = 1.5, items = 'lockpick',
        onSelect = function()
            if working then return end
            working = true
            local r = lib.callback.await('spc_crime:robStart', false)
            if not r or not r.ok then
                if r and r.error then notify(r.error, 'error') end
                working = false return
            end
            notify('O alarme disparou!', 'warning')
            local ok = lib.skillCheck({ 'easy', 'medium', 'medium' }, { 'e' })
            local p = lib.callback.await('spc_crime:robPick', false, ok == true)
            if not p or not p.ok then
                notify(p and p.broke and 'O grampo quebrou.' or 'Não abriu.', 'error')
                working = false return
            end
            local done = timed('Esvaziando o caixa...', p.secs * 1000, { dict = 'oddjobs@shop_robbery@rob_till', clip = 'loop', flag = 1 })
            local d = lib.callback.await('spc_crime:robDone', false)
            if done and d and d.ok and d.dropped then notify(('Mochila cheia: %s (sujo) caiu no chão. Pegue e suma!'):format(brl(d.reais)), 'inform')
            elseif done and d and d.ok then notify(('Pegou %s (sujo). Some daqui!'):format(brl(d.reais)), 'success')
            else notify(d and d.error or 'Você largou o caixa.', 'error') end
            working = false
        end,
    },
})

-- ===== doleiro =====
local function fenceMenu()
    local info = lib.callback.await('spc_crime:fenceInfo', false)
    if not info then return end
    lib.registerContext({ id = 'spc_crime_fence', title = 'Contato', options = {
        { title = 'Lavar dinheiro', icon = 'money-bill-wave',
          description = ('Você tem %s sujo. Taxa %d%% · hoje ainda cabe %s.'):format(brl(info.dirty), C.LAUNDER_FEE_PCT, brl(info.left)),
          onSelect = function()
              local res = lib.inputDialog('Lavar dinheiro', { { type = 'number', label = 'Quanto (R$)', min = C.LAUNDER_MIN, max = math.min(info.dirty, info.left), required = true } })
              if not res then return end
              local r = lib.callback.await('spc_crime:launder', false, res[1])
              if r and r.ok then notify(('Caiu %s na sua conta. O contato ficou com %s.'):format(brl(r.net), brl(r.fee)), 'success')
              else notify(r and r.error or 'Não deu.', 'error') end
          end },
        { title = ('Comprar grampo — %s em espécie'):format(brl(C.LOCKPICK_PRICE)), icon = 'key',
          onSelect = function()
              local r = lib.callback.await('spc_crime:buyLockpick', false)
              if r and r.ok then notify('Comprou um grampo.', 'success') else notify(r and r.error or 'Não deu.', 'error') end
          end },
    } })
    lib.showContext('spc_crime_fence')
end

CreateThread(function()
    local f = C.FENCE
    local model = joaat('g_m_m_armboss_01')
    lib.requestModel(model)
    local ped = CreatePed(4, model, f.x, f.y, f.z - 1.0, f.h, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_SMOKING', 0, true)
    SetModelAsNoLongerNeeded(model)
    exports.ox_target:addLocalEntity(ped, { { name = 'spc_crime_fence', icon = 'fa-solid fa-user-secret', label = 'Falar com o contato', distance = 2.5, onSelect = fenceMenu } })
end)

-- ===== alerta para a polícia =====
RegisterNetEvent('spc_crime:dispatch', function(p, code, text)
    lib.notify({ title = 'COPOM ' .. code, description = text .. ' (marcado no mapa)', type = 'warning', duration = 10000 })
    PlaySoundFrontend(-1, 'Lose_1st', 'GTAO_FM_Events_Soundset', false)
    local blip = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(blip, 161); SetBlipColour(blip, 1); SetBlipScale(blip, 1.2); SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(code .. ' ' .. text); EndTextCommandSetBlipName(blip)
    SetTimeout(90000, function() RemoveBlip(blip) end)
end)

-- ===== efeito da erva =====
RegisterNetEvent('spc_crime:high', function()
    SetTimecycleModifier('spectator5'); SetTimecycleModifierStrength(0.6)
    ShakeGameplayCam('DRUNK_SHAKE', 0.4)
    SetTimeout(30000, function() ClearTimecycleModifier(); StopGameplayCamShaking(true) end)
end)
