-- Servidor do hospital: decide caído/respawn/reanimação e cobra pelo ledger. Spec: specs/hospital-sistema.md §6
local E = SPCEms
local core = exports.spc_core
local inv = exports.ox_inventory
local downed = {}            -- src → { at, respawnAt, busy }
local lastCall = {}

local function log(action, data, level)
    pcall(function() exports.spc_logs:Log('ems', action, data, level) end)
end

local function notify(src, msg, kind)
    TriggerClientEvent('ox_lib:notify', src, { title = 'Hospital', description = msg, type = kind or 'inform' })
end

local function loaded(src)
    local p = core:GetPlayer(src)
    return p and p.character and p or nil
end

-- médico = grupo ems EM SERVIÇO (spec grupos-servico.md §2)
local function isMedic(src)
    return core:GetState(src, 'duty') == 'ems'
end

local function medicsOnline()
    local n = 0
    for _, id in ipairs(GetPlayers()) do if isMedic(tonumber(id)) then n = n + 1 end end
    return n
end

local function setDead(citizenid, dead)
    MySQL.update('UPDATE characters SET is_dead = ? WHERE citizenid = ?', { dead and 1 or 0, citizenid })
end

local function putDown(src, reason)
    local p = loaded(src)
    if not p or downed[src] then return false end
    local now = os.time()
    downed[src] = { at = now, respawnAt = E.respawnAt(now, medicsOnline()) }
    core:SetState(src, 'downed', true)
    core:SetState(src, 'emsRespawnAt', downed[src].respawnAt)
    setDead(p.character.citizenid, true)
    log('downed', { src = src, citizenid = p.character.citizenid, reason = reason })
    return true
end

local function standUp(src, how, spawn)
    local p = loaded(src)
    downed[src] = nil
    core:SetState(src, 'downed', false)
    core:SetState(src, 'emsRespawnAt', nil)
    Player(src).state:set('injuries', nil, true)
    if p then setDead(p.character.citizenid, false) end
    TriggerClientEvent('spc_ems:revived', src, how, spawn)
end

-- o cliente avisa que caiu; o servidor só aceita se a vida do personagem acabou de verdade
RegisterNetEvent('spc_ems:down', function()
    local src = source
    local ped = GetPlayerPed(src)
    if ped == 0 or GetEntityHealth(ped) > 101 then
        log('down_refused', { src = src, health = ped ~= 0 and GetEntityHealth(ped) or nil }, 'warn')
        return
    end
    putDown(src, 'client')
end)

--- Outro recurso derruba o jogador pelo caminho normal de "caído" (SAMU, espera e hospital valem igual).
--- Devolve false se não há personagem ou se já estava caído. Spec: specs/hospital-sistema.md §6
exports('Down', function(src, reason)
    src = tonumber(src)
    if not src or not putDown(src, tostring(reason or 'external')) then return false end
    TriggerClientEvent('spc_ems:forceDown', src)
    return true
end)

lib.callback.register('spc_ems:now', function() return os.time() end)

-- ferimentos vêm do cliente só para exibição ao médico (não mexem em dinheiro/itens); tamanho limitado
RegisterNetEvent('spc_ems:syncInjuries', function(inj)
    local src = source
    if inj ~= nil and type(inj) ~= 'table' then return end
    local clean
    if inj then
        clean = {}
        for part in pairs(SPCEms.PART_LABEL) do
            local v = inj[part]
            if type(v) == 'table' and SPCEms.KIND_LABEL[v.kind] then
                clean[part] = { kind = v.kind, count = math.min(tonumber(v.count) or 1, 99) }
            end
        end
        if next(clean) == nil then clean = nil end
    end
    Player(src).state:set('injuries', clean, true)
end)

-- Respawn no hospital: perdas e taxa uma vez só (critério 3)
RegisterNetEvent('spc_ems:respawn', function()
    local src = source
    local d = downed[src]
    local p = loaded(src)
    if not d or not p or d.busy or os.time() < d.respawnAt then return end
    -- preso algemado ou sendo levado não acorda no hospital, longe da polícia: espera o SAMU ou ser solto
    if core:GetState(src, 'handcuffed') or core:GetState(src, 'escortedBy') then
        TriggerClientEvent('ox_lib:notify', src, { description = 'Você está algemado: aguarde o SAMU ou a polícia.', type = 'error' })
        return
    end
    d.busy = true
    local cid = p.character.citizenid

    for _, item in ipairs(E.ILLEGAL_ITEMS) do
        local n = inv:GetItemCount(src, item) or 0
        if n > 0 then inv:RemoveItem(src, item, n) end
    end
    local lost = E.cashLoss(inv:GetItemCount(src, 'money') or 0)
    if lost > 0 and inv:RemoveItem(src, 'money', lost) then
        local okLost, res = core:Execute({ legs = { { from = { system = 'CASH_VAULT' }, to = { system = 'SINK_FEE' }, amount = lost * 100,
            reason = 'ems.cash_lost', ref = { type = 'character', id = cid } } } }, 'char:' .. cid)
        log('cash_lost', { src = src, citizenid = cid, amount = lost, txId = okLost and res.txId or nil, err = not okLost and res or nil }, not okLost and 'error' or nil)
    end
    local ok = core:Charge(src, E.RESPAWN_FEE, 'SINK_FEE', 'ems.respawn', { type = 'character', id = cid })
    if not ok then log('debt', { src = src, citizenid = cid, amount = E.RESPAWN_FEE, reason = 'ems.respawn' }, 'warn') end

    local h = E.nearestHospital(GetEntityCoords(GetPlayerPed(src)))
    standUp(src, 'respawn', h.spawn)
    notify(src, ('Você acordou no %s. Taxa de atendimento: R$ 4.000%s. Você não lembra dos últimos 15 minutos.')
        :format(h.name, ok and '' or ' (sem saldo — ficou registrada)'), 'inform')
    log('respawn', { src = src, citizenid = cid, cashLost = lost, charged = ok and true or false, hospital = h.name })
end)

-- SAMU (G caído)
RegisterNetEvent('spc_ems:callSamu', function()
    local src = source
    if not downed[src] then return end
    local now = os.time()
    if lastCall[src] and now - lastCall[src] < 60 then return notify(src, 'Você já chamou o SAMU. Aguarde.', 'error') end
    lastCall[src] = now
    local c = GetEntityCoords(GetPlayerPed(src))
    local p = loaded(src)
    local patient = p and (p.character.firstName .. ' ' .. p.character.lastName) or 'Paciente'
    local n = 0
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if isMedic(id) then
            n = n + 1
            TriggerClientEvent('spc_ems:samuCall', id, { x = c.x, y = c.y, z = c.z }, patient)
        end
    end
    notify(src, n > 0 and 'SAMU chamado. Aguarde socorro.' or 'Nenhum médico em serviço agora.', n > 0 and 'success' or 'error')
end)

-- Médico reanima (critério 4: tudo conferido aqui)
RegisterNetEvent('spc_ems:revive', function(target)
    local src = source
    target = tonumber(target)
    if not target or not isMedic(src) or not downed[target] or downed[target].busy then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > E.REVIVE_RANGE then return end
    if (inv:GetItemCount(src, 'medkit') or 0) < 1 then return notify(src, 'Você precisa de um kit de primeiros socorros.', 'error') end
    downed[target].busy = true
    inv:RemoveItem(src, 'medkit', 1)
    local tp = loaded(target)
    local ok = core:Charge(target, E.REVIVE_FEE, 'SINK_FEE', 'ems.revive', { type = 'character', id = tp and tp.character.citizenid })
    if ok then
        core:Pay(src, E.bonus(E.REVIVE_FEE), 'MINT_SALARY', 'ems.bonus', { type = 'revive', id = tostring(target) })
    else
        log('debt', { src = target, amount = E.REVIVE_FEE, reason = 'ems.revive' }, 'warn')
    end
    standUp(target, 'medic')
    notify(target, 'Você foi reanimado.' .. (ok and ' Atendimento: R$ 3.000.' or ''), 'success')
    notify(src, 'Paciente reanimado.' .. (ok and ' Bônus: R$ 1.200.' or ' (paciente sem saldo)'), 'success')
    log('revive', { medic = src, target = target, charged = ok and true or false })
end)

lib.callback.register('spc_ems:injuriesOf', function(src, target)
    target = tonumber(target)
    if not target or not isMedic(src) then return nil end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(GetPlayerPed(target))) > E.REVIVE_RANGE then return nil end
    return { injuries = Player(target).state.injuries or {}, downed = downed[target] ~= nil }
end)

-- Dr. Plantão (só sem médico online)
lib.callback.register('spc_ems:npcTreat', function(src, idx)
    local h = E.HOSPITALS[tonumber(idx) or 0]
    if not h or not loaded(src) or downed[src] then return { ok = false } end
    if medicsOnline() > 0 then return { ok = false, error = 'Tem médico em serviço: chame o SAMU ou vá à recepção.' } end
    local c = GetEntityCoords(GetPlayerPed(src))
    if #(c - vector3(h.desk.x, h.desk.y, h.desk.z)) > 5.0 then return { ok = false } end
    local ok, err = core:Charge(src, E.NPC_TREAT_FEE, 'SINK_FEE', 'ems.npc_treat', { type = 'hospital', id = tostring(idx) })
    if not ok then return { ok = false, error = err == 'insufficient_funds' and 'Saldo insuficiente (R$ 800).' or 'Pagamento não concluído.' } end
    Player(src).state:set('injuries', nil, true)
    TriggerClientEvent('spc_ems:healed', src)
    log('npc_treat', { src = src, hospital = h.name })
    return { ok = true }
end)

-- Itens médicos (ox_inventory já consumiu o item)
AddEventHandler('ox_inventory:usedItem', function(src, name)
    if name == 'bandage' or name == 'medkit' or name == 'painkiller' or name == 'splint' then
        if downed[src] then return end
        TriggerClientEvent('spc_ems:item', src, name)
    end
end)

-- Staff /reviver
AddEventHandler('spc_admin:server:revive', function(target)
    target = tonumber(target)
    if target then standUp(target, 'staff') end
end)

-- Voltou ao jogo caído
AddEventHandler('spc_core:server:characterLoaded', function(src)
    CreateThread(function()
        Wait(3000)
        local p = loaded(src)
        if not p then return end
        local dead = MySQL.scalar.await('SELECT is_dead FROM characters WHERE citizenid = ?', { p.character.citizenid })
        if tonumber(dead) == 1 then
            putDown(src)
            TriggerClientEvent('spc_ems:forceDown', src)
        end
    end)
end)

AddEventHandler('playerDropped', function() downed[source] = nil; lastCall[source] = nil end)
