-- Lógica pura das empresas de jogador v1 (sem natives). Spec: docs/sp-capital-rp/specs/empresas.md
SPCBusiness = {}
local B = SPCBusiness

B.TYPES = {
    restaurante = { label = 'Restaurante / lanchonete', license = 8000000 },
    bar = { label = 'Bar / casa noturna', license = 6000000 },
    oficina = { label = 'Oficina mecânica', license = 12000000 },
    revenda = { label = 'Revenda de usados', license = 15000000 },
    imobiliaria = { label = 'Imobiliária', license = 8000000 },
    transportes = { label = 'Transportes', license = 5000000 },
    loja = { label = 'Loja (roupa, tatuagem, barbearia)', license = 5000000 },
    advocacia = { label = 'Advocacia', license = 10000000 },
    seguranca = { label = 'Segurança privada', license = 10000000 },
    midia = { label = 'Mídia', license = 5000000 },
    lavanderia = { label = 'Lavanderia / lava-rápido', license = 15000000 },
}
B.GRADES = { [0] = 'Estagiário', [1] = 'Funcionário', [2] = 'Gerente', [3] = 'Dono' }
B.OWNER = 3
B.MAX_OWNED, B.MAX_MEMBERS = 2, 15
B.WAGE_MIN, B.WAGE_MAX = 300000, 2000000            -- centavos por hora
B.DEFAULT_WAGES = { [0] = 300000, [1] = 350000, [2] = 450000, [3] = 0 }
B.PAY_INTERVAL_S, B.DAY_CAP_S, B.AFK_S = 30 * 60, 8 * 3600, 10 * 60
B.TAX_PCT = 6
B.CHARGE_MIN, B.CHARGE_MAX = 100, 5000000            -- centavos
B.POINT_RADIUS, B.WORK_RADIUS, B.CHARGE_RADIUS = 30.0, 80.0, 3.0
B.STASH_SLOTS, B.STASH_WEIGHT = 80, 500000

-- o que cada cargo pode
local NEED = { duty = 0, charge = 0, stash = 1, hire = 2, deposit = 2, withdraw = 3, wages = 3, promote = 3 }
function B.can(grade, action)
    local need = NEED[action]
    return need ~= nil and grade ~= nil and grade >= need
end

--- gerente contrata/demite só cargos abaixo do dele; dono pode tudo menos mexer em outro dono
function B.canManage(actorGrade, targetGrade, newGrade)
    if not B.can(actorGrade, 'hire') then return false end
    if targetGrade and targetGrade >= actorGrade then return false end
    if newGrade and (newGrade < 0 or newGrade >= B.OWNER or newGrade >= actorGrade) then return false end
    return true
end

--- pode abrir mais uma empresa deste tipo? owned = lista de tipos que a pessoa já tem (ativas/pendentes)
function B.canOpen(owned, typ)
    if not B.TYPES[typ] then return false, 'type' end
    if #owned >= B.MAX_OWNED then return false, 'max' end
    for _, t in ipairs(owned) do if t == typ then return false, 'same_type' end end
    return true
end

--- valor por hora → pagamento de um período de 30 min (centavos)
function B.paycheck(wages, grade)
    local w = (wages and (wages[grade] or wages[tostring(grade)])) or B.DEFAULT_WAGES[grade] or 0
    return w * B.PAY_INTERVAL_S // 3600
end

function B.validWage(cents)
    cents = math.tointeger(tonumber(cents))
    return cents ~= nil and (cents == 0 or (cents >= B.WAGE_MIN and cents <= B.WAGE_MAX))
end

--- pode receber? lastMove = os.time() do último movimento, paid = segundos pagos hoje
function B.canPay(lastMove, now, paid)
    if now - lastMove > B.AFK_S then return false, 'afk' end
    if (paid or 0) + B.PAY_INTERVAL_S > B.DAY_CAP_S then return false, 'cap' end
    return true
end

--- cobrança: devolve ok, liquido, imposto (centavos)
function B.split(cents)
    cents = math.tointeger(tonumber(cents))
    if not cents or cents < B.CHARGE_MIN or cents > B.CHARGE_MAX then return false end
    local tax = math.ceil(cents * B.TAX_PCT / 100)
    return true, cents - tax, tax
end

function B.validName(name)
    return type(name) == 'string' and #name >= 3 and #name <= 48 and not name:find('[<>]')
end
