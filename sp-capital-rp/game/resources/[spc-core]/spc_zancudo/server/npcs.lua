-- NPCs de rede do Projeto ET: o servidor cria, guarda a vida (em "tiros de corpo") e decide a morte.
-- O cliente dono da entidade só executa o papel (animação, perseguição, ataque) lido do estado confiável 'spcz'.
-- Spec §4, §8, §10, §11.
local Z, Cfg, S = SPCZ.Core, SPCZ.Config, SPCZ.S
local state = SPCZ.State
local core = exports.spc_core
local LEADER_PLAYER = GetHashKey('WEAPON_XENOPISTOL_LEADER')
local NPC_WEAPON = { common = 'WEAPON_XENOPISTOL_ALIEN', leader = 'WEAPON_XENOPISTOL_THRONE' }
local ALIEN_MODEL = 's_m_m_movalien_01'

local N = { recs = {}, byEntity = {} }
SPCZ.Npcs = N

for _, def in ipairs(SPCZ.NetNpcs) do
    N.recs[def.id] = { def = def, alive = true, acc = 0, entity = nil, deadAt = nil, dropped = false }
end

function N.isAlien(rec) return rec.def.model == ALIEN_MODEL end
function N.kind(rec) return rec.def.role == 'leader' and 'leader' or 'common' end

--- Área precisa de NPCs? Subsolo: alguém lá embaixo ou perseguição do subsolo. Superfície: alguém perto da base.
function N.wanted(area)
    if area == 'under' then
        if next(state.underground) or S.countChases('under') > 0 then return true end
        return SPCZ.Leaders and SPCZ.Leaders.ceremonyActive() or false
    end
    for _, src in ipairs(S.players()) do
        if Z.near(S.posOf(src), Cfg.Base, Cfg.SpawnRadius) then return true end
    end
    return false
end

local function weaponFor(rec)
    local w = rec.def.weapon
    if w == 'common' then return NPC_WEAPON.common end
    if w == 'leader' then
        return (SPCZ.Leaders and SPCZ.Leaders.armed(rec.def.slot)) and NPC_WEAPON.leader or nil
    end
    return w
end

function N.publish(rec, extra)
    if not rec.entity then return end
    local d = rec.def
    local data = { id = d.id, role = d.role, area = d.area, slot = d.slot, scenario = d.scenario, weapon = weaponFor(rec),
        route = d.route, start = d.start, human = d.human or not N.isAlien(rec), dead = not rec.alive,
        target = rec.target, mode = rec.mode }
    for k, v in pairs(extra or {}) do data[k] = v end
    core:SetEntityState(rec.entity, 'spcz', data)
end

function N.spawn(rec)
    if rec.entity or not rec.alive then return end
    local d = rec.def
    local ped = S.spawnPed(d.model, d.coords, { id = d.id, role = d.role })
    if not ped then return end
    rec.entity = ped
    N.byEntity[ped] = rec
    N.publish(rec)
end

function N.despawn(rec)
    if rec.entity then
        N.byEntity[rec.entity] = nil
        S.delete({ rec.entity })
        rec.entity = nil
    end
end

--- Mantém cada área com NPCs só quando alguém precisa vê-los (desempenho, spec §17).
function N.sync()
    local want = { under = N.wanted('under'), surface = N.wanted('surface') }
    for _, rec in pairs(N.recs) do
        if want[rec.def.area] then
            if rec.alive and not rec.entity then N.spawn(rec) end
        elseif rec.entity then
            N.despawn(rec)
        end
    end
end

--- NPCs vivos (de rede) do subsolo, para o minimapa de quem está lá dentro (C2).
function N.underNetIds()
    local out = {}
    for _, rec in pairs(N.recs) do
        if rec.def.area == 'under' and rec.alive and rec.entity and DoesEntityExist(rec.entity) then
            out[#out + 1] = NetworkGetNetworkIdFromEntity(rec.entity)
        end
    end
    return out
end

--- Faz um grupo de NPCs atacar/perseguir `target` (src). mode = 'attack' (atira) | 'chase' (não letal) | 'throne'.
function N.engage(filter, target, mode)
    for _, rec in pairs(N.recs) do
        if rec.alive and filter(rec) then
            rec.target, rec.mode = target, mode
            N.publish(rec)
        end
    end
end

function N.disengage(target)
    for _, rec in pairs(N.recs) do
        if rec.target == target then rec.target, rec.mode = nil, nil; N.publish(rec) end
    end
end

function N.kill(rec, killer, cause)
    if not rec.alive then return end
    rec.alive, rec.deadAt, rec.target, rec.mode = false, S.now(), nil, nil
    local pos = rec.entity and DoesEntityExist(rec.entity) and GetEntityCoords(rec.entity) or rec.def.coords
    N.publish(rec, { dead = true })
    -- A arma cai no chão uma única vez por morte (se houver vaga, spec §9)
    if not rec.dropped and N.isAlien(rec) and rec.def.weapon and S.started('spc_xeno') then
        rec.dropped = true
        local kind = rec.def.weapon == 'leader' and 'leader' or 'common'
        if kind ~= 'leader' or SPCZ.Leaders.armed(rec.def.slot) then
            local ok, serial = pcall(function() return exports.spc_xeno:DropFromNpc(kind, pos, rec.def.slot) end)
            if ok and serial and kind == 'leader' then SPCZ.Leaders.weaponLost(rec.def.slot, serial) end
        end
    end
    if rec.def.role == 'leader' then SPCZ.Leaders.onDeath(rec.def.slot) end
    S.log('npc_killed', { id = rec.def.id, killer = killer, cause = cause }, rec.def.role == 'leader' and 'warn' or 'info')
    TriggerEvent('spc_zancudo:server:npcKilled', rec.def.id, killer)
end

--- Acerto num alienígena (o evento de dano do jogo é cancelado: a resistência é a da spec §10).
function N.hit(rec, attacker, weaponHash, component)
    if not rec.alive then return false end
    local isHead = Cfg.HeadComponents[tonumber(component) or -1] == true
    local instant = weaponHash == LEADER_PLAYER -- Xeno do Líder na mão de jogador: 1 tiro
    local acc, dead = Z.alienHit(rec.acc, isHead, N.kind(rec), Cfg.Toughness, instant)
    rec.acc = acc
    if dead then N.kill(rec, attacker, isHead and 'head' or 'body') end
    return dead
end

AddEventHandler('weaponDamageEvent', function(sender, data)
    local ent = NetworkGetEntityFromNetworkId(data.hitGlobalId or 0)
    local rec = ent and N.byEntity[ent]
    if not rec then return end
    if not N.isAlien(rec) then
        -- soldados e instrutor: dano normal do jogo; quem atacou é invasor/agressor (spec §5.3)
        if SPCZ.Surface then SPCZ.Surface.soldierAttacked(sender, rec) end
        return
    end
    CancelEvent()
    N.hit(rec, sender, data.weaponType, data.hitComponent)
    if SPCZ.Under then SPCZ.Under.alienAttacked(sender, rec) end
end)

--- Laço: corpos somem, humanos mortos são detectados pela vida, alienígenas renascem só sem perseguição (B3).
function N.tick()
    local t = S.now()
    local canRespawn = Z.canRespawnAliens(S.countChases('under'))
    for _, rec in pairs(N.recs) do
        if rec.alive and rec.entity and not N.isAlien(rec) and DoesEntityExist(rec.entity) and (GetEntityHealth(rec.entity) or 200) <= 0 then
            N.kill(rec, nil, 'health')
            if SPCZ.Surface then SPCZ.Surface.soldierDied(rec) end
        end
        if not rec.alive and rec.entity and t - rec.deadAt >= Cfg.Npc.CorpseMs then N.despawn(rec) end
        if not rec.alive and rec.def.role ~= 'leader' then
            local due
            if N.isAlien(rec) then due = canRespawn               -- alienígena: só quando tudo se acalma (B3)
            else due = t - rec.deadAt >= Cfg.Funeral.RespawnMs end -- soldado: turno seguinte (10 min)
            if due then
                N.despawn(rec)
                rec.alive, rec.acc, rec.dropped, rec.deadAt = true, 0, false, nil
            end
        end
    end
    N.sync()
end

--- Líder novo nomeado: volta a viver no trono (o módulo de líderes decide quando).
function N.revive(id)
    local rec = N.recs[id]
    if not rec then return end
    N.despawn(rec)
    rec.alive, rec.acc, rec.dropped, rec.deadAt, rec.target, rec.mode = true, 0, false, nil, nil, nil
end

AddEventHandler('entityRemoved', function(ent)
    local rec = N.byEntity[ent]
    if rec then N.byEntity[ent] = nil; rec.entity = nil end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, rec in pairs(N.recs) do N.despawn(rec) end
end)
