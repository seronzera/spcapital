# Gerador de mapas (Blender + Sollumz, por código)

Prédios desenhados 100% por script — nada copiado de outros mods.

## Ferramentas (fora do git)
- Blender 5.2 LTS portátil: `C:\SPCapital\tools\blender-5.2.5-windows-x64\`
- Extensão Sollumz 2.9.1 (+ szio, PyMateria) instalada no modo portátil.

## Locadora Capital
```
blender -b --python tools/mapgen/locadora.py -- C:/SPCapital/tools/locadora_out
blender -b C:/SPCapital/tools/locadora_out/spc_locadora.blend --python tools/mapgen/render.py -- C:/SPCapital/tools/locadora_out/previews dia
```
Saída em `locadora_out/build/gen9/` (GTA V Enhanced). Copiar para `game/resources/[spc-maps]/spc_locadora/stream/`
e duplicar a colisão como `hi@spc_locadora_col.ybn`.

- `lib.py` — caixas, prismas, cilindros, texto 3D, DDS (BC1) feito à mão.
- `textures.py` — texturas procedurais.
- `locadora.py` — o prédio. Coordenadas locais; origem/ângulo precisam bater com
  `spc_locadora/shared/locadora_core.lua` (testado em `tests/lua/test_locadora_building.lua`).
