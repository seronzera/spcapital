# Renderiza prévias do prédio (EEVEE) a partir do .blend salvo pelo locadora.py.
#   blender -b <saida>/spc_locadora.blend --python tools/mapgen/render.py -- <pasta_imagens> [dia|noite]
import bpy, math, os, sys
from mathutils import Vector

ARGS = sys.argv[sys.argv.index('--') + 1:]
OUT = ARGS[0]; MODE = ARGS[1] if len(ARGS) > 1 else 'dia'
os.makedirs(OUT, exist_ok=True)
sc = bpy.context.scene
for o in list(bpy.data.objects):
    if o.name.endswith('_col') or o.type == 'LIGHT':
        bpy.data.objects.remove(o)
sc.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE_NEXT'
sc.render.resolution_x, sc.render.resolution_y = 1600, 900
sc.view_settings.view_transform = 'AgX' if MODE == 'dia' else 'Standard'
# chão
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, -0.02))
g = bpy.context.object; gm = bpy.data.materials.new('chao'); gm.use_nodes = True
gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.18, 0.18, 0.19, 1)
g.data.materials.append(gm)
# praça de cima (referência) e pista
bpy.ops.mesh.primitive_cube_add(location=(0, -70, 3.2)); p = bpy.context.object; p.scale = (40, 18, 3.2); p.data.materials.append(gm)
world = bpy.data.worlds.new('w'); sc.world = world; world.use_nodes = True
bg = world.node_tree.nodes['Background']
if MODE == 'dia':
    bg.inputs['Color'].default_value = (0.55, 0.7, 0.95, 1); bg.inputs['Strength'].default_value = 1.0
    sun = bpy.data.lights.new('sol', 'SUN'); sun.energy = 4.0
    so = bpy.data.objects.new('sol', sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(50), 0, math.radians(35))
else:
    bg.inputs['Color'].default_value = (0.02, 0.03, 0.06, 1); bg.inputs['Strength'].default_value = 1.0
    for x, y, z in ((0, -16, 3.8), (0, -6, 3.8), (-4, -20, 3.8), (4, -20, 3.8), (0, -14, 9.5), (0, -30, 9.5)):
        l = bpy.data.lights.new('p', 'POINT'); l.energy = 300; l.color = (1, 0.9, 0.75)
        lo = bpy.data.objects.new('p', l); sc.collection.objects.link(lo); lo.location = (x, y, z)


def shot(name, loc, look, lens=24):
    cam = bpy.data.cameras.new(name); ob = bpy.data.objects.new(name, cam)
    sc.collection.objects.link(ob); ob.location = loc
    d = Vector(look) - Vector(loc); ob.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam.lens = lens; cam.clip_end = 1000; cam.clip_start = 0.05
    sc.camera = ob; sc.render.filepath = os.path.join(OUT, f'{MODE}_{name}.png')
    bpy.ops.render.render(write_still=True)


shot('01_spawn', (2.8, -71.4, 9.1), (0, -20, 7), 28)
shot('02_aerea', (-38, -62, 28), (0, -12, 3), 26)
shot('03_lateral_estacionamento', (34, -30, 6), (0, -5, 4), 24)
if MODE == 'dia':
    shot('04_salao', (-5.5, -24.5, 1.8), (2, -6, 1.4), 18)
    shot('05_balcao', (0, -11, 1.7), (0, -2, 2.2), 20)
    shot('06_lounge', (5.5, -20.2, 8.2), (-3, -8, 7.2), 18)
    shot('07_escada', (9.5, -40, 4.5), (3, -31, 3.5), 22)
    shot('08_reuniao', (-2.4, 7.0, 8.3), (-5.5, 13.5, 7.3), 16)
print('RENDER_DONE')
