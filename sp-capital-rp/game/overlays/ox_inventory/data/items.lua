-- Itens da SP Capital mesclados aos itens originais do ox_inventory.
-- O instalador renomeia o items.lua original para items_upstream.lua (uma única vez).
-- Spec: docs/sp-capital-rp/specs/inventario.md §5
local items = lib.load('data.items_upstream') or {}

local spc = {
    ['money'] = { label = 'Dinheiro', weight = 0 },
    ['dirty_money'] = { label = 'Dinheiro sujo', weight = 0, description = 'Notas sem origem. Não aceitas no banco.' },
    ['phone'] = { label = 'Celular', weight = 190, stack = false, consume = 0 },
    ['radio'] = { label = 'Rádio comunicador', weight = 800, stack = false, allowArmed = true },
    ['id_card'] = { label = 'RG', weight = 5, stack = false, close = true },
    ['driver_license'] = { label = 'CNH', weight = 5, stack = false, close = true },
    -- Comida/bebida: o efeito (fome/sede/estresse) é aplicado pelo spc_needs no servidor (evento usedItem).
    -- A animação com usetime é necessária: é ela que conclui o uso e dispara o evento.
    ['water'] = { label = 'Água mineral', weight = 500, consume = 1, client = { anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' }, usetime = 2500 } },
    ['soda'] = { label = 'Refrigerante', weight = 350, consume = 1, client = { anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' }, usetime = 2500 } },
    ['coffee'] = { label = 'Café coado', weight = 150, consume = 1, client = { anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' }, usetime = 3000 } },
    ['sandwich'] = { label = 'Misto-quente', weight = 220, consume = 1, client = { anim = 'eating', prop = 'burger', usetime = 3000 } },
    -- Bebida alcoólica: deixa o personagem bêbado (spc_needs, statebag `drunk`)
    ['beer'] = { label = 'Cerveja long neck', weight = 350, consume = 1, client = { anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' }, prop = { model = 'prop_amb_beer_bottle', pos = vec3(0.0, 0.0, 0.06), rot = vec3(0.0, 0.0, 0.0) }, usetime = 3000 } },
    ['cachaca'] = { label = 'Dose de cachaça', weight = 100, consume = 1, client = { anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' }, usetime = 2000 } },
    ['pastel'] = { label = 'Pastel de feira', weight = 200, consume = 1, client = { anim = 'eating', prop = 'burger', usetime = 3000 } },
    -- Itens médicos: o efeito é aplicado pelo spc_ems (evento usedItem → cliente). Spec: hospital-sistema.md §6
    ['bandage'] = { label = 'Atadura', weight = 115, consume = 1, description = 'Estanca sangramento.', client = { anim = { dict = 'missheistdockssetup1clipboard@idle_a', clip = 'idle_a', flag = 49 }, usetime = 4000 } },
    ['medkit'] = { label = 'Kit de primeiros socorros', weight = 1000, stack = false, consume = 1, description = 'Trata todos os ferimentos. Médicos usam para reanimar.', client = { anim = { dict = 'missheistdockssetup1clipboard@idle_a', clip = 'idle_a', flag = 49 }, usetime = 7000 } },
    ['painkiller'] = { label = 'Analgésico', weight = 20, consume = 1, description = 'Tira a dor por 10 minutos (não cura).', client = { anim = { dict = 'mp_suicide', clip = 'pill', flag = 49 }, usetime = 2000 } },
    ['splint'] = { label = 'Tala', weight = 300, consume = 1, description = 'Imobiliza braço ou perna machucados.', client = { anim = { dict = 'missheistdockssetup1clipboard@idle_a', clip = 'idle_a', flag = 49 }, usetime = 5000 } },
    ['lockpick'] = { label = 'Grampo', weight = 160 },
    -- Crime v1 (specs/crime-v1.md): o efeito da trouxinha (estresse −15 e visual) vem do spc_crime pelo usedItem
    -- Lazer v1 (specs/lazer-v1.md): a vara chama o spc_leisure (pescar perto da água)
    ['casino_chip'] = { label = 'Ficha do cassino', weight = 0, description = 'Vale R$ 1 no caixa do Cassino Capital.' },
    ['fishingrod'] = { label = 'Vara de pesca', weight = 1200, stack = false, close = true, client = { export = 'spc_leisure.useRod' } },
    ['fishbait'] = { label = 'Isca', weight = 10 },
    ['fish_sardinha'] = { label = 'Sardinha', weight = 300 },
    ['fish_robalo'] = { label = 'Robalo', weight = 2500 },
    ['fish_garoupa'] = { label = 'Garoupa', weight = 4000 },
    ['fish_dourado'] = { label = 'Dourado', weight = 5000 },
    ['fish_tilapia'] = { label = 'Tilápia', weight = 600 },
    ['fish_tucunare'] = { label = 'Tucunaré', weight = 2000 },
    ['fish_pintado'] = { label = 'Pintado', weight = 4000 },
    ['fish_pirarucu'] = { label = 'Pirarucu', weight = 8000 },
    ['fish_boot'] = { label = 'Bota velha', weight = 800 },
    -- Justiça v1 (specs/justica.md): nome e número no metadata
    ['oab_card'] = { label = 'Carteira da OAB', weight = 10, stack = false },
    -- Caça (lazer v1.1): a licença leva nome e validade no metadata
    ['hunting_license'] = { label = 'Licença de caça', weight = 10, stack = false },
    ['hunt_meat'] = { label = 'Carne de caça', weight = 1500 },
    ['pelt_deer'] = { label = 'Couro de cervo', weight = 3000 },
    ['pelt_boar'] = { label = 'Couro de javali', weight = 2500 },
    ['pelt_coyote'] = { label = 'Pele de coiote', weight = 1500 },
    ['pelt_rabbit'] = { label = 'Pele de coelho', weight = 300 },
    ['pelt_lion'] = { label = 'Pele de puma', weight = 4000 },
    ['weed_leaf'] = { label = 'Folha de erva', weight = 20, description = 'Precisa ser processada.' },
    ['weed_bag'] = { label = 'Trouxinha de erva', weight = 10, consume = 1, client = { anim = { dict = 'amb@world_human_smoking@male@male_a@enter', clip = 'enter' }, prop = { model = 'prop_cs_ciggy_01', pos = vec3(0.0, 0.0, 0.0), rot = vec3(0.0, 0.0, 0.0) }, usetime = 4000 } },
    -- Mecânica v1 (specs/mecanica.md): o kit chama o spc_mechanic (motor até 600); a peça só a oficina usa
    ['repairkit'] = { label = 'Kit de reparo', weight = 2500, stack = false, close = true, client = { export = 'spc_mechanic.useKit' } },
    ['car_parts'] = { label = 'Peça automotiva', weight = 3000, description = 'Usada pela oficina no reparo completo.' },
    ['fuelcan'] = { label = 'Galão de combustível', weight = 5000, stack = false },
}

-- Substitui (não mescla): evita herdar `client.status` dos itens originais, que alteraria fome/sede no cliente
for name, data in pairs(spc) do items[name] = data end

return items
