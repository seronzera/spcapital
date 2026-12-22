-- Callbacks, laços, comandos da staff e ciclo de vida dos jogadores do Projeto ET.
local Z, Cfg, S = SPCZ.Core, SPCZ.Config, SPCZ.S
local state = SPCZ.State
local core = exports.spc_core
local Surface, Under, I, L, N = SPCZ.Surface, SPCZ.Under, SPCZ.Interrogation, SPCZ.Leaders, SPCZ.Npcs

---------------------------------------------------------------------------
-- Pistas (spec §4)
---------------------------------------------------------------------------
function SPCZ.findClue(src, clueId)
    local c = S.character(src)
    if not c then return { ok = false, error = 'not_loaded' } end
    local clue = type(clueId) == 'string' and Cfg.Clues[clueId]
    if not clue then return { ok = false, error = 'invalid_clue' } end
    if not Z.near(S.posOf(src), clue.coords, 3.0) then return { ok = false, error = 'too_far' } end
    local before = tonumber(S.db(MySQL.scalar.await, 'SELECT COUNT(*) FROM zancudo_clues WHERE character_id = ?', { c.id })) or 0
    local added = S.db(MySQL.update.await, 'INSERT IGNORE INTO zancudo_clues (character_id, clue_id) VALUES (?, ?)', { c.id, clueId })
    local after = before + ((tonumber(added) or 0) > 0 and 1 or 0)
    local total = 0
    for _ in pairs(Cfg.Clues) do total = total + 1 end
    if after > before then S.log('clue', { src = src, clue = clueId, found = after }) end
    return { ok = true, title = clue.title, text = clue.text, found = after, total = total, hint = Z.newHint(before, after, Cfg.ClueHints) }
end

---------------------------------------------------------------------------
-- Soldado decorativo (local) morto: funeral para todos. Só vale perto daquele soldado.
---------------------------------------------------------------------------
function SPCZ.soldierKilled(src, index)
    index = math.tointeger(tonumber(index))
    if not index or index < 1 or index > #SPCZ.Soldiers then return { ok = false, error = 'invalid_soldier' } end
    local t = S.now()
    if state.lastReport[src] and t - state.lastReport[src] < Cfg.Funeral.ReportCooldownMs then return { ok = false, error = 'rate_limited' } end
    if not Z.near(S.posOf(src), SPCZ.Soldiers[index].coords, 120.0) then return { ok = false, error = 'too_far' } end
    if state.deadSoldiers[index] and state.deadSoldiers[index] > t then return { ok = false, error = 'already_dead' } end
    state.lastReport[src] = t
    state.deadSoldiers[index] = t + Cfg.Funeral.RespawnMs
    local funeral = Z.canAlarm(t, state.lastFuneralAt, Cfg.Funeral.CooldownMs)
    if funeral then state.lastFuneralAt = t end
    TriggerClientEvent('spc_zancudo:client:soldierDied', -1, index, funeral, Cfg.Funeral.RespawnMs)
    S.log('soldier_killed', { src = src, index = index, funeral = funeral })
    -- matar soldado na base: invasor (ou visitante agressor) é perseguido
    if Z.inRestricted(S.posOf(src), Cfg.Restricted) and not S.exempt(src) then
        Surface.soldierAttacked(src, { def = { id = 'decor_' .. index } })
    end
    return { ok = true, funeral = funeral }
end

---------------------------------------------------------------------------
-- Callbacks (com limite de frequência)
---------------------------------------------------------------------------
local limiter = SPC.RateLimit.new()
local function guarded(name, interval, fn)
    lib.callback.register('spc_zancudo:' .. name, function(src, ...)
        if not limiter:allow(src .. ':' .. name, interval, S.now()) then return { ok = false, error = 'rate_limited' } end
        return fn(src, ...)
    end)
end
guarded('clue', 1000, SPCZ.findClue)
guarded('buyVisit', 3000, Surface.buyVisit)
guarded('seen', 1000, Surface.seen)
guarded('surrender', 2000, Surface.surrender)
guarded('enterHatch', 2000, Under.enterHatch)
guarded('exitLadder', 2000, Under.exitLadder)
guarded('spotted', 1000, Under.spotted)
guarded('labGrab', Cfg.Lab.GrabMs, Under.labGrab)
guarded('payRansom', 3000, I.payRansom)
guarded('soldierKilled', 1000, SPCZ.soldierKilled)

lib.callback.register('spc_zancudo:deadSoldiers', function()
    local t, out = S.now(), {}
    for idx, back in pairs(state.deadSoldiers) do if back > t then out[#out + 1] = idx end end
    return out
end)
lib.callback.register('spc_zancudo:ceremony', function() return L.current() end)

---------------------------------------------------------------------------
-- Laços
---------------------------------------------------------------------------
function SPCZ.tick(deltaMs)
    Surface.tick(deltaMs)
    Under.tick(deltaMs)
    I.tick()
    N.tick()
    L.tick()
end

CreateThread(function()
    L.load()
    local TICK, n = 1000, 0
    while true do
        Wait(TICK)
        SPCZ.tick(TICK)
        n = n + 1
        if n % 2 == 0 then Under.minimapTick() end
    end
end)

---------------------------------------------------------------------------
-- Entrada e saída
---------------------------------------------------------------------------
AddEventHandler('spc_core:server:characterLoaded', function(src)
    local c = S.character(src)
    if not c then return end
    Surface.loadVisit(src, c.id)
    if I.resume(src, c.id) then return end
    -- saiu durante a condução: a prisão continua (spec §5.3)
    local pending = S.getPending(c.id)
    if pending then
        S.setPending(c.id, nil)
        local charges = Z.charges(pending, Cfg.Army)
        local ok, r = pcall(function() return exports.spc_police:Deliver(src, { articles = charges.articles, reason = charges.reason }) end)
        S.log('delivered_on_login', { src = src, kind = pending, result = ok and r or false }, 'warn')
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local ch = state.chases[src]
    if ch then S.delete(ch.entities); S.delete(ch.ufos); N.disengage(src) end
    local cd = state.conducts[src]
    if cd then S.delete(cd.entities) end -- a pendência de prisão fica no banco
    local of = state.overflights[src]
    if of then S.delete(of.jets) end
    state.chases[src], state.underground[src], state.lastReport[src] = nil, nil, nil
    state.conducts[src], state.overflights[src], state.warns[src] = nil, nil, nil
    state.spotting[src], state.near[src] = nil, nil
    state.visits[src] = nil       -- a visita continua no banco e volta no próximo login
    state.captures[src] = nil     -- a captura continua 'active' no banco e é retomada no próximo login
    limiter:clear(src .. ':')
end)

---------------------------------------------------------------------------
-- Staff
---------------------------------------------------------------------------
RegisterCommand('zancudo', function(src, args)
    if not core:HasPermission(src, 'players.revive') then return end
    local target = math.tointeger(tonumber(args[2]))
    if args[1] == 'soltar' and target and state.captures[target] then
        I.finish(target, 'escaped_staff', Cfg.ReleasePoint)
        S.log('staff_release', { src = target, actor = src }, 'warn')
    elseif args[1] == 'parar' and target then
        Surface.endChase(target, 'staff'); Under.endChase(target, 'staff')
        S.log('staff_stop_chase', { src = target, actor = src }, 'warn')
    end
end, false)
