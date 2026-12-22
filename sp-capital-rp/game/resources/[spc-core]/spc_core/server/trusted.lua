-- Estado confiável: a verdade fica na memória do servidor; o state bag é só uma cópia para os clientes lerem.
-- Um cliente adulterado consegue escrever no próprio state bag, então o servidor NUNCA decide lendo de lá.
-- Spec: docs/sp-capital-rp/specs/spc_core.md §4.6
SPC.Trusted = {}
local Trusted = SPC.Trusted
local players, entities = {}, {}   -- src → { chave = valor } · entidade → { chave = valor }

function Trusted.get(src, key)
    local t = players[tonumber(src)]
    return t and t[key]
end

function Trusted.all(src)
    local out = {}
    for k, v in pairs(players[tonumber(src)] or {}) do out[k] = v end
    return out
end

--- Grava a verdade e publica a cópia no state bag. `replicated = false` não envia aos clientes.
function Trusted.set(src, key, value, replicated)
    src = tonumber(src)
    if not src or type(key) ~= 'string' then return false end
    players[src] = players[src] or {}
    players[src][key] = value
    Player(src).state:set(key, value, replicated ~= false)
    return true
end

function Trusted.getEntity(entity, key)
    local t = entities[entity]
    return t and t[key]
end

function Trusted.setEntity(entity, key, value)
    if type(entity) ~= 'number' or entity == 0 or type(key) ~= 'string' then return false end
    entities[entity] = entities[entity] or {}
    entities[entity][key] = value
    Entity(entity).state:set(key, value, true)
    return true
end

exports('GetState', Trusted.get)
exports('GetStates', Trusted.all)
exports('SetState', Trusted.set)
exports('GetEntityState', Trusted.getEntity)
exports('SetEntityState', Trusted.setEntity)

-- espera um pouco: outros recursos ainda consultam o estado no próprio playerDropped (ex.: saiu algemado)
AddEventHandler('playerDropped', function()
    local src = source
    CreateThread(function()
        Wait(10000)
        players[src] = nil
    end)
end)

-- o número da entidade é reaproveitado pelo servidor: sem isto, um carro novo herdaria a chave do antigo
AddEventHandler('entityRemoved', function(entity) entities[entity] = nil end)
