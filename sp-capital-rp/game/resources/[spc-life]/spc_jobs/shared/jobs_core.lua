-- Lógica pura dos empregos (testada em tests/lua/test_jobs.lua). Spec: specs/empregos.md
SPCJobs = {}
local J = SPCJobs

J.AGENCY = { x = -265.0, y = -963.6, z = 31.22, h = 205.0 }
J.SPAWN_RADIUS = 80.0
J.TASK_RADIUS = 40.0
J.XP_PER_TASK, J.XP_PER_LEVEL, J.MAX_LEVEL, J.LEVEL_BONUS_PCT = 10, 200, 10, 8
J.FATIGUE = { { hours = 5, pct = 40 }, { hours = 3, pct = 20 } }
J.SESSION_RESET_S = 30 * 60

J.JOBS = {
    delivery = { label = 'Entregador Rapidinho', vehicle = 'faggio', vtype = 'bike', pay = 35000, minGap = 40, taskMs = 5000,
        needFoot = true, taskLabel = 'Entregar pacote', blip = 'Entrega' },
    garbage = { label = 'Gari CapLimpa', vehicle = 'trash', vtype = 'automobile', pay = 30000, minGap = 20, taskMs = 8000,
        nearVehicle = 25.0, taskLabel = 'Recolher lixo', blip = 'Coleta de lixo' },
}

-- pontos aproximados da cidade (o cliente ajusta para a rua mais próxima)
J.POINTS = {
    { x = 195.0, y = -933.0, z = 30.7, area = 'Praça Central' }, { x = 298.6, y = -584.5, z = 43.3, area = 'Pillbox' },
    { x = 441.0, y = -982.0, z = 30.7, area = 'Mission Row' }, { x = -1196.0, y = -1477.0, z = 4.4, area = 'Vespucci' },
    { x = -1630.0, y = -1010.0, z = 13.0, area = 'Del Perro' }, { x = 1150.0, y = -640.0, z = 57.0, area = 'Mirror Park' },
    { x = 280.0, y = 180.0, z = 104.5, area = 'Vinewood' }, { x = -800.0, y = -200.0, z = 37.3, area = 'Rockford Hills' },
    { x = -700.0, y = -900.0, z = 19.5, area = 'Little Seoul' }, { x = 200.0, y = -1500.0, z = 29.2, area = 'Strawberry' },
    { x = 100.0, y = -1700.0, z = 29.2, area = 'Davis' }, { x = 800.0, y = -1000.0, z = 26.2, area = 'La Mesa' },
    { x = -40.0, y = -1100.0, z = 26.4, area = 'Pillbox Sul' }, { x = -350.0, y = -130.0, z = 39.0, area = 'Burton' },
    { x = 30.0, y = -1350.0, z = 29.3, area = 'Strawberry Norte' }, { x = -560.0, y = -1210.0, z = 18.2, area = 'Little Seoul Sul' },
    { x = 1180.0, y = -330.0, z = 69.0, area = 'Mirror Park Norte' }, { x = -1440.0, y = -280.0, z = 46.2, area = 'Morningwood' },
    { x = 620.0, y = 270.0, z = 103.0, area = 'Vinewood Leste' }, { x = -720.0, y = -935.0, z = 19.0, area = 'Koreatown' },
}

--- motivo no ledger: só um ponto ('job.delivery'); o ledger recusa 'job.delivery.task' (achado no teste de 23/12)
function J.reason(job) return 'job.' .. tostring(job) end

function J.level(xp) return math.min(J.MAX_LEVEL, 1 + (xp or 0) // J.XP_PER_LEVEL) end

function J.fatiguePct(sessionSeconds)
    local h = (sessionSeconds or 0) / 3600
    for _, f in ipairs(J.FATIGUE) do if h >= f.hours then return f.pct end end
    return 0
end

--- pagamento (centavos inteiros) de uma tarefa
function J.pay(job, xp, sessionSeconds)
    local def = J.JOBS[job]; if not def then return 0 end
    local lvl = J.level(xp)
    local v = def.pay * (100 + (lvl - 1) * J.LEVEL_BONUS_PCT) // 100
    return v * (100 - J.fatiguePct(sessionSeconds)) // 100
end

--- intervalo mínimo respeitado?
function J.gapOk(job, last, now)
    local def = J.JOBS[job]
    return def ~= nil and (not last or now - last >= def.minGap)
end

--- sorteia o próximo ponto, nunca o mesmo da vez anterior
function J.nextPoint(prev, rnd)
    local n = #J.POINTS
    local i = rnd(1, n)
    if i == prev then i = i % n + 1 end
    return i
end

--- sessão contínua: continua contando ou zera se parou muito tempo
function J.session(startAt, lastTask, now)
    if not startAt or not lastTask or now - lastTask > J.SESSION_RESET_S then return now end
    return startAt
end
