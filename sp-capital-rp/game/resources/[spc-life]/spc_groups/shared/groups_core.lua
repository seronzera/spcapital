-- Lógica pura dos grupos (testada em tests/lua/test_groups.lua). Spec: specs/grupos-servico.md
SPCGroups = {}
local G = SPCGroups

local MR = { x = 441.0, y = -982.0, z = 30.69 }
G.GROUPS = {
    pmc = { label = 'Polícia Militar da Capital', police = true, point = MR, min = 5000, max = 12000,
        grades = { 'Recruta', 'Soldado', 'Cabo', 'Sargento', 'Tenente', 'Capitão', 'Coronel' } },
    pciv = { label = 'Polícia Civil', police = true, point = MR, min = 5500, max = 12000,
        grades = { 'Agente', 'Investigador', 'Escrivão', 'Delegado', 'Delegado-Geral' } },
    prc = { label = 'Polícia Rodoviária da Capital', police = true, point = MR, min = 5000, max = 11000,
        grades = { 'Agente', 'Inspetor', 'Chefe', 'Superintendente' } },
    ems = { label = 'Hospital / SAMU', point = { x = 308.3, y = -595.3, z = 43.28 }, min = 5500, max = 13000,
        grades = { 'Estagiário', 'Socorrista', 'Enfermeiro', 'Médico', 'Cirurgião', 'Diretor' } },
    fire = { label = 'Bombeiros', point = { x = 199.8, y = -1643.8, z = 29.8 }, min = 5000, max = 11000,
        grades = { 'Soldado', 'Cabo', 'Sargento', 'Tenente', 'Comandante' } },
    detran = { label = 'DETRAN', point = { x = 409.0, y = -1623.0, z = 29.29 }, min = 4500, max = 9000,
        grades = { 'Atendente', 'Examinador', 'Supervisor', 'Diretor' } },
    court = { label = 'Tribunal de Justiça', point = { x = -545.0, y = -204.0, z = 38.2 }, min = 6000, max = 15000,
        grades = { 'Escrivão', 'Defensor Público', 'Promotor', 'Juiz', 'Desembargador' } },
}
G.DUTY_RADIUS = 30.0
G.PAY_INTERVAL_S = 15 * 60
G.AFK_S = 10 * 60
G.MAX_PAID_S_PER_DAY = 8 * 3600

function G.valid(group, grade)
    local g = G.GROUPS[group]
    grade = math.tointeger(tonumber(grade))
    return g ~= nil and grade ~= nil and grade >= 0 and grade < #g.grades
end

function G.gradeLabel(group, grade)
    local g = G.GROUPS[group]
    return g and g.grades[(grade or 0) + 1] or '?'
end

--- salário por hora em reais (inteiro), interpolado do grau 0 ao máximo
function G.hourly(group, grade)
    local g = G.GROUPS[group]; if not g then return 0 end
    local top = #g.grades - 1
    if top <= 0 then return g.min end
    grade = math.max(0, math.min(top, grade or 0))
    return g.min + (g.max - g.min) * grade // top
end

--- valor de um pagamento de 15 min, em centavos
function G.paycheck(group, grade) return G.hourly(group, grade) * 100 // 4 end

function G.isPolice(group) local g = G.GROUPS[group] return g ~= nil and g.police == true end

--- pode receber este pagamento? (AFK e teto diário)
function G.canPay(lastMoveAt, now, paidToday)
    if not lastMoveAt or now - lastMoveAt >= G.AFK_S then return false, 'afk' end
    if (paidToday or 0) + G.PAY_INTERVAL_S > G.MAX_PAID_S_PER_DAY then return false, 'daily_limit' end
    return true
end
