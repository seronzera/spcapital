-- Servidor dos grupos: carrega/salva grupos, liga serviço e paga salário pelo Governo. Spec: specs/grupos-servico.md
local G = SPCGroups
local core = exports.spc_core
local duty = {}      -- src → { group, since, paidAt, lastMove, lastPos }
local paidToday = {} -- citizenid → segundos pagos hoje
local today = os.date('%Y-%m-%d')

local function log(action, data, level) pcall(function() exports.spc_logs:Log('groups', action, data, level) end) end
local function notify(src, msg, kind) TriggerClientEvent('ox_lib:notify', src, { title = 'Serviço', description = msg, type = kind or 'inform' }) end
local function cidOf(src) local p = core:GetPlayer(src) return p and p.character and p.character.citizenid end

local function setDuty(src, group)
    if group then
        local pos = GetEntityCoords(GetPlayerPed(src))
        duty[src] = { group = group, since = os.time(), paidAt = os.time(), lastMove = os.time(), lastPos = pos }
    else
        duty[src] = nil
    end
    Player(src).state:set('duty', group, true)
end

AddEventHandler('spc_core:server:characterLoaded', function(src, citizenid)
    local rows = MySQL.query.await('SELECT grp, grade FROM character_groups WHERE citizenid = ?', { citizenid }) or {}
    for _, r in ipairs(rows) do
        if G.GROUPS[r.grp] then core:SetGroup(src, r.grp, tonumber(r.grade)) end
    end
end)

-- staff: /setgrupo <id> <grupo> <grau | -1>
RegisterCommand('setgrupo', function(src, args)
    if src ~= 0 and not core:HasPermission(src, 'orgs.manage') then return notify(src, 'Sem permissão.', 'error') end
    local t, group, grade = tonumber(args[1]), args[2], tonumber(args[3])
    local cid = t and cidOf(t)
    if not cid or not G.GROUPS[group] or not grade then
        local msg = 'Uso: /setgrupo <id> <pmc|pciv|prc|ems|fire|detran> <grau> (−1 demite)'
        if src == 0 then print(msg) return end
        return notify(src, msg, 'error')
    end
    if grade == -1 then
        MySQL.update.await('DELETE FROM character_groups WHERE citizenid = ? AND grp = ?', { cid, group })
        core:SetGroup(t, group, nil)
        if duty[t] and duty[t].group == group then setDuty(t, nil) end
        notify(t, ('Você foi desligado de %s.'):format(G.GROUPS[group].label), 'warning')
    else
        if not G.valid(group, grade) then return notify(src, ('Grau inválido (0 a %d).'):format(#G.GROUPS[group].grades - 1), 'error') end
        MySQL.update.await([[INSERT INTO character_groups (citizenid, grp, grade) VALUES (?, ?, ?)
            ON DUPLICATE KEY UPDATE grade = VALUES(grade)]], { cid, group, grade })
        core:SetGroup(t, group, grade)
        notify(t, ('Agora você é %s em %s. Entre em serviço com /servico no seu posto.'):format(G.gradeLabel(group, grade), G.GROUPS[group].label), 'success')
    end
    pcall(function() exports.spc_admin:Audit(src, 'set_group', 'character:' .. cid, nil, { group = group, grade = grade }) end)
    log('set_group', { actor = src, src = t, group = group, grade = grade })
    if src ~= 0 then notify(src, 'Feito.', 'success') end
end, false)

-- /servico: liga/desliga perto do posto do grupo
local function toggle(src)
    if duty[src] then
        local g = duty[src].group
        setDuty(src, nil)
        log('duty_off', { src = src, group = g })
        return notify(src, 'Você saiu de serviço.')
    end
    local groups = core:GetGroups(src) or {}
    local pos = GetEntityCoords(GetPlayerPed(src))
    for name, grade in pairs(groups) do
        local g = G.GROUPS[name]
        if g and grade ~= nil and #(pos - vector3(g.point.x, g.point.y, g.point.z)) <= G.DUTY_RADIUS then
            setDuty(src, name)
            log('duty_on', { src = src, group = name })
            return notify(src, ('Em serviço: %s (%s). Salário a cada 15 min.'):format(g.label, G.gradeLabel(name, grade)), 'success')
        end
    end
    notify(src, 'Vá até o seu posto de trabalho para entrar em serviço.', 'error')
end
RegisterCommand('servico', function(src) if src ~= 0 then toggle(src) end end, false)
RegisterNetEvent('spc_groups:toggleDuty', function() toggle(source) end)

exports('GetDuty', function(src) return duty[src] and duty[src].group or nil end)
exports('CountOnDuty', function(filter)
    local n = 0
    for _, d in pairs(duty) do
        if (type(filter) == 'function' and filter(d.group)) or filter == d.group then n = n + 1 end
    end
    return n
end)

-- salário (verificado a cada minuto)
CreateThread(function()
    while true do
        Wait(60000)
        local now = os.time()
        local d = os.date('%Y-%m-%d')
        if d ~= today then today, paidToday = d, {} end
        for src, st in pairs(duty) do
            local ped = GetPlayerPed(src)
            if ped == 0 then duty[src] = nil else
                local pos = GetEntityCoords(ped)
                if #(pos - st.lastPos) > 1.0 then st.lastMove, st.lastPos = now, pos end
                if now - st.paidAt >= G.PAY_INTERVAL_S then
                    st.paidAt = now
                    local cid = cidOf(src)
                    local ok, why = G.canPay(st.lastMove, now, paidToday[cid])
                    if ok and cid then
                        local grade = (core:GetGroups(src) or {})[st.group] or 0
                        local cents = G.paycheck(st.group, grade)
                        local paid, res, from = exports.spc_economy:PayFromGovernment(src, cents, 'salary.' .. st.group, { type = 'group', id = st.group })
                        if paid then
                            paidToday[cid] = (paidToday[cid] or 0) + G.PAY_INTERVAL_S
                            notify(src, ('Salário: R$ %d (%s).'):format(cents // 100, G.GROUPS[st.group].label), 'success')
                            log('salary', { src = src, group = st.group, cents = cents, from = from, txId = res and res.txId })
                        else
                            log('salary_failed', { src = src, group = st.group, err = res }, 'error')
                        end
                    else
                        log('salary_skipped', { src = src, group = st.group, reason = why })
                        if why == 'afk' then notify(src, 'Sem salário neste período: você ficou parado (AFK).', 'warning') end
                    end
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    if duty[source] then log('duty_off', { src = source, group = duty[source].group, reason = 'dropped' }) end
    duty[source] = nil
end)
