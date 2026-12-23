-- Executa o roteiro pedido pelo servidor de teste. Spec: docs/sp-capital-rp/specs/teste-automatico.md
RegisterNetEvent('spc_autotest:pedido', function(id, code)
    if source == '' then return end        -- só o servidor manda
    local fn, err = load(code, '=roteiro', 't', _G)
    if not fn then return TriggerServerEvent('spc_autotest:resposta', id, false, err) end
    CreateThread(function()
        local r = table.pack(xpcall(fn, function(e) return tostring(e) end))
        local v = r[2]
        if type(v) == 'vector3' then v = { x = v.x, y = v.y, z = v.z } end
        TriggerServerEvent('spc_autotest:resposta', id, r[1], v)
    end)
end)

--- segura um controle do jogo (ex.: 32 = andar para frente) por N milissegundos
function Segurar(control, ms, value)
    local t = GetGameTimer() + ms
    while GetGameTimer() < t do SetControlNormal(0, control, value or 1.0) Wait(0) end
end

--- espera a condição ficar verdadeira; devolve false se estourar o prazo
function Esperar(fn, ms)
    local t = GetGameTimer() + (ms or 10000)
    while GetGameTimer() < t do if fn() then return true end Wait(50) end
    return false
end

--- leva o personagem a um lugar e espera o chão carregar
-- Teleporte em etapas de no máximo 300 m, esperando o mapa carregar em cada uma: pular o mapa inteiro de uma vez
-- derrubou o jogo com ERR_GFX_STATE (placa de vídeo) duas vezes em 23/12.
function Ir(x, y, z, h)
    local ped = PlayerPedId()
    local from = GetEntityCoords(ped)
    local dist = #(vector3(x, y, z) - from)
    local passos = math.floor(dist / 300)
    for i = 1, passos do
        local f = i / (passos + 1)
        local px, py = from.x + (x - from.x) * f, from.y + (y - from.y) * f
        SetFocusPosAndVel(px, py, 100.0, 0.0, 0.0, 0.0)
        FreezeEntityPosition(ped, true)
        SetEntityCoordsNoOffset(ped, px, py, 300.0, false, false, false)
        Wait(4000)
    end
    SetFocusPosAndVel(x, y, z, 0.0, 0.0, 0.0)
    FreezeEntityPosition(ped, true)
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    if h then SetEntityHeading(ped, h) end
    local ok = Esperar(function() RequestCollisionAtCoord(x, y, z) return HasCollisionLoadedAroundEntity(ped) end, 15000)
    ClearFocus()
    FreezeEntityPosition(ped, false)
    Wait(500)
    return ok
end
