-- Conexão: ban, whitelist e vínculo license ↔ discord.
-- Spec: docs/sp-capital-rp/specs/spc_core.md §3
local DB = SPC.DB

-- license → { account, expiresAt } aguardando o playerJoining (troca do source temporário)
local pending = {}
local PENDING_TTL_MS = 120000
-- O FiveM Enhanced perde a mensagem se a recusa chega logo após o update: o jogador vê só "Websocket closed"
-- (visto no jogo em 2026-12-22). Com esta espera a mensagem aparece.
local REFUSE_DELAY_MS = 1500

local MESSAGES = {
    no_license = 'Não foi possível identificar sua licença Rockstar. Reinicie o FiveM.',
    no_discord = 'Abra o Discord (aplicativo) antes do FiveM para entrar na SP Capital.',
    pending = 'Você ainda não tem whitelist na SP Capital.\n\nSeu ID: %d\n\nEnvie este número no canal %s do nosso Discord e aguarde a liberação.',
    rejected = 'Sua whitelist foi reprovada (ID: %d). Abra um ticket no Discord para saber como tentar de novo.',
    suspended = 'Sua conta está suspensa. Abra um ticket no Discord.',
    mismatch = 'Esta licença ou conta Discord já está vinculada a outra conta. Abra um ticket no Discord.',
    error = 'Erro ao verificar sua conta. Tente novamente em instantes.',
}

local WHITELIST_CHANNEL = GetConvar('spc_whitelist_channel', '#liberação')

local function identifiersOf(src)
    local ids = {}
    for _, t in ipairs({ 'license', 'license2', 'discord', 'fivem', 'steam' }) do
        ids[t] = GetPlayerIdentifierByType(src, t)
    end
    return ids
end

--- Tokens de hardware do cliente (`token:<valor>`), usados para impedir ban evasion no mesmo PC.
function SPC.tokensOf(src)
    local tokens = {}
    for i = 0, GetNumPlayerTokens(src) - 1 do
        local t = GetPlayerToken(src, i)
        if t then tokens[#tokens + 1] = 'token:' .. t end
    end
    return tokens
end

SPC.identifiersOf = identifiersOf

local function findBan(identifierList, accountId)
    local params = {}
    for _, v in ipairs(identifierList) do params[#params + 1] = v end
    local accountClause = ''
    if accountId then
        accountClause = ' OR b.account_id = ?'
        params[#params + 1] = accountId
    end
    return DB.single(([[
        SELECT b.id, b.reason, DATE_FORMAT(b.expires_at, '%%d/%%m/%%Y %%H:%%i') AS expires
        FROM bans b
        WHERE b.revoked_at IS NULL AND (b.expires_at IS NULL OR b.expires_at > NOW())
          AND (b.id IN (SELECT ban_id FROM ban_identifiers WHERE identifier IN (%s))%s)
        ORDER BY b.expires_at IS NULL DESC, b.expires_at DESC
        LIMIT 1]]):format(DB.placeholders(#identifierList), accountClause), params)
end

local function banMessage(ban)
    return ('Você está banido da SP Capital.\nMotivo: %s\nExpira: %s\nID do ban: #%d (use no ticket de revisão)')
        :format(ban.reason, ban.expires or 'permanente', DB.int(ban.id))
end

--- Verifica a conta. Retorna account (linha) ou nil, chave de mensagem / ban.
function SPC.checkAccount(ids, tokens)
    local discordId = ids.discord and ids.discord:gsub('^discord:', '') or nil
    local identifierList = {}
    for _, v in pairs(ids) do identifierList[#identifierList + 1] = v end
    for _, t in ipairs(tokens or {}) do identifierList[#identifierList + 1] = t end

    local ban = findBan(identifierList, nil)
    if ban then return nil, 'ban', ban end

    local rows = DB.query([[
        SELECT a.id, a.discord_id, a.license, a.whitelist_status, a.char_slots, s.role AS staff_role, s.active AS staff_active
        FROM accounts a LEFT JOIN staff s ON s.account_id = a.id
        WHERE a.license = ? OR a.discord_id = ?]], { ids.license, discordId })
    if not rows then return nil, 'error' end
    if #rows == 0 then
        -- Liberação por ID (spec fila-whitelist §1.1): cria a conta pendente; a staff libera com /liberar
        local id = DB.insert("INSERT INTO accounts (discord_id, license, whitelist_status) VALUES (?, ?, 'pending')",
            { discordId, ids.license })
        if not id then return nil, 'error' end
        SPC.Log('connection', 'account_created', { license = ids.license, discord = ids.discord, accountId = DB.int(id) })
        return nil, 'pending', nil, { id = id }
    end
    if #rows > 1 then return nil, 'mismatch' end

    local acc = rows[1]
    if acc.discord_id ~= discordId or (acc.license and acc.license ~= ids.license) then return nil, 'mismatch' end
    if acc.whitelist_status ~= 'approved' then return nil, acc.whitelist_status, nil, acc end

    ban = findBan(identifierList, DB.int(acc.id))
    if ban then return nil, 'ban', ban end
    return acc
end

AddEventHandler('playerConnecting', function(_, _, deferrals)
    local src = source
    deferrals.defer()
    Wait(0)
    deferrals.update('Verificando sua conta na SP Capital...')
    local function refuse(message)
        Wait(REFUSE_DELAY_MS)
        deferrals.done(message)
    end

    local ids = identifiersOf(src)
    if not ids.license then return refuse(MESSAGES.no_license) end
    if not ids.discord then return refuse(MESSAGES.no_discord) end

    local ok, acc, reason, ban, info = pcall(SPC.checkAccount, ids, SPC.tokensOf(src))
    if not ok then
        SPC.Log('connection', 'error', { license = ids.license, error = tostring(acc) }, 'warn')
        return refuse(MESSAGES.error)
    end
    if not acc then
        SPC.Log('connection', 'refused', { license = ids.license, discord = ids.discord, reason = reason,
            banId = ban and DB.int(ban.id) or nil })
        if reason == 'ban' then return refuse(banMessage(ban)) end
        if (reason == 'pending' or reason == 'rejected') and info then
            return refuse(MESSAGES[reason]:format(DB.int(info.id), WHITELIST_CHANNEL))
        end
        return refuse(MESSAGES[reason] or MESSAGES.error)
    end

    local accountId = DB.int(acc.id)
    DB.update([[
        UPDATE accounts SET license = COALESCE(license, ?), license2 = ?, fivem_id = ?, steam_id = ?, last_login_at = NOW()
        WHERE id = ?]], { ids.license, ids.license2, ids.fivem, ids.steam, accountId })

    pending[ids.license] = {
        expiresAt = GetGameTimer() + PENDING_TTL_MS,
        session = {
            accountId = accountId, license = ids.license, discordId = acc.discord_id,
            charSlots = DB.int(acc.char_slots),
            staffRole = (DB.int(acc.staff_active) == 1) and acc.staff_role or nil,
        },
    }
    SPC.Log('connection', 'accepted', { license = ids.license, accountId = accountId })
    deferrals.done()
end)

AddEventHandler('playerJoining', function()
    local src = source
    local license = GetPlayerIdentifierByType(src, 'license')
    local p = license and pending[license]
    if not p or p.expiresAt < GetGameTimer() then
        pending[license or ''] = nil
        DropPlayer(src, MESSAGES.error)
        return
    end
    pending[license] = nil
    local session = p.session
    session.source = src
    session.joinedAt = os.time()
    SPC.Players.add(session)
    TriggerEvent('spc_core:server:playerJoined', src, session.accountId)
end)

-- Limpeza de pendências expiradas (conexões abandonadas durante o carregamento)
CreateThread(function()
    while true do
        Wait(60000)
        local now = GetGameTimer()
        for license, p in pairs(pending) do
            if p.expiresAt < now then pending[license] = nil end
        end
    end
end)
