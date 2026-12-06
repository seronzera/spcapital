-- Lógica pura da justiça v1 (sem natives). Spec: docs/sp-capital-rp/specs/justica.md
SPCJustice = {}
local J = SPCJustice

J.GROUP = 'court'
J.JUDGE_GRADE = 3
J.BAIL_MIN, J.BAIL_MAX = 50000, 10000000   -- centavos
J.BAIL_COOLDOWN_S = 120
J.CONFIRM_S = 30
J.OAB_DIST = 3.0

--- juiz em serviço? duty = grupo em serviço, grade = grau no tribunal (ou nil)
function J.isJudge(duty, grade) return duty == J.GROUP and grade ~= nil and grade >= J.JUDGE_GRADE end

function J.bailValid(cents) return math.type(cents) == 'integer' and cents >= J.BAIL_MIN and cents <= J.BAIL_MAX end

function J.reasonValid(s)
    s = tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')
    return #s >= 5 and #s <= 200, s
end

--- número da OAB: "SP 123.456". rnd(a, b) inteiro
function J.oabNumber(rnd)
    local n = rnd(100000, 999999)
    return ('SP %d.%03d'):format(n // 1000, n % 1000)
end
