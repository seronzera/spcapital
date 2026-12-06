-- Lógica pura da mecânica v1 (sem natives). Spec: docs/sp-capital-rp/specs/mecanica.md
SPCMechanic = {}
local M = SPCMechanic

M.KIT_ENGINE = 600.0
M.KIT_S, M.REPAIR_S, M.WASH_S = 15, 20, 8
M.VEH_DIST = 4.0
M.WORKSHOP_RADIUS = 80.0
M.PARTS_PRICE, M.PARTS_MAX = 40000, 10          -- centavos / por compra
M.PARTS_SHOP = { x = -347.0, y = -133.0, z = 39.0, h = 70.0 }   -- Burton, perto da LS Customs (conferir)

--- o kit ajuda? (motor abaixo do alvo)
function M.kitHelps(engine) return tonumber(engine) ~= nil and engine < M.KIT_ENGINE end

--- funcionário em serviço numa oficina e perto dela? biz = { type, x, y, z } ou nil
function M.canWorkshop(biz, pos)
    if not biz or biz.type ~= 'oficina' or biz.status == 'closed' then return false end
    local dx, dy, dz = pos.x - biz.x, pos.y - biz.y, pos.z - biz.z
    return math.sqrt(dx * dx + dy * dy + dz * dz) <= M.WORKSHOP_RADIUS
end

--- o trabalho terminou no tempo certo? (1 s de folga para a rede)
function M.timeOk(job, kind, now)
    local need = ({ kit = M.KIT_S, repair = M.REPAIR_S, wash = M.WASH_S })[kind]
    return job ~= nil and job.kind == kind and need ~= nil and now - job.at >= need - 1
end

function M.partsCount(n)
    n = math.tointeger(tonumber(n))
    if not n or n < 1 or n > M.PARTS_MAX then return nil end
    return n
end
