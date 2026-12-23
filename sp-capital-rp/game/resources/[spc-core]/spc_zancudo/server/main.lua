-- Servidor do Projeto ET (v2): estado em memória e funções comuns aos módulos.
-- Tudo que vem do cliente é conferido aqui; o servidor é a verdade. Spec: specs/fort-zancudo-projeto-et.md
-- Módulos: npcs (NPCs de rede, vida, morte, renascer) · surface (visita, invasão, sobrevoo, condução) ·
-- underground (escotilha, avistamento, perseguição, sala do trono, laboratório) · leaders (funeral e nomeação) ·
-- interrogation (noites, resgate, morte) · loops (callbacks, laços e comandos).
local Cfg = SPCZ.Config
local core = exports.spc_core
local bind = SPC.Util.bindNulls

SPCZ.State = {
    lastAlarmAt = nil,
    lastFuneralAt = nil,
    deadSoldiers = {},  -- índice do soldado decorativo → horário de volta
    lastReport = {},    -- src → último aviso de morte de soldado decorativo
    underground = {},   -- src → true
    chases = {},        -- src → { area = 'under'|'surface', kind, startedAt, heldMs, entities = {} }
    captures = {},      -- src → { id, characterId, by, night, endsAt, nightStartedAt, status }
    visits = {},        -- src → { id, expiresAt, entered }
    warns = {},         -- src → estado do aviso de invasão (Z.warnStep)
    overflights = {},   -- src → { st, vehicle, jets = {}, clearAt }
    conducts = {},      -- src → { kind, entities, startedAt, vehicle }
    spotting = {},      -- src → { npcId, at }  (alienígena pegando o rádio)
    near = {},          -- src → { npcId, since } (encostado num guarda: visto mesmo sem o cliente avisar)
    lab = { stock = Cfg.Lab.Stock },
    conductCount = 0,
}
local S = {}
SPCZ.S = S

function S.now() return GetGameTimer() end
function S.db(fn, sql, p) return fn(bind(sql, p)) end
function S.log(action, data, level)
    if GetResourceState('spc_logs') == 'started' then exports.spc_logs:Log('zancudo', action, data, level) end
end
function S.notify(src, msg, kind)
    TriggerClientEvent('ox_lib:notify', src, { title = 'Fort Zancudo', description = msg, type = kind or 'inform' })
end
function S.posOf(src) return GetEntityCoords(GetPlayerPed(src)) end
function S.character(src)
    local p = core:GetPlayer(src)
    return p and p.character or nil
end
function S.teleport(src, c)
    local ped = GetPlayerPed(src)
    ClearPedTasksImmediately(ped) -- tira do veículo antes
    SetEntityCoords(ped, c.x, c.y, c.z, false, false, false, false)
    if c.h then SetEntityHeading(ped, c.h) end
end
function S.duty(src) return core:GetState(src, 'duty') end
function S.exempt(src) return SPCZ.Core.isExempt(S.duty(src), Cfg.ExemptDuty) end
function S.started(res) return GetResourceState(res) == 'started' end

--- Posição de saída (spc_core:SetSavePosition): quem está num interior do Projeto ET (subsolo, sala de interrogatório)
--- grava um ponto de fora; se o servidor cair, a pessoa não nasce presa lá dentro.
--- S.savePosition(src, p) define (p) ou limpa (nil). S.leaveInterior(src, dest) grava `dest` agora e limpa
--- (mesmo padrão do spc_housing: logo depois de um teleporte o servidor ainda pode ler a posição antiga).
local function setSave(src, p)
    exports.spc_core:SetSavePosition(src, p and { x = p.x, y = p.y, z = p.z, h = p.h or 0.0 } or nil)
end
function S.savePosition(src, p)
    if not S.started('spc_core') then return end
    if not pcall(setSave, src, p) then S.log('save_position_failed', { src = src }, 'warn') end
end
function S.leaveInterior(src, dest)
    if not S.started('spc_core') then return end
    local ok = pcall(function()
        setSave(src, dest)
        exports.spc_core:SaveCharacterNow(src)
        setSave(src, nil)
    end)
    if not ok then S.log('save_position_failed', { src = src }, 'warn') end
end

--- Motivo para NÃO capturar/mexer neste jogador (nil = pode). Spec §12.
function S.blocked(src)
    local st = core:GetStates(src) or {}
    local joined = false
    if S.started('spc_events') then
        local ok, r = pcall(function() return exports.spc_events:IsJoined(src) end)
        joined = ok and r == true
    end
    return SPCZ.Core.captureBlocked(st, GetPlayerRoutingBucket(src), joined)
end

--- Toca a sirene nas duas bases (com intervalo mínimo).
function S.alarm()
    local st, t = SPCZ.State, S.now()
    if not SPCZ.Core.canAlarm(t, st.lastAlarmAt, Cfg.Alarm.CooldownMs) then return false end
    st.lastAlarmAt = t
    TriggerClientEvent('spc_zancudo:client:alarm', -1, Cfg.Alarm.SirenMs)
    return true
end

--- Quantas perseguições existem numa área ('under' | 'surface' | nil = todas).
function S.countChases(area)
    local n = 0
    for _, ch in pairs(SPCZ.State.chases) do if not area or ch.area == area then n = n + 1 end end
    return n
end

function S.players()
    local out = {}
    for _, id in ipairs(GetPlayers()) do out[#out + 1] = tonumber(id) end
    return out
end

--- Cria um NPC de rede pelo servidor (OneSync) e marca o estado confiável dele.
--- Ferido (vida baixa, mas vivo): a perseguição não letal termina em captura (spec §5.2 e §12).
function S.lowHealth(src)
    local h = GetEntityHealth(GetPlayerPed(src)) or 200
    return h > 0 and h <= Cfg.Chase.CaptureHealth
end

function S.spawnPed(model, c, data)
    local ped = CreatePed(4, GetHashKey(model), c.x, c.y, c.z, c.h or 0.0, true, true)
    if not ped or ped == 0 then return nil end
    SetEntityOrphanMode(ped, 2)
    core:SetEntityState(ped, 'spcz', data)
    return ped
end

function S.spawnVehicle(model, c, data)
    local veh = CreateVehicle(GetHashKey(model), c.x, c.y, c.z, c.h or 0.0, true, true)
    if not veh or veh == 0 then return nil end
    SetEntityOrphanMode(veh, 2)
    core:SetEntityState(veh, 'spcz', data)
    return veh
end

function S.delete(entities)
    for _, e in pairs(entities or {}) do
        if e and e ~= 0 and DoesEntityExist(e) then DeleteEntity(e) end
    end
end

--- Pendências que sobrevivem a desconectar (prisão por invasão/agressão ainda não entregue)
function S.setPending(characterId, value)
    if value == nil then
        S.db(MySQL.update.await, 'DELETE FROM zancudo_state WHERE k = ?', { 'arrest:' .. characterId })
    else
        S.db(MySQL.update.await, 'INSERT INTO zancudo_state (k, v) VALUES (?, ?) ON DUPLICATE KEY UPDATE v = VALUES(v)', { 'arrest:' .. characterId, value })
    end
end
function S.getPending(characterId)
    return S.db(MySQL.scalar.await, 'SELECT v FROM zancudo_state WHERE k = ?', { 'arrest:' .. characterId })
end
