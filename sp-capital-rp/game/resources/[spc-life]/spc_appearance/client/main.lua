-- Ao entrar: aplica a aparência salva; personagem novo usa o criador próprio, desenhado pelo jogo (sem NUI),
-- para funcionar em qualquer PC (o editor do illenium depende do navegador embutido e trava em alguns).
-- Spec: specs/vida-basica.md §7
local IA = 'illenium-appearance'
local C = SPCCreator

-- ===== desenho na tela (natives do jogo, não usa NUI) =====
-- A fonte do jogo não tem setas nem ✔ (viram quadrados), e '<' começa uma tag: o texto inteiro some.
local function text(s, x, y, scale, r, g, b, center)
    SetTextFont(4); SetTextScale(scale, scale); SetTextColour(r or 255, g or 255, b or 255, 255)
    if (r or 255) > 60 then SetTextOutline() end          -- contorno preto em letra preta vira borrão
    SetTextCentre(center == true)
    BeginTextCommandDisplayText('STRING'); AddTextComponentSubstringPlayerName(s); EndTextCommandDisplayText(x, y)
end

local creating = false

local function runCreator()
    if creating then return end
    creating = true
    local ped = cache.ped
    local gender = LocalPlayer.state.gender == 'f' and 'f' or 'm'
    local opts = C.visible(gender)
    local v = { father = 0, mother = 21, shape = 5, skin = 5, hair = 0, hairColor = 0, beard = -1, beardColor = 0, brows = 0,
        top = GetPedDrawableVariation(ped, 11), topTex = GetPedTextureVariation(ped, 11), under = GetPedDrawableVariation(ped, 8),
        arms = GetPedDrawableVariation(ped, 3), legs = GetPedDrawableVariation(ped, 4), legsTex = GetPedTextureVariation(ped, 4),
        shoes = GetPedDrawableVariation(ped, 6), shoesTex = GetPedTextureVariation(ped, 6) }
    local sel, confirm, zoomFace = 1, false, true

    local function maxOf(o)
        if o.max then return o.max end
        if o.kind == 'hair' then return GetNumberOfPedDrawableVariations(ped, 2) - 1 end
        if o.kind == 'haircolor' or o.kind == 'overlaycolor' then return GetNumHairColors() - 1 end
        if o.kind == 'overlay' then return GetPedHeadOverlayNum(o.overlay) - 1 end
        if o.kind == 'comp' then return GetNumberOfPedDrawableVariations(ped, o.comp) - 1 end
        if o.kind == 'tex' then return GetNumberOfPedTextureVariations(ped, o.comp, GetPedDrawableVariation(ped, o.comp)) - 1 end
        return 0
    end

    local function apply()
        SetPedHeadBlendData(ped, v.father, v.mother, 0, v.father, v.mother, 0, C.mix(v.shape), C.mix(v.skin), 0.0, false)
        SetPedComponentVariation(ped, 2, v.hair, 0, 0)
        SetPedHairColor(ped, v.hairColor, v.hairColor)
        if gender == 'm' then
            SetPedHeadOverlay(ped, 1, v.beard == -1 and 255 or v.beard, 1.0)
            SetPedHeadOverlayColor(ped, 1, 1, v.beardColor, v.beardColor)
        end
        SetPedHeadOverlay(ped, 2, v.brows == -1 and 255 or v.brows, 1.0)
        SetPedHeadOverlayColor(ped, 2, 1, v.hairColor, v.hairColor)
        SetPedComponentVariation(ped, 11, v.top, v.topTex, 0)
        SetPedComponentVariation(ped, 8, v.under, 0, 0)
        SetPedComponentVariation(ped, 3, v.arms, 0, 0)
        SetPedComponentVariation(ped, 4, v.legs, v.legsTex, 0)
        SetPedComponentVariation(ped, 6, v.shoes, v.shoesTex, 0)
    end

    -- câmera na frente do personagem
    FreezeEntityPosition(ped, true)
    ClearPedTasksImmediately(ped)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    local function placeCam()
        local fwd = GetEntityForwardVector(ped)
        local p = GetEntityCoords(ped)
        local dist, h = zoomFace and 0.9 or 2.6, zoomFace and 0.65 or 0.1
        SetCamCoord(cam, p.x + fwd.x * dist, p.y + fwd.y * dist, p.z + h)
        PointCamAtCoord(cam, p.x, p.y, p.z + h)
    end
    placeCam()
    RenderScriptCams(true, false, 0, true, true)
    apply()

    while creating do
        DisableAllControlActions(0)
        EnableControlAction(0, 245, true) -- chat (T)
        local o = opts[sel]
        -- teclas
        if IsDisabledControlJustPressed(0, 172) then sel = C.cycle(sel, 1, #opts, -1) confirm = false end
        if IsDisabledControlJustPressed(0, 173) then sel = C.cycle(sel, 1, #opts, 1) confirm = false end
        local d = (IsDisabledControlJustPressed(0, 174) and -1) or (IsDisabledControlJustPressed(0, 175) and 1) or 0
        if d ~= 0 and o.kind ~= 'done' then
            v[o.id] = C.cycle(v[o.id], o.min, maxOf(o), d)
            if o.kind == 'comp' then
                local tex = ({ [11] = 'topTex', [4] = 'legsTex', [6] = 'shoesTex' })[o.comp]
                if tex then v[tex] = 0 end
            end
            apply()
        end
        if IsDisabledControlPressed(0, 34) then SetEntityHeading(ped, GetEntityHeading(ped) + 2.0) placeCam() end
        if IsDisabledControlPressed(0, 35) then SetEntityHeading(ped, GetEntityHeading(ped) - 2.0) placeCam() end
        if IsDisabledControlJustPressed(0, 44) or IsDisabledControlJustPressed(0, 38) then zoomFace = not zoomFace placeCam() end -- Q / E
        if IsDisabledControlJustPressed(0, 191) and o.kind == 'done' then
            if confirm then creating = false else confirm = true end
        end

        -- painel
        local x, y, w, rowH = 0.03, 0.18, 0.26, 0.032
        DrawRect(x + w / 2, y - 0.03, w, 0.05, 20, 120, 60, 230)
        text('CRIE SEU PERSONAGEM', x + 0.01, y - 0.048, 0.5)
        for i, it in ipairs(opts) do
            local yy = y + (i - 1) * rowH
            local on = i == sel
            DrawRect(x + w / 2, yy + rowH / 2, w, rowH - 0.002, on and 255 or 0, on and 255 or 0, on and 255 or 0, on and 200 or 150)
            local c = on and 0 or 255
            text(it.label, x + 0.008, yy + 0.004, 0.34, c, c, c)
            if it.kind ~= 'done' then
                text(('%d / %d'):format(v[it.id], maxOf(it)), x + w - 0.07, yy + 0.004, 0.34, c, c, c)
            end
        end
        local hy = y + #opts * rowH + 0.012
        text('Setas: cima/baixo escolhe, esquerda/direita muda · A/D gira · Q/E rosto ou corpo', x + 0.008, hy, 0.3)
        if o.kind == 'done' then
            text(confirm and 'Aperte ENTER de novo para confirmar' or 'Aperte ENTER para salvar', x + 0.008, hy + 0.025, 0.34, 120, 255, 140)
        end
        Wait(0)
    end

    RenderScriptCams(false, true, 500, true, true)
    DestroyCam(cam, false)
    FreezeEntityPosition(ped, false)
    local app = exports[IA]:getPedAppearance(ped)
    local ok = lib.callback.await('spc_appearance:saveNew', false, app)
    lib.notify({ description = ok and 'Visual salvo. Bem-vindo à SP Capital!' or 'Não deu para salvar o visual.', type = ok and 'success' or 'error' })
end

AddEventHandler('spc_core:client:spawned', function(data)
    if GetResourceState(IA) ~= 'started' then return end
    if data and type(data.appearance) == 'table' and data.appearance.model then
        exports[IA]:setPlayerAppearance(data.appearance)
        return
    end
    if lib.callback.await('spc_appearance:needsCreation', false) then
        Wait(1500)
        runCreator()
    end
end)
