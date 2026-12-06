# Utilitários do gerador de mapas (Blender 5.2 + Sollumz 2.9, modo headless).
# Geometria por código: caixas, prismas, cilindros, texto 3D, texturas procedurais em DDS (BC1).
import bpy, math, os, struct
import numpy as np
from contextlib import contextmanager
from mathutils import Matrix, Vector

# ---------------------------------------------------------------- texturas
_rng = np.random.default_rng(1234)


def noise(h, w, scale=4, octaves=4, seed=None):
    """Ruído de valor tileável em [0,1]."""
    rng = np.random.default_rng(seed) if seed is not None else _rng
    acc = np.zeros((h, w)); amp = 1.0; tot = 0.0
    for o in range(octaves):
        g = max(2, int(scale * 2 ** o))
        r = rng.random((g + 1, g + 1)); r[-1, :] = r[0, :]; r[:, -1] = r[:, 0]
        ys = np.linspace(0, g, h, endpoint=False); xs = np.linspace(0, g, w, endpoint=False)
        y0 = ys.astype(int); x0 = xs.astype(int)
        fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = r[y0][:, x0]; b = r[y0][:, x0 + 1]; c = r[y0 + 1][:, x0]; d = r[y0 + 1][:, x0 + 1]
        acc += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        tot += amp; amp *= 0.5
    return acc / tot


def rgb(hexstr):
    hexstr = hexstr.lstrip('#')
    return np.array([int(hexstr[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def solid(size, color, var=0.03, scale=6):
    n = noise(size, size, scale)
    return np.clip(color[None, None, :] * (1 - var + 2 * var * n[..., None]), 0, 1)


def _bc1(img):
    h, w, _ = img.shape
    b = (img * 255).clip(0, 255).reshape(h // 4, 4, w // 4, 4, 3).transpose(0, 2, 1, 3, 4).reshape(-1, 16, 3).astype(np.float32)
    mn = b.min(1); mx = b.max(1); inset = (mx - mn) / 16
    mn = np.clip(mn + inset, 0, 255); mx = np.clip(mx - inset, 0, 255)

    def to565(c):
        r = np.rint(c[:, 0] * 31 / 255).astype(np.uint32); g = np.rint(c[:, 1] * 63 / 255).astype(np.uint32)
        bb = np.rint(c[:, 2] * 31 / 255).astype(np.uint32)
        return (r << 11) | (g << 5) | bb

    def from565(v):
        return np.stack([((v >> 11) & 31) * 255 / 31, ((v >> 5) & 63) * 255 / 63, (v & 31) * 255 / 31], 1)

    c0 = to565(mx); c1 = to565(mn)
    sw = c0 < c1; c0, c1 = np.where(sw, c1, c0), np.where(sw, c0, c1)
    p0 = from565(c0); p1 = from565(c1)
    pal = np.stack([p0, p1, (2 * p0 + p1) / 3, (p0 + 2 * p1) / 3], 1)
    d = ((b[:, :, None, :] - pal[:, None, :, :]) ** 2).sum(-1)
    idx = d.argmin(-1).astype(np.uint64)
    idx[c0 == c1] = 0
    bits = (idx << (2 * np.arange(16, dtype=np.uint64))).sum(1).astype(np.uint32)
    rec = np.empty(len(c0), dtype=[('c0', '<u2'), ('c1', '<u2'), ('bits', '<u4')])
    rec['c0'] = c0; rec['c1'] = c1; rec['bits'] = bits
    return rec.tobytes()


def _down(img):
    h, w = img.shape[:2]
    return img.reshape(h // 2, 2, w // 2, 2, -1).mean((1, 3))


def write_dds(path, img, alpha=None):
    """img HxWx3 (0..1, linha 0 = topo). Sem alfa → BC1; com alfa → BGRA 32 bits."""
    h, w = img.shape[:2]
    levels = []
    if alpha is None:
        cur = img
        while True:
            levels.append(_bc1(cur))
            if min(cur.shape[:2]) <= 4: break
            cur = _down(cur)
        flags = 0x1 | 0x2 | 0x4 | 0x1000 | 0x20000 | 0x80000
        pitch = max(1, w // 4) * max(1, h // 4) * 8
        pf = struct.pack('<II4sIIIII', 32, 0x4, b'DXT1', 0, 0, 0, 0, 0)
    else:
        cur = np.concatenate([img, alpha[..., None]], -1)
        while True:
            px = (cur * 255).clip(0, 255).astype(np.uint8)
            levels.append(px[..., [2, 1, 0, 3]].tobytes())
            if min(cur.shape[:2]) <= 1: break
            cur = _down(cur)
        flags = 0x1 | 0x2 | 0x4 | 0x1000 | 0x20000 | 0x8
        pitch = w * 4
        pf = struct.pack('<II4sIIIII', 32, 0x41, b'\0\0\0\0', 32, 0x00ff0000, 0x0000ff00, 0x000000ff, 0xff000000)
    hdr = struct.pack('<4sIIIIIII', b'DDS ', 124, flags, h, w, pitch, 0, len(levels)) + b'\0' * 44
    caps = struct.pack('<IIIII', 0x1000 | 0x400000 | 0x8, 0, 0, 0, 0)
    with open(path, 'wb') as fh:
        fh.write(hdr + pf + caps + b''.join(levels))


# ---------------------------------------------------------------- geometria
def _sat(A, B):
    """Penetração mínima entre dois polígonos convexos 2D (eixos separadores). <= 0 = não se sobrepõem."""
    best = float('inf')
    for poly in (A, B):
        n = len(poly)
        for i in range(n):
            (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
            ax, ay = y0 - y1, x1 - x0
            L = math.hypot(ax, ay)
            if L < 1e-9: continue
            ax /= L; ay /= L
            pa = [x * ax + y * ay for x, y in A]; pb = [x * ax + y * ay for x, y in B]
            o = min(max(pa), max(pb)) - max(min(pa), min(pb))
            if o < best: best = o
            if best <= 0: return best
    return best


class Builder:
    """Acumula faces (cada face com seus vértices/UVs) e uma chave de material."""

    def __init__(self):
        self.V = []; self.UV = []; self.F = []; self.M = []
        self.S = set()    # faces lisas (vértices compartilhados, normal suave): peças curvas como louça
        self.xf = [Matrix.Identity(4)]
        self.tiles = {}   # chave de material → metros por repetição da textura

    @contextmanager
    def at(self, x=0, y=0, z=0, rz=0, s=1.0):
        self.xf.append(self.xf[-1] @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, 'Z') @ Matrix.Scale(s, 4))
        try:
            yield
        finally:
            self.xf.pop()

    def face(self, pts, mk, uvs=None):
        m = self.xf[-1]
        wp = [m @ Vector(p) for p in pts]
        if uvs is None:
            t = self.tiles.get(mk, 1.0)
            n = (wp[1] - wp[0]).cross(wp[2] - wp[0])
            if n.length < 1e-9 and len(wp) > 3:
                n = (wp[2] - wp[0]).cross(wp[3] - wp[0])
            ax = max(range(3), key=lambda i: abs(n[i]))
            a, b = [(1, 2), (0, 2), (0, 1)][ax]
            uvs = [(p[a] / t, p[b] / t) for p in wp]
        base = len(self.V)
        self.V.extend(tuple(p) for p in wp)
        self.UV.extend(uvs)
        self.F.append(tuple(range(base, base + len(wp))))
        self.M.append(mk)

    def box(self, x0, y0, z0, x1, y1, z1, mk, skip=''):
        if x0 > x1: x0, x1 = x1, x0
        if y0 > y1: y0, y1 = y1, y0
        if z0 > z1: z0, z1 = z1, z0
        P = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        self.hexa(P, mk, skip)

    def hexa(self, P, mk, skip=''):
        """8 pontos na ordem da caixa (base 0-3 anti-horário, topo 4-7). mk pode ser dict por face."""
        faces = {'-z': (0, 3, 2, 1), '+z': (4, 5, 6, 7), '-y': (0, 1, 5, 4), '+y': (2, 3, 7, 6), '-x': (3, 0, 4, 7), '+x': (1, 2, 6, 5)}
        for k, f in faces.items():
            if k in skip: continue
            m = mk.get(k, mk.get('all')) if isinstance(mk, dict) else mk
            if m is None: continue
            self.face([P[i] for i in f], m)

    def beam(self, p0, p1, r, mk, seg=6):
        """Barra (prisma) entre dois pontos."""
        p0 = Vector(p0); p1 = Vector(p1); d = p1 - p0
        q = d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        q.translation = p0
        self.xf.append(self.xf[-1] @ q)
        try:
            self.cyl(0, 0, 0, d.length, r, mk, seg=seg, top=True, bottom=True)
        finally:
            self.xf.pop()

    def prism(self, pts, z0, z1, mk, mk_side=None, top=True, bottom=True):
        """Polígono 2D (anti-horário) extrudado de z0 a z1."""
        mk_side = mk_side or mk
        n = len(pts)
        if top: self.face([(x, y, z1) for x, y in pts], mk)
        if bottom: self.face([(x, y, z0) for x, y in reversed(pts)], mk)
        for i in range(n):
            (ax, ay), (bx, by) = pts[i], pts[(i + 1) % n]
            self.face([(ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1)], mk_side)

    def cyl(self, cx, cy, z0, z1, r, mk, seg=16, top=True, bottom=False, r1=None):
        r1 = r if r1 is None else r1
        ring0 = [(cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        ring1 = [(cx + r1 * math.cos(2 * math.pi * i / seg), cy + r1 * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        circ = 2 * math.pi * max(r, r1)
        t = self.tiles.get(mk, 1.0)
        for i in range(seg):
            j = (i + 1) % seg
            u0 = circ * i / seg / t; u1 = circ * (i + 1) / seg / t
            self.face([(*ring0[i], z0), (*ring0[j], z0), (*ring1[j], z1), (*ring1[i], z1)], mk,
                      uvs=[(u0, z0 / t), (u1, z0 / t), (u1, z1 / t), (u0, z1 / t)])
        if top: self.face([(x, y, z1) for x, y in ring1], mk)
        if bottom: self.face([(x, y, z0) for x, y in reversed(ring0)], mk)

    def blob(self, cx, cy, cz, rx, ry, rz, mk, seg=8, rings=5):
        pts = lambda i, j: (cx + rx * math.sin(math.pi * j / rings) * math.cos(2 * math.pi * i / seg),
                            cy + ry * math.sin(math.pi * j / rings) * math.sin(2 * math.pi * i / seg),
                            cz + rz * math.cos(math.pi * j / rings))
        for j in range(rings):
            for i in range(seg):
                a, b, c, d = pts(i, j), pts(i + 1, j), pts(i + 1, j + 1), pts(i, j + 1)
                if j == 0: self.face([a, d, c], mk)
                elif j == rings - 1: self.face([a, d, b], mk)
                else: self.face([a, d, c, b], mk)

    def quad_uv(self, pts, mk):
        """Retângulo com UV 0..1 cheio (telas, quadros, placas). pts: BL, BR, TR, TL."""
        self.face(pts, mk, uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])

    def add_mesh(self, me, mat, mk):
        m = self.xf[-1] @ mat
        t = self.tiles.get(mk, 1.0)
        for poly in me.polygons:
            pts = [m @ me.vertices[i].co for i in poly.vertices]
            base = len(self.V)
            self.V.extend(tuple(p) for p in pts)
            self.UV.extend((p[0] / t, p[2] / t) for p in pts)
            self.F.append(tuple(range(base, base + len(pts))))
            self.M.append(mk)

    def add_smooth(self, me, mk, mat=None):
        """Malha curva com vértices compartilhados e sombreamento suave (louça, cromados). As quinas vivas devem vir
        já separadas na malha (modificador Edge Split), senão o sombreamento "derrete" nelas."""
        m = self.xf[-1] @ (mat or Matrix.Identity(4))
        t = self.tiles.get(mk, 1.0)
        base = len(self.V)
        r3 = m.to_3x3()
        for v in me.vertices:
            p = m @ v.co
            n = r3 @ v.normal
            ax = max(range(3), key=lambda i: abs(n[i]))      # projeção pelo eixo da normal (topo não "escorre")
            a, b = [(1, 2), (0, 2), (0, 1)][ax]
            self.V.append(tuple(p)); self.UV.append((p[a] / t, p[b] / t))
        for poly in me.polygons:
            self.S.add(len(self.F))
            self.F.append(tuple(base + i for i in poly.vertices)); self.M.append(mk)

    def fix_zfight(self, tol=0.003, step=0.006, passes=4, log=print):
        """Acha faces no mesmo plano, viradas para o mesmo lado e sobrepostas (o jogo "pisca" entre elas)
        e afasta a MENOR alguns milímetros na direção da normal. Faces não compartilham vértices, então mover
        uma não deforma as outras. Repete para casos com 3+ camadas."""
        total = 0
        for _ in range(passes):
            info = []
            for fi, f in enumerate(self.F):
                if fi in self.S:
                    info.append(None); continue
                P = [Vector(self.V[i]) for i in f]
                n = Vector((0, 0, 0))
                for k in range(1, len(P) - 1):
                    n += (P[k] - P[0]).cross(P[k + 1] - P[0])
                area = n.length / 2
                if area < 1e-6:
                    info.append(None); continue
                n.normalize()
                # base do plano (u, v)
                a = Vector((1, 0, 0)) if abs(n.x) < 0.9 else Vector((0, 1, 0))
                u = n.cross(a).normalized(); v = n.cross(u)
                pts = [(p.dot(u), p.dot(v)) for p in P]
                us = [q[0] for q in pts]; vs = [q[1] for q in pts]
                info.append((n, P[0].dot(n), area, min(us), max(us), min(vs), max(vs), pts))
            buckets = {}
            for fi, it in enumerate(info):
                if it is None: continue
                n, d = it[0], it[1]
                key = (round(n.x, 2), round(n.y, 2), round(n.z, 2), int(math.floor(d / tol)))
                buckets.setdefault(key, []).append(fi)
            move = set()
            def check(fa, fb):
                a, b = info[fa], info[fb]
                if abs(a[1] - b[1]) > tol: return
                ou = min(a[4], b[4]) - max(a[3], b[3]); ov = min(a[6], b[6]) - max(a[5], b[5])
                if ou > 0.002 and ov > 0.002 and _sat(a[7], b[7]) > 0.002:
                    move.add(fa if a[2] <= b[2] else fb)

            for key, lst in buckets.items():
                for i in range(len(lst)):
                    for j in range(i + 1, len(lst)):
                        check(lst[i], lst[j])
                nb = buckets.get(key[:3] + (key[3] + 1,))
                if nb:
                    for fa in lst:
                        for fb in nb:
                            check(fa, fb)
            if not move: break
            for fi in move:
                n = info[fi][0] * step
                for vi in self.F[fi]:
                    x, y, z = self.V[vi]
                    self.V[vi] = (x + n.x, y + n.y, z + n.z)
            total += len(move)
            from collections import Counter
            log('ZFIGHT passada:', len(move), Counter(self.M[i] for i in move).most_common(12))
        log('ZFIGHT faces afastadas:', total)
        return total

    def to_object(self, name, materials):
        """materials: chave → bpy material. Cria o objeto com UVMap 1 e Color 1 brancos."""
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.V, [], self.F)
        keys = sorted(set(self.M))
        for k in keys: me.materials.append(materials[k])
        idx = {k: i for i, k in enumerate(keys)}
        me.polygons.foreach_set('material_index', [idx[k] for k in self.M])
        uv = me.uv_layers.new(name='UVMap 1')
        flat = []
        for poly in me.polygons:
            for li in poly.loop_indices:
                flat.extend(self.UV[me.loops[li].vertex_index])
        uv.data.foreach_set('uv', flat)
        if self.S:
            me.polygons.foreach_set('use_smooth', [i in self.S for i in range(len(self.F))])
        col = me.color_attributes.new('Color 1', 'BYTE_COLOR', 'CORNER')
        col.data.foreach_set('color', [1.0] * (4 * len(me.loops)))
        me.validate(); me.update()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def text_mesh(body, font, size=1.0, depth=0.02, align='CENTER'):
    """Texto 3D convertido em malha (no plano XZ, de frente para -Y)."""
    cu = bpy.data.curves.new('txt', 'FONT')
    cu.body = body; cu.font = font; cu.size = size; cu.extrude = depth
    cu.align_x = align; cu.align_y = 'BOTTOM'; cu.resolution_u = 3
    ob = bpy.data.objects.new('txt', cu)
    bpy.context.scene.collection.objects.link(ob)
    ob.rotation_euler = (math.radians(90), 0, 0)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    mat = ob.matrix_world.copy()
    bpy.data.objects.remove(ob); bpy.data.curves.remove(cu)
    # triangula n-gons do texto para não gerar polígonos inválidos
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(me); bm.free()
    return me, mat
