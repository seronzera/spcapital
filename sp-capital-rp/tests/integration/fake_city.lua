-- Complemento do fivem_fake.lua para os sistemas da cidade (empresas, imóveis, crime, cassino, polícia, hospital, eventos).
-- Carregado depois do spc_core, spc_bank e spc_zancudo: só acrescenta, não muda o que os testes antigos usam.
local V = {}
V.__index = V
V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__len = function(a) return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local rawCoords = GetEntityCoords
function GetEntityCoords(ped) local c = rawCoords(ped) return vector3(c.x, c.y, c.z) end

-- relógio controlável
local realTime = os.time
Fake.shift = 0
os.time = function(t) if t then return realTime(t) end return realTime() + Fake.shift end

-- MySQL.update(sql, p) sem await também existe no oxmysql
for _, op in ipairs({ 'query', 'update', 'insert' }) do
    setmetatable(MySQL[op], { __call = function(self, sql, p) return self.await(sql, p) end })
end

-- threads: guardadas para o teste rodar uma volta de cada vez
Fake.threads, Fake.timeouts = {}, {}
function CreateThread(fn) Fake.threads[#Fake.threads + 1] = fn end
function SetTimeout(_, fn) Fake.timeouts[#Fake.timeouts + 1] = fn end
local waits
function Wait() if waits then waits = waits - 1; if waits < 0 then error('__halt', 0) end end end
--- roda a thread até ela esperar pela (n+1)ª vez
function Fake.spin(fn, n)
    waits = n
    local ok, err = pcall(fn)
    waits = nil
    if not ok and err ~= '__halt' then error(err, 2) end
end

function RegisterNetEvent(name, fn) if fn then AddEventHandler(name, fn) end end
Fake.kvp = {}
function SetResourceKvp(k, v) Fake.kvp[k] = v end
function GetResourceKvpString(k) return Fake.kvp[k] end
function DeleteResourceKvp(k) Fake.kvp[k] = nil end
function LoadResourceFile(_, path) return Fake.files[path] end
Fake.files = {}
function GetPlayerRoutingBucket(src) return Fake.buckets[src] or 0 end
function GetPlayerPing(src) return Fake.identifiers[src] and 20 or 0 end
function GetVehiclePedIsIn() return 0 end

Fake.cmds = {}
lib.addCommand = function(name, _, fn) for _, n in ipairs(type(name) == 'table' and name or { name }) do Fake.cmds[n] = fn end end
Fake.answer = {}   -- resposta do cliente a lib.callback.await(nome)
lib.callback.await = function(name) return Fake.answer[name] end

local E = Fake.exportsTable
E.RegisterStash = function() end
E.GetInventoryItems = function() return {} end
E.ClearInventory = function() end
E.forceOpenInventory = function() end
E.Log = function() end
E.setPlayerCall = function(src, ch) Fake.voice = Fake.voice or {}; Fake.voice[src] = ch end
E.Breath = function() return nil end
E.AddStress = function() end
E.Audit = E.Audit or function() end
E.CanCarryItem = function() return not Fake.failAdd end
E = nil
