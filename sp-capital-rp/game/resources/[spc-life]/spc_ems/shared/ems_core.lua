-- Lógica pura do hospital (testada em tests/lua/test_ems.lua)
SPCEms = {}
local E = SPCEms

E.DOWNED_SECONDS = 600
E.DOWNED_NO_MEDIC_SECONDS = 180
E.CASH_KEEP = 1000                 -- reais em espécie que o jogador mantém ao morrer
E.RESPAWN_FEE = 400000             -- centavos (R$ 4.000)
E.REVIVE_FEE = 300000              -- R$ 3.000
E.MEDIC_BONUS_PCT = 40
E.NPC_TREAT_FEE = 80000            -- R$ 800
E.ILLEGAL_ITEMS = { 'dirty_money', 'lockpick', 'weed_leaf', 'weed_bag' }
E.REVIVE_RANGE = 3.0
E.BLEED_DAMAGE, E.BLEED_INTERVAL_MS = 1, 5000
E.PAINKILLER_MS = 10 * 60 * 1000

E.HOSPITALS = {
    { name = 'Hospital Central (Pillbox)', spawn = { x = 298.6, y = -584.5, z = 43.26, h = 70.0 }, desk = { x = 308.3, y = -595.3, z = 43.28 } },
    { name = 'Posto Sandy Shores', spawn = { x = 1839.4, y = 3672.9, z = 34.28, h = 210.0 }, desk = { x = 1838.9, y = 3673.6, z = 34.28 } },
    { name = 'Posto Paleto Bay', spawn = { x = -247.8, y = 6331.5, z = 32.43, h = 225.0 }, desk = { x = -254.9, y = 6330.0, z = 32.43 } },
}

-- ossos do GTA → parte do corpo
local BONES = {
    [31086] = 'head', [39317] = 'head', [12844] = 'head', [65068] = 'head',
    [24816] = 'torso', [24817] = 'torso', [24818] = 'torso', [11816] = 'torso', [23553] = 'torso', [57597] = 'torso', [0] = 'torso',
    [45509] = 'larm', [61163] = 'larm', [18905] = 'larm', [26610] = 'larm', [4089] = 'larm', [4090] = 'larm',
    [40269] = 'rarm', [28252] = 'rarm', [57005] = 'rarm', [58866] = 'rarm', [64016] = 'rarm', [64017] = 'rarm',
    [58271] = 'lleg', [63931] = 'lleg', [14201] = 'lleg', [2108] = 'lleg', [65245] = 'lleg', [57717] = 'lleg',
    [51826] = 'rleg', [36864] = 'rleg', [52301] = 'rleg', [20781] = 'rleg', [35502] = 'rleg', [24806] = 'rleg',
}
E.PART_LABEL = { head = 'Cabeça', torso = 'Tronco', larm = 'Braço esquerdo', rarm = 'Braço direito', lleg = 'Perna esquerda', rleg = 'Perna direita' }
E.KIND_LABEL = { bullet = 'tiro', cut = 'corte', impact = 'pancada' }

function E.boneToPart(bone) return BONES[bone] or 'torso' end

-- grupo de dano da arma (GetWeaponDamageType: 1 melee? 2 bullet...). Recebe o tipo do GTA:
-- 2 = melee, 3 = bala, 5 = explosão, 6 = fogo, 8 = queda, outros = impacto
function E.kindFromDamageType(dt, isBlade)
    if dt == 3 then return 'bullet' end
    if isBlade then return 'cut' end
    return 'impact'
end

function E.bleeds(kind) return kind == 'bullet' or kind == 'cut' end

-- adiciona ferimento numa tabela { [part] = { kind=, count= } } e devolve a nova
function E.addInjury(inj, part, kind)
    inj = inj or {}
    local cur = inj[part]
    if cur then
        cur.count = cur.count + 1
        if kind == 'bullet' or (kind == 'cut' and cur.kind == 'impact') then cur.kind = kind end
    else
        inj[part] = { kind = kind, count = 1 }
    end
    return inj
end

function E.effects(inj, painkiller)
    local fx = { limp = false, shake = false, blur = false }
    if not inj or painkiller then return fx end
    fx.limp = inj.lleg ~= nil or inj.rleg ~= nil
    fx.shake = inj.larm ~= nil or inj.rarm ~= nil
    fx.blur = inj.head ~= nil
    return fx
end

-- tala: limpa braços e pernas
function E.applySplint(inj)
    if not inj then return {} end
    inj.larm, inj.rarm, inj.lleg, inj.rleg = nil, nil, nil, nil
    return inj
end

-- quando o respawn fica liberado
function E.respawnAt(downAt, medicsOnline)
    return downAt + ((medicsOnline or 0) > 0 and E.DOWNED_SECONDS or E.DOWNED_NO_MEDIC_SECONDS)
end

-- quanto dinheiro em espécie (reais) perde ao renascer
function E.cashLoss(cash) return math.max(0, (cash or 0) - E.CASH_KEEP) end

function E.bonus(fee) return fee * E.MEDIC_BONUS_PCT // 100 end

function E.nearestHospital(pos)
    local best, bd
    for _, h in ipairs(E.HOSPITALS) do
        local dx, dy = h.spawn.x - pos.x, h.spawn.y - pos.y
        local d = dx * dx + dy * dy
        if not bd or d < bd then best, bd = h, d end
    end
    return best
end
