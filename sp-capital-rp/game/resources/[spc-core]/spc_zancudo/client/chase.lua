-- Sirene e indicação da perseguição (spec §5–§7). Os perseguidores (pelotão, viatura, alienígenas, caças em
-- rasante e as naves) são criados pelo SERVIDOR e comandados por client/netnpcs.lua; a captura também é do servidor.
local U, Cfg = SPCZC.U, SPCZ.Config
local chase = nil

RegisterNetEvent('spc_zancudo:client:alarm', function(ms)
    local near = U.dist(U.playerPos(), Cfg.Base) <= Cfg.NearBaseRadius or LocalPlayer.state.zancudoUnder
    if not near then return end
    local name = Cfg.Alarm.SoundName
    CreateThread(function()
        local t = GetGameTimer() + 5000
        while not PrepareAlarm(name) and GetGameTimer() < t do Wait(0) end
        StartAlarm(name, false)
        Wait(ms)
        StopAlarm(name, true)
    end)
end)

local function cleanup()
    chase = nil
    SetFakeWantedLevel(0)
    U.setHostile(false)
end

RegisterNetEvent('spc_zancudo:client:chase', function(data)
    local first = chase == nil
    chase = data
    SetFakeWantedLevel(data.stars or 5)
    U.setHostile(true)
    if data.kind == 'underground' then
        if data.area == 'surface' then
            U.subtitle('~r~As naves e o Exército estão atrás de você. Fuja para longe da base!', 7000)
        elseif first then
            U.subtitle('~r~ALERTA!~s~ Os alienígenas sabem que você está aqui.', 6000)
        end
    else
        U.subtitle('~r~O Exército está atrás de você.~s~ Fuja ou se renda.', 6000)
    end
end)

RegisterNetEvent('spc_zancudo:client:spotted', function(_, radioMs)
    U.subtitle(('~o~Um alienígena te viu e está falando no rádio!~s~ Você tem %d s.'):format(math.floor((radioMs or 4000) / 1000)), radioMs or 4000)
end)

RegisterNetEvent('spc_zancudo:client:chaseEnd', function(reason)
    cleanup()
    if reason == 'escaped' then U.subtitle('Você despistou todos eles... por enquanto.', 5000) end
end)

-- morreu ou caiu: some a indicação na hora (o servidor encerra a perseguição pelos bloqueios).
-- Laço próprio, não gameEventTriggered: no FiveM Enhanced esse evento não chega aos scripts (teste do PC, 23/12).
CreateThread(function()
    while true do
        if chase then
            local ped = PlayerPedId()
            if IsEntityDead(ped) or GetEntityHealth(ped) <= 100 or LocalPlayer.state.downed then SetFakeWantedLevel(0) end
            Wait(250)
        else
            Wait(1000)
        end
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then cleanup() end end)
