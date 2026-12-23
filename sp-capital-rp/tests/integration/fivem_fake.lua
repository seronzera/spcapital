-- Ambiente FiveM/oxmysql simulado para rodar o Lua real do servidor fora do FXServer.
-- `jsdb(op, sql, params)` é injetado pelo run.mjs e retorna uma Promise (aguardada com :await()).
Fake = { events = {}, callbacks = {}, clientEvents = {}, serverEvents = {}, dropped = {}, identifiers = {},
    states = {}, exportsTable = {}, now = 1000 }

local function call(op, sql, params) return jsdb(op, sql, params):await().v end

MySQL = {
    query = { await = function(sql, p) return call('query', sql, p) end },
    single = { await = function(sql, p) return call('single', sql, p) end },
    scalar = { await = function(sql, p) return call('scalar', sql, p) end },
    insert = { await = function(sql, p) return call('insert', sql, p) end },
    update = { await = function(sql, p) return call('update', sql, p) end },
}

-- Mesma semântica do oxmysql: retorno false => ROLLBACK; erro => ROLLBACK e retorna false
function MySQL.startTransaction(fn)
    call('begin')
    local ok, commit = pcall(fn, function(sql, p) return call('query', sql, p) end)
    if ok and commit ~= false then call('commit'); return true end
    if not ok then print('[fake oxmysql] erro na transação: ' .. tostring(commit)) end
    call('rollback')
    return false
end

json = { encode = function(v) return jsonEncode(v) end, decode = function(s) return jsonDecode(s) end }

function GetGameTimer() Fake.now = Fake.now + 1; return Fake.now end
function GetConvarInt() return 0 end
function GetConvar(_, default) return default end

-- Recursos: o run.mjs troca Fake.currentResource antes de carregar os arquivos de cada recurso.
-- Fake.resourceStates[nome] = 'started' | 'stopped' | ... (o que não estiver aqui é 'missing').
Fake.currentResource, Fake.resourceStates, Fake.invoking = 'spc_core', {}, 'test_resource'
function GetResourceState(name) return Fake.resourceStates[name] or 'missing' end
function GetInvokingResource() return Fake.invoking end
function GetCurrentResourceName() return Fake.currentResource end

-- Relógio: os.time() anda junto com Fake.advance (Fake.timeOffset em milissegundos).
Fake.timeOffset = 0
local realTime = os.time
os.time = function(t) if t then return realTime(t) end return realTime() + Fake.timeOffset // 1000 end

-- Threads cooperativas: CreateThread cria uma corrotina que só roda quando o teste chama Fake.advance(ms).
-- Wait(ms) dentro dela suspende até o relógio passar. Fora de thread, Wait não faz nada (como antes).
-- O :await() do wasmoon também suspende a corrotina; o agendador repassa essa suspensão para o wasmoon.
local WAIT = {}
Fake.threads, Fake.threadErrors = {}, {}
local current
function CreateThread(fn)
    local t = { co = coroutine.create(fn), wake = Fake.now, resource = Fake.currentResource }
    Fake.threads[#Fake.threads + 1] = t
    return t
end
Citizen = { CreateThread = CreateThread, Wait = function(ms) return Wait(ms) end }
function Wait(ms)
    if current and coroutine.running() == current.co then return coroutine.yield(WAIT, ms or 0) end
end
function SetTimeout(ms, fn) CreateThread(function() Wait(ms); fn() end) end

local function step(t)
    local prev = current
    current = t
    local res = table.pack(coroutine.resume(t.co))
    while res[1] and coroutine.status(t.co) == 'suspended' and res[2] ~= WAIT do
        -- suspensão estrangeira (await do wasmoon): propaga até o wasmoon e retoma depois
        current = prev
        coroutine.yield(table.unpack(res, 2, res.n))
        current = t
        res = table.pack(coroutine.resume(t.co))
    end
    current = prev
    if not res[1] then
        t.dead = true
        Fake.threadErrors[#Fake.threadErrors + 1] = t.resource .. ': ' .. tostring(res[2])
        print('[fake] erro em thread de ' .. t.resource .. ': ' .. tostring(res[2]))
    elseif coroutine.status(t.co) == 'dead' then
        t.dead = true
    else
        t.wake = Fake.now + (res[3] or 0)
    end
end

-- Avança o relógio em ms, acordando as threads na ordem certa. `only` limita a um recurso.
function Fake.advance(ms, only)
    local target = Fake.now + (ms or 0)
    local startSec = Fake.now
    while true do
        local nextT
        for _, t in ipairs(Fake.threads) do
            if not t.dead and t.wake <= target and (not only or t.resource == only)
                and (not nextT or t.wake < nextT.wake) then nextT = t end
        end
        if not nextT then break end
        if nextT.wake > Fake.now then
            Fake.timeOffset = Fake.timeOffset + (nextT.wake - Fake.now)
            Fake.now = nextT.wake
        end
        step(nextT)
    end
    Fake.timeOffset = Fake.timeOffset + (target - Fake.now)
    Fake.now = target
    local alive = {}
    for _, t in ipairs(Fake.threads) do if not t.dead then alive[#alive + 1] = t end end
    Fake.threads = alive
    return Fake.now - startSec
end

-- vector3 com as operações que o código do servidor usa (#(a - b) = distância)
local V = {}
V.__index = V
local function vec(x, y, z) return setmetatable({ x = x or 0.0, y = y or 0.0, z = z or 0.0 }, V) end
V.__add = function(a, b) return vec(a.x + b.x, a.y + b.y, a.z + b.z) end
V.__sub = function(a, b) return vec(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__mul = function(a, b)
    if type(a) == 'number' then a, b = b, a end
    if type(b) == 'number' then return vec(a.x * b, a.y * b, a.z * b) end
    return vec(a.x * b.x, a.y * b.y, a.z * b.z)
end
V.__div = function(a, b) return vec(a.x / b, a.y / b, a.z / b) end
V.__unm = function(a) return vec(-a.x, -a.y, -a.z) end
V.__len = function(a) return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end
V.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
V.__tostring = function(a) return ('vector3(%g, %g, %g)'):format(a.x, a.y, a.z) end
vector3, vec3 = vec, vec
function vector4(x, y, z, w) local v = vec(x, y, z); v.w = w or 0.0; return v end
vec4 = vector4
function Fake.vec(p) return vec(p.x, p.y, p.z) end

function AddEventHandler(name, fn)
    Fake.events[name] = Fake.events[name] or {}
    table.insert(Fake.events[name], fn)
end

function Fake.emit(name, src, ...)
    source = src
    for _, fn in ipairs(Fake.events[name] or {}) do fn(...) end
end

function TriggerEvent(name, ...) table.insert(Fake.serverEvents, { name = name, args = { ... } }) end
function TriggerClientEvent(name, src, ...) table.insert(Fake.clientEvents, { name = name, src = src, args = { ... } }) end
function DropPlayer(src, reason) table.insert(Fake.dropped, { src = src, reason = reason }) end
function GetPlayerIdentifierByType(src, t) return (Fake.identifiers[src] or {})[t] end
Fake.tokens = {}
function GetNumPlayerTokens(src) return #(Fake.tokens[src] or {}) end
function GetPlayerToken(src, i) return (Fake.tokens[src] or {})[i + 1] end
Fake.coords = {}
function GetPlayerPed(src) return src end
function GetEntityCoords(ped) local c = Fake.coords[ped] or { x = 100.5, y = 200.25, z = 30.0 }; return vec(c.x, c.y, c.z) end
function GetPlayers()
    local out = {}
    for src in pairs(SPC.Players.bySource) do out[#out + 1] = tostring(src) end
    return out
end

-- Inventário simulado (ox_inventory): Fake.inv[src][item] = quantidade
-- Fake.failAdd = true faz todo AddItem falhar; = { item = true } faz só esses itens falharem.
Fake.inv, Fake.failAdd = {}, false
local function bag(src) Fake.inv[src] = Fake.inv[src] or {}; return Fake.inv[src] end
Fake.exportsTable.CanCarryItem = function() return true end
Fake.exportsTable.GetItemCount = function(src, item) return bag(src)[item] or 0 end
Fake.exportsTable.AddItem = function(src, item, n)
    if Fake.failAdd == true or (type(Fake.failAdd) == 'table' and Fake.failAdd[item]) then return false end
    bag(src)[item] = (bag(src)[item] or 0) + n
    return true
end
Fake.exportsTable.RemoveItem = function(src, item, n)
    if (bag(src)[item] or 0) < n then return false end
    bag(src)[item] = bag(src)[item] - n
    return true
end
function GetEntityHeading() return 90.0 end

function Player(src)
    Fake.states[src] = Fake.states[src] or {}
    local bag = Fake.states[src]
    return { state = setmetatable({ set = function(_, k, v) bag[k] = v end }, { __index = bag }) }
end

-- exports(name, fn) registra no recurso atual (e na tabela plana, por compatibilidade);
-- exports.recurso:Nome(...) procura primeiro no recurso, depois na tabela plana (o self é descartado, como no FiveM).
-- Fake.setExport('spc_police', 'Arrest', fn) simula o export de um recurso que não foi carregado.
-- Teste que troca Fake.exportsTable[nome] na hora (ex.: HasPermission no test_city) vence o registrado pelo recurso.
Fake.resExports, Fake.registered = {}, {}
function Fake.setExport(res, name, fn)
    Fake.resExports[res] = Fake.resExports[res] or {}
    Fake.resExports[res][name] = fn
end
exports = setmetatable({}, {
    __call = function(_, name, fn)
        Fake.exportsTable[name] = fn
        Fake.registered[name] = fn
        Fake.setExport(Fake.currentResource, name, fn)
    end,
    __index = function(_, res)
        return setmetatable({}, { __index = function(_, name)
            local flat = Fake.exportsTable[name]
            local fn = (flat ~= nil and flat ~= Fake.registered[name]) and flat
                or (Fake.resExports[res] or {})[name] or flat
            if not fn then error(('No such export %s in resource %s'):format(name, res), 2) end
            return function(_, ...) return fn(...) end
        end })
    end,
})

Fake.commands = {}
function RegisterCommand(name, fn) Fake.commands[name] = fn end
function Fake.run(src, line)
    local args = {}
    for w in line:gmatch('%S+') do args[#args + 1] = w end
    local name = table.remove(args, 1)
    source = src
    Fake.commands[name](src, args, line)
end
function GetPlayerName(src) return Fake.identifiers[src] and 'Jogador' or nil end
function GetPlayerEndpoint() return '127.0.0.1' end
function SetEntityCoords(ped, x, y, z) Fake.coords[ped] = vec(x, y, z) end
function SetEntityHeading() end
Fake.buckets = {}
function SetPlayerRoutingBucket(src, b) Fake.buckets[src] = b end
function Fake.notices(src)
    local out = {}
    for _, e in ipairs(Fake.clientEvents) do
        if e.name == 'ox_lib:notify' and e.src == src then out[#out + 1] = e.args[1].description end
    end
    return out
end

lib = { callback = { register = function(name, fn) Fake.callbacks[name] = fn end } }

-- ===== Mundo simulado (OneSync): entidades criadas pelo servidor, rede, veículos e armas =====
-- Peds de jogador: a entidade é o próprio source (GetPlayerPed(src) = src). Entidades criadas começam em 100000.
function GetHashKey(s)
    s = tostring(s):lower()
    local h = 0
    for i = 1, #s do
        h = (h + s:byte(i)) & 0xFFFFFFFF
        h = (h + (h << 10)) & 0xFFFFFFFF
        h = h ~ (h >> 6)
    end
    h = (h + (h << 3)) & 0xFFFFFFFF
    h = h ~ (h >> 11)
    h = (h + (h << 15)) & 0xFFFFFFFF
    if h >= 0x80000000 then h = h - 0x100000000 end
    return h
end
joaat = GetHashKey

Fake.entities, Fake.nextEntity = {}, 100000
Fake.entityState, Fake.playerVehicle, Fake.selectedWeapon, Fake.health, Fake.armour = {}, {}, {}, {}, {}
Fake.owner, Fake.canceled = {}, false
local function newEntity(kind, model, x, y, z, h)
    Fake.nextEntity = Fake.nextEntity + 1
    local e = Fake.nextEntity
    Fake.entities[e] = { kind = kind, model = model, heading = h or 0.0, health = 200, vehicleType = nil }
    Fake.coords[e] = vec(x, y, z)
    return e
end
function CreatePed(_, model, x, y, z, h) return newEntity(1, model, x, y, z, h) end
function CreateVehicle(model, x, y, z, h) return newEntity(2, model, x, y, z, h) end
function CreateObject(model, x, y, z) return newEntity(3, model, x, y, z, 0.0) end
function SetEntityOrphanMode() end
function DoesEntityExist(e)
    if Fake.entities[e] then return true end
    return type(e) == 'number' and e > 0 and e < 100000 and Fake.identifiers[e] ~= nil
end
function DeleteEntity(e)
    Fake.entities[e] = nil
    Fake.coords[e] = nil
    Fake.emit('entityRemoved', nil, e)
end
function GetEntityType(e) local x = Fake.entities[e]; return x and x.kind or 1 end
function GetEntityModel(e) local x = Fake.entities[e]; return x and x.model or GetHashKey('mp_m_freemode_01') end
function GetEntityHealth(e)
    if Fake.entities[e] then return Fake.entities[e].health end
    return Fake.health[e] or 200
end
function GetPedArmour(e) return Fake.armour[e] or 0 end
function NetworkGetNetworkIdFromEntity(e) return e end
function NetworkGetEntityFromNetworkId(n) return n end
function NetworkGetEntityOwner(e) return Fake.owner[e] or (Fake.entities[e] and 0 or e) end
function IsPedAPlayer(e) return Fake.entities[e] == nil and DoesEntityExist(e) end
function GetVehiclePedIsIn(ped) return Fake.playerVehicle[ped] or 0 end
function GetVehicleType(veh) local x = Fake.entities[veh]; return x and x.vehicleType or 'automobile' end
function GetPedInVehicleSeat(veh, seat)
    if seat ~= -1 then return 0 end
    for ped, v in pairs(Fake.playerVehicle) do if v == veh then return ped end end
    return 0
end
function GetSelectedPedWeapon(ped) return Fake.selectedWeapon[ped] or GetHashKey('WEAPON_UNARMED') end
function ClearPedTasksImmediately() end
function GetPlayerRoutingBucket(src) return Fake.buckets[src] or 0 end
function CancelEvent() Fake.canceled = true end
function Entity(e)
    Fake.entityState[e] = Fake.entityState[e] or {}
    local bag = Fake.entityState[e]
    return { state = setmetatable({ set = function(_, k, v) bag[k] = v end }, { __index = bag }) }
end
--- Dispara um evento de servidor com argumentos (ex.: weaponDamageEvent(sender, data)). Retorna se foi cancelado.
function Fake.fire(name, ...)
    Fake.canceled = false
    for _, fn in ipairs(Fake.events[name] or {}) do fn(...) end
    return Fake.canceled
end
--- Coloca um jogador numa aeronave/veículo simulado.
function Fake.putInVehicle(src, vehicleType, x, y, z)
    local veh = newEntity(2, GetHashKey('fake_vehicle'), x, y, z, 0.0)
    Fake.entities[veh].vehicleType = vehicleType
    Fake.playerVehicle[src] = veh
    Fake.coords[src] = vec(x, y, z)
    return veh
end
function Fake.clientEventsNamed(name, src)
    local out = {}
    for _, e in ipairs(Fake.clientEvents) do if e.name == name and (src == nil or e.src == src) then out[#out + 1] = e end end
    return out
end
function RegisterNetEvent(name, fn) if fn then AddEventHandler(name, fn) end end
function TriggerNetEvent(name, src, ...) source = src; return Fake.fire(name, ...) end
