-- Salva a aparência do personagem. Primeira vez (personagem novo) é de graça; mudanças depois só pelas lojas
-- (barbearia/roupas/tatuagem — próximas etapas, cobrando pelo ledger).
local A = SPCAppearance
local core = exports.spc_core
local pendingFree = {}          -- src → true quando o personagem ainda não tem aparência

local function log(action, data, level)
    pcall(function() exports.spc_logs:Log('appearance', action, data, level) end)
end

local function save(citizenid, app)
    local enc = json.encode(app)
    local ok, err = A.validate(app, #enc)
    if not ok then return false, err end
    MySQL.update.await('UPDATE characters SET appearance = ? WHERE citizenid = ?', { enc, citizenid })
    return true
end
exports('SaveFor', function(citizenid, app) return save(citizenid, app) end)

lib.callback.register('spc_appearance:needsCreation', function(src)
    local p = core:GetPlayer(src)
    if not p or not p.character then return false end
    local raw = MySQL.scalar.await('SELECT appearance FROM characters WHERE citizenid = ?', { p.character.citizenid })
    local need = raw == nil or raw == '' or raw == 'null'
    pendingFree[src] = need or nil
    return need
end)

lib.callback.register('spc_appearance:saveNew', function(src, app)
    if not pendingFree[src] then return false end      -- só a criação do personagem é livre
    local p = core:GetPlayer(src)
    if not p or not p.character then return false end
    local ok, err = save(p.character.citizenid, app)
    if ok then pendingFree[src] = nil end
    log(ok and 'created' or 'rejected', { src = src, citizenid = p.character.citizenid, err = err }, ok and 'info' or 'warn')
    return ok
end)

AddEventHandler('playerDropped', function() pendingFree[source] = nil end)
