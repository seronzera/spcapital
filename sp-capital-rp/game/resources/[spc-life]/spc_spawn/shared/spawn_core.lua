-- Lógica pura da escolha de spawn (sem natives).
SPCSpawn = {}
local S = SPCSpawn
S.WINDOW_S = 90        -- só dá para escolher logo depois de entrar
S.POINTS = {
    bus = { label = 'Rodoviária da Capital', x = 436.0, y = -646.0, z = 28.7, h = 85.0 },
    airport = { label = 'Aeroporto Internacional', x = -1037.74, y = -2738.04, z = 20.17, h = 330.0 },
}

--- valida a escolha. homes = lista do spc_housing; st = statebag do jogador; loadedAt/now = os.time()
--- devolve o ponto {x,y,z,h} (nil = ficar onde está) ou false, motivo
function S.resolve(choice, homes, st, loadedAt, now)
    st = st or {}
    if st.jailed or st.downed or st.handcuffed then return false, 'blocked' end
    if not loadedAt or now - loadedAt > S.WINDOW_S then return false, 'late' end
    if choice == 'last' then return nil end
    if S.POINTS[choice] then return S.POINTS[choice] end
    local id = type(choice) == 'string' and tonumber(choice:match('^home:(%d+)$'))
    if id then
        for _, h in ipairs(homes or {}) do if h.id == id then return h end end
        return false, 'not_yours'
    end
    return false, 'invalid'
end
