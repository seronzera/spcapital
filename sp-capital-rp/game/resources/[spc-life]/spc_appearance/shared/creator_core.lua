-- Lógica pura do criador de visual "nativo" (sem NUI): lista de opções e como os valores andam.
-- Testada em tests/lua/test_vida_basica.lua. Spec: specs/vida-basica.md §7
SPCCreator = {}
local C = SPCCreator

-- kind: 'blend' (pai/mãe/semelhança/pele) · 'hair' · 'haircolor' · 'overlay' · 'overlaycolor' · 'comp' · 'tex' · 'done'
-- max = nil → o cliente descobre pelo jogo (quantidade de roupas do modelo)
C.OPTIONS = {
    { id = 'father', label = 'Pai (rosto)', kind = 'blend', min = 0, max = 45 },
    { id = 'mother', label = 'Mãe (rosto)', kind = 'blend', min = 0, max = 45 },
    { id = 'shape', label = 'Parecido com', kind = 'blend', min = 0, max = 10 },
    { id = 'skin', label = 'Tom de pele', kind = 'blend', min = 0, max = 10 },
    { id = 'hair', label = 'Cabelo', kind = 'hair', min = 0 },
    { id = 'hairColor', label = 'Cor do cabelo', kind = 'haircolor', min = 0 },
    { id = 'beard', label = 'Barba', kind = 'overlay', overlay = 1, min = -1, only = 'm' },
    { id = 'beardColor', label = 'Cor da barba', kind = 'overlaycolor', overlay = 1, min = 0, only = 'm' },
    { id = 'brows', label = 'Sobrancelha', kind = 'overlay', overlay = 2, min = -1 },
    { id = 'top', label = 'Camisa / jaqueta', kind = 'comp', comp = 11, min = 0 },
    { id = 'topTex', label = 'Cor da camisa', kind = 'tex', comp = 11, min = 0 },
    { id = 'under', label = 'Por baixo', kind = 'comp', comp = 8, min = 0 },
    { id = 'arms', label = 'Braços (ajuste)', kind = 'comp', comp = 3, min = 0 },
    { id = 'legs', label = 'Calça', kind = 'comp', comp = 4, min = 0 },
    { id = 'legsTex', label = 'Cor da calça', kind = 'tex', comp = 4, min = 0 },
    { id = 'shoes', label = 'Sapato', kind = 'comp', comp = 6, min = 0 },
    { id = 'shoesTex', label = 'Cor do sapato', kind = 'tex', comp = 6, min = 0 },
    { id = 'done', label = '✔ Pronto — salvar visual', kind = 'done' },
}

--- opções que valem para o gênero ('m' | 'f')
function C.visible(gender)
    local out = {}
    for _, o in ipairs(C.OPTIONS) do
        if not o.only or o.only == gender then out[#out + 1] = o end
    end
    return out
end

--- anda d passos dando a volta entre min e max (inclusive)
function C.cycle(v, min, max, d)
    if max < min then return min end
    local n = max - min + 1
    return min + ((v - min + d) % n + n) % n
end

--- 0..10 → 0.0..1.0
function C.mix(v) return math.max(0, math.min(10, v)) / 10 end
