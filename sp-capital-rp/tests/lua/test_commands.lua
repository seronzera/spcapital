-- Comandos do ox_lib (lib.addCommand): um parâmetro com type = 'string' RECUSA números ("1", "500").
-- Isso quebrou /empresa criar|fechar, /evento premiar, /imovel remover e /fianca (achado no teste de 23/12).
-- Regra: só a ação (primeira palavra, nunca número) pode ser 'string'; ids/valores ficam sem type e o código converte.
local FILES = {
    'game/resources/[spc-life]/spc_business/server/main.lua',
    'game/resources/[spc-life]/spc_events/server/main.lua',
    'game/resources/[spc-life]/spc_fire/server/main.lua',
    'game/resources/[spc-life]/spc_housing/server/main.lua',
    'game/resources/[spc-life]/spc_justice/server/main.lua',
    'game/resources/[spc-life]/spc_race/server/main.lua',
}

describe('lib.addCommand params', function()
    it("só 'acao' pode ter type = 'string'", function()
        for _, f in ipairs(FILES) do
            local h = assert(io.open(f, 'r'), f)
            local src = h:read('a') or h:read('*a')
            h:close()
            for name in src:gmatch("name%s*=%s*'([%w_]+)'%s*,%s*type%s*=%s*'string'") do
                eq(f .. ':' .. name, f .. ':acao')
            end
        end
    end)
end)
