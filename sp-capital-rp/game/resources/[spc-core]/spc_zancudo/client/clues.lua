-- Pistas (panfletos, lousa, página, rádio, pegadas) e a escotilha escondida. Spec §3 e §5.
local U, Cfg = SPCZC.U, SPCZ.Config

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
