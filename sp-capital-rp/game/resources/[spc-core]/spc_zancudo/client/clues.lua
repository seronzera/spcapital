-- Pistas (panfletos, lousa, página, rádio, pegadas) e a escotilha escondida. Spec §3 e §5.
-- Cada pista tem um OBJETO visível. Os nossos modelos (tools/zancudo-props) vêm primeiro; se ainda não
-- estiverem no stream, entra o substituto do jogo base.
local U, Cfg = SPCZC.U, SPCZ.Config
local KIND_MODELS = {
    flyer = { 'spc_z_flyer', 'prop_cs_documents_01' },
    lousa = { 'spc_z_chalkboard', 'prop_cs_whiteboard_01' },
    pagina = { 'spc_z_page', 'prop_cs_documents_01' },
    radio = { 'prop_radio_01', 'prop_boombox_01' },
    pegadas = { 'spc_z_footprints' },
    hatch = { 'h4_prop_h4_hatch_01a', 'm24_2_prop_m42_hatch_01a' },
}
local function kindOf(id)
    if id:find('^flyer') then return 'flyer' end
    if id == 'lousa' then return 'lousa' end
    if id:find('^pagina') then return 'pagina' end
    if id:find('^radio') then return 'radio' end
    if id == 'pegadas' then return 'pegadas' end
end
local spawned = {} -- id → objeto (só perto do jogador)
local function modelFor(kind)
    for _, m in ipairs(KIND_MODELS[kind] or {}) do if IsModelInCdimage(GetHashKey(m)) then return m end end
end
local function place(id, c, kind)
    local m = modelFor(kind)
    if not m then return end
    local hash = U.loadModel(m)
    if not hash then return end
    local o = CreateObject(hash, c.x, c.y, c.z - (kind == 'hatch' and 1.0 or 0.0), false, false, false)
    if kind == 'hatch' or kind == 'pegadas' then PlaceObjectOnGroundProperly(o) end
    SetEntityHeading(o, c.h or 0.0)
    FreezeEntityPosition(o, true)
    SetModelAsNoLongerNeeded(hash)
    spawned[id] = o
end

-- objetos aparecem a até 80 m e somem a 120 m (não pesa longe)
CreateThread(function()
    while true do
        local p = U.playerPos()
        local points = { hatch = { c = Cfg.Hatch, kind = 'hatch' } }
        for id, clue in pairs(Cfg.Clues) do points[id] = { c = clue.coords, kind = kindOf(id) } end
        for id, pt in pairs(points) do
            local d = #(p - vector3(pt.c.x, pt.c.y, pt.c.z))
            if d <= 80.0 and not spawned[id] then place(id, pt.c, pt.kind)
            elseif d > 120.0 and spawned[id] then U.delete(spawned[id]); spawned[id] = nil end
        end
        Wait(1500)
    end
end)
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then for _, o in pairs(spawned) do U.delete(o) end end
end)

local function readClue(id)
    local r = lib.callback.await('spc_zancudo:clue', false, id)
    if not r or not r.ok then return end
    U.readText(r.title, r.text .. ('\n\n— Pistas encontradas: %d de %d'):format(r.found, r.total))
    if r.hint then U.notify(r.hint, 'inform') end
end

CreateThread(function()
    for id, clue in pairs(Cfg.Clues) do
        local c = clue.coords
        exports.ox_target:addSphereZone({
            coords = vec3(c.x, c.y, c.z), radius = 1.0, debug = false,
            options = { { name = 'spcz_clue_' .. id, icon = 'fa-solid fa-magnifying-glass', label = 'Examinar',
                distance = 2.0, onSelect = function() readClue(id) end } },
        })
    end

    -- Escotilha: sem blip, sem marcador. Só aparece no olho do ox_target bem de perto.
    local h = Cfg.Hatch
    exports.ox_target:addSphereZone({
        coords = vec3(h.x, h.y, h.z), radius = Cfg.HatchRadius, debug = false,
        options = { { name = 'spcz_hatch', icon = 'fa-solid fa-dungeon', label = 'Abrir a escotilha', distance = 1.5,
            onSelect = function()
                DoScreenFadeOut(800); Wait(900)
                local r = lib.callback.await('spc_zancudo:enterHatch', false)
                Wait(800); DoScreenFadeIn(800)
                if r and r.ok then U.notify('Um corredor frio. Você ouve passos... que não parecem humanos.', 'warning') end
            end } },
    })
end)
