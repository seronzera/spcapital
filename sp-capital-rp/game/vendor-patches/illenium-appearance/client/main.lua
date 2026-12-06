-- Ponte SP Capital (spc_core) — só vale quando não há ESX/QB/ox_core. Quem salva a aparência é o spc_appearance.
if Framework.ESX() or Framework.QBCore() or Framework.Ox() or GetResourceState('spc_core') == 'missing' then return end

Framework.PlayerData = {}
function Framework.GetPlayerGender()
    local g = LocalPlayer.state.gender
    return g == 'f' and 'Female' or 'Male'
end
function Framework.UpdatePlayerData() end
function Framework.HasTracker() return false end
function Framework.CheckPlayerMeta() return LocalPlayer.state.isDead or LocalPlayer.state.handcuffed or IsPedCuffed(cache.ped) end
function Framework.IsPlayerAllowed(cid) return cid == LocalPlayer.state.citizenid end
function Framework.GetRankInputValues() return {} end
function Framework.GetJobGrade() return 0 end
function Framework.GetGangGrade() return 0 end
function Framework.CachePed() end
function Framework.RestorePlayerArmour() end
