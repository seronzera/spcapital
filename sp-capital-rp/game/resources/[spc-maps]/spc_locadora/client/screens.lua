-- Telas do prédio (TVs, totem e cardápio do café): página html/screen.html desenhada por DUI e colocada
-- por cima das texturas de tela do modelo (spc_locadora_tvscreen / _totem / _menu).
-- Carros e preços vêm da configuração do spc_rental (mesma fonte da tela de aluguel). Visual/local.
local L = SPCLocadora
local RES = GetCurrentResourceName()

local SCREENS = {
    { tex = 'spc_locadora_tvscreen', mode = 'tv', w = 1024, h = 576 },
    { tex = 'spc_locadora_totem', mode = 'totem', w = 512, h = 1024 },
    { tex = 'spc_locadora_menu', mode = 'menu', w = 1024, h = 320 },
}
local TXD = 'spc_locadora_dui'
local active = false
local duis = {}
local txd = nil       -- dicionário criado uma vez só
local gen = 0         -- nome novo de textura a cada vez que as telas ligam

local function payload()
    local cfg = SPCRental and SPCRental.Config
    if not cfg or not cfg.Cars then return nil end
    local cars, maxd = {}, 0
    for _, c in ipairs(cfg.Cars) do
        cars[#cars + 1] = { model = c.model, tier = c.tier, name = c.name, perHour = c.perHour, stats = c.stats, blurb = c.blurb }
    end
    for _, p in ipairs(cfg.Packages or {}) do if (p.discount or 0) > maxd then maxd = p.discount end end
    return json.encode({ cars = cars, maxDiscount = maxd })
end

local function status(msg)            -- diagnóstico: o spc_devcam lê isto do servidor (statebag do jogador)
    LocalPlayer.state:set('spc_telas', msg, true)
end

local function start()
    if active then return end
    active = true
    txd = txd or CreateRuntimeTxd(TXD)
    gen = gen + 1
    local myGen = gen
    for _, s in ipairs(SCREENS) do
        duis[#duis + 1] = { s = s, dui = CreateDui(('nui://%s/html/screen.html?m=%s'):format(RES, s.mode), s.w, s.h) }
    end
    -- a textura da DUI só pode ser criada depois que a página estiver pronta (IsDuiAvailable)
    local t = GetGameTimer() + 10000
    local ready = false
    while GetGameTimer() < t do
        ready = true
        for _, d in ipairs(duis) do if not IsDuiAvailable(d.dui) then ready = false end end
        if ready or not active or gen ~= myGen then break end
        Wait(100)
    end
    if not active or gen ~= myGen then return end
    for _, d in ipairs(duis) do
        local name = ('%s_%d'):format(d.s.mode, gen)
        CreateRuntimeTextureFromDuiHandle(txd, name, GetDuiHandle(d.dui))
        AddReplaceTexture('spc_locadora', d.s.tex, TXD, name)
    end
    local msg = payload()
    status(('ligadas gen=%d duis=%d prontas=%s dados=%s'):format(gen, #duis, tostring(ready), msg and 'sim' or 'nao'))
    if msg then
        CreateThread(function()            -- a página demora um pouco para carregar: manda os dados mais de uma vez
            for _, wait in ipairs({ 1500, 3500, 8000 }) do
                Wait(wait)
                if not active then return end
                for _, d in ipairs(duis) do SendDuiMessage(d.dui, msg) end
            end
        end)
    end
end

local function stop()
    if not active then return end
    active = false
    for _, s in ipairs(SCREENS) do RemoveReplaceTexture('spc_locadora', s.tex) end
    for _, d in ipairs(duis) do DestroyDui(d.dui) end
    duis = {}
end

CreateThread(function()
    local cx, cy, cz = L.toWorld(0.0, -10.0, 4.0)
    local center = vector3(cx, cy, cz)
    while true do
        local d = #(GetEntityCoords(PlayerPedId()) - center)
        if d < 70.0 then start() elseif d > 90.0 then stop() end
        Wait(1500)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == RES then stop() end
end)
