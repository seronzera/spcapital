-- Locadora do aeroporto. Toda decisão no servidor: o cliente só escolhe índices de carro e pacote.
-- Spec: docs/sp-capital-rp/specs/locadora.md
local R, Cfg = SPCRental.Core, SPCRental.Config
local core = exports.spc_core
local active = {}   -- [citizenid] = { id, src, veh, plate, endsAt, warned, model }
local last = {}

local function log(action, data, level)
    if GetResourceState('spc_logs') == 'started' then exports.spc_logs:Log('rental', action, data, level) end
end

local function notify(src, text, kind)
    TriggerClientEvent('ox_lib:notify', src, { title = 'Locadora Capital', description = text, type = kind or 'inform' })
end

local function context(src)
    local p = core:GetPlayer(src)
    if not p or not p.character then return nil, 'not_loaded' end
    local now = GetGameTimer()
    if last[src] and now - last[src] < Cfg.CooldownMs then return nil, 'rate_limited' end
    last[src] = now
    if not R.near(GetEntityCoords(GetPlayerPed(src)), Cfg.Counter, Cfg.MaxDistance) then return nil, 'too_far' end
    return p
end

local function occupied(veh)
    for seat = -1, 6 do
        if GetPedInVehicleSeat(veh, seat) ~= 0 then return true end
    end
    return false
end

local function finish(citizenid, reason)
    local r = active[citizenid]
    if not r then return end
    active[citizenid] = nil
    if r.veh and DoesEntityExist(r.veh) then DeleteEntity(r.veh) end
    MySQL.update('UPDATE vehicle_rentals SET ended_at = NOW(), end_reason = ? WHERE id = ? AND ended_at IS NULL', { reason, r.id })
    if r.src and GetPlayerName(r.src) then
        local text = ({ returned = 'Carro devolvido. Obrigado!', expired = 'Seu aluguel terminou e o carro foi recolhido.',
            destroyed = 'O carro alugado foi destruído. O aluguel terminou.' })[reason]
        if text then notify(r.src, text, reason == 'returned' and 'success' or 'warning') end
    end
    log('ended', { citizenid = citizenid, id = r.id, plate = r.plate, reason = reason })
end

local function vehiclesNearSpots()
    local list = {}
    for _, v in ipairs(GetAllVehicles()) do
        local c = GetEntityCoords(v)
        list[#list + 1] = { x = c.x, y = c.y, z = c.z }
    end
    return list
end

local function spawnVehicle(model, spot, plate, cid)
    local veh = CreateVehicleServerSetter(joaat(model), 'automobile', spot.x, spot.y, spot.z, spot.h)
    local timeout = GetGameTimer() + 5000
    while not DoesEntityExist(veh) and GetGameTimer() < timeout do Wait(0) end
    if not DoesEntityExist(veh) then return nil end
    SetEntityOrphanMode(veh, 2)          -- não some sozinho; nós recolhemos
    SetVehicleNumberPlateText(veh, plate)
    SetVehicleDoorsLocked(veh, 1)
    Entity(veh).state:set('rental', true, true)
    core:SetEntityState(veh, 'keys', { [cid] = true })   -- acesso ao carro (spc_vehicles: liga, tranca)
    core:SetEntityState(veh, 'fuel', 100.0)               -- tanque cheio; consumo pelo spc_vehicles
    return veh
end

lib.callback.register('spc_rental:info', function(src)
    local p = core:GetPlayer(src)
    if not p or not p.character then return { ok = false, error = 'not_loaded' } end
    local r = active[p.character.citizenid]
    local cars = {}
    for i, c in ipairs(Cfg.Cars) do
        cars[i] = { tier = c.tier, name = c.name, stats = c.stats, blurb = c.blurb, perHour = c.perHour }
    end
    return {
        ok = true, cars = cars, packages = Cfg.Packages, prices = R.priceTable(Cfg),
        balance = core:GetBalance(p.character.bankAccountId) or 0,
        active = r and { plate = r.plate, model = r.model, secondsLeft = math.max(0, r.endsAt - os.time()) } or nil,
    }
end)

lib.callback.register('spc_rental:rent', function(src, carIdx, pkgIdx)
    local p, err = context(src)
    if not p then return { ok = false, error = err } end
    local cid = p.character.citizenid
    if active[cid] then return { ok = false, error = 'already_renting' } end

    carIdx, pkgIdx = math.tointeger(carIdx), math.tointeger(pkgIdx)
    local price, perr = R.price(Cfg, carIdx, pkgIdx)
    if not price then return { ok = false, error = perr } end
    local car, pkg = Cfg.Cars[carIdx], Cfg.Packages[pkgIdx]

    local spot = R.freeSpot(Cfg.Spots, vehiclesNearSpots(), Cfg.SpotClearRadius)
    if not spot then return { ok = false, error = 'no_spot' } end

    active[cid] = { pending = true }   -- trava contra dois cliques simultâneos
    local plate = R.plate(math.random)
    local ok, res = core:Charge(src, price, 'SINK_RENT', 'rental.payment', { type = 'rental', id = plate })
    if not ok then
        active[cid] = nil
        return { ok = false, error = res }
    end

    local veh = spawnVehicle(car.model, spot, plate, cid)
    if not veh then
        -- Não conseguiu criar o carro: devolve o dinheiro
        core:Execute({ legs = { { from = { system = 'SINK_RENT' }, to = { id = p.character.bankAccountId }, amount = price,
            reason = 'rental.refund', ref = { type = 'tx', id = res.txId } } } }, 'system')
        active[cid] = nil
        log('spawn_failed', { src = src, model = car.model }, 'warn')
        return { ok = false, error = 'spawn_failed' }
    end

    local endsAt = os.time() + pkg.hours * 3600
    local id = MySQL.insert.await([[INSERT INTO vehicle_rentals (character_id, model, plate, hours, price, ledger_tx, ends_at)
        VALUES (?, ?, ?, ?, ?, ?, FROM_UNIXTIME(?))]], { p.character.id, car.model, plate, pkg.hours, price, res.txId or '', endsAt })
    active[cid] = { id = id, src = src, veh = veh, plate = plate, model = car.model, endsAt = endsAt, warned = {} }
    TaskWarpPedIntoVehicle(GetPlayerPed(src), veh, -1)
    log('rented', { src = src, citizenid = cid, model = car.model, hours = pkg.hours, price = price, plate = plate, txId = res.txId })
    return { ok = true, plate = plate, hours = pkg.hours, price = price, netId = NetworkGetNetworkIdFromEntity(veh) }
end)

lib.callback.register('spc_rental:return', function(src)
    local p, err = context(src)
    if not p then return { ok = false, error = err } end
    local r = active[p.character.citizenid]
    if not r or r.pending then return { ok = false, error = 'no_rental' } end
    finish(p.character.citizenid, 'returned')
    return { ok = true }
end)

-- Relógio dos aluguéis
CreateThread(function()
    while true do
        Wait(Cfg.TickMs)
        local now = os.time()
        for cid, r in pairs(active) do
            if not r.pending then
                -- explodido: vida 0 (o motor de um carro explodido fica perto de -2500, não chega a -4000)
                if not DoesEntityExist(r.veh) or GetEntityHealth(r.veh) <= 0 or GetVehicleEngineHealth(r.veh) <= -3999.0 then
                    finish(cid, 'destroyed')
                else
                    local action, minutes = R.step(now, r.endsAt, occupied(r.veh), r.warned, Cfg)
                    if action == 'warn' then
                        r.warned[minutes] = true
                        notify(r.src, ('Faltam %d minutos para o fim do aluguel (placa %s).'):format(minutes, r.plate), 'warning')
                    elseif action == 'wait' and not r.warned.ended then
                        r.warned.ended = true
                        notify(r.src, 'Seu aluguel acabou. Saia do carro — ele será recolhido.', 'warning')
                    elseif action == 'collect' then
                        finish(cid, 'expired')
                    end
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    last[src] = nil
    for cid, r in pairs(active) do
        if r.src == src and not r.pending then finish(cid, 'dropped') end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for cid in pairs(active) do finish(cid, 'dropped') end
end)

-- Ao subir: aluguéis abertos de uma sessão anterior não têm mais carro
CreateThread(function()
    MySQL.update.await("UPDATE vehicle_rentals SET ended_at = NOW(), end_reason = 'dropped' WHERE ended_at IS NULL")
end)

-- Só no servidor de teste (set spc_autotest true): adianta o fim do aluguel para testar avisos e recolhimento.
-- Spec: specs/teste-automatico.md §3.1
if GetConvar('spc_autotest', 'false') == 'true' then
    exports('TestSetSecondsLeft', function(src, seconds)
        for _, r in pairs(active) do
            if r.src == src and not r.pending then r.endsAt = os.time() + math.floor(tonumber(seconds) or 0) return true end
        end
        return false
    end)
end
