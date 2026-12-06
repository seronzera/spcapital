-- Ponte SP Capital (spc_core) no servidor. Lojas do illenium estão desligadas (Config.Stores = {}).
if Framework.ESX() or Framework.QBCore() or Framework.Ox() or GetResourceState('spc_core') == 'missing' then return end

function Framework.GetPlayerID(src)
    local p = exports.spc_core:GetPlayer(src)
    return p and p.character and p.character.citizenid
end
function Framework.HasMoney() return false end
function Framework.RemoveMoney() return false end
function Framework.GetJob() return nil end
function Framework.GetGang() return nil end
function Framework.GetAppearance(citizenid)
    local raw = MySQL.scalar.await('SELECT appearance FROM characters WHERE citizenid = ?', { citizenid })
    return raw and json.decode(raw) or nil
end
function Framework.SaveAppearance(appearance, citizenid)
    exports.spc_appearance:SaveFor(citizenid, appearance)
end
