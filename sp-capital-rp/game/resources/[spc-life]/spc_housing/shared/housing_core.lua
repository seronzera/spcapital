-- Lógica pura dos imóveis v1 (sem natives). Spec: docs/sp-capital-rp/specs/imoveis.md
SPCHousing = {}
local H = SPCHousing

H.DAY = 86400
H.RENT_DAYS, H.RENT_MAX_AHEAD_DAYS, H.GRACE_DAYS = 7, 28, 3
H.MAX_OWNED, H.MAX_KEYS = 2, 5
H.SELL_PCT = 60
H.DOOR_RADIUS = 3.0
H.BUCKET_BASE = 100000   -- faixas de instância: spc_core/shared/util.lua (SPC.Buckets)

-- interiores do próprio GTA (sempre carregados). entry = onde se chega/porta de saída
H.TIERS = {
    low = { label = 'Quarto e sala', price = 35000000, rent = 200000, slots = 30, weight = 150000,
            entry = { x = 266.0, y = -1007.5, z = -101.0, h = 0.0 } },
    medium = { label = 'Apartamento', price = 120000000, rent = 600000, slots = 50, weight = 300000,
               entry = { x = 346.5, y = -1012.6, z = -99.2, h = 0.0 } },
}

function H.bucket(id) return H.BUCKET_BASE + id end
function H.stashId(id) return 'spc_house_' .. id end

--- estado do aluguel: 'active' | 'grace' | 'expired'
function H.rentState(now, untilTs)
    if not untilTs then return 'expired' end
    if now < untilTs then return 'active' end
    if now < untilTs + H.GRACE_DAYS * H.DAY then return 'grace' end
    return 'expired'
end

--- nova data após renovar 7 dias; nil se passar de 28 dias à frente
function H.renew(now, untilTs)
    local base = (untilTs and untilTs > now) and untilTs or now
    local new = base + H.RENT_DAYS * H.DAY
    if new - now > H.RENT_MAX_AHEAD_DAYS * H.DAY then return nil end
    return new
end

function H.sellBack(tier) local t = H.TIERS[tier] return t and t.price * H.SELL_PCT // 100 end

--- quem pode entrar direto: dono com contrato válido ou quem tem chave (e o contrato do dono está válido)
--- p = { owner, mode, rentedUntil }, keys = { [citizenid]=true }
function H.canEnter(p, cid, keys, now)
    if not p.owner then return false end
    if p.mode == 'rented' and H.rentState(now, p.rentedUntil) ~= 'active' then return false end
    return p.owner == cid or (keys and keys[cid] == true) or false
end

--- status mostrado na porta para quem pergunta
function H.status(p, cid, now)
    if not p.owner then return 'free' end
    if p.owner == cid then
        if p.mode == 'rented' and H.rentState(now, p.rentedUntil) ~= 'active' then return 'mine_expired' end
        return 'mine'
    end
    return 'taken'
end

--- imóvel volta a ficar livre? (aluguel vencido além da carência)
function H.shouldReclaim(p, now)
    return p.owner ~= nil and p.mode == 'rented' and H.rentState(now, p.rentedUntil) == 'expired'
end

function H.validTier(t) return H.TIERS[t] ~= nil end
