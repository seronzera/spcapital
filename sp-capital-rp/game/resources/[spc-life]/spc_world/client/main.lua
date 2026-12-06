-- Aplica hora/clima do servidor e as regras do mundo (sem polícia do GTA, trânsito mais leve).
local W = SPCWorld
local current

local function applyWeather(w, instant)
    if not w or w == current then return end
    current = w
    ClearOverrideWeather(); ClearWeatherTypePersist()
    if instant then
        SetWeatherTypeNowPersist(w)
    else
        SetWeatherTypeOvertimePersist(w, 30.0)
    end
    SetRainLevel(-1.0)
    SetForceVehicleTrails(false); SetForcePedFootstepsTracks(false)
end

AddStateBagChangeHandler('spc_weather', 'global', function(_, _, value) applyWeather(value, false) end)

CreateThread(function()
    applyWeather(GlobalState.spc_weather or 'CLOUDS', true)
    for i = 1, 15 do EnableDispatchService(i, false) end
    while true do
        local clock = GlobalState.spc_clock
        if clock then
            -- relógio do servidor em os.time(); o cliente usa a hora de rede do GTA (GetCloudTimeAsInt)
            local m = W.minuteOfDay(clock, GetCloudTimeAsInt())
            NetworkOverrideClockTime(m // 60, m % 60, 0)
        end
        Wait(1000)
    end
end)

CreateThread(function()
    local pid = PlayerId()
    while true do
        SetMaxWantedLevel(0)
        if GetPlayerWantedLevel(pid) > 0 then ClearPlayerWantedLevel(pid) end
        SetCreateRandomCops(false); SetCreateRandomCopsNotOnScenarios(false); SetCreateRandomCopsOnScenarios(false)
        SetRandomBoats(false); SetGarbageTrucks(true)
        SetPedDropsWeaponsWhenDead(PlayerPedId(), false)
        DisablePlayerVehicleRewards(pid)
        SetAudioFlag('PoliceScannerDisabled', true)
        Wait(1000)
    end
end)

CreateThread(function()
    while true do              -- natives de densidade valem só no quadro em que são chamadas
        SetVehicleDensityMultiplierThisFrame(0.6)
        SetRandomVehicleDensityMultiplierThisFrame(0.6)
        SetParkedVehicleDensityMultiplierThisFrame(0.7)
        SetPedDensityMultiplierThisFrame(0.7)
        SetScenarioPedDensityMultiplierThisFrame(0.7, 0.7)
        Wait(0)
    end
end)
