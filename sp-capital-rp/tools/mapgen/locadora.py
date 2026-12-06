# Gerador do prédio da LOCADORA CAPITAL (aeroporto, onde o jogador nasce).
# Spec: docs/sp-capital-rp/specs/locadora.md (seção "Prédio").
#
# Uso (Blender 5.2 portátil + Sollumz 2.9):
#   blender -b --python tools/mapgen/locadora.py -- <pasta_saida> [--render]
#
# Coordenadas locais: X = largura (+X = lado do estacionamento), Y = comprimento (+Y = fundos,
# -Y = fachada virada para o terminal/spawn), Z = altura acima do chão (z mundo 12.78).
import bpy, math, os, sys, random
from contextlib import contextmanager
from mathutils import Vector, Matrix, Quaternion

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import Builder, write_dds, text_mesh   # noqa: E402
import gta_props as GP                            # noqa: E402
import textures as T                              # noqa: E402

ARGS = sys.argv[sys.argv.index('--') + 1:]
OUT = os.path.abspath(ARGS[0]); RENDER = '--render' in ARGS
TEXDIR = os.path.join(OUT, 'tex'); os.makedirs(TEXDIR, exist_ok=True)
NAME = 'spc_locadora'
ORIGIN = Vector((-1004.43, -2674.83, 12.78))
YAW = math.radians(-30.0)          # local +Y aponta para o norte-nordeste (heading 330)

bpy.ops.wm.read_factory_settings(use_empty=True)
import addon_utils  # noqa: E402
addon_utils.enable('bl_ext.user_default.sollumz', default_set=True)
from bl_ext.user_default.sollumz.ydr.shader_materials import create_shader  # noqa: E402
from bl_ext.user_default.sollumz.ydr.operators.materials import post_create_shader_update_object  # noqa: E402
from bl_ext.user_default.sollumz.ybn.collision_materials import create_collision_material_from_index, collisionmats  # noqa: E402
from bl_ext.user_default.sollumz.tools.boundhelper import convert_objs_to_single_composite  # noqa: E402
from bl_ext.user_default.sollumz.sollumz_properties import SollumType  # noqa: E402

FONT = bpy.data.fonts.load(r'C:\Windows\Fonts\arialbd.ttf')
FONT_LIGHT = bpy.data.fonts.load(r'C:\Windows\Fonts\arial.ttf')

# ------------------------------------------------------------------ materiais
TEX = {  # chave: (shader, gerador, metros por repetição, emissivo)
    'tile': ('spec.sps', T.porcelain, 1.2, 0), 'wood': ('default.sps', T.wood_floor, 1.6, 0),
    'carpet': ('default.sps', T.carpet, 2.0, 0), 'plaster': ('default.sps', T.white_wall, 3.0, 0),
    'concrete': ('default.sps', T.white_wall, 3.0, 0), 'dark': ('default.sps', T.dark_panel, 2.0, 0),
    'walnut': ('spec.sps', T.white_gloss, 1.0, 0), 'oak': ('spec.sps', T.white_gloss, 1.0, 0),
    'metal': ('default.sps', T.metal, 1.0, 0), 'fabric': ('default.sps', lambda: T.fabric('3c5a63'), 0.8, 0),
    'fabric2': ('default.sps', lambda: T.fabric('8a8f99'), 0.8, 0), 'leather': ('default.sps', lambda: T.fabric('8a4a22'), 0.8, 0),
    'leaves': ('default.sps', T.leaves, 0.6, 0), 'bath': ('spec.sps', T.porcelain, 1.2, 0),
    'ceiling': ('default.sps', T.white_wall, 1.2, 0), 'paver': ('default.sps', T.paver, 2.0, 0),
    'black': ('default.sps', lambda: T.flat('15161a'), 1, 0), 'white': ('default.sps', lambda: T.flat('f1f1ef'), 1, 0),
    'yellow': ('default.sps', lambda: T.flat('ffc72c'), 1, 0), 'steel': ('default.sps', lambda: T.flat('3a3d42'), 1, 0),
    'pot': ('default.sps', lambda: T.flat('4a4d52'), 1, 0), 'soil': ('default.sps', T.soil, 0.5, 0),
    'books': ('default.sps', T.books, 1, 0), 'cardboard': ('default.sps', T.cardboard, 0.6, 0),
    'keys': ('default.sps', T.keys_board, 1, 0), 'board': ('default.sps', T.whiteboard, 1, 0),
    'art1': ('default.sps', lambda: T.art(3), 1, 0), 'art2': ('default.sps', lambda: T.art(17), 1, 0),
    'art3': ('default.sps', lambda: T.art(29), 1, 0), 'orange': ('default.sps', lambda: T.flat('ff7a1a'), 1, 0),
    'mirror': ('spec.sps', T.mirror, 1, 0), 'glass_out': ('spec.sps', T.glass_out, 1, 0), 'roof': ('default.sps', lambda: T.flat('6e7074'), 1, 0),
    'rubber': ('default.sps', lambda: T.flat('1c1c1e'), 1, 0),
    'led_white': ('emissive.sps', lambda: T.flat('fff6e6'), 1, 6.0), 'led_yellow': ('emissive.sps', lambda: T.flat('ffc22a'), 1, 8.0),
    'sign_white': ('emissive.sps', lambda: T.flat('ffffff'), 1, 10.0), 'sign_yellow': ('emissive.sps', lambda: T.flat('ffc22a'), 1, 12.0),
    'screen': ('emissive.sps', T.screen_brand, 1, 2.5), 'screen2': ('emissive.sps', T.screen_info, 1, 2.0),
    'glass': ('glass.sps', None, 1, 0),
    'ceramic': ('spec.sps', lambda: T.flat('fbfbf9'), 1, 0), 'chrome': ('spec.sps', lambda: T.flat('c8ccd0'), 1, 0),
    'tvscreen': ('emissive.sps', T.screen_default, 1, 2.0), 'menu': ('emissive.sps', T.screen_default, 1, 2.0),
    'totem': ('emissive.sps', lambda: T.screen_default(portrait=True), 1, 2.0),
}
SCREEN_TXD = ('tvscreen', 'menu', 'totem')   # ficam num .ytd próprio: o AddReplaceTexture (telas DUI) precisa achar o dicionário pelo nome
SPEC = {'tile': (1.0, 160.0, 0.97), 'bath': (1.0, 160.0, 0.97), 'walnut': (0.6, 60.0, 0.9), 'oak': (0.6, 60.0, 0.9),
        'mirror': (1.0, 400.0, 0.98), 'ceramic': (1.0, 220.0, 0.97), 'chrome': (1.0, 500.0, 0.99), 'glass_out': (1.0, 300.0, 0.98)}
MATS = {}
_reported = set()


def make_material(key):
    shader, gen, tile, emis = TEX[key]
    path = os.path.join(TEXDIR, f'{NAME}_{key}.dds')
    if not os.path.exists(path):
        if key == 'glass':
            import numpy as np
            img = np.ones((16, 16, 3)) * np.array([0.62, 0.74, 0.78]); a = np.ones((16, 16)) * 0.32
            write_dds(path, img, a)
        else:
            write_dds(path, gen())
    mat = create_shader(shader)
    mat.name = f'{NAME}_{key}'
    img = bpy.data.images.load(path); img.name = f'{NAME}_{key}'
    for n in mat.node_tree.nodes:
        if isinstance(n, bpy.types.ShaderNodeTexImage):
            if n.name == 'DiffuseSampler':
                n.image = img; n.texture_properties.embedded = key not in SCREEN_TXD
            elif n.name == 'SpecSampler' and key in SPEC:
                sp = os.path.join(TEXDIR, f'{NAME}_{key}_s.dds')
                if not os.path.exists(sp): write_dds(sp, T.porcelain_spec() if key in ('tile', 'bath') else T.flat('f0f0f0'))
                si = bpy.data.images.load(sp); si.name = f'{NAME}_{key}_s'
                n.image = si; n.texture_properties.embedded = True
        elif emis and n.name == 'emissiveMultiplier':
            for inp in n.inputs:
                if inp.name in ('X', 'x'): inp.default_value = emis
        elif key in SPEC and n.name in ('specularIntensityMult', 'specularFalloffMult', 'specularFresnel'):
            v = SPEC[key][('specularIntensityMult', 'specularFalloffMult', 'specularFresnel').index(n.name)]
            for inp in n.inputs:
                if inp.name in ('X', 'x'): inp.default_value = v
    if shader not in _reported:
        _reported.add(shader)
        print('SHADER', shader, [n.name for n in mat.node_tree.nodes])
    return mat


G = Builder()     # visual
C = Builder()     # colisão (chaves = nomes de material de colisão)
for k, v in TEX.items(): G.tiles[k] = v[2]
LIGHTS = []
PROPS = []        # props do GTA: (nome, posição local, yaw local)


@contextmanager
def at(x=0, y=0, z=0, rz=0):
    with G.at(x, y, z, rz), C.at(x, y, z, rz):
        yield


def box(x0, y0, z0, x1, y1, z1, mk, col=None, skip=''):
    G.box(x0, y0, z0, x1, y1, z1, mk, skip)
    if col: C.box(x0, y0, z0, x1, y1, z1, col)


def cbox(x0, y0, z0, x1, y1, z1, col='CONCRETE'):
    C.box(x0, y0, z0, x1, y1, z1, col)


def light(x, y, z, color=(1.0, 0.92, 0.8), intensity=3.0, falloff=9.0):
    p = G.xf[-1] @ Vector((x, y, z))
    LIGHTS.append((p, color, intensity, falloff))


def text(body, x, y, z, size, mk, rz=0, depth=0.02, align='CENTER', font=None):
    me, mat = text_mesh(body, font or FONT, size, depth, align)
    with G.at(x, y, z, rz):
        G.add_mesh(me, mat, mk)
    bpy.data.meshes.remove(me)


def floor_q(x0, y0, x1, y1, z, mk):
    G.face([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], mk)


def ceil_q(x0, y0, x1, y1, z, mk='ceiling'):
    G.face([(x0, y0, z), (x0, y1, z), (x1, y1, z), (x1, y0, z)], mk)


def panel_q(x0, x1, z0, z1, y, mk, facing=-1):
    """Retângulo vertical com UV cheio, no plano y, virado para -Y (facing=-1) ou +Y."""
    if facing < 0:
        G.quad_uv([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], mk)
    else:
        G.quad_uv([(x1, y, z0), (x0, y, z0), (x0, y, z1), (x1, y, z1)], mk)


# ------------------------------------------------------------------ paredes com aberturas
def _segments(a, b, openings):
    """openings: (s0, s1, zb, zt). Devolve pedaços sólidos e as aberturas ordenadas."""
    ops = sorted(o for o in openings if o[1] > a and o[0] < b)
    solid, cur = [], a
    for s0, s1, zb, zt in ops:
        if s0 > cur: solid.append((cur, s0))
        cur = max(cur, s1)
    if cur < b: solid.append((cur, b))
    return solid, ops


BASE_FACES = ('plaster', 'bath')     # faces internas ganham rodapé


def _skirting(a0, a1, c, t, z0, mk_neg, mk_pos, along_x):
    """Rodapé cinza-grafite de 8 cm nas faces internas de um pedaço de parede que encosta no piso."""
    for side, mk in ((-1, mk_neg), (1, mk_pos)):
        if mk not in BASE_FACES: continue
        f = c + side * t / 2
        lo, hi = sorted((f, f + side * 0.012))
        if along_x: G.box(a0, lo, z0, a1, hi, z0 + 0.08, 'steel')
        else: G.box(lo, a0, z0, hi, a1, z0 + 0.08, 'steel')


def wall_x(x0, x1, y, z0, z1, t, mk_neg, mk_pos, openings=(), glass=True, col='CONCRETE', mk_edge=None, oneway=None):
    """Parede ao longo de X centrada em y. mk_neg = face voltada para -Y.
    oneway=(lado, s_min): janelas com início >= s_min ganham vidro espelhado do lado de fora (lado = -1/+1 em Y):
    quem está fora vê um espelho; de dentro a face espelhada fica de costas (não é desenhada) e se vê tudo."""
    mk = {'-y': mk_neg, '+y': mk_pos, 'all': mk_edge or mk_pos}
    solid, ops = _segments(x0, x1, openings)
    for s0, s1 in solid:
        G.box(s0, y - t / 2, z0, s1, y + t / 2, z1, mk); C.box(s0, y - t / 2, z0, s1, y + t / 2, z1, col)
        _skirting(s0, s1, y, t, z0, mk_neg, mk_pos, True)
    for s0, s1, zb, zt in ops:
        if zt < z1:
            G.box(s0, y - t / 2, zt, s1, y + t / 2, z1, mk); C.box(s0, y - t / 2, zt, s1, y + t / 2, z1, col)
        if zb > z0:
            G.box(s0, y - t / 2, z0, s1, y + t / 2, zb, mk); C.box(s0, y - t / 2, z0, s1, y + t / 2, zb, col)
            _skirting(s0, s1, y, t, z0, mk_neg, mk_pos, True)
            if glass:
                G.box(s0, y - 0.01, zb, s1, y + 0.01, zt, 'glass'); C.box(s0, y - 0.01, zb, s1, y + 0.01, zt, 'GLASS_BULLETPROOF')
                G.box(s0, y - t / 2 - 0.02, zb - 0.04, s1, y + t / 2 + 0.02, zb, 'steel')   # peitoril
                if oneway and s0 >= oneway[1] - 1e-6:
                    yo = y + oneway[0] * 0.013
                    q = [(s0, yo, zb), (s1, yo, zb), (s1, yo, zt), (s0, yo, zt)]
                    G.quad_uv(q if oneway[0] < 0 else [q[1], q[0], q[3], q[2]], 'glass_out')


def wall_y(y0, y1, x, z0, z1, t, mk_neg, mk_pos, openings=(), glass=True, col='CONCRETE', mk_edge=None, oneway=None):
    """Parede ao longo de Y centrada em x. mk_neg = face voltada para -X."""
    mk = {'-x': mk_neg, '+x': mk_pos, 'all': mk_edge or mk_pos}
    solid, ops = _segments(y0, y1, openings)
    for s0, s1 in solid:
        G.box(x - t / 2, s0, z0, x + t / 2, s1, z1, mk); C.box(x - t / 2, s0, z0, x + t / 2, s1, z1, col)
        _skirting(s0, s1, x, t, z0, mk_neg, mk_pos, False)
    for s0, s1, zb, zt in ops:
        if zt < z1:
            G.box(x - t / 2, s0, zt, x + t / 2, s1, z1, mk); C.box(x - t / 2, s0, zt, x + t / 2, s1, z1, col)
        if zb > z0:
            G.box(x - t / 2, s0, z0, x + t / 2, s1, zb, mk); C.box(x - t / 2, s0, z0, x + t / 2, s1, zb, col)
            _skirting(s0, s1, x, t, z0, mk_neg, mk_pos, False)
            if glass:
                G.box(x - 0.01, s0, zb, x + 0.01, s1, zt, 'glass'); C.box(x - 0.01, s0, zb, x + 0.01, s1, zt, 'GLASS_BULLETPROOF')
                G.box(x - t / 2 - 0.02, s0, zb - 0.04, x + t / 2 + 0.02, s1, zb, 'steel')
                if oneway and s0 >= oneway[1] - 1e-6:
                    xo = x + oneway[0] * 0.013     # face virada para +X quando lado=+1
                    q = [(xo, s0, zb), (xo, s1, zb), (xo, s1, zt), (xo, s0, zt)]
                    G.quad_uv(q if oneway[0] > 0 else [q[1], q[0], q[3], q[2]], 'glass_out')


def curtain_x(x0, x1, y, z0, z1, door=None, step=1.6):
    """Fachada de vidro ao longo de X, com montantes e porta (abertura) opcional (dx0, dx1, altura)."""
    n = max(1, round((x1 - x0) / step))
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    for x in xs:
        if door and door[0] - 0.05 < x < door[1] + 0.05: continue      # nada no meio da passagem
        box(x - 0.05, y - 0.08, z0, x + 0.05, y + 0.08, z1, 'steel', 'METAL_SOLID_MEDIUM')
    if door:
        for xd in door[:2]:
            box(xd - 0.05, y - 0.08, z0, xd + 0.05, y + 0.08, z1, 'steel', 'METAL_SOLID_MEDIUM')
        box(x0, y - 0.1, z0, door[0], y + 0.1, z0 + 0.08, 'steel', 'METAL_SOLID_MEDIUM')
        box(door[1], y - 0.1, z0, x1, y + 0.1, z0 + 0.08, 'steel', 'METAL_SOLID_MEDIUM')
    else:
        box(x0, y - 0.1, z0, x1, y + 0.1, z0 + 0.08, 'steel', 'METAL_SOLID_MEDIUM')
    box(x0, y - 0.1, z1 - 0.1, x1, y + 0.1, z1, 'steel', 'METAL_SOLID_MEDIUM')
    for a, b in zip(xs[:-1], xs[1:]):
        if door and a < door[1] and b > door[0]:
            for s0, s1 in ((a, max(a, door[0])), (min(b, door[1]), b)):
                if s1 - s0 > 0.05:
                    box(s0, y - 0.01, z0 + 0.08, s1, y + 0.01, z1 - 0.1, 'glass', 'GLASS_BULLETPROOF')
            top = z0 + door[2]
            box(max(a, door[0]), y - 0.01, top, min(b, door[1]), y + 0.01, z1 - 0.1, 'glass', 'GLASS_BULLETPROOF')
        else:
            box(a, y - 0.01, z0 + 0.08, b, y + 0.01, z1 - 0.1, 'glass', 'GLASS_BULLETPROOF')
    if door:
        box(door[0] - 0.08, y - 0.12, z0 + door[2], door[1] + 0.08, y + 0.12, z0 + door[2] + 0.12, 'steel', 'METAL_SOLID_MEDIUM')
        # portas de correr abertas, recolhidas atrás do vidro fixo
        w = (door[1] - door[0]) / 2
        box(door[0] - w + 0.05, y + 0.06, z0, door[0] + 0.05, y + 0.08, z0 + door[2], 'glass')
        box(door[1] - 0.05, y + 0.06, z0, door[1] + w - 0.05, y + 0.08, z0 + door[2], 'glass')


def rail_y(y0, y1, x, z0, h=1.05):
    """Guarda-corpo de vidro ao longo de Y."""
    n = max(1, int(abs(y1 - y0) / 1.5))
    for i in range(n + 1):
        yy = y0 + (y1 - y0) * i / n
        G.box(x - 0.03, yy - 0.03, z0, x + 0.03, yy + 0.03, z0 + h, 'metal')
    G.box(x - 0.01, min(y0, y1), z0 + 0.08, x + 0.01, max(y0, y1), z0 + h - 0.1, 'glass')
    G.box(x - 0.04, min(y0, y1), z0 + h - 0.04, x + 0.04, max(y0, y1), z0 + h + 0.02, 'metal')
    C.box(x - 0.05, min(y0, y1), z0, x + 0.05, max(y0, y1), z0 + h + 0.02, 'GLASS_BULLETPROOF')


def rail_x(x0, x1, y, z0, h=1.05):
    n = max(1, int(abs(x1 - x0) / 1.5))
    for i in range(n + 1):
        xx = x0 + (x1 - x0) * i / n
        G.box(xx - 0.03, y - 0.03, z0, xx + 0.03, y + 0.03, z0 + h, 'metal')
    G.box(min(x0, x1), y - 0.01, z0 + 0.08, max(x0, x1), y + 0.01, z0 + h - 0.1, 'glass')
    G.box(min(x0, x1), y - 0.04, z0 + h - 0.04, max(x0, x1), y + 0.04, z0 + h + 0.02, 'metal')
    C.box(min(x0, x1), y - 0.05, z0, max(x0, x1), y + 0.05, z0 + h + 0.02, 'GLASS_BULLETPROOF')


def door_frame_y(x, y0, y1, z0, h=2.3, t=0.2, plate=None, facing=1):
    """Batente de porta numa parede ao longo de Y (abertura de y0 a y1) e placa com o nome da sala."""
    # batente 1,5 cm mais grosso que a parede e cobrindo a quina da abertura (sem faces no mesmo plano)
    T = t / 2 + 0.015
    G.box(x - T, y0 - 0.06, z0 + h - 0.03, x + T, y1 + 0.06, z0 + h + 0.07, 'walnut')
    G.box(x - T, y0 - 0.06, z0, x + T, y0 + 0.03, z0 + h - 0.03, 'walnut')
    G.box(x - T, y1 - 0.03, z0, x + T, y1 + 0.06, z0 + h - 0.03, 'walnut')
    if plate:
        off = (t / 2 + 0.03) * facing
        G.box(x + off - 0.01, (y0 + y1) / 2 - 0.55, z0 + h + 0.15, x + off + 0.01, (y0 + y1) / 2 + 0.55, z0 + h + 0.45, 'dark')
        text(plate, x + off + 0.015 * facing, (y0 + y1) / 2, z0 + h + 0.23, 0.14, 'sign_white', rz=90 if facing > 0 else -90, depth=0.004)


def door_frame_x(y, x0, x1, z0, h=2.3, t=0.2, plate=None, facing=-1):
    T = t / 2 + 0.015
    G.box(x0 - 0.06, y - T, z0 + h - 0.03, x1 + 0.06, y + T, z0 + h + 0.07, 'walnut')
    G.box(x0 - 0.06, y - T, z0, x0 + 0.03, y + T, z0 + h - 0.03, 'walnut')
    G.box(x1 - 0.03, y - T, z0, x1 + 0.06, y + T, z0 + h - 0.03, 'walnut')
    if plate:
        off = (t / 2 + 0.03) * facing
        G.box((x0 + x1) / 2 - 0.55, y + off - 0.01, z0 + h + 0.15, (x0 + x1) / 2 + 0.55, y + off + 0.01, z0 + h + 0.45, 'dark')
        text(plate, (x0 + x1) / 2, y + off + 0.015 * facing, z0 + h + 0.23, 0.14, 'sign_white', rz=0 if facing < 0 else 180, depth=0.004)


DOOR = 'apa_p_mp_door_04'                  # porta do GTA: 1,12 m x 2,20 m, dobradiça na origem
DH = round(GP.BB[DOOR][1][2] - GP.BB[DOOR][0][2] + 0.02, 3)   # altura do vão das portas


def door_y(x, y0, y1, z0, double=False):
    """Porta(s) de verdade do GTA (abrem com o empurrão) num vão de parede ao longo de Y."""
    # a dobradiça fica 3 cm para dentro do vão: aberta a 90°, a folha não encosta no batente
    if double:
        prop(DOOR, x, y0 + 0.03, z0, 90); prop(DOOR, x, y1 - 0.03, z0, -90)
    else:
        prop(DOOR, x, y0 + 0.03, z0, 90)


# ------------------------------------------------------------------ mobília (de frente para -Y)
def prop(name, x=0.0, y=0.0, z=0.0, rz=0.0):
    """Coloca um prop do próprio GTA (entidade no ymap, com colisão e física do jogo).
    (x, y, z) local; z = base do objeto (corrige props com a origem acima da base)."""
    m = G.xf[-1]
    p = m @ Vector((x, y, z - GP.BB[name][0][2]))
    yaw = math.atan2(m[1][0], m[0][0]) + math.radians(rz)
    PROPS.append((name, p.copy(), yaw))


def back_y(name, back=0.0):
    """y da origem para o fundo do prop (lado +Y) ficar em y=back."""
    return back - GP.BB[name][1][1]


def sofa(w=2.2, d=0.9, mk='fabric'):
    n = 'ex_mp_h_off_sofa_02' if mk == 'leather' else 'ex_mp_h_off_sofa_01'
    prop(n, 0, back_y(n, d / 2))


def armchair(mk='leather'):
    n = 'ex_mp_h_off_easychair_01'
    prop(n, 0, back_y(n, 0.42))


def coffee_table(w=1.2, d=0.6, h=0.4):
    prop('ex_mp_h_tab_coffee_08', 0, 0, 0, 90 if d > w else 0)


def round_table(r=0.45, h=0.74):
    prop('prop_table_07')


def chair(mk='fabric2'):
    prop('ex_mp_h_din_chair_12' if mk == 'leather' else 'ex_mp_h_din_chair_08')


def office_chair(mk='black'):
    prop('ex_prop_offchair_exec_04' if mk == 'leather' else 'ex_prop_offchair_exec_01')


PLANTS = ['m25_2_prop_m52_art_plant_03a', 'm25_2_prop_m52_art_plant_09a', 'm25_2_prop_m52_art_plant_02a', 'm25_2_prop_m52_art_plant_05a']
_plant_i = [0]


def plant_tall(h=1.9):
    """Planta de vaso do GTA (costela-de-adão, palmeira-leque, ave-do-paraíso...), alternando o modelo."""
    if h >= 1.95:
        prop('ch_prop_ch_planter_01'); return
    n = PLANTS[_plant_i[0] % len(PLANTS)]; _plant_i[0] += 1
    bb = GP.BB[n]
    prop(n, -(bb[0][0] + bb[1][0]) / 2, -(bb[0][1] + bb[1][1]) / 2)


def plant_small():
    n = 'm25_2_prop_m52_art_plant_05a'; bb = GP.BB[n]
    prop(n, -(bb[0][0] + bb[1][0]) / 2, -(bb[0][1] + bb[1][1]) / 2)


def planter(w=2.1, d=1.1, h=0.55):
    """Floreira baixa do GTA com plantas (2,09 x 1,09 m), centrada; frente virada para -Y."""
    n = 'm25_2_prop_m52_planter_low'; bb = GP.BB[n]
    prop(n, -(bb[0][0] + bb[1][0]) / 2, -(bb[0][1] + bb[1][1]) / 2)


DESK_TOP = GP.BB['prop_office_desk_01'][1][2] - GP.BB['prop_office_desk_01'][0][2]


def workstation(x, y, rz=0):
    """Monitor + teclado de verdade sobre um tampo (z local = altura do tampo); usuário do lado -Y."""
    with at(x, y, 0, rz):
        prop('ex_prop_monitor_01_ex', 0, 0.12)
        prop('prop_keyboard_01a', 0, -0.22)


def desk(w=1.6, d=0.75, mon=1):
    """Mesa de escritório do GTA com monitor e teclado; quem trabalha senta do lado -Y."""
    prop('prop_office_desk_01')
    with at(0, 0, DESK_TOP):
        workstation(0, 0.05)


def tv(w=1.6, h=0.9, mk='tvscreen'):
    """TV de parede fina: o fundo encosta em y=0, a tela fica virada para -Y; z = borda de baixo.
    A tela usa a textura 'tvscreen', trocada no jogo pela animação da locadora (DUI, client/screens.lua)."""
    rbox(-w / 2, -0.045, 0, w / 2, 0, h, 'black', 'METAL_SOLID_MEDIUM', r=0.012)
    G.box(-0.15, -0.012, h / 2 - 0.15, 0.15, 0.0, h / 2 + 0.15, 'black')
    G.quad_uv([(-w / 2 + 0.025, -0.047, 0.025), (w / 2 - 0.025, -0.047, 0.025), (w / 2 - 0.025, -0.047, h - 0.025), (-w / 2 + 0.025, -0.047, h - 0.025)], 'tvscreen')


def frame(w, h, mk):
    if mk == 'board':          # quadro branco (procedural)
        G.box(-w / 2, -0.04, 0, w / 2, 0, h, 'black')
        G.quad_uv([(-w / 2 + 0.05, -0.042, 0.05), (w / 2 - 0.05, -0.042, 0.05), (w / 2 - 0.05, -0.042, h - 0.05), (-w / 2 + 0.05, -0.042, h - 0.05)], mk)
        return
    n = 'ex_mp_h_acc_artwalll_02' if w >= 2.4 else ('ex_mp_h_acc_artwallm_03' if mk == 'art3' else 'ex_mp_h_acc_artwallm_02')
    bb = GP.BB[n]
    prop(n, 0, -0.005, h / 2 - (bb[1][2] - bb[0][2]) / 2)


def rug(x, y, rz=0):
    prop('ex_mp_h_acc_rugwoolm_04', x, y, 0.003, rz)


def bookshelf(w=1.6, h=2.1, d=0.38):
    n = 'apa_mp_h_str_shelffloorm_02'
    prop(n, 0, back_y(n, d / 2))


def lockers(n=6):
    k = max(1, round(0.45 * n / 1.04))
    for i in range(k):
        prop('ch_prop_ch_service_locker_02a', (i - (k - 1) / 2) * 1.05, 0.25)


def toilet():
    prop('prop_toilet_01', 0, back_y('prop_toilet_01', 0.38))


def sink_counter(w=2.2, extras=1):
    """Bancada branca suspensa com cubas de apoio do GTA, torneiras cromadas, espelho grande com moldura e LED,
    saboneteiras; extras=+1/-1 põe papel-toalha e lixeira na ponta +X/-X (0 = sem). Parede em y=+0.3, frente -Y."""
    rbox(-w / 2, -0.28, 0.82, w / 2, 0.28, 0.88, 'white', 'MARBLE', r=0.02)
    rbox(-w / 2, 0.0, 0.62, w / 2, 0.28, 0.82, 'oak', r=0.015)                  # gaveteiro suspenso
    G.box(-w / 2 + 0.05, -0.002, 0.64, w / 2 - 0.05, 0.0, 0.645, 'led_white')
    n = max(1, round(w / 0.9))
    for i in range(n):
        x = -w / 2 + (i + 0.5) * w / n
        prop('v_res_mbsink', x, -0.04, 0.88)
        G.cyl(x, 0.2, 0.88, 1.16, 0.014, 'metal', seg=8)                  # torneira
        G.box(x - 0.012, 0.03, 1.14, x + 0.012, 0.2, 1.165, 'metal')
    mw = w / 2 - 0.25
    G.box(-mw - 0.03, 0.27, 1.17, mw + 0.03, 0.29, 2.08, 'steel')         # moldura
    G.box(-mw - 0.05, 0.285, 1.15, mw + 0.05, 0.29, 2.1, 'led_white')     # luz de fundo (vaza pelas bordas)
    G.quad_uv([(-mw, 0.268, 1.2), (mw, 0.268, 1.2), (mw, 0.268, 2.05), (-mw, 0.268, 2.05)], 'mirror')
    for sx in (-1, 1):
        prop('prop_soap_disp_01', sx * (w / 2 - 0.12), back_y('prop_soap_disp_01', 0.29), 1.18)
    if extras:
        prop('prop_handdry_01', extras * (w / 2 + 0.32), back_y('prop_handdry_01', 0.29), 1.15)
        prop('hei_heist_kit_bin_01', extras * (w / 2 + 0.32), 0.0)
    C.box(-w / 2, -0.28, 0.6, w / 2, 0.28, 0.9, 'MARBLE')


_SMOOTH = {}
_RBOX = {}


def _rbox_mesh(dx, dy, dz, r, seg):
    """Caixa com quinas arredondadas (chanfro redondo). As faces planas ficam separadas do arredondado,
    então continuam lisas e retas; só a quina recebe a curva."""
    key = (round(dx, 3), round(dy, 3), round(dz, 3), round(r, 3), seg)
    if key in _RBOX: return _RBOX[key]
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(dx, dy, dz), verts=bm.verts)
    r = min(r, dx / 2 - 0.001, dy / 2 - 0.001, dz / 2 - 0.001)
    res = bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=r, offset_type='OFFSET', segments=seg,
                          profile=0.5, affect='EDGES', clamp_overlap=True)
    curved = set(res['faces'])
    border = [e for e in bm.edges if len(e.link_faces) == 2 and ((e.link_faces[0] in curved) != (e.link_faces[1] in curved))]
    bmesh.ops.split_edges(bm, edges=border)
    me = bpy.data.meshes.new('rbox'); bm.to_mesh(me); bm.free()
    for pl in me.polygons: pl.use_smooth = True
    me.update()
    _RBOX[key] = me
    return me


def rbox(x0, y0, z0, x1, y1, z1, mk, col=None, r=0.02, seg=3):
    """Como box(), mas com as quinas arredondadas (balcões, colunas, bancadas, divisórias)."""
    x0, x1 = sorted((x0, x1)); y0, y1 = sorted((y0, y1)); z0, z1 = sorted((z0, z1))
    me = _rbox_mesh(x1 - x0, y1 - y0, z1 - z0, r, seg)
    G.add_smooth(me, mk, Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)))
    if col: C.box(x0, y0, z0, x1, y1, z1, col)




def _smooth_mesh(key, build):
    """Monta uma peça curva com modificadores do Blender (chanfro, booleana, quinas vivas) uma vez só e guarda a malha."""
    if key not in _SMOOTH:
        dg = bpy.context.evaluated_depsgraph_get()
        objs = build()
        dg.update()
        ob = objs[0]
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        for o in objs: bpy.data.objects.remove(o, do_unlink=True)
        _SMOOTH[key] = me
    return _SMOOTH[key]


def _mesh_obj(name, bm):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    return ob


def _urinal_body():
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.38, 0.34, 0.70), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0, -0.17, 0.75), verts=bm.verts)
    # costas retas na parede, frente mais estreita embaixo (louça afunila)
    for v in bm.verts:
        if v.co.y < -0.3 and v.co.z < 0.5: v.co.x *= 0.78
    body = _mesh_obj('ur_body', bm)
    bv = body.modifiers.new('bv', 'BEVEL'); bv.width = 0.07; bv.segments = 6; bv.limit_method = 'NONE'
    sub = body.modifiers.new('sub', 'SUBSURF'); sub.levels = 1; sub.render_levels = 1
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1.0)
    bmesh.ops.scale(bm, vec=(0.15, 0.22, 0.25), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0, -0.30, 0.72), verts=bm.verts)
    cav = _mesh_obj('ur_cav', bm); cav.hide_render = True
    bo = body.modifiers.new('bo', 'BOOLEAN'); bo.operation = 'DIFFERENCE'; bo.object = cav; bo.solver = 'EXACT'
    es = body.modifiers.new('es', 'EDGE_SPLIT'); es.split_angle = math.radians(40)
    return [body, cav]


def _pipe(r, h, seg=20):
    import bmesh
    def f():
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
        bmesh.ops.translate(bm, vec=(0, 0, h / 2), verts=bm.verts)
        ob = _mesh_obj('pipe', bm)
        es = ob.modifiers.new('es', 'EDGE_SPLIT'); es.split_angle = math.radians(40)
        return [ob]
    return f


def urinal():
    """Mictório suspenso de louça (curvo, liso, com bacia aberta na frente) + válvula cromada. Parede em y=0, frente -Y."""
    G.add_smooth(_smooth_mesh('urinal', _urinal_body), 'ceramic')
    v = _smooth_mesh('pipe_v', _pipe(0.016, 0.22)); hzt = _smooth_mesh('pipe_h', _pipe(0.016, 0.14))
    G.add_smooth(v, 'chrome', Matrix.Translation((0, -0.11, 1.08)))
    G.add_smooth(hzt, 'chrome', Matrix.Translation((0, -0.11, 1.28)) @ Matrix.Rotation(math.radians(-90), 4, 'X'))
    G.add_smooth(_smooth_mesh('flush', _pipe(0.035, 0.06)), 'chrome', Matrix.Translation((0, -0.11, 1.22)))
    G.box(-0.06, -0.006, 1.22, 0.06, 0.0, 1.34, 'chrome')               # espelho da válvula na parede
    C.box(-0.19, -0.34, 0.4, 0.19, 0.0, 1.1, 'MARBLE')


def urinal_row(n, step=0.8):
    """n mictórios ao longo de +X a partir de x=0 (centros), com divisórias brancas entre eles; parede em y=0."""
    for i in range(n):
        with at(i * step, 0, 0):
            urinal()
    for i in range(n - 1):
        x = (i + 0.5) * step
        rbox(x - 0.015, -0.48, 0.5, x + 0.015, 0.0, 1.55, 'oak', 'WOOD_SOLID_POLISHED', r=0.012)
        G.box(x - 0.025, -0.02, 0.6, x + 0.025, 0.0, 1.45, 'chrome')


def stall(w=1.5, depth=1.55, h=2.3):
    """Cabine com divisórias brancas, painel frontal e porta do GTA. Fundo em y=0, abre para -Y; vaso no fundo."""
    for sx in (-1, 1):
        rbox(sx * w / 2 - 0.015, -depth, 0.12, sx * w / 2 + 0.015, 0.0, h, 'oak', 'WOOD_SOLID_POLISHED', r=0.012)
    dw = GP.BB['ch_prop_ch_toilet_door_beam'][1][0] + 0.02
    d0 = -dw / 2
    for a, b in ((-w / 2, d0), (d0 + dw, w / 2)):
        if b - a > 0.01:
            rbox(a, -depth - 0.02, 0.12, b, -depth + 0.02, h, 'oak', 'WOOD_SOLID_POLISHED', r=0.012)
    rbox(d0, -depth - 0.02, 2.25, d0 + dw, -depth + 0.02, h, 'oak', r=0.012)
    prop('ch_prop_ch_toilet_door_beam', d0 + 0.01, -depth, 0.02)
    with at(0, -0.4, 0, 0):
        toilet()


def kitchen(w=3.0):
    rbox(-w / 2, -0.3, 0, w / 2, 0.3, 0.88, 'oak', 'WOOD_SOLID_POLISHED', r=0.015)
    rbox(-w / 2 - 0.02, -0.32, 0.88, w / 2 + 0.02, 0.32, 0.92, 'dark', r=0.012)
    C.box(-w / 2 - 0.02, -0.32, 0.88, w / 2 + 0.02, 0.32, 0.92, 'WOOD_SOLID_POLISHED')
    for i in range(int(w / 0.6)):
        x = -w / 2 + 0.3 + i * 0.6
        G.box(x - 0.15, -0.31, 0.75, x + 0.15, -0.3, 0.78, 'metal')
    G.box(-0.3, -0.18, 0.92, 0.2, 0.18, 0.93, 'metal')
    G.cyl(0.0, 0.22, 0.92, 1.2, 0.015, 'metal', seg=6)
    rbox(-w / 2, 0.0, 1.5, w / 2, 0.35, 2.2, 'oak', r=0.015)
    prop('ex_mp_h_acc_coffeemachine_01', w / 2 - 0.4, 0.05, 0.92)
    prop('prop_microwave_1', -w / 2 + 0.45, 0.02, 0.92)


def fridge():
    prop('prop_fridge_03')


def water_cooler():
    prop('prop_watercooler')


def filing_cabinet():
    prop('prop_cabinet_01')


def safe_box():
    prop('prop_ld_int_safe_01')


def kiosk():
    """Totem de autoatendimento: coluna branca com tela vertical (textura 'totem', animada no jogo)."""
    rbox(-0.34, -0.12, 0, 0.34, 0.12, 1.85, 'white', 'METAL_SOLID_MEDIUM', r=0.06, seg=5)
    G.box(-0.31, -0.135, 0.55, 0.31, -0.12, 1.8, 'black')
    G.quad_uv([(-0.29, -0.137, 0.58), (0.29, -0.137, 0.58), (0.29, -0.137, 1.77), (-0.29, -0.137, 1.77)], 'totem')
    G.box(-0.34, -0.125, 0.02, 0.34, -0.12, 0.06, 'led_yellow')
    G.box(-0.25, -0.2, 0.0, 0.25, 0.2, 0.03, 'steel')


def brochure_rack():
    box(-0.35, -0.12, 0, 0.35, 0.12, 1.5, 'steel', 'METAL_SOLID_MEDIUM')
    for i in range(4):
        z = 0.35 + i * 0.3
        G.box(-0.32, -0.2, z, 0.32, -0.12, z + 0.25, 'art' + str(1 + i % 3))


def shelf_unit(w=1.8, h=2.2, d=0.5, boxes=True):
    n = 'prop_shelves_01'
    prop(n, 0, back_y(n, d / 2))


def tires(n=4):
    prop('prop_offroad_tyres02', 0, 0, 0, n * 40)


def cone():
    prop('prop_roadcone01a')


def pendant(x, y, zc, drop=1.2, mk='black'):
    n = 'ex_mp_h_lit_lightpendant_01'
    prop(n, x, y, zc + GP.BB[n][0][2])


def ceiling_panels(x0, y0, x1, y1, z, nx, ny, w=1.2, d=0.3):
    for i in range(nx):
        for j in range(ny):
            cx = x0 + (x1 - x0) * (i + 0.5) / nx; cy = y0 + (y1 - y0) * (j + 0.5) / ny
            ceil_q(cx - w / 2, cy - d / 2, cx + w / 2, cy + d / 2, z - 0.005, 'led_white')


def bench_concrete():
    box(-0.9, -0.25, 0.0, -0.75, 0.25, 0.42, 'concrete', 'CONCRETE')
    box(0.75, -0.25, 0.0, 0.9, 0.25, 0.42, 'concrete', 'CONCRETE')
    for i in range(5):
        y = -0.22 + i * 0.11
        G.box(-1.0, y, 0.42, 1.0, y + 0.08, 0.46, 'oak')
    C.box(-1.0, -0.25, 0, 1.0, 0.25, 0.46, 'WOOD_SOLID_POLISHED')


def bench():
    prop('prop_bench_01a')


def bollard():
    G.cyl(0, 0, 0, 0.9, 0.09, 'steel', seg=10)
    G.cyl(0, 0, 0.78, 0.84, 0.095, 'led_white', seg=10, top=False)
    C.box(-0.09, -0.09, 0, 0.09, 0.09, 0.9, 'METAL_SOLID_MEDIUM')


def lamp_post(h=3.2):
    G.cyl(0, 0, 0, h, 0.05, 'steel', seg=8)
    G.box(-0.12, -0.12, h, 0.12, 0.12, h + 0.08, 'steel')
    G.box(-0.1, -0.1, h - 0.01, 0.1, 0.1, h, 'led_white')
    light(0, 0, h - 0.2, (1.0, 0.9, 0.75), 2.0, 7.0)


def flag_pole(h=7.0, mk='yellow'):
    G.cyl(0, 0, 0, h, 0.05, 'metal', seg=8)
    G.blob(0, 0, h + 0.05, 0.07, 0.07, 0.07, 'metal', seg=6, rings=4)
    G.box(0.05, -0.01, h - 1.3, 1.95, 0.01, h - 0.15, mk)
    C.box(-0.06, -0.06, 0, 0.06, 0.06, h, 'METAL_SOLID_MEDIUM')


# ================================================================== PRÉDIO
FG, CG, FU, CU, ROOF, PAR = 0.20, 4.30, 6.55, 10.0, 10.35, 11.0
XW = 8.0
Y0, Y1 = -26.0, 26.0
YT = -21.0          # fachada do 1º andar (terraço na frente)
COLS_Y = [-24.7, -14.9, -5.0, 4.8, 14.6, 24.4]   # pilares do toldo antigo (colisão do jogo) → viram colunas

# ---------- lajes e pisos
box(-XW, Y0, -0.15, XW, Y1, FG, {'+z': None, 'all': 'concrete'}, 'CONCRETE')
floor_q(-XW, Y0, XW, -2, FG, 'tile')                       # salão
floor_q(-1.4, -2, 1.4, Y1, FG, 'tile')                     # corredor
floor_q(-XW, -2, -1.4, 17, FG, 'tile')                   # contratos 1 e 2
floor_q(-XW, 17, -1.4, Y1, FG, 'bath')                     # sanitários
floor_q(1.4, -2, XW, 17, FG, 'tile')                       # vistoria e copa
floor_q(1.4, 17, XW, Y1, FG, 'tile')                      # depósito
# degrau/rampa de acesso na frente
G.face([(-3, Y0 - 1.2, 0.02), (3, Y0 - 1.2, 0.02), (3, Y0, FG), (-3, Y0, FG)], 'paver')
C.hexa([(-3, Y0 - 1.2, -0.1), (3, Y0 - 1.2, -0.1), (3, Y0, -0.1), (-3, Y0, -0.1), (-3, Y0 - 1.2, 0.02), (3, Y0 - 1.2, 0.02), (3, Y0, FG), (-3, Y0, FG)], 'CONCRETE')
for sx in (-1, 1):
    G.box(sx * 3, Y0 - 1.2, -0.1, sx * 3 + sx * 0.01, Y0, FG, 'concrete')

# entreforro (esconde a cobertura antiga) e piso do 1º andar
box(-XW, Y0, CG, XW, Y1, FU, {'-z': 'ceiling', '+z': None, 'all': 'dark'}, 'CONCRETE')
floor_q(-XW, Y0, XW, YT, FU, 'paver')                      # terraço
floor_q(-XW, YT, XW, -6, FU, 'tile')                       # lounge/café
floor_q(-1.4, -6, 1.4, Y1, FU, 'tile')                     # corredor
floor_q(-XW, -6, -1.4, 16, FU, 'tile')                   # diretoria, reunião
floor_q(-XW, 16, -1.4, Y1, FU, 'bath')                     # sanitário
floor_q(1.4, -6, XW, 6, FU, 'tile')                      # sala VIP
floor_q(1.4, 6, XW, 16, FU, 'tile')                        # descanso
floor_q(1.4, 16, XW, Y1, FU, 'tile')                     # arquivo
# faixas de LED no entreforro (fachadas)
for sx in (-1, 1):
    G.box(sx * XW, Y0, CG + 0.12, sx * (XW + 0.03), Y1, CG + 0.18, 'led_yellow')
G.box(-XW, Y0 - 0.03, CG + 0.12, XW, Y0, CG + 0.18, 'led_yellow')

# forro e cobertura do 1º andar
box(-XW, YT, CU, XW, Y1, ROOF, {'-z': 'ceiling', '+z': 'roof', 'all': 'dark'}, 'CONCRETE')
for sx in (-1, 1):
    box(sx * XW - (0.25 if sx > 0 else 0), YT, ROOF, sx * XW + (0.25 if sx < 0 else 0), Y1, PAR, 'dark', 'CONCRETE')
box(-XW, Y1 - 0.25, ROOF, XW, Y1, PAR, 'dark', 'CONCRETE')
# casas de máquinas no telhado
box(-5, 12, ROOF, -1, 18, ROOF + 1.4, 'metal', 'METAL_SOLID_MEDIUM')
box(2, 14, ROOF, 5.5, 20, ROOF + 1.1, 'metal', 'METAL_SOLID_MEDIUM')
for i in range(3):
    G.cyl(3.75, 15 + i * 1.8, ROOF + 1.1, ROOF + 1.2, 0.6, 'steel', seg=16)

# ---------- colunas (envolvem os pilares do toldo antigo)
for cy in COLS_Y:
    for cx in (-4.9, 4.9):
        rbox(cx - 0.3, cy - 0.3, FG, cx + 0.3, cy + 0.3, CG, 'plaster', 'CONCRETE', r=0.06, seg=5)
        if cy < -2:
            G.box(cx - 0.32, cy - 0.32, FG, cx + 0.32, cy + 0.32, FG + 0.1, 'steel')
            G.box(cx - 0.31, cy - 0.31, CG - 0.12, cx + 0.31, cy + 0.31, CG - 0.06, 'led_yellow')

# ---------- paredes externas do térreo
EXT, INT = 'concrete', 'plaster'
win_lobby = [(-25.4, -21.4, 0.7, 3.9), (-20.4, -16.4, 0.7, 3.9), (-15.4, -11.4, 0.7, 3.9), (-10.4, -6.4, 0.7, 3.9)]
wall_y(Y0, Y1, -XW + 0.15, FG, CG, 0.3, EXT, INT, win_lobby + [
    (1.0, 5.0, 1.0, 2.6), (10.5, 14.5, 1.0, 2.6), (18.2, 20.6, 1.9, 2.6), (22.6, 25.0, 1.9, 2.6)], oneway=(-1, -2.0))
wall_y(Y0, Y1, XW - 0.15, FG, CG, 0.3, INT, EXT, [
    (-25.4, -21.4, 0.7, 3.9), (-20.4, -16.4, 0.7, 3.9), (-15.4, -12.0, 0.7, 3.9), (-11.6, -9.2, FG, FG + DH),
    (-8.8, -4.4, 0.7, 3.9), (0.0, 3.0, 1.0, 2.6), (4.1, 5.28, FG, FG + DH), (10.5, 14.5, 1.0, 2.6), (19.0, 22.0, 1.9, 2.6)], oneway=(1, -2.0))
wall_x(-XW, XW, Y1 - 0.15, FG, CG, 0.3, INT, EXT)
curtain_x(-XW, XW, Y0 + 0.1, FG, CG, door=(-1.6, 1.6, 2.9))
# porta lateral (salão → estacionamento) e porta da vistoria: batentes
door_frame_y(XW - 0.15, -11.6, -9.2, FG, h=DH, t=0.3)
door_frame_y(XW - 0.15, 4.1, 5.28, FG, h=DH, t=0.3)
door_y(XW - 0.15, -11.6, -9.2, FG, double=True)
door_y(XW - 0.15, 4.1, 5.28, FG)
G.box(XW, -11.8, 2.75, XW + 1.4, -9.0, 2.85, 'steel')            # marquise da porta lateral
G.box(XW, 3.8, 2.55, XW + 1.2, 5.6, 2.65, 'steel')
G.box(XW + 0.01, -11.8, 2.72, XW + 1.4, -9.0, 2.75, 'led_white')

# ---------- paredes internas do térreo
wall_x(-XW + 0.3, XW - 0.3, -2.0, FG, CG, 0.2, 'walnut', INT, [(-1.4, 1.4, FG, FG + 2.8)], glass=False)
wall_y(-2.0, Y1 - 0.3, -1.4, FG, CG, 0.15, INT, INT, [
    (1.5, 2.68, FG, FG + DH), (3.2, 7.5, 1.0, 2.4), (11.0, 12.18, FG, FG + DH), (12.7, 16.3, 1.0, 2.4), (18.0, 19.18, FG, FG + DH), (21.9, 23.08, FG, FG + DH)], oneway=(1, -99))
wall_y(-2.0, Y1 - 0.3, 1.4, FG, CG, 0.15, INT, INT, [(1.5, 2.68, FG, FG + DH), (11.0, 12.18, FG, FG + DH), (18.0, 19.18, FG, FG + DH)])
for y in (8.5, 17.0):
    wall_x(-XW + 0.3, -1.475, y, FG, CG, 0.15, INT, INT)
    wall_x(1.475, XW - 0.3, y, FG, CG, 0.15, INT, INT)
wall_x(-XW + 0.3, -1.475, 21.5, FG, CG, 0.15, 'bath', 'bath')
for y0, y1, plate in ((1.5, 2.68, 'CONTRATOS 1'), (11.0, 12.18, 'CONTRATOS 2'), (18.0, 19.18, 'SANITÁRIO MASC.'), (21.9, 23.08, 'SANITÁRIO FEM.')):
    door_frame_y(-1.4, y0, y1, FG, h=DH, t=0.15, plate=plate, facing=1)
    door_y(-1.4, y0, y1, FG)
for y0, y1, plate in ((1.5, 2.68, 'VISTORIA E CHAVES'), (11.0, 12.18, 'COPA'), (18.0, 19.18, 'DEPÓSITO')):
    door_frame_y(1.4, y0, y1, FG, h=DH, t=0.15, plate=plate, facing=-1)
    door_y(1.4, y0, y1, FG)
door_frame_x(-2.0, -1.4, 1.4, FG, h=2.8, t=0.2)

# poço do elevador (atravessa os dois andares)
box(-1.4, 23.6, FG, 1.4, Y1 - 0.3, CU, {'-y': 'metal', 'all': 'plaster'}, 'METAL_SOLID_MEDIUM')
for fz in (FG, FU):
    G.box(-0.7, 23.55, fz, 0.7, 23.6, fz + 2.3, 'steel')
    G.box(-0.005, 23.54, fz, 0.005, 23.55, fz + 2.3, 'black')
    G.box(-0.8, 23.5, fz + 2.3, 0.8, 23.6, fz + 2.45, 'dark')
    G.box(0.85, 23.58, fz + 1.0, 1.0, 23.6, fz + 1.3, 'dark')
    G.box(0.89, 23.575, fz + 1.08, 0.96, 23.58, fz + 1.22, 'led_yellow')
    text('ELEVADOR', 0, 23.49, fz + 2.32, 0.1, 'sign_white', depth=0.003)

# ---------- SALÃO (térreo, frente)
ceil_q(-XW + 0.3, Y0 + 0.2, XW - 0.3, Y1 - 0.3, CG - 0.0)
ceiling_panels(-6.5, -25, 6.5, -3, CG, 4, 6)
for lx, ly in ((-3.5, -21), (3.5, -21), (-3.5, -13), (3.5, -13), (0, -8), (-6.2, -17), (6.2, -17), (0, -4)):
    light(lx, ly, CG - 0.3, (1.0, 0.94, 0.85), 4.0, 10.0)

# pódio do carro em exposição (o carro é colocado pelo script do cliente)
G.cyl(0, -16.5, FG, FG + 0.22, 2.9, 'dark', seg=40)
G.cyl(0, -16.5, FG + 0.06, FG + 0.1, 2.92, 'led_yellow', seg=40, top=False)
G.cyl(0, -16.5, FG + 0.22, FG + 0.225, 2.6, 'tile', seg=40)
C.cyl(0, -16.5, FG, FG + 0.225, 2.9, 'MARBLE', seg=16, bottom=True)
light(0, -16.5, CG - 0.2, (1.0, 0.97, 0.9), 6.0, 7.0)
with at(7.3, -15.9, FG, -90):
    kiosk()

# balcão de atendimento
# (duas metades: o vão de 2,4 m no meio leva ao corredor, sem passar por trás do balcão)
with at(0, -6.0, FG):
    for sx, word in ((-1, 'LOCADORA'), (1, 'CAPITAL')):
        a, b = sorted((sx * 1.2, sx * 4.2))
        rbox(a, -0.45, 0, b, 0.45, 1.05, 'oak', 'WOOD_SOLID_POLISHED', r=0.04, seg=4)
        rbox(a - 0.1, -0.55, 1.05, b + 0.1, 0.5, 1.1, 'white', r=0.02)
        G.box(a, -0.46, 0.04, b, -0.45, 0.1, 'led_yellow')
        text(word, (a + b) / 2, -0.47, 0.45, 0.24, 'sign_yellow', depth=0.008)
        rbox(a + 0.1, 0.45, 0.72, b - 0.1, 1.1, 0.76, 'oak', r=0.012)          # bancada de trabalho
        C.box(a + 0.1, 0.45, 0.72, b - 0.1, 1.1, 0.76, 'WOOD_SOLID_POLISHED')
        with at(0, 0, 0.76):
            workstation(sx * 2.7, 0.75, 180)
        if sx > 0:                       # do lado oeste fica a atendente do spc_rental (Points.clerk)
            with at(sx * 2.7, 1.55, 0, 0):
                office_chair()
    G.box(-3.9, -0.5, 1.1, -3.5, -0.2, 1.12, 'art1')
# parede de destaque atrás do balcão
text('LOCADORA', 0, -2.12, 3.25, 0.55, 'black', depth=0.03)
text('CAPITAL', 0, -2.12, 2.85, 0.34, 'sign_yellow', depth=0.03)
G.box(-4.6, -2.13, 3.08, 4.6, -2.11, 3.12, 'led_yellow')
for sx in (-1, 1):
    with at(sx * 3.3, -2.1, FG + 1.3):
        tv(1.5, 0.85, 'screen' if sx < 0 else 'screen2')

# área de espera (lado oeste)
for sy in (-22.0, -12.0):
    with at(-6.9, sy, FG, 90):
        sofa(2.4)
    with at(-5.6, sy, FG, 90):
        coffee_table(1.1, 0.55)
    with at(-6.0, sy - 2.2, FG, 180):
        armchair()
    with at(-6.0, sy + 2.2, FG, 0):
        armchair()
    with at(0, 0, FG):
        rug(-6.0, sy)
    light(-6.5, sy, CG - 0.4, (1.0, 0.9, 0.75), 2.5, 6.0)
for py in (-25.0, -17.2, -8.0, -3.0):
    with at(-7.05, py, FG):
        plant_tall(1.8 + (py % 3) * 0.1)
# lado leste: totem de informações, folhetos, TV e plantas
with at(6.7, -24.8, FG):
    plant_tall(2.0)
with at(6.8, -3.0, FG):
    plant_tall(1.7)
with at(6.4, -13.0, FG, 90):
    bench()
with at(-2.4, -25.3, FG):
    plant_small()
with at(2.4, -25.3, FG):
    plant_small()
# tapete de entrada
G.box(-1.5, -25.85, FG, 1.5, -23.8, FG + 0.012, 'black')

# ---------- CONTRATOS 1 e 2 (oeste)
for ry0, ry1, art in ((-2.0, 8.5, 'art2'), (8.5, 17.0, 'art1')):
    cy = (ry0 + ry1) / 2
    with at(-4.0, cy + 0.6, FG):
        with at(0.2, 0, 0, 180):
            desk()
        G.box(0.6, -0.25, DESK_TOP, 0.9, 0.05, DESK_TOP + 0.01, 'white')     # contrato
        for sx in (-0.5, 0.6):
            with at(sx, -1.0, 0, 180):
                chair('leather')
        with at(0.2, 1.05, 0, 0):
            office_chair()
    with at(-7.68, ry1 - 1.6, FG + 1.5, 90):     # parede cheia (a janela fica no meio da sala)
        frame(1.3, 1.2, art)
    with at(-7.05, ry0 + 0.6, FG):
        plant_tall(1.6)
    with at(-2.9, ry1 - 0.4, FG, 0):
        filing_cabinet()
    ceiling_panels(-7.0, ry0 + 1, -2.0, ry1 - 1, CG, 2, 2)
    light(-4.5, cy, CG - 0.3, (1.0, 0.94, 0.85), 3.0, 7.0)
    with at(0, 0, FG):
        rug(-4.3, cy - 1.35)          # longe do pilar (x -4,9)

# ---------- sanitários do térreo (cabines na parede externa, pias na parede do corredor)
for ry0, ry1, sink_y, extras in ((17.0, 21.5, 20.45, 0), (21.5, Y1 - 0.3, 24.0, -1)):
    for i in range(2):
        with at(-7.68, ry0 + 0.9 + i * 1.55, FG, 90):
            stall()
    with at(-1.8, sink_y, FG, -90):
        sink_counter(1.8, extras)
    if ry1 <= 21.5:                       # masculino: 3 mictórios na parede do fundo, papel-toalha e lixeira
        with at(-5.6, ry1 - 0.075, FG):
            urinal_row(3)
        with at(-2.5, ry1 - 0.075, FG):
            prop('prop_handdry_01', 0, back_y('prop_handdry_01'), 1.15)
            prop('hei_heist_kit_bin_01', 0, -0.3)
    ceiling_panels(-7.0, ry0 + 0.5, -2.0, ry1 - 0.5, CG, 2, 1)
    light(-4.5, (ry0 + ry1) / 2, CG - 0.3, (0.95, 0.97, 1.0), 2.5, 6.0)

# ---------- VISTORIA E CHAVES (leste, com porta para o estacionamento)
with at(4.5, 1.2, FG, 180):
    desk(1.8, 0.8, 2)
with at(4.5, 2.2, FG, 0):
    office_chair()
with at(4.2, -0.2, FG, 180):
    chair('leather')
with at(7.68, 6.8, FG + 0.4, -90):
    G.box(-1.3, -0.12, 0, 1.3, 0, 1.8, 'dark'); C.box(-1.3, -0.12, 0, 1.3, 0, 1.8, 'METAL_SOLID_MEDIUM')
    G.quad_uv([(-1.25, -0.125, 0.05), (1.25, -0.125, 0.05), (1.25, -0.125, 1.75), (-1.25, -0.125, 1.75)], 'keys')
    text('CHAVES', 0, -0.13, 1.85, 0.14, 'sign_yellow', depth=0.004)
with at(2.2, 7.6, FG):
    tires(4)
for cx in (6.2, 6.7, 7.2):
    with at(cx, -1.3, FG):
        cone()
with at(1.55, 4.8, FG + 1.2, 90):
    frame(1.6, 1.0, 'board')
ceiling_panels(2.0, -1.5, 7.2, 8.0, CG, 2, 3)
light(4.6, 3.2, CG - 0.3, (1.0, 0.96, 0.9), 3.0, 8.0)

# ---------- COPA (leste)
with at(4.6, 16.6, FG, 0):
    kitchen(3.4)
with at(7.2, 15.9, FG, -90):
    fridge()
with at(4.5, 11.8, FG):
    round_table(0.55)
    for a in range(4):
        with at(0.85 * math.cos(a * math.pi / 2), 0.85 * math.sin(a * math.pi / 2), 0, a * 90 - 90):
            chair('fabric')
with at(2.0, 9.2, FG):
    water_cooler()
with at(7.68, 9.55, FG + 1.5, -90):
    frame(1.4, 0.9, 'art2')
pendant(4.5, 11.8, CG, 1.4)
light(4.5, 12.5, CG - 0.3, (1.0, 0.9, 0.75), 3.0, 7.0)
ceiling_panels(2.0, 9.0, 7.2, 16.5, CG, 2, 2)

# ---------- DEPÓSITO (leste)
with at(7.4, 21.5, FG, -90):
    shelf_unit(4.0, 2.2, 0.5)
with at(4.2, Y1 - 0.62, FG, 0):
    shelf_unit(2.6, 2.2, 0.5)
with at(2.2, 19.6, FG):
    tires(4)
with at(3.0, 18.0, FG):
    cone()
light(4.5, 21.5, CG - 0.3, (1.0, 0.98, 0.95), 2.5, 7.0)
ceiling_panels(2.0, 17.5, 7.2, 25.5, CG, 2, 2)

# corredor do térreo
ceiling_panels(-1.0, -1.0, 1.0, 23.0, CG, 1, 6, w=0.3, d=1.2)
for ly in (2.0, 12.0, 20.0):
    light(0, ly, CG - 0.3, (1.0, 0.94, 0.85), 2.5, 7.0)
for fy, mk in ((5.0, 'art1'), (14.0, 'art3')):
    with at(1.32, fy, FG + 1.4, -90):
        frame(1.2, 0.8, mk)

# ================================================================== 1º ANDAR
# fachada da frente (vidro) e paredes externas
curtain_x(-XW, XW, YT, FU, CU, door=(-1.6, 1.6, 2.8))
win_u = (7.2, 9.5)
wall_y(YT, Y1, -XW + 0.15, FU, CU, 0.3, EXT, INT, [
    (-20.4, -16.4, *win_u), (-15.4, -11.4, *win_u), (-10.4, -6.6, *win_u), (-4.5, 4.5, *win_u), (7.5, 14.5, *win_u), (18.5, 20.5, 8.6, 9.5)], oneway=(-1, -6.0))
wall_y(YT, Y1, XW - 0.15, FU, CU, 0.3, INT, EXT, [
    (-20.4, -16.4, *win_u), (-15.4, -11.4, *win_u), (-10.4, -6.6, *win_u), (-4.5, 4.5, *win_u), (7.5, 14.5, *win_u), (18.0, 24.0, 8.3, 9.5)], oneway=(1, -6.0))
wall_x(-XW, XW, Y1 - 0.15, FU, CU, 0.3, INT, EXT)
# terraço: guarda-corpos (abertura central para a passarela)
rail_x(-XW + 0.1, -2.0, Y0 + 0.08, FU)
rail_x(2.0, XW - 0.1, Y0 + 0.08, FU)
rail_y(Y0 + 0.08, YT, -XW + 0.08, FU)
rail_y(Y0 + 0.08, YT, XW - 0.08, FU)
for sx in (-1, 1):
    rbox(sx * 7.75 - 0.15, Y0 + 0.1, FU, sx * 7.75 + 0.15, Y0 + 0.4, CU, 'white', 'CONCRETE', r=0.04)     # pilares da marquise
    with at(sx * 5.2, -23.6, FU):
        round_table(0.4)
        for a in (0, 180):
            with at(0.7 * math.cos(math.radians(a)), 0, 0, a - 90):
                chair('fabric')
    with at(sx * 7.05, -21.6, FU):
        plant_tall(1.7)
    with at(sx * 3.0, -21.75, FU):
        planter()

# paredes internas do 1º andar
wall_x(-XW + 0.3, XW - 0.3, -6.0, FU, CU, 0.2, 'walnut', INT, [(-1.4, 1.4, FU, 2.8 + FU)], glass=False)
wall_y(-6.0, Y1 - 0.3, -1.4, FU, CU, 0.15, INT, INT, [(-2.0, -0.82, FU, FU + DH), (8.0, 9.18, FU, FU + DH), (18.0, 19.18, FU, FU + DH), (9.6, 15.4, FU + 0.9, FU + 2.4)], oneway=(1, -99))
wall_y(-6.0, Y1 - 0.3, 1.4, FU, CU, 0.15, INT, INT, [(-2.0, -0.82, FU, FU + DH), (8.0, 9.18, FU, FU + DH), (18.0, 19.18, FU, FU + DH)])
for y in (6.0, 16.0):
    wall_x(-XW + 0.3, -1.475, y, FU, CU, 0.15, INT, INT)
    wall_x(1.475, XW - 0.3, y, FU, CU, 0.15, INT, INT)
for y0, y1, plate in ((-2.0, -0.82, 'DIRETORIA'), (8.0, 9.18, 'SALA DE REUNIÃO'), (18.0, 19.18, 'SANITÁRIOS')):
    door_frame_y(-1.4, y0, y1, FU, h=DH, t=0.15, plate=plate, facing=1)
    door_y(-1.4, y0, y1, FU)
for y0, y1, plate in ((-2.0, -0.82, 'SALA VIP'), (8.0, 9.18, 'DESCANSO'), (18.0, 19.18, 'ARQUIVO')):
    door_frame_y(1.4, y0, y1, FU, h=DH, t=0.15, plate=plate, facing=-1)
    door_y(1.4, y0, y1, FU)
door_frame_x(-6.0, -1.4, 1.4, FU, h=2.8, t=0.2)
ceil_q(-XW + 0.3, YT + 0.1, XW - 0.3, Y1 - 0.3, CU)

# ---------- LOUNGE / CAFÉ
with at(5.4, -9.0, FU):           # balcão do café
    rbox(-2.0, -0.4, 0, 2.0, 0.4, 1.08, 'oak', 'WOOD_SOLID_POLISHED', r=0.04, seg=4)
    rbox(-2.1, -0.5, 1.08, 2.1, 0.45, 1.13, 'dark', r=0.02)
    G.box(-2.0, -0.41, 0.05, 2.0, -0.4, 0.1, 'led_yellow')
    text('CAFÉ', 0, -0.42, 0.5, 0.3, 'sign_yellow', depth=0.008)
    prop('ex_mp_h_acc_coffeemachine_01', -0.65, 0.0, 1.13)
    G.box(0.4, -0.25, 1.13, 1.2, 0.25, 1.5, 'glass')                # vitrine de doces
    for i in range(3):
        G.blob(0.55 + i * 0.25, 0, 1.2, 0.08, 0.08, 0.05, 'orange', seg=8, rings=3)
    for sx in (-1.4, -0.5, 0.5, 1.4):
        prop('prop_bar_stool_01', sx, -0.85)
G.box(4.0, -6.12, FU + 1.2, 7.4, -6.1, FU + 2.3, 'dark')            # menu
G.quad_uv([(4.1, -6.125, FU + 1.25), (7.3, -6.125, FU + 1.25), (7.3, -6.125, FU + 2.25), (4.1, -6.125, FU + 2.25)], 'menu')
for tx, ty in ((-5.2, -18.0), (-5.2, -13.2), (-1.6, -16.0), (1.8, -12.0), (5.2, -16.5)):
    with at(tx, ty, FU):
        round_table(0.42)
        for a in (0, 120, 240):
            with at(0.75 * math.cos(math.radians(a)), 0.75 * math.sin(math.radians(a)), 0, a - 90):
                chair('fabric' if a else 'leather')
    pendant(tx, ty, CU, 1.3, 'yellow')
with at(-6.8, -8.6, FU, 90):
    sofa(2.6, 0.9, 'leather')
with at(-5.3, -8.6, FU, 90):
    coffee_table(1.2, 0.6)
for px, py in ((-7.05, -20.2), (7.05, -20.2), (-7.05, -6.75), (2.05, -6.75)):
    with at(px, py, FU):
        plant_tall(1.6)
for lx, ly in ((-4.0, -17.0), (4.0, -17.0), (0, -10.0), (-5.0, -9.0), (5.0, -9.5)):
    light(lx, ly, CU - 0.4, (1.0, 0.9, 0.75), 3.5, 9.0)
text('LOUNGE CAPITAL', 0, -6.12, FU + 2.95, 0.3, 'sign_yellow', depth=0.02)
with at(-XW + 0.3, -15.9, FU, 90):          # máquina de café: parede cheia entre duas janelas, longe do balcão
    prop('prop_vend_coffe_01', 0, back_y('prop_vend_coffe_01'))

# ---------- DIRETORIA (oeste)
with at(-4.6, 2.6, FU, 180):
    desk(2.0, 0.9, 2)
with at(-4.6, 3.7, FU, 0):
    office_chair('leather')
for sx in (-5.2, -4.0):
    with at(sx, 1.2, FU, 180):
        chair('leather')
with at(-6.0, 5.73, FU, 0):
    bookshelf(2.4, 2.2)
with at(-2.4, 5.5, FU, 0):
    safe_box()
with at(-7.0, -3.6, FU, 90):
    sofa(2.0, 0.85, 'leather')
with at(-5.6, -3.6, FU, 90):
    coffee_table(0.9, 0.5)
with at(-2.0, -5.4, FU):
    plant_tall(1.7)
with at(0, 0, FU):
    rug(-4.5, 1.9)
light(-4.6, 0.0, CU - 0.4, (1.0, 0.9, 0.75), 3.0, 8.0)
ceiling_panels(-7.0, -5.0, -2.2, 5.0, CU, 2, 2)

# ---------- SALA DE REUNIÃO (oeste)
with at(-4.4, 11.0, FU):
    prop('ex_mp_h_din_table_04', 0, 0, 0, 90)
    for i in range(3):
        y = -1.2 + i * 1.2
        for sx in (-1, 1):
            with at(sx * 1.35, y, 0, -90 * sx):
                office_chair()
with at(-4.4, 15.92, FU + 1.0, 0):
    tv(2.6, 1.45, 'screen')
with at(-2.0, 6.6, FU):
    plant_tall(1.5)
light(-4.4, 11.0, CU - 0.4, (1.0, 0.94, 0.85), 3.5, 8.0)
ceiling_panels(-6.8, 7.0, -2.0, 15.0, CU, 2, 3)

# ---------- SANITÁRIOS (1º andar, oeste)
for i in range(3):
    with at(-7.68, 16.9 + i * 1.55, FU, 90):
        stall()
with at(-1.8, 22.9, FU, -90):
    sink_counter(2.6)
light(-4.5, 20.5, CU - 0.4, (0.95, 0.97, 1.0), 2.5, 6.0)
ceiling_panels(-7.0, 16.5, -2.2, 25.2, CU, 2, 2)

# ---------- SALA VIP (leste)
with at(6.7, 0.0, FU, -90):
    sofa(2.8, 0.95, 'leather')
with at(5.0, 0.0, FU, 90):
    coffee_table(1.3, 0.6)
for sy in (-2.2, 2.2):
    with at(5.0, sy, FU, 180 if sy < 0 else 0):
        armchair('fabric')
with at(4.5, -5.89, FU + 1.2, 180):
    tv(2.2, 1.25, 'screen')
with at(2.0, 5.4, FU):
    plant_tall(1.8)
with at(7.2, 5.3, FU):
    water_cooler()
with at(0, 0, FU):
    rug(5.1, 0.0)
light(5.0, 0, CU - 0.4, (1.0, 0.9, 0.75), 3.0, 8.0)
ceiling_panels(2.2, -5.0, 7.2, 5.0, CU, 2, 2)
text('ATENDIMENTO VIP', 4.5, 5.9, FU + 2.6, 0.22, 'sign_yellow', depth=0.01)

# ---------- DESCANSO DOS FUNCIONÁRIOS (leste)
with at(5.2, 15.65, FU, 0):
    lockers(7)
with at(6.9, 9.6, FU, -90):
    sofa(2.2, 0.85, 'fabric')
with at(4.0, 10.6, FU):
    round_table(0.5)
    for a in (0, 180):
        with at(0.8 * math.cos(math.radians(a)), 0, 0, a - 90):
            chair('fabric2')
with at(2.0, 6.6, FU):
    water_cooler()
with at(4.5, 6.08, FU + 1.3, 180):
    tv(1.4, 0.8, 'screen2')
light(4.5, 11.0, CU - 0.4, (1.0, 0.92, 0.8), 2.5, 7.0)
ceiling_panels(2.2, 6.8, 7.2, 15.2, CU, 2, 2)

# ---------- ARQUIVO (leste)
for i in range(5):
    with at(2.4 + i * 0.62, 16.4, FU, 180):
        filing_cabinet()
with at(7.4, 21.0, FU, -90):
    shelf_unit(3.6, 2.2, 0.5)
with at(4.2, 21.5, FU, 0):
    desk(1.4, 0.7, 1)
with at(4.2, 20.6, FU, 180):
    office_chair()
light(4.5, 20.5, CU - 0.4, (1.0, 0.98, 0.95), 2.5, 7.0)
ceiling_panels(2.2, 16.6, 7.2, 25.2, CU, 2, 2)

# corredor do 1º andar
ceiling_panels(-1.0, -5.0, 1.0, 23.0, CU, 1, 6, w=0.3, d=1.2)
for ly in (0.0, 10.0, 19.0):
    light(0, ly, CU - 0.4, (1.0, 0.94, 0.85), 2.5, 7.0)
for fy, mk in ((3.0, 'art2'), (13.0, 'art1')):
    with at(1.32, fy, FU + 1.4, -90):
        frame(1.2, 0.8, mk)
with at(-0.8, 22.9, FU):
    plant_small()

# ================================================================== EXTERIOR
# marquise pontuda ("pontinha") — continua o telhado para a frente, sobre o terraço e a passarela
TIP = -36.5
prow = [(-XW - 0.4, YT), (-XW - 0.4, Y0 - 0.5), (0.0, TIP), (XW + 0.4, Y0 - 0.5), (XW + 0.4, YT)]
G.prism(prow, CU, ROOF, 'roof', mk_side='led_yellow', top=True, bottom=False)
G.face([(x, y, CU) for x, y in reversed(prow)], 'walnut')
C.prism(prow, CU, ROOF, 'CONCRETE')
for i in range(5):            # spots na parte de baixo
    t = (i + 1) / 6
    light(-6 + 12 * t, -24.0, CU - 0.2, (1.0, 0.9, 0.7), 3.0, 8.0)
light(0, -31.0, CU - 0.2, (1.0, 0.9, 0.7), 4.0, 9.0)
# (sem escoras: a ponta é em balanço, a passarela fica livre)
# mastro na ponta
G.cyl(0, TIP + 0.6, ROOF, ROOF + 4.5, 0.07, 'white', seg=10)
G.blob(0, TIP + 0.6, ROOF + 4.55, 0.14, 0.14, 0.14, 'led_yellow', seg=8, rings=5)
G.box(0.07, TIP + 0.59, ROOF + 2.6, 2.3, TIP + 0.61, ROOF + 4.3, 'yellow')
light(0, TIP + 0.6, ROOF + 4.3, (1.0, 0.85, 0.4), 2.0, 6.0)

# letreiro no telhado (as palavras deixam um vão para o mastro)
for sx, word, mk, size in ((-1, 'LOCADORA', 'sign_white', 1.25), (1, 'CAPITAL', 'sign_yellow', 1.25)):
    text(word, sx * 0.9, YT + 0.7, ROOF + 0.95, size, mk, depth=0.08, align='RIGHT' if sx < 0 else 'LEFT')
G.box(-7.6, YT + 0.65, ROOF, 7.6, YT + 0.9, ROOF + 0.9, 'dark')
for x in (-7.0, -3.5, 3.5, 7.0):
    G.box(x - 0.05, YT + 0.9, ROOF, x + 0.05, YT + 1.3, ROOF + 2.0, 'steel')
light(-4.0, YT - 2.5, ROOF + 0.5, (1.0, 1.0, 1.0), 2.0, 6.0)
light(4.0, YT - 2.5, ROOF + 0.5, (1.0, 1.0, 1.0), 2.0, 6.0)

# letreiros na faixa do entreforro (frente e laterais)
text('LOCADORA', -4.9, Y0 - 0.03, CG + 0.55, 0.85, 'sign_white', depth=0.05)
text('CAPITAL', 4.9, Y0 - 0.03, CG + 0.55, 0.85, 'sign_yellow', depth=0.05)
for sx in (-1, 1):
    text('LOCADORA CAPITAL', sx * (XW + 0.03), -6.0, CG + 0.6, 0.9, 'sign_white' if sx < 0 else 'sign_yellow',
         rz=-90 if sx < 0 else 90, depth=0.05)
    text('ALUGUEL DE VEÍCULOS', sx * (XW + 0.03), 13.0, CG + 0.75, 0.55, 'sign_white', rz=-90 if sx < 0 else 90, depth=0.04)

# ---------- passarela (praça de cima → terraço do 1º andar)
# O começo passa POR CIMA da floreira/meio-fio do jogo (y -52,4 a -50,3, topo z 6,89):
# rampa da praça até z 6,97, trecho plano sobre a floreira e rampa suave até o nível do terraço.
BY1 = Y0
BPROF = [(-54.6, 6.30), (-51.9, 6.97), (-50.1, 6.97), (-47.8, FU)]   # (y, z do piso)
BZ = 5.95                                                            # fundo da laje


def sloped_rail_y(ya, yb, x, za, zb, h=1.05):
    """Guarda-corpo de vidro ao longo de Y acompanhando a inclinação do piso."""
    G.hexa([(x - 0.01, ya, za + 0.08), (x + 0.01, ya, za + 0.08), (x + 0.01, yb, zb + 0.08), (x - 0.01, yb, zb + 0.08),
            (x - 0.01, ya, za + h - 0.1), (x + 0.01, ya, za + h - 0.1), (x + 0.01, yb, zb + h - 0.1), (x - 0.01, yb, zb + h - 0.1)], 'glass')
    G.hexa([(x - 0.04, ya, za + h - 0.04), (x + 0.04, ya, za + h - 0.04), (x + 0.04, yb, zb + h - 0.04), (x - 0.04, yb, zb + h - 0.04),
            (x - 0.04, ya, za + h + 0.02), (x + 0.04, ya, za + h + 0.02), (x + 0.04, yb, zb + h + 0.02), (x - 0.04, yb, zb + h + 0.02)], 'metal')
    for yy, zz in ((ya, za), (yb, zb)):
        G.box(x - 0.03, yy - 0.03, zz, x + 0.03, yy + 0.03, zz + h, 'metal')
    C.hexa([(x - 0.05, ya, za), (x + 0.05, ya, za), (x + 0.05, yb, zb), (x - 0.05, yb, zb),
            (x - 0.05, ya, za + h + 0.02), (x + 0.05, ya, za + h + 0.02), (x + 0.05, yb, zb + h + 0.02), (x - 0.05, yb, zb + h + 0.02)], 'GLASS_BULLETPROOF')


for (ya, za), (yb, zb) in zip(BPROF[:-1], BPROF[1:]):
    base = 6.0 if ya < -51 else BZ
    P = [(-2.0, ya, base), (2.0, ya, base), (2.0, yb, base), (-2.0, yb, base),
         (-2.0, ya, za), (2.0, ya, za), (2.0, yb, zb), (-2.0, yb, zb)]
    G.hexa(P, {'+z': 'paver', '-z': 'dark', 'all': 'dark'})
    C.hexa(P, 'CONCRETE')
YD = BPROF[-1][0]
box(-2.0, YD, BZ, 2.0, BY1, FU, {'+z': 'paver', '-z': 'dark', 'all': 'dark'}, 'CONCRETE')
for sx in (-1, 1):
    box(sx * 2.0, YD, 5.35, sx * 2.25, BY1, FU + 0.15, 'white', 'METAL_SOLID_MEDIUM')     # vigas laterais
    G.box(sx * 2.25, YD, 5.55, sx * 2.27, BY1, 5.62, 'led_yellow')
    # guarda-corpo acompanhando a rampa (com abertura onde a escada desce)
    for (ya, za), (yb, zb) in zip(BPROF[1:-1], BPROF[2:]):
        sloped_rail_y(ya, yb, sx * 1.95, za, zb)
    sloped_rail_y(BPROF[0][0] + 1.6, BPROF[1][0], sx * 1.95,
                  BPROF[0][1] + (BPROF[1][1] - BPROF[0][1]) * 1.6 / (BPROF[1][0] - BPROF[0][0]), BPROF[1][1])
    rail_y(YD, -33.2, sx * 1.95, FU)
    rail_y(-31.1, BY1, sx * 1.95, FU)
    for y in range(-46, -26, 6):
        with at(sx * 1.85, y, FU):
            G.box(-0.04, -0.04, 0, 0.04, 0.04, 0.7, 'steel')
            G.box(-0.05, -0.05, 0.7, 0.05, 0.05, 0.74, 'led_white')
    rbox(sx * 2.3 - 0.25, -34.25, 0.0, sx * 2.3 + 0.25, -33.75, 5.95, 'white', 'CONCRETE', r=0.05, seg=4)    # pilares na calçada
for y in (-48.0, -42.0, -38.0):
    light(0, y, FU + 2.5, (1.0, 0.9, 0.75), 2.0, 6.0)
G.box(-2.0, YD, 5.94, 2.0, BY1, 5.95, 'led_white', skip='+z')
# pórtico "BEM-VINDO" sobre o trecho plano (em cima da floreira)
ZW, YW = BPROF[1][1], -51.0
text('BEM-VINDO À CAPITAL', 0, YW - 0.05, ZW + 2.35, 0.22, 'sign_yellow', depth=0.01)
for sx in (-1, 1):
    box(sx * 1.9 - 0.075, YW - 0.075, ZW, sx * 1.9 + 0.075, YW + 0.075, ZW + 2.65, 'steel', 'METAL_SOLID_MEDIUM')
G.box(-1.9, YW - 0.04, ZW + 2.3, 1.9, YW + 0.04, ZW + 2.65, 'dark')


# ---------- escadarias dos dois lados (passarela → calçada)
def stair_flight(xa, xb, ya, yb, za, zb, n=16):
    """Degraus de xa (z=za) até xb (z=zb), largura de ya a yb; rampa de colisão por baixo."""
    for k in range(n):
        x0 = xa + (xb - xa) * k / n; x1 = xa + (xb - xa) * (k + 1) / n
        z = za + (zb - za) * (k + 1) / n
        G.box(min(x0, x1), ya, z - 0.06, max(x0, x1), yb, z, 'paver')
        G.box(min(x0, x1), ya, z, max(x0, x1), ya + 0.04, z + 0.002, 'led_white' if k % 4 == 0 else 'paver')
    if xa > xb: xa, xb, za, zb = xb, xa, zb, za     # mantém a ordem dos vértices (normais para fora)
    # longarinas
    for y in (ya - 0.05, yb + 0.05):
        G.hexa([(xa, y - 0.04, za - 0.4), (xb, y - 0.04, zb - 0.4), (xb, y + 0.04, zb - 0.4), (xa, y + 0.04, za - 0.4),
                (xa, y - 0.04, za), (xb, y - 0.04, zb), (xb, y + 0.04, zb), (xa, y + 0.04, za)], 'white')
    C.hexa([(xa, ya, za - 0.3), (xb, ya, zb - 0.3), (xb, yb, zb - 0.3), (xa, yb, za - 0.3),
            (xa, ya, za), (xb, ya, zb), (xb, yb, zb), (xa, yb, za)], 'CONCRETE')


def sloped_rail(xa, xb, y, za, zb, h=1.0):
    if xa > xb: xa, xb, za, zb = xb, xa, zb, za
    G.hexa([(xa, y - 0.01, za + 0.1), (xb, y - 0.01, zb + 0.1), (xb, y + 0.01, zb + 0.1), (xa, y + 0.01, za + 0.1),
            (xa, y - 0.01, za + h - 0.1), (xb, y - 0.01, zb + h - 0.1), (xb, y + 0.01, zb + h - 0.1), (xa, y + 0.01, za + h - 0.1)], 'glass')
    G.hexa([(xa, y - 0.04, za + h - 0.04), (xb, y - 0.04, zb + h - 0.04), (xb, y + 0.04, zb + h - 0.04), (xa, y + 0.04, za + h - 0.04),
            (xa, y - 0.04, za + h + 0.02), (xb, y - 0.04, zb + h + 0.02), (xb, y + 0.04, zb + h + 0.02), (xa, y + 0.04, za + h + 0.02)], 'metal')
    C.hexa([(xa, y - 0.05, za), (xb, y - 0.05, zb), (xb, y + 0.05, zb), (xa, y + 0.05, za),
            (xa, y - 0.05, za + h), (xb, y - 0.05, zb + h), (xb, y + 0.05, zb + h), (xa, y + 0.05, za + h)], 'GLASS_BULLETPROOF')


ZL = FU - 3.2      # patamar
LA = (-33.1, -31.2)    # lance de cima (encostado na passarela, lado da rua)
LB = (-31.1, -29.2)    # lance de baixo
for sx in (-1, 1):
    xa, xb, xl = sx * 2.25, sx * 6.6, sx * 8.4
    stair_flight(xa, xb, LA[0], LA[1], FU, ZL)
    stair_flight(xb, xa, LB[0], LB[1], ZL, 0.12)
    box(min(xb, xl), LA[0], ZL - 0.25, max(xb, xl), LB[1], ZL, {'+z': 'paver', 'all': 'white'}, 'CONCRETE')   # patamar
    box(sx * 7.5 - 0.2, -31.35, 0.0, sx * 7.5 + 0.2, -30.95, ZL - 0.25, 'white', 'CONCRETE')
    sloped_rail(xa, xb, LA[0] - 0.05, FU, ZL)                           # lado da rua
    sloped_rail(xb, xa, LB[1] + 0.05, ZL, 0.12)                         # lado do prédio
    # divisória branca entre os lances (do chão até 1 m acima do lance de cima)
    p0, p1 = (xa, FU + 1.0), (xb, ZL + 1.0)
    if xa > xb: p0, p1 = p1, p0
    D = [(p0[0], LA[1], 0.0), (p1[0], LA[1], 0.0), (p1[0], LB[0], 0.0), (p0[0], LB[0], 0.0),
         (p0[0], LA[1], p0[1]), (p1[0], LA[1], p1[1]), (p1[0], LB[0], p1[1]), (p0[0], LB[0], p0[1])]
    G.hexa(D, 'white'); C.hexa(D, 'CONCRETE')
    rail_y(LA[0] - 0.05, LB[1] + 0.05, xl - sx * 0.05, ZL)
    rail_x(min(xb, xl), max(xb, xl), LA[0] - 0.05, ZL)                  # patamar: lado da rua
    rail_x(min(xb, xl), max(xb, xl), LB[1] + 0.05, ZL)                  # patamar: lado do prédio
    box(min(xa, xb), LA[0] - 0.06, -0.35, max(xa, xb), LB[1] + 0.06, 0.12, {'+z': 'paver', 'all': 'white'}, 'CONCRETE')   # base
    box(xa - sx * 0.35, LA[0] - 0.06, -0.35, xa, LB[1] + 0.06, -0.05, {'+z': 'paver', 'all': 'white'}, 'CONCRETE')     # degrau
    light(sx * 6.0, -31.2, FU + 1.0, (1.0, 0.9, 0.75), 2.0, 6.0)

# ---------- área externa: floreiras, bancos, balizadores, bandeiras
# altura da calçada do jogo em cada floreira (lida pelo verify_locadora.py; a calçada não é plana)
PLANTER_Z = {(-1, 'f'): 0.07, (1, 'f'): 0.10, (-1, -24.0): 0.13, (-1, -16.0): 0.10, (-1, -3.5): 0.13,
             (1, -24.0): 0.20, (1, -16.0): 0.20, (1, -3.5): 0.20}
for sx in (-1, 1):
    with at(sx * 5.0, -27.6, PLANTER_Z[(sx, 'f')]):
        planter()
    for y in (-24.0, -16.0, -3.5):     # longe das portas laterais (folhas abrem para fora) e do banco
        with at(sx * (XW + 0.7), y, PLANTER_Z[(sx, y)], 90 * sx):
            planter()
    for i in range(4):
        with at(sx * (2.9 + i * 1.3), -34.6, 0.0):
            bollard()
    with at(sx * 9.2, -27.2, 0.0):
        flag_pole(7.5)
with at(XW + 1.5, -6.0, 0.13, 90):     # calçada do jogo fica 13 cm acima
    bench()

# ---------- estacionamento: totem de retirada
with at(20.8, -24.5, 0.0, 90):
    box(-0.9, -0.15, 0, 0.9, 0.15, 3.2, 'dark', 'METAL_SOLID_MEDIUM')
    G.box(-0.9, -0.16, 2.6, 0.9, 0.16, 3.2, 'yellow')
    for face, rz in ((-1, 0), (1, 180)):
        text('RETIRADA', 0, face * 0.17, 1.8, 0.32, 'sign_white', rz=rz, depth=0.01)
        text('DE VEÍCULOS', 0, face * 0.17, 1.4, 0.22, 'sign_white', rz=rz, depth=0.01)
        text('LOCADORA CAPITAL', 0, face * 0.17, 2.75, 0.2, 'black', rz=rz, depth=0.01)
    light(0, -0.8, 3.4, (1.0, 0.95, 0.85), 2.0, 6.0)

# ================================================================== MONTAGEM
G.fix_zfight()
print('FACES', len(G.F), 'VERTS', len(G.V), 'COL_FACES', len(C.F), 'LIGHTS', len(LIGHTS))
for k in sorted(set(G.M)): MATS[k] = make_material(k)
vis = G.to_object(NAME, MATS)
for mat in vis.data.materials:
    post_create_shader_update_object(vis, mat)

# lâmpadas (luzes do drawable)
from bl_ext.user_default.sollumz.sollumz_properties import LightType  # noqa: E402
light_objs = []
for i, (p, colr, inten, fall) in enumerate(LIGHTS):
    ld = bpy.data.lights.new(f'{NAME}_l{i}', 'POINT')
    ld.sollum_type = LightType.POINT
    ob = bpy.data.objects.new(f'{NAME}_l{i}', ld)
    ob.sollum_type = SollumType.LIGHT
    bpy.context.scene.collection.objects.link(ob)
    ob.location = p
    ld.color = colr
    lp = ld.light_properties
    lp.intensity = inten
    lp.falloff = fall
    if hasattr(lp, 'falloff_exponent'): lp.falloff_exponent = 8.0
    if hasattr(ld, 'time_flags'):
        for f in dir(ld.time_flags):
            if f.startswith('hour_'): setattr(ld.time_flags, f, True)
    light_objs.append(ob)
    if i == 0:
        print('LIGHTPROPS', [a for a in dir(lp) if not a.startswith('_') and not a.startswith('bl_')])

# colisão em coordenadas do mundo (ybn estático)
CM = {}
names = [m.name for m in collisionmats]
for k in sorted(set(C.M)):
    CM[k] = create_collision_material_from_index(names.index(k))
colobj = C.to_object(NAME + '_col', CM)
W = Matrix.Translation(ORIGIN) @ Matrix.Rotation(YAW, 4, 'Z')
colobj.data.transform(W)
colobj.data.update()

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, NAME + '.blend'))
print('SAVED_BLEND')

# ================================================================== EXPORTAÇÃO (ydr + ybn + ytyp + ymap, Gen9 e Gen8)
from pathlib import Path  # noqa: E402
BUILD = os.path.join(OUT, 'build'); os.makedirs(BUILD, exist_ok=True)


def export_selected(root):
    bpy.ops.object.select_all(action='DESELECT')
    for o in [root] + list(root.children_recursive): o.select_set(True)
    bpy.context.view_layer.objects.active = root
    r = bpy.ops.sollumz.export_assets(directory=BUILD + os.sep, direct_export=True, use_custom_settings=True,
                                      target_formats={'NATIVE'}, target_versions={'GEN8', 'GEN9'}, limit_to_selected=True)
    print('EXPORT', root.name, r)


# drawable
bpy.ops.object.select_all(action='DESELECT')
vis.select_set(True); bpy.context.view_layer.objects.active = vis
bpy.context.scene.auto_create_embedded_col = False
bpy.ops.sollumz.converttodrawable()
dr = next(o for o in bpy.data.objects if o.sollum_type == SollumType.DRAWABLE)
dr.name = NAME
for lo in light_objs: lo.parent = dr
if hasattr(dr, 'drawable_properties'):
    dp = dr.drawable_properties
    for attr, val in (('lod_dist_high', 450.0), ('lod_dist_med', 450.0), ('lod_dist_low', 450.0), ('lod_dist_vlow', 450.0)):
        if hasattr(dp, attr): setattr(dp, attr, val)
export_selected(dr)

# colisão estática
comp = convert_objs_to_single_composite([colobj], SollumType.BOUND_GEOMETRYBVH, 'General (Default)')
comp.name = NAME + '_col'
export_selected(comp)

# ytyp + ymap
from szio.gta5 import (AssetMapTypes, Archetype, ArchetypeType, ArchetypeAssetType, AssetMapData, Entity,  # noqa: E402
                       EntityFlags, EntityLodLevel, EntityPriorityLevel, MapContentFlags, MapFlags, save_asset,
                       AssetTarget, AssetFormat, AssetVersion)
xs = [v[0] for v in G.V]; ys = [v[1] for v in G.V]; zs = [v[2] for v in G.V]
bmin = Vector((min(xs), min(ys), min(zs))); bmax = Vector((max(xs), max(ys), max(zs)))
center = (bmin + bmax) / 2; radius = (bmax - bmin).length / 2
LOD = 450.0
arch = Archetype(name=NAME, type=ArchetypeType.BASE, flags=0, lod_dist=LOD, special_attribute=0, hd_texture_dist=150.0,
                 texture_dictionary=NAME, clip_dictionary='', drawable_dictionary='', physics_dictionary='',
                 bb_min=bmin, bb_max=bmax, bs_center=center, bs_radius=radius, asset_name=NAME,
                 asset_type=ArchetypeAssetType.DRAWABLE, extensions=[])
targets = [AssetTarget(AssetFormat.NATIVE, AssetVersion.GEN9), AssetTarget(AssetFormat.NATIVE, AssetVersion.GEN8)]
save_asset(AssetMapTypes(name=NAME, archetypes=[arch]), targets, Path(BUILD), NAME)
from szio.gta5 import AssetTextureDictionary, EmbeddedTexture  # noqa: E402
from szio.types import DataSource  # noqa: E402
_tx = {}
for _k in SCREEN_TXD:
    _n = f'{NAME}_{_k}'; _im = bpy.data.images[_n]
    _tx[_n] = EmbeddedTexture(_n, _im.size[0], _im.size[1], DataSource.create(Path(os.path.join(TEXDIR, _n + '.dds')), _n + '.dds'))
save_asset(AssetTextureDictionary(textures=_tx), targets, Path(BUILD), NAME)
qrot = Quaternion((0, 0, 1), YAW).conjugated()          # ymap guarda a rotação conjugada
ent = Entity(archetype_name=NAME, position=ORIGIN.copy(), rotation=qrot, scale_xy=1.0, scale_z=1.0,
             flags=EntityFlags.CAST_STATIC_SHADOWS | EntityFlags.CAST_DYNAMIC_SHADOWS, guid=0x5C10CA01, parent_index=-1,
             lod_dist=LOD, child_lod_dist=0.0, lod_level=EntityLodLevel.ORPHANHD, priority_level=EntityPriorityLevel.REQUIRED,
             num_children=0, ambient_occlusion_multiplier=255, artificial_ambient_occlusion=255, tint_value=0, extensions=[])
W3 = Matrix.Translation(ORIGIN) @ Matrix.Rotation(YAW, 4, 'Z')
corners = [W3 @ Vector((x, y, z)) for x in (bmin.x, bmax.x) for y in (bmin.y, bmax.y) for z in (bmin.z, bmax.z)]
# props do próprio GTA (móveis, portas, monitores): entidades soltas, com a colisão/física do jogo
ents = [ent]
for i, (pname, lp, lyaw) in enumerate(PROPS):
    wp = W3 @ lp
    ents.append(Entity(archetype_name=pname, position=wp, rotation=Quaternion((0, 0, 1), YAW + lyaw).conjugated(),
                       scale_xy=1.0, scale_z=1.0, flags=EntityFlags.CAST_STATIC_SHADOWS | EntityFlags.CAST_DYNAMIC_SHADOWS,
                       guid=0x5C1D0000 + i, parent_index=-1, lod_dist=120.0, child_lod_dist=0.0,
                       lod_level=EntityLodLevel.ORPHANHD, priority_level=EntityPriorityLevel.REQUIRED, num_children=0,
                       ambient_occlusion_multiplier=255, artificial_ambient_occlusion=255, tint_value=0, extensions=[]))
    corners.append(wp)
print('PROPS', len(PROPS))
import json  # noqa: E402  (planta de conferência: props + paredes de colisão, coordenadas locais)
with open(os.path.join(OUT, 'props.json'), 'w') as fh:
    json.dump({'props': [(n, list(v), math.degrees(y)) for n, v, y in PROPS], 'bb': GP.BB,
               'col': [[C.V[i] for i in f] for f in C.F]}, fh)
# posições "oficiais" dos props (o cliente prende cada um no lugar: ninguém derruba bebedouro, cadeira...)
FREE = ('apa_p_mp_door_04', 'ch_prop_ch_toilet_door_beam')        # portas continuam abrindo
_lua = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'game', 'resources', '[spc-maps]',
                    'spc_locadora', 'client', 'props_data.lua')
with open(_lua, 'w', encoding='utf-8', newline='\n') as fh:
    fh.write('-- GERADO por tools/mapgen/locadora.py — não editar à mão.\n')
    fh.write('-- Props do GTA colocados no ymap do prédio: modelo, posição no mundo e heading. Portas ficam de fora.\n')
    fh.write('SPCLocadoraProps = {\n')
    for n, lp, lyaw in PROPS:
        if n in FREE: continue
        wp = W3 @ lp
        fh.write("    { '%s', %.3f, %.3f, %.3f, %.2f },\n" % (n, wp.x, wp.y, wp.z, math.degrees(YAW + lyaw) % 360.0))
    fh.write('}\n')
emin = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
emax = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
smin = emin - Vector((LOD, LOD, LOD)); smax = emax + Vector((LOD, LOD, LOD))
ymap = AssetMapData(name=NAME, parent_name='', flags=MapFlags(0), content_flags=MapContentFlags.HAS_ENTITIES_HD,
                    streaming_extents=(smin, smax), entities_extents=(emin, emax), entities=ents)
save_asset(ymap, targets, Path(BUILD), NAME)
for r, d, f in os.walk(BUILD):
    for x in f: print('OUTFILE', os.path.join(r, x), os.path.getsize(os.path.join(r, x)))
print('ALL_DONE')
