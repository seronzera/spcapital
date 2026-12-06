-- Cliente do DETRAN: totem com atendente, prova teórica em diálogos e prova prática com checkpoints.
-- O servidor sorteia, corrige, mede velocidade e emite a CNH. Spec: specs/detran-sistema.md §6
local D = SPCDetran
local function notify(msg, kind) lib.notify({ title = 'DETRAN', description = msg, type = kind or 'inform' }) end
local function brl(c) local s = tostring(c // 100):reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '') return 'R$ ' .. s end

local exam = nil -- { cat, route = {vector3}, next, blip }

-- ===== prova prática =====
local function clearExamBlip() if exam and exam.blip then RemoveBlip(exam.blip); exam.blip = nil end end
local function markNext()
    clearExamBlip()
    local p = exam.route[exam.next]; if not p then return end
    exam.blip = AddBlipForCoord(p.x, p.y, p.z)
    SetBlipSprite(exam.blip, 1); SetBlipColour(exam.blip, 5); SetBlipRoute(exam.blip, true); SetBlipRouteColour(exam.blip, 5)
end

local function snapRoute()
    local out = {}
    for i, p in ipairs(D.ROUTE) do
        local ok, node = GetClosestVehicleNode(p.x, p.y, p.z, 1, 3.0, 0)
        out[i] = (ok and #(node - vector3(p.x, p.y, p.z)) < 35.0) and node or vector3(p.x, p.y, p.z)
    end
    return out
end

local function findSpot()
    local t = vector3(D.TOTEM.x, D.TOTEM.y, D.TOTEM.z)
    for n = 1, 30 do
        local ok, pos, heading = GetNthClosestVehicleNodeWithHeading(t.x, t.y, t.z, n, 1, 3.0, 2.5)
        if ok and #(pos - t) < 80.0 then return { x = pos.x, y = pos.y, z = pos.z + 0.5, h = heading } end
    end
end

local function examLoop()
    CreateThread(function()
        local lastBelt = 0
        while exam do
            local ped = PlayerPedId()
            local veh = GetVehiclePedIsIn(ped, false)
            local p = exam.route[exam.next]
            if p then
                DrawMarker(1, p.x, p.y, p.z - 1.0, 0, 0, 0, 0, 0, 0, 6.0, 6.0, 2.0, 255, 200, 0, 120, false, false, 2, false, nil, nil, false)
                if #(GetEntityCoords(ped) - p) < 8.0 and not exam.sent then
                    exam.sent = true
                    TriggerServerEvent('spc_detran:checkpoint', exam.next)
                    SetTimeout(1500, function() if exam then exam.sent = false end end)
                end
            end
            if veh ~= 0 then
                if HasEntityCollidedWithAnything(veh) and GetEntitySpeed(veh) > 3.0 then TriggerServerEvent('spc_detran:fault', 'collision') end
                if exam.cat == 'B' and not LocalPlayer.state.cinto and GetEntitySpeed(veh) * 3.6 > 20.0 and GetGameTimer() - lastBelt > 15000 then
                    lastBelt = GetGameTimer()
                    TriggerServerEvent('spc_detran:fault', 'no_belt')
                end
            end
            Wait(0)
        end
    end)
end

RegisterNetEvent('spc_detran:nextCheckpoint', function(i)
    if not exam then return end
    exam.next = i
    markNext()
    notify(('Ponto %d de %d.'):format(i, #exam.route))
end)

local FAULT = { collision = 'Batida', no_belt = 'Sem cinto', speeding = 'Excesso de velocidade' }
RegisterNetEvent('spc_detran:faultAdded', function(kind, grave, n)
    notify(('Falta%s: %s (%d no total).'):format(grave and ' GRAVE' or '', FAULT[kind] or kind, n), 'warning')
end)

RegisterNetEvent('spc_detran:practicalEnd', function(passed, reason)
    clearExamBlip()
    exam = nil
    if passed then notify('Aprovado! Sua CNH está no inventário.', 'success')
    else notify('Reprovado: ' .. (reason or '') .. ' Nova tentativa custa 25% da taxa.', 'error') end
end)

local function startPractical(cat)
    local spot = findSpot()
    if not spot then return notify('Sem vaga na rua agora. Tente de novo.', 'error') end
    local r = lib.callback.await('spc_detran:practicalStart', false, cat, spot)
    if not r or not r.ok then return notify(r and r.error or 'Não foi possível.', 'error') end
    exam = { cat = cat, route = snapRoute(), next = 1 }
    markNext()
    examLoop()
    notify(('Prova prática: siga os %d pontos no GPS. Limite 80 km/h, use o cinto e não bata. 10 minutos.'):format(#exam.route), 'inform')
end

-- ===== prova teórica =====
local function startTheory(cat)
    local def = D.CATEGORIES[cat]
    local okc = lib.alertDialog({ header = 'Prova teórica — ' .. def.label,
        content = ('%d perguntas, precisa acertar %d. Tempo máximo 20 min. A taxa é cobrada agora no banco.'):format(D.THEORY_N, D.THEORY_PASS),
        centered = true, cancel = true })
    if okc ~= 'confirm' then return end
    local r = lib.callback.await('spc_detran:theoryStart', false, cat)
    if not r or not r.ok then return notify(r and r.error or 'Não foi possível.', 'error') end
    notify(('Taxa paga: %s.'):format(brl(r.fee)))
    local answers = {}
    for i, q in ipairs(r.questions) do
        local opts = {}
        for k, o in ipairs(q.o) do opts[k] = { value = k, label = o } end
        local res = lib.inputDialog(('Pergunta %d/%d'):format(i, #r.questions), {
            { type = 'select', label = q.q, options = opts, required = true },
        })
        if not res then answers[i] = 0 else answers[i] = tonumber(res[1]) or 0 end
    end
    local g = lib.callback.await('spc_detran:theorySubmit', false, answers)
    if not g or not g.ok then return notify('Prova expirou.', 'error') end
    if g.passed then
        notify(('Aprovado na teórica: %d/%d. Agora faça a prática no totem.'):format(g.score, g.total), 'success')
    else
        notify(('Reprovado: %d/%d (precisa %d). %sNova tentativa em 30 min.'):format(g.score, g.total, g.need, g.why and (g.why .. ' ') or ''), 'error')
    end
end

-- ===== totem =====
local STATUS = { theory = 'teórica aprovada', valid = 'válida', suspended = 'suspensa' }
local function finesMenu(fines)
    local opts = {}
    for _, f in ipairs(fines) do
        opts[#opts + 1] = { title = ('%s — %s'):format(brl(tonumber(f.amount)), f.reason), description = f.at, icon = 'file-invoice-dollar',
            onSelect = function()
                local r = lib.callback.await('spc_detran:payFine', false, f.id)
                if r and r.ok then notify('Multa paga.', 'success') else notify(r and r.error or 'Não foi possível.', 'error') end
            end }
    end
    if #opts == 0 then opts[1] = { title = 'Nenhuma multa em aberto', disabled = true } end
    lib.registerContext({ id = 'spc_detran_fines', title = 'Multas', menu = 'spc_detran_main', options = opts })
    lib.showContext('spc_detran_fines')
end

local function totemMenu()
    if exam then return notify('Termine a prova prática primeiro.', 'error') end
    local st = lib.callback.await('spc_detran:status', false)
    if not st then return end
    local opts = {}
    for _, cat in ipairs({ 'A', 'B' }) do
        local def, l = D.CATEGORIES[cat], st.licenses[cat]
        if l and l.status == 'valid' then
            opts[#opts + 1] = { title = 'CNH ' .. def.label, description = 'Válida · nº ' .. (l.number or '?'), icon = 'id-card', disabled = true }
        elseif l and l.status == 'theory' then
            opts[#opts + 1] = { title = 'Prova prática ' .. def.label, description = 'Teórica aprovada. Vá até o carro da autoescola.', icon = 'car', onSelect = function() startPractical(cat) end }
        else
            opts[#opts + 1] = { title = 'Tirar CNH ' .. def.label, description = ('Prova teórica + prática · %s'):format(brl(def.fee)), icon = 'book',
                onSelect = function() startTheory(cat) end }
        end
        if l and STATUS[l.status] == nil then opts[#opts].description = l.status end
    end
    opts[#opts + 1] = { title = ('Multas em aberto (%d)'):format(#st.fines), icon = 'file-invoice-dollar', onSelect = function() finesMenu(st.fines) end }
    lib.registerContext({ id = 'spc_detran_main', title = 'DETRAN — Totem', options = opts })
    lib.showContext('spc_detran_main')
end

CreateThread(function()
    local t = D.TOTEM
    local blip = AddBlipForCoord(t.x, t.y, t.z)
    SetBlipSprite(blip, 498); SetBlipColour(blip, 3); SetBlipScale(blip, 0.8); SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('DETRAN'); EndTextCommandSetBlipName(blip)
    local model = joaat('a_m_y_business_02')
    lib.requestModel(model)
    local ped = CreatePed(4, model, t.x, t.y, t.z - 1.0, t.h, false, true)
    SetEntityInvincible(ped, true); FreezeEntityPosition(ped, true); SetBlockingOfNonTemporaryEvents(ped, true)
    SetModelAsNoLongerNeeded(model)
    exports.ox_target:addLocalEntity(ped, { { name = 'spc_detran_totem', icon = 'fa-solid fa-id-card', label = 'Atendimento DETRAN', distance = 2.5, onSelect = totemMenu } })
end)
