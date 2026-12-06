-- Cliente dos empregos: menu da Agência, marcador do destino e a tarefa. O servidor confere e paga.
local J = SPCJobs
local current, target, blip = nil, nil, nil
local function notify(msg, kind) lib.notify({ title = 'Trabalho', description = msg, type = kind or 'inform' }) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end

local function clearBlip() if blip then RemoveBlip(blip); blip = nil end end

-- ajusta o ponto para a rua mais próxima (o servidor aceita até 40 m do ponto sorteado)
local function snap(p)
    local ok, node = GetClosestVehicleNode(p.x, p.y, p.z, 1, 3.0, 0)
    if ok and #(node - vector3(p.x, p.y, p.z)) < 35.0 then return node end
    return vector3(p.x, p.y, p.z)
end

RegisterNetEvent('spc_jobs:point', function(job, _, p)
    clearBlip()
    current = job
    if not job or not p then target = nil return end
    target = snap(p)
    local def = J.JOBS[job]
    blip = AddBlipForCoord(target.x, target.y, target.z)
    SetBlipSprite(blip, job == 'delivery' and 501 or 318); SetBlipColour(blip, 5); SetBlipRoute(blip, true); SetBlipRouteColour(blip, 5)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(('%s — %s'):format(def.blip, p.area)); EndTextCommandSetBlipName(blip)
    notify(('Próximo destino: %s (marcado no GPS).'):format(p.area))
end)

local function requestVehicle()
    local a = vector3(J.AGENCY.x, J.AGENCY.y, J.AGENCY.z)
    for n = 1, 25 do
        local ok, pos, heading = GetNthClosestVehicleNodeWithHeading(a.x, a.y, a.z, n, 1, 3.0, 2.5)
        if ok and #(pos - a) < J.SPAWN_RADIUS - 5.0 and not IsAnyVehicleNearPoint(pos.x, pos.y, pos.z, 4.0) then
            local r = lib.callback.await('spc_jobs:vehicle', false, { x = pos.x, y = pos.y, z = pos.z + 0.5, h = heading })
            if r and r.ok then
                SetNewWaypoint(pos.x, pos.y)
                return notify('Seu veículo de trabalho está na rua ao lado (marcado no mapa). Ele some quando você sair do emprego.', 'success')
            end
            return notify(r and r.error or 'Não foi possível.', 'error')
        end
    end
    notify('Nenhuma vaga livre na rua agora. Tente de novo em instantes.', 'error')
end

local function agencyMenu()
    local info = lib.callback.await('spc_jobs:info', false)
    if not info then return end
    local o = {}
    for _, j in ipairs(info.jobs) do
        local isCur = info.current == j.id
        o[#o + 1] = { title = j.label .. (isCur and ' (atual)' or ''), description = ('Nível %d · %s por tarefa · %d tarefas feitas'):format(j.level, brl(j.pay), j.tasks),
            icon = j.id == 'delivery' and 'motorcycle' or 'trash', disabled = isCur, onSelect = function()
                local r = lib.callback.await('spc_jobs:start', false, j.id)
                if r and r.ok then notify(('Você começou como %s. Peça o veículo de trabalho aqui mesmo.'):format(j.label), 'success')
                else notify(r and r.error or 'Não foi possível.', 'error') end
            end }
    end
    if info.current then
        o[#o + 1] = { title = 'Pedir veículo de trabalho', icon = 'car', disabled = info.hasVehicle, onSelect = requestVehicle }
        o[#o + 1] = { title = 'Sair do emprego', icon = 'right-from-bracket', onSelect = function()
            lib.callback.await('spc_jobs:stop', false); notify('Expediente encerrado.')
        end }
    end
    lib.registerContext({ id = 'spc_jobs', title = 'Agência de Empregos', options = o })
    lib.showContext('spc_jobs')
end

local busy = false
local function doTask()
    if busy then return end
    busy = true
    local def = J.JOBS[current]
    local anim = current == 'delivery' and { dict = 'mp_common', clip = 'givetake1_a' } or { dict = 'anim@heists@narcotics@trash', clip = 'pickup' }
    local done = lib.progressBar({ duration = def.taskMs, label = def.taskLabel, canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = anim.dict, clip = anim.clip, flag = 49 } })
    if done then
        local r = lib.callback.await('spc_jobs:task', false)
        if r and r.ok then
            notify(('Tarefa concluída: +%s no banco.'):format(brl(r.amount)), 'success')
            if r.levelUp then notify(('Você subiu para o nível %d!'):format(r.levelUp), 'success') end
        else notify(r and r.error or 'Não foi possível.', 'error') end
    end
    busy = false
end

CreateThread(function()
    local b = AddBlipForCoord(J.AGENCY.x, J.AGENCY.y, J.AGENCY.z)
    SetBlipSprite(b, 408); SetBlipColour(b, 2); SetBlipScale(b, 0.8); SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Agência de Empregos'); EndTextCommandSetBlipName(b)
    local hash = GetHashKey('a_f_y_business_02')
    RequestModel(hash)
    local t = GetGameTimer() + 10000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(50) end
    local ped = CreatePed(4, hash, J.AGENCY.x, J.AGENCY.y, J.AGENCY.z - 1.0, J.AGENCY.h, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(hash)
    exports.ox_target:addLocalEntity(ped, { { name = 'spc_jobs_agency', icon = 'fa-solid fa-briefcase', label = 'Agência de Empregos', distance = 2.5, onSelect = agencyMenu } })
    AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then DeleteEntity(ped) end end)
end)

-- marcador do destino e tecla E
CreateThread(function()
    while true do
        local sleep = 800
        if current and target then
            local ped = PlayerPedId()
            local d = #(GetEntityCoords(ped) - target)
            if d < 30.0 then
                sleep = 0
                DrawMarker(1, target.x, target.y, target.z - 1.0, 0, 0, 0, 0, 0, 0, 2.0, 2.0, 0.6, 255, 200, 40, 120, false, false, 2, false, nil, nil, false)
                if d < 4.0 and not busy then
                    BeginTextCommandDisplayHelp('STRING'); AddTextComponentSubstringPlayerName(('~INPUT_CONTEXT~ %s'):format(J.JOBS[current].taskLabel)); EndTextCommandDisplayHelp(0, false, true, -1)
                    if IsControlJustPressed(0, 38) then CreateThread(doTask) end
                end
            end
        end
        Wait(sleep)
    end
end)
