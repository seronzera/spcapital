# Conferência automática do prédio da locadora ANTES de mandar para o jogo.
# Monta o prédio gerado + os props do GTA + o pedaço do aeroporto (arquivos do próprio jogo, só leitura local)
# e procura os erros que o dono já achou em jogo: coisa atravessando a passagem, buraco/degrau no piso,
# móvel dentro da parede, móvel flutuando/afundado, móvel em cima de móvel, porta que não abre,
# vaga de carro ocupada. Depois tira fotos de vários pontos.
#
# Uso (Blender 5.2 portátil + Sollumz):
#   blender -b --python tools/mapgen/verify_locadora.py -- <pasta_saida_do_gerador> <pasta_scan> [--no-render]
#   <pasta_scan> = onde ficam archetypes.tsv, ytyps.txt, area/area.blend e props/*.ydr|yft (tools/scan, fora do git)
import bpy, addon_utils, json, math, os, re, sys
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree

ARGS = sys.argv[sys.argv.index('--') + 1:]
OUT, SCAN = os.path.abspath(ARGS[0]), os.path.abspath(ARGS[1])
RENDER = '--no-render' not in ARGS
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
GAME = r'C:/Program Files (x86)/Steam/steamapps/common/Grand Theft Auto V Enhanced'
sys.path.insert(0, HERE)
import gta_props as GP  # noqa: E402

ORIGIN = Vector((-1004.43, -2674.83, 12.78)); YAW = math.radians(-30.0)
W3 = Matrix.Translation(ORIGIN) @ Matrix.Rotation(YAW, 4, 'Z'); W3i = W3.inverted()
FG, CG, FU, CU = 0.20, 4.30, 6.55, 10.0
LA, LB, ZL = (-33.1, -31.2), (-31.1, -29.2), FU - 3.2
REPORT = []


def rep(kind, msg):
    REPORT.append((kind, msg)); print('CHECK', kind, msg)


def L(v):
    """mundo → local do prédio (para o relatório)."""
    p = W3i @ Vector(v); return '(%.1f, %.1f, %.2f)' % (p.x, p.y, p.z)


# ------------------------------------------------------------------ cena: aeroporto + prédio + props
bpy.ops.wm.open_mainfile(filepath=os.path.join(SCAN, 'area', 'area.blend'))
addon_utils.enable('bl_ext.user_default.sollumz', default_set=True)
from szio import VPath                     # noqa: E402
from szio.gta5 import try_load_asset       # noqa: E402

core = open(os.path.join(REPO, 'game/resources/[spc-maps]/spc_locadora/shared/locadora_core.lua'), encoding='utf-8').read()
HIDE = [(m, float(x), float(y), float(z), float(r)) for m, x, y, z, r in re.findall(
    r"model = '([^']+)', x = ([-\d.]+), y = ([-\d.]+), z = ([-\d.]+), radius = ([\d.]+)", core)]
HIDE_NAMES = {h[0] for h in HIDE}
for o in list(bpy.data.objects):
    root = o
    while root.parent: root = root.parent
    if root.name.split('.')[0] in HIDE_NAMES:
        o.hide_render = True; o.hide_set(True)
    if 'bound' in str(o.sollum_type).lower():
        o.hide_render = True; o.hide_set(True)

with bpy.data.libraries.load(os.path.join(OUT, 'spc_locadora.blend')) as (src, dst):
    dst.objects = [n for n in src.objects if n in ('spc_locadora', 'spc_locadora_col')]
for o in dst.objects:
    bpy.context.scene.collection.objects.link(o)
VIS = bpy.data.objects['spc_locadora']; VIS.matrix_world = W3
COL = bpy.data.objects['spc_locadora_col']; COL.hide_render = True        # já está em coordenadas do mundo

DATA = json.load(open(os.path.join(OUT, 'props.json')))
PROPS = []   # (nome, posição mundo da origem, yaw mundo)
for n, p, yaw in DATA['props']:
    PROPS.append((n, W3 @ Vector(p), YAW + math.radians(yaw)))

# props soltos do jogo em volta (postes, placas, lixeiras…): caixa do .ytyp
ARCH = {}
for l in open(os.path.join(SCAN, 'archetypes.tsv'), encoding='utf-8'):
    r = l.rstrip('\n').split('\t'); ARCH.setdefault(r[0].lower(), ((float(r[1]), float(r[2]), float(r[3])), (float(r[4]), float(r[5]), float(r[6]))))
AREA_NAMES = {o.name.split('.')[0] for o in bpy.data.objects if o.parent is None}
GAME_PROPS = []
for p in VPath(GAME + '/x64l.rpf/levels/gta5/_cityw/airport_01/airport_metadata.rpf').glob('*.ymap'):
    m = try_load_asset(p)
    if m is None: continue
    for e in m.entities:
        if str(e.lod_level).split('.')[-1] not in ('HD', 'ORPHANHD'): continue
        pos = Vector(e.position); lp = W3i @ pos
        if not (-30 < lp.x < 60 and -70 < lp.y < 40): continue
        name = e.archetype_name.lower()
        if name in AREA_NAMES or name not in ARCH: continue
        if any(name == h[0] and (pos - Vector(h[1:4])).length < h[4] for h in HIDE): continue
        q = Quaternion((e.rotation[0], e.rotation[1], e.rotation[2], e.rotation[3])).conjugated()
        bb = ARCH[name]
        if max(bb[1][i] - bb[0][i] for i in range(3)) > 25: continue
        if any(k in name for k in ('palm', 'tree', 'bush', 'plant')):
            bb = ((-0.3, -0.3, bb[0][2]), (0.3, 0.3, bb[1][2]))       # a copa fica no alto: só o tronco atrapalha   # peças grandes de mapa: ficam de fora
        GAME_PROPS.append((name, pos, q.to_euler().z, bb))
print('GAME_PROPS', len(GAME_PROPS))


# ------------------------------------------------------------------ geometria auxiliar
def obb_pts(bb, pos, yaw, shrink=0.0):
    (a, b, c), (d, e, f) = bb
    a, b, c, d, e, f = a + shrink, b + shrink, c + shrink, d - shrink, e - shrink, f - shrink
    if a > d: a = d = (a + d) / 2
    if b > e: b = e = (b + e) / 2
    if c > f: c = f = (c + f) / 2
    R = Matrix.Rotation(yaw, 3, 'Z')
    return [pos + R @ Vector(v) for v in ((a, b, c), (d, b, c), (d, e, c), (a, e, c), (a, b, f), (d, b, f), (d, e, f), (a, e, f))]


BOXF = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (3, 0, 4, 7), (1, 2, 6, 5)]


def box_bvh(pts):
    return BVHTree.FromPolygons(pts, BOXF)


def mesh_bvh(objs):
    V, F, owner = [], [], []
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        me = o.evaluated_get(dg).to_mesh(); mw = o.matrix_world
        base = len(V); V.extend(mw @ v.co for v in me.vertices)
        for p in me.polygons:
            F.append([base + i for i in p.vertices]); owner.append(o.name)
        o.evaluated_get(dg).to_mesh_clear()
    return BVHTree.FromPolygons(V, F), owner


PROP_BB = {n: GP.BB[n] for n in GP.BB}
SKIP_SOLID = ('ex_mp_h_acc_rugwoolm_04', 'apa_p_mp_door_04', 'ex_mp_h_lit_lightpendant_01', 'prop_keyboard_01a')
solid_props = [(n, p, y, PROP_BB[n]) for n, p, y in PROPS if n not in SKIP_SOLID] + GAME_PROPS
PB_V, PB_F, PB_OWN = [], [], []
for i, (n, p, y, bb) in enumerate(solid_props):
    pts = obb_pts(bb, p, y, 0.02); base = len(PB_V); PB_V.extend(pts)
    for f in BOXF: PB_F.append([base + k for k in f]); PB_OWN.append(i)
BVH_PROPS = BVHTree.FromPolygons(PB_V, PB_F)
BVH_COL, _ = mesh_bvh([COL])
game_meshes = [o for o in bpy.data.objects if o.type == 'MESH' and not o.hide_get() and o not in (VIS, COL)]
BVH_GAME, GAME_OWN = mesh_bvh(game_meshes)
BVH_VIS, _ = mesh_bvh([VIS])
# colisão real do jogo (chão, meio-fio, muretas) lida dos .ybn do aeroporto
GV, GF = [], []
for rpf in VPath(GAME + '/x64l.rpf/levels/gta5/_cityw/airport_01').iterdir():
    if not (rpf.name.startswith('ap1_0') and rpf.name.endswith('.rpf')): continue
    for f in rpf.iterdir():
        if not f.name.endswith('.ybn'): continue
        b = try_load_asset(f)
        for c in (getattr(b, 'children', None) or []) if b is not None else []:
            if c is None or c.geometry_vertices is None or not c.geometry_primitives: continue
            verts = [Vector(v.co) for v in c.geometry_vertices]
            loc = [W3i @ v for v in verts]
            for pr in c.geometry_primitives:
                if str(pr.primitive_type).split('.')[-1] != 'TRIANGLE': continue
                ids = pr.vertices
                if any(-30 < loc[i].x < 60 and -70 < loc[i].y < 40 for i in ids):
                    base = len(GV); GV.extend(verts[i] for i in ids); GF.append([base, base + 1, base + 2])
BVH_GCOL = BVHTree.FromPolygons(GV, GF)
COL_V, COL_F = [], []
dg0 = bpy.context.evaluated_depsgraph_get(); _me = COL.evaluated_get(dg0).to_mesh()
COL_V = [COL.matrix_world @ v.co for v in _me.vertices]; COL_F = [list(pl.vertices) for pl in _me.polygons]
COL_MAT = [COL.data.materials[pl.material_index].name if COL.data.materials else '' for pl in _me.polygons]
COL.evaluated_get(dg0).to_mesh_clear()
print('BVH ok', len(game_meshes), 'tri jogo', len(GF))


def col_where(pairs):
    """Caixa (local) das faces de colisão do prédio tocadas — para achar o culpado."""
    pts = [W3i @ COL_V[i] for _, g in pairs[:6] for i in COL_F[g]]
    return '[x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f]' % (min(p.x for p in pts), max(p.x for p in pts), min(p.y for p in pts),
                                                         max(p.y for p in pts), min(p.z for p in pts), max(p.z for p in pts))


def inside_obb(pt, item, shrink=0.0):
    n, p, y, bb = item
    q = Matrix.Rotation(-y, 3, 'Z') @ (Vector(pt) - p)
    return all(bb[0][i] + shrink <= q[i] <= bb[1][i] - shrink for i in range(3))


def hits(pts, use_vis=True, use_game=True, use_props=True, ignore=()):
    """Quem encosta na caixa pts? Devolve lista de nomes."""
    b = box_bvh(pts); out = set()
    ov = b.overlap(BVH_COL)
    if ov: out.add('colisão do prédio ' + col_where(ov))
    if b.overlap(BVH_GCOL): out.add('colisão do jogo')
    if use_vis and b.overlap(BVH_VIS): out.add('visual do prédio')
    if use_game:
        for a, g in b.overlap(BVH_GAME): out.add('jogo:' + GAME_OWN[g].split('.')[0])
    if use_props:
        for a, g in b.overlap(BVH_PROPS):
            nm = solid_props[PB_OWN[g]][0]
            if nm not in ignore: out.add('prop:' + nm)
        c = sum(pts, Vector()) / 8
        for it in solid_props:
            if it[0] not in ignore and inside_obb(c, it): out.add('prop:' + it[0])
    return sorted(out)


def floor_at(p, top=1.5):
    """Piso (z) embaixo de p: colisão do prédio e colisão do jogo."""
    best = None
    for bvh in (BVH_COL, BVH_GCOL):
        h = bvh.ray_cast(Vector((p.x, p.y, p.z + top)), Vector((0, 0, -1)), top + 3.0)
        if h[0] is not None and (best is None or h[0].z > best): best = h[0].z
    return best


# ------------------------------------------------------------------ 1. caminhos: livres e com piso contínuo
def route(name, pts_local, step=0.25, width=0.5, h0=0.4, h1=1.9, ignore=()):
    blocked, gaps, prev = [], [], None
    for (ax, ay, az), (bx, by, bz) in zip(pts_local[:-1], pts_local[1:]):
        n = max(1, int(math.hypot(bx - ax, by - ay) / step))
        for k in range(n + 1):
            t = k / n
            lp = Vector((ax + (bx - ax) * t, ay + (by - ay) * t, az + (bz - az) * t))
            wp = W3 @ lp
            z = floor_at(wp)
            if z is None:
                gaps.append('sem chão em %s' % L(wp)); prev = None; continue
            if prev is not None and abs(z - prev) > 0.36:     # degrau de escada/meio-fio passa
                gaps.append('degrau/buraco de %.2f m em %s' % (z - prev, L(wp)))
            prev = z
            c = Vector((wp.x, wp.y, z))
            R = Matrix.Rotation(YAW, 3, 'Z'); w = width / 2
            pts = [c + R @ Vector(v) for v in ((-w, -w, h0), (w, -w, h0), (w, w, h0), (-w, w, h0), (-w, -w, h1), (w, -w, h1), (w, w, h1), (-w, w, h1))]
            hh = hits(pts, ignore=ignore)
            if hh: blocked.append((L(c), hh))
    for g in gaps[:12]: rep('PISO', '%s: %s' % (name, g))
    seen = set()
    for where, hh in blocked:
        key = tuple(hh)
        if key in seen: continue
        seen.add(key); rep('PASSAGEM', '%s: bloqueado em %s por %s' % (name, where, ', '.join(hh)))
    if not gaps and not blocked: rep('OK', '%s livre' % name)


route('passarela (centro)', [(0, -56.0, 6.3), (0, -26.4, FU), (0, -22.0, FU)])
for x in (-1.3, 1.3):
    route('passarela (x=%.1f)' % x, [(x, -55.0, 6.3), (x, -26.4, FU)])
for sx in (-1, 1):
    yA, yB = sum(LA) / 2, sum(LB) / 2
    route('escada %s' % ('oeste' if sx < 0 else 'leste'),
          [(sx * 1.2, yA, FU), (sx * 2.3, yA, FU), (sx * 6.6, yA, ZL), (sx * 7.9, yA, ZL), (sx * 7.9, yB, ZL), (sx * 6.6, yB, ZL), (sx * 2.25, yB, 0.1), (sx * 1.0, -28.6, 0)], width=0.45)
route('entrada do térreo e salão', [(0, -29.0, 0), (0, -25.0, 0), (-3.6, -22.0, 0), (-3.6, -9.0, 0), (0, -7.4, 0)])
route('salão lado leste', [(0, -25.0, 0), (3.8, -22.0, 0), (3.8, -9.0, 0)])
route('corredor do térreo', [(0, -7.4, 0), (0, -3.0, 0), (0, 22.8, 0)], ignore=('apa_p_mp_door_04',))
route('corredor do 1º andar', [(0, -22.0, FU), (0, -7.0, FU), (0, 22.8, FU)])
route('saída lateral', [(4.0, -10.4, 0), (10.0, -10.4, 0)], width=0.45)
route('porta da vistoria', [(6.0, 4.7, 0), (10.0, 4.7, 0)], width=0.45)   # (pilar do toldo em x 4,9)
for fz, doors in ((0.0, ((-1, 2.05), (-1, 11.55), (-1, 18.55), (-1, 22.45), (1, 2.05), (1, 11.55), (1, 18.55))),
                  (FU, ((-1, -1.45), (-1, 8.55), (-1, 18.55), (1, -1.45), (1, 8.55), (1, 18.55)))):
    for sx, y in doors:
        route('porta %s y=%.1f %s' % ('oeste' if sx < 0 else 'leste', y, 'térreo' if fz == 0 else '1º andar'),
              [(0, y, fz), (sx * 2.6, y, fz)], width=0.4)


# ------------------------------------------------------------------ 2. props: na parede, flutuando, empilhados
WALL_OK = ('ex_mp_h_acc_artwalll_02', 'ex_mp_h_acc_artwallm_02', 'ex_mp_h_acc_artwallm_03', 'ex_prop_ex_tv_flat_01',
           'ex_mp_h_lit_lightpendant_01', 'apa_p_mp_door_04', 'prop_soap_disp_01', 'prop_handdry_01')
ON_WALL = ('ex_mp_h_acc_artwall', 'ex_prop_ex_tv_flat_01', 'prop_soap_disp_01', 'prop_handdry_01')
ON_TOP = ('ex_prop_monitor_01_ex', 'prop_keyboard_01a', 'ex_mp_h_acc_coffeemachine_01', 'prop_microwave_1')
mine = [(n, p, y, PROP_BB[n]) for n, p, y in PROPS]
for i, (n, p, y, bb) in enumerate(mine):
    if n in WALL_OK: continue
    pts = obb_pts(bb, p, y, 0.03)
    ov = box_bvh(pts).overlap(BVH_COL)
    if ov:
        rep('PROP_PAREDE', '%s em %s encosta/entra na colisão do prédio %s' % (n, L(p), col_where(ov)))
    if n == 'ex_mp_h_acc_rugwoolm_04': continue
    # base
    zb = p.z + bb[0][2]
    best = None
    for bvh in (BVH_COL, BVH_GCOL, BVH_PROPS):
        o = Vector((p.x, p.y, zb + 0.3))
        for _ in range(6):
            h = bvh.ray_cast(o, Vector((0, 0, -1)), 2.0)
            if h[0] is None: break
            if bvh is BVH_PROPS and solid_props[PB_OWN[h[2]]][1] == p:
                o = h[0] - Vector((0, 0, 0.001)); continue
            if best is None or h[0].z > best: best = h[0].z
            break
    if best is None or abs(best + (0.02 if n in ON_TOP else 0) - zb) > 0.06:
        rep('PROP_APOIO', '%s em %s: base z %.2f, apoio em %s' % (n, L(p), zb, 'nada' if best is None else '%.2f' % best))
for i in range(len(mine)):
    for j in range(i + 1, len(mine)):
        a, b = mine[i], mine[j]
        if (a[1] - b[1]).length > 4: continue
        if {a[0], b[0]} & {'ex_mp_h_acc_rugwoolm_04', 'ex_mp_h_lit_lightpendant_01'}: continue
        if a[0] in ON_TOP or b[0] in ON_TOP: continue
        pa = obb_pts(a[3], a[1], a[2], 0.03); pb = obb_pts(b[3], b[1], b[2], 0.03)
        if box_bvh(pa).overlap(box_bvh(pb)) or inside_obb(sum(pa, Vector()) / 8, b) or inside_obb(sum(pb, Vector()) / 8, a):
            rep('PROP_SOBREPOSTO', '%s e %s se atravessam em %s' % (a[0], b[0], L((a[1] + b[1]) / 2)))

# quadros e TVs: atrás deles tem que ter parede, não vidro de janela
for n, p, y, bb in mine:
    if not n.startswith(ON_WALL): continue
    c = p + Matrix.Rotation(y, 3, 'Z') @ Vector((0, 0, (bb[0][2] + bb[1][2]) / 2))
    back = Matrix.Rotation(y, 3, 'Z') @ Vector((0, 1, 0))
    for dx in (-0.4, 0.0, 0.4):
        o = c + Matrix.Rotation(y, 3, 'Z') @ Vector((dx * (bb[1][0] - bb[0][0]), 0, 0)) - back * 0.1
        h = BVH_COL.ray_cast(o, back, 0.6)
        if h[0] is None or 'GLASS' in COL_MAT[h[2]].upper():
            rep('PAREDE_VIDRO', '%s em %s está pendurado %s' % (n, L(p), 'no vazio' if h[0] is None else 'em cima de uma janela'))
            break

# assentos: cadeira perto de mesa tem que estar virada para ela (frente dos props = -Y)
SEATS = ('ex_mp_h_din_chair_08', 'ex_mp_h_din_chair_12', 'ex_prop_offchair_exec_01', 'ex_prop_offchair_exec_04')
TABLES = ('ex_mp_h_din_table_04', 'prop_table_07', 'prop_office_desk_01', 'h4_prop_office_desk_01',
          'm24_1_prop_m41_officedesk_01a', 'ex_mp_h_yacht_coffee_table_01')


def center(n, p, y, bb):
    return p + Matrix.Rotation(y, 3, 'Z') @ Vector([(bb[0][i] + bb[1][i]) / 2 for i in range(3)])


n_seat = 0
for n, p, y, bb in mine:
    if n not in SEATS: continue
    c = center(n, p, y, bb); best = None
    for tn, tp, ty, tbb in mine:
        if tn not in TABLES: continue
        tc = center(tn, tp, ty, tbb)
        d = Vector((tc.x - c.x, tc.y - c.y, 0))
        if abs(tc.z - c.z) < 0.8 and d.length < 1.4 and (best is None or d.length < best.length): best = d
    if best is None or best.length < 0.05: continue
    n_seat += 1
    fwd = Matrix.Rotation(y, 3, 'Z') @ Vector((0, -1, 0))
    ang = math.degrees(fwd.angle(best.normalized()))
    if ang > 60:
        rep('ASSENTO_VIRADO', '%s em %s está %.0f° fora da direção da mesa' % (n, L(p), ang))
print('CHECK assentos conferidos:', n_seat)

# beiradas: piso alto (terraço, passarela, patamar, 1º andar) sem parede/guarda-corpo onde cai mais de 0,6 m
n_edge, edges = 0, []
for ix in range(-24, 25):
    for iy in range(-112, 55):
        lx, ly = ix * 0.5 + 0.25, iy * 0.5 + 0.25     # fora das bordas exatas das lajes
        for ztop in (FU + 0.6, ZL + 0.3):
            o = W3 @ Vector((lx, ly, ztop))
            h = BVH_COL.ray_cast(o, Vector((0, 0, -1)), 0.9 if ztop > FU else 0.5)
            if h[0] is None or h[1].z < 0.7: continue
            if 'METAL' in COL_MAT[h[2]].upper(): continue            # topo de viga/caixa metálica não é piso
            z0 = h[0].z; zl = (W3i @ h[0]).z
            if not (FU - 0.7 < zl < FU + 0.5 or abs(zl - ZL) < 0.1): continue
            # tem teto/espaço para uma pessoa? (exclui tampos e caixas)
            up = BVH_COL.ray_cast(h[0] + Vector((0, 0, 0.05)), Vector((0, 0, 1)), 1.8)
            if up[0] is not None: continue
            n_edge += 1
            for a in range(8):
                d = Matrix.Rotation(YAW + a * math.pi / 4, 3, 'Z') @ Vector((1, 0, 0))
                q = h[0] + d * 0.35 + Vector((0, 0, 0.3))
                hd = BVH_COL.ray_cast(q, Vector((0, 0, -1)), 0.9)
                hg = BVH_GCOL.ray_cast(q, Vector((0, 0, -1)), 0.9)
                if hd[0] is not None or hg[0] is not None: continue          # piso continua (ou degrau pequeno)
                blocked = False
                for zz in (0.3, 0.9):
                    s0 = h[0] + Vector((0, 0, zz))
                    for bvh in (BVH_COL, BVH_GCOL):
                        if bvh.ray_cast(s0, d, 0.5)[0] is not None: blocked = True
                # faixa estreita do lado de fora de um guarda-corpo (topo de viga): ninguém chega lá
                if not blocked and BVH_COL.ray_cast(h[0] + Vector((0, 0, 0.5)), -d, 0.6)[0] is not None:
                    blocked = True
                if not blocked:
                    edges.append((W3i @ h[0], a))
                    break
print('CHECK pontos de piso alto conferidos:', n_edge)
seen = []
for e, a in edges:
    if any((e - s).length < 2.0 for s in seen): continue
    seen.append(e)
    rep('BEIRADA', 'piso alto sem proteção perto de (%.1f, %.1f, %.2f), queda para %d°' % (e.x, e.y, e.z, a * 45))

# ------------------------------------------------------------------ 3. portas: abrem para algum lado?
for n, p, y, bb in mine:
    if n != 'apa_p_mp_door_04': continue
    free = []
    for ang in (90, -90):
        yy = y + math.radians(ang)
        pts = obb_pts(((0.12, -0.02, bb[0][2] + 0.05), (bb[1][0] - 0.02, 0.02, bb[1][2] - 0.05)), p, yy)
        hh = hits(pts, use_vis=False, ignore=('apa_p_mp_door_04',))
        free.append(not hh)
        if hh: rep('PORTA_LADO', 'porta em %s não abre %s: %s' % (L(p), '+90°' if ang > 0 else '-90°', ', '.join(hh)))
    if not any(free): rep('PORTA', 'porta em %s não abre para nenhum lado' % L(p))

# ------------------------------------------------------------------ 4. vagas do aluguel
cfg = open(os.path.join(REPO, 'game/resources/[spc-core]/spc_rental/shared/config.lua'), encoding='utf-8').read()
spots_txt = cfg[cfg.index('Spots'):]
for x, y, z, h in re.findall(r"\{ x = ([-\d.]+), y = ([-\d.]+), z = ([-\d.]+), h = ([-\d.]+) \}", spots_txt):
    p = Vector((float(x), float(y), float(z))); yaw = math.radians(float(h))
    zf = floor_at(p) or p.z - 0.6
    pts = obb_pts(((-1.0, -2.35, 0.35), (1.0, 2.35, 1.6)), Vector((p.x, p.y, zf)), yaw)
    hh = hits(pts)
    rep('VAGA' if hh else 'OK', 'vaga %s,%s h=%s: %s' % (x, y, h, ', '.join(hh) if hh else 'livre (chão z %.2f)' % zf))

# ------------------------------------------------------------------ relatório
with open(os.path.join(OUT, 'verificacao.txt'), 'w', encoding='utf-8') as fh:
    bad = [r for r in REPORT if r[0] != 'OK']
    fh.write('PROBLEMAS: %d\n' % len(bad))
    for k, m in REPORT: fh.write('%-16s %s\n' % (k, m))
print('PROBLEMAS', len([r for r in REPORT if r[0] != 'OK']))

# ------------------------------------------------------------------ fotos
if RENDER:
    PDIR = os.path.join(SCAN, 'props')
    cache = {}
    coll_root = bpy.data.collections.new('gta_props'); bpy.context.scene.collection.children.link(coll_root)
    coll_root.hide_render = True    # protótipos escondidos; as instâncias ficam visíveis

    def proto(n):
        if n in cache: return cache[n]
        f = next((n + e for e in ('.ydr', '.yft') if os.path.exists(os.path.join(PDIR, n + e))), None)
        if not f: cache[n] = None; return None
        before = set(bpy.data.objects)
        try:
            bpy.ops.sollumz.import_assets(directory=PDIR, files=[{'name': f}])
        except Exception as ex:
            print('IMPORTFAIL', n, ex); cache[n] = None; return None
        c = bpy.data.collections.new('p_' + n); coll_root.children.link(c)
        for o in set(bpy.data.objects) - before:
            for uc in list(o.users_collection): uc.objects.unlink(o)
            c.objects.link(o)
            if 'bound' in str(o.sollum_type).lower(): o.hide_render = True
            if o.parent is None: o.matrix_world = Matrix.Identity(4)
        cache[n] = c; return c

    for n, p, y in PROPS:
        c = proto(n)
        if c is None: continue
        e = bpy.data.objects.new('i_' + n, None); e.instance_type = 'COLLECTION'; e.instance_collection = c
        e.location = p; e.rotation_euler = (0, 0, y); bpy.context.scene.collection.objects.link(e)
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.color_type = 'TEXTURE'
    sc.display.shading.light = 'STUDIO'; sc.display.shading.show_shadows = True
    sc.display.shading.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    sc.world = bpy.data.worlds.new('w'); sc.world.color = (0.62, 0.72, 0.85)
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.clip_start = 0.05
    VIEWS = {  # nome: (olho local, alvo local, lente mm)
        'ponte_comeco': ((0, -60, 8.4), (0, -45, 6.9), 20), 'ponte_lado': ((9, -54, 8.5), (0, -49, 6.5), 22),
        'ponte_topo': ((0, -40, 8.4), (0, -27, 7.0), 20), 'escada_baixo': ((5.5, -36.5, 1.6), (5, -30, 3.0), 18),
        'escada_cima': ((3.0, -32.2, 8.3), (7.0, -30.2, 4.0), 18), 'fachada': ((15, -42, 3.0), (0, -24, 4.0), 22),
        'salao': ((-2.6, -25.4, 1.7), (2, -8, 1.0), 16), 'balcao': ((0, -12, 1.7), (0, -5, 1.0), 18),
        'contratos1': ((-2.3, -1.4, 1.7), (-5.5, 4.5, 0.8), 16), 'copa': ((3.2, 9.0, 1.75), (6, 15, 0.8), 16),
        'vistoria': ((2.0, -1.5, 1.8), (6.5, 6.0, 0.8), 16), 'deposito': ((2.0, 17.5, 1.8), (6, 24, 0.8), 16),
        'sanitario': ((-2.0, 17.5, 1.8), (-7, 20.5, 0.6), 16), 'mictorio': ((-3.6, 19.2, 1.55), (-4.8, 21.4, 0.85), 20),
        'pia_masc': ((-4.5, 19.6, 1.6), (-1.5, 20.6, 1.2), 20), 'corredor': ((0, -1.0, 1.7), (0, 20, 1.2), 22),
        'lounge': ((6.5, -20.5, 8.2), (-2, -8, 7.0), 16), 'cafe': ((0, -14, 8.2), (5.5, -8.5, 7.3), 18),
        'diretoria': ((-2.3, -5.4, 8.3), (-5.5, 3.5, 7.0), 16), 'reuniao': ((-2.3, 6.8, 8.3), (-5, 14.5, 7.0), 16),
        'vip': ((2.4, -5.3, 8.3), (6.0, 2.5, 7.0), 16), 'descanso': ((2.4, 6.8, 8.3), (6.0, 15.0, 7.0), 16),
        'arquivo': ((2.4, 24.8, 8.3), (6.0, 17.0, 7.0), 16), 'corredor1': ((0, -5.0, 8.2), (0, 20, 7.6), 22),
        'estacionamento': ((35, -55, 12), (25, -35, 0), 22),
    }
    RDIR = os.path.join(OUT, 'verificacao'); os.makedirs(RDIR, exist_ok=True)
    for nm, (eye, tgt, lens) in VIEWS.items():
        cam.location = W3 @ Vector(eye); cam.data.lens = lens
        cam.rotation_euler = ((W3 @ Vector(tgt)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(RDIR, nm + '.png'); bpy.ops.render.render(write_still=True)
        print('RENDER', nm)
print('VERIFY_DONE')
