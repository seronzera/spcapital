#!/usr/bin/env python3
"""
Gerador procedural da Pistola Xeno (arma alienígena do Projeto ET).

Produz, em build/:
  - xeno_body_d.dds, xeno_body_s.dds, xeno_glow_d.dds  (texturas A8R8G8B8 com mipmaps)
  - w_pi_xeno.ydr.xml  (modelo no formato XML do CodeWalker)
  - w_pi_xeno.ytd.xml  (dicionário de texturas)
  - preview_*.png      (renderizações para revisão)

Depois, tools/cwconvert transforma os XML em .ydr/.ytd (binários do GTA V).
Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md §4

Eixos do modelo: +X = cano (frente), +Z = cima, origem = mão (topo da empunhadura). Unidades em metros.
"""
import math
import os
import struct
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build')
NAME = 'w_pi_xeno'


# ---------------------------------------------------------------------------
# Malha
# ---------------------------------------------------------------------------
class Mesh:
    def __init__(self):
        self.v, self.n, self.uv, self.idx = [], [], [], []

    def add(self, verts, normals, uvs, tris):
        base = len(self.v)
        self.v += list(verts)
        self.n += list(normals)
        self.uv += list(uvs)
        self.idx += [(a + base, b + base, c + base) for a, b, c in tris]

    def arrays(self):
        return np.array(self.v, float), np.array(self.n, float), np.array(self.uv, float), np.array(self.idx, int)


def normalize(a):
    a = np.asarray(a, float)
    n = np.linalg.norm(a, axis=-1, keepdims=True)
    n[n == 0] = 1
    return a / n


def frames_along(path):
    """Referenciais (tangente, normal, binormal) sem torção ao longo de um caminho."""
    path = np.asarray(path, float)
    t = np.gradient(path, axis=0)
    t = normalize(t)
    up = np.array([0.0, 0.0, 1.0])
    if abs(np.dot(t[0], up)) > 0.9:
        up = np.array([0.0, 1.0, 0.0])
    n0 = normalize(np.cross(up, t[0]))
    ns, bs = [n0], [np.cross(t[0], n0)]
    for i in range(1, len(path)):
        n = ns[-1] - np.dot(ns[-1], t[i]) * t[i]
        n = normalize(n)
        ns.append(n)
        bs.append(np.cross(t[i], n))
    return t, np.array(ns), np.array(bs)


def loft(path, radius_fn, segs=32, cap_start=True, cap_end=True, frames=None):
    """Tubo com seção variável. radius_fn(i, s, ang) → (ry, rz) no plano (normal, binormal)."""
    path = np.asarray(path, float)
    rings = len(path)
    t, nrm, bin_ = frames if frames is not None else frames_along(path)
    verts, uvs = [], []
    for i in range(rings):
        s = i / (rings - 1)
        for j in range(segs + 1):
            ang = 2 * math.pi * j / segs
            ry, rz = radius_fn(i, s, ang)
            p = path[i] + nrm[i] * math.cos(ang) * ry + bin_[i] * math.sin(ang) * rz
            verts.append(p)
            uvs.append((s, j / segs))
    verts = np.array(verts)
    tris = []
    row = segs + 1
    for i in range(rings - 1):
        for j in range(segs):
            a, b = i * row + j, i * row + j + 1
            c, d = (i + 1) * row + j, (i + 1) * row + j + 1
            tris += [(a, c, b), (b, c, d)]
    normals = smooth_normals(verts, tris)
    mesh = Mesh()
    mesh.add(verts, normals, uvs, tris)
    for end, flag in ((0, cap_start), (rings - 1, cap_end)):
        if not flag:
            continue
        ring = verts[end * row:end * row + segs]
        center = ring.mean(axis=0)
        nn = -t[end] if end == 0 else t[end]
        cv = [center] + list(ring)
        cn = [nn] * len(cv)
        cuv = [(0.5, 0.5)] + [(0.5 + 0.5 * math.cos(2 * math.pi * j / segs), 0.5 + 0.5 * math.sin(2 * math.pi * j / segs)) for j in range(segs)]
        ct = []
        for j in range(segs):
            a, b = 1 + j, 1 + (j + 1) % segs
            ct.append((0, b, a) if end == 0 else (0, a, b))
        mesh.add(cv, cn, cuv, ct)
    return mesh


def smooth_normals(verts, tris):
    n = np.zeros_like(verts)
    for a, b, c in tris:
        fn = np.cross(verts[b] - verts[a], verts[c] - verts[a])
        n[a] += fn
        n[b] += fn
        n[c] += fn
    # soldar a costura (u=0 e u=1 ocupam a mesma posição)
    keys = {}
    for i, p in enumerate(verts):
        k = tuple(np.round(p, 6))
        keys.setdefault(k, []).append(i)
    for group in keys.values():
        if len(group) > 1:
            s = n[group].sum(axis=0)
            for g in group:
                n[g] = s
    return normalize(n)


def ellipsoid(center, radii, segs=28, rings=18):
    cx, cy, cz = center
    path = []
    for i in range(rings + 1):
        phi = math.pi * i / rings
        path.append((cx - radii[0] * math.cos(phi), cy, cz))
    path = np.array(path)
    t = np.tile([1.0, 0.0, 0.0], (len(path), 1))
    nrm = np.tile([0.0, 1.0, 0.0], (len(path), 1))
    bn = np.tile([0.0, 0.0, 1.0], (len(path), 1))

    def rad(i, s, ang):
        k = math.sin(math.pi * i / rings)
        return radii[1] * k + 1e-5, radii[2] * k + 1e-5
    return loft(path, rad, segs, False, False, frames=(t, nrm, bn))


def torus(center, axis_x_radius, tube, segs=40, tsegs=14):
    cx, cy, cz = center
    path = [(cx, cy + axis_x_radius * math.cos(a), cz + axis_x_radius * math.sin(a))
            for a in np.linspace(0, 2 * math.pi, segs + 1)]
    return loft(path, lambda i, s, a: (tube, tube), tsegs, False, False)


# ---------------------------------------------------------------------------
# Forma da pistola
# ---------------------------------------------------------------------------
X0, X1 = -0.080, 0.150  # traseira → boca do emissor


def body_center(x):
    """Linha central do corpo: leve arco para cima na frente."""
    s = (x - X0) / (X1 - X0)
    return np.array([x, 0.0, 0.034 + 0.010 * math.sin(math.pi * s * 0.9)])


def body_radius(x, ang):
    """Raio do corpo (ry, rz) com gota orgânica, segmentos de carapaça e crista dorsal."""
    s = (x - X0) / (X1 - X0)
    # perfil em gota: traseira arredondada, máximo a 30%, afina para a frente e abre um pouco no emissor
    base = 0.031 * (math.sin(math.pi * min(1.0, s / 0.30) * 0.5) if s < 0.30 else 1.0 - 0.42 * ((s - 0.30) / 0.70) ** 1.2)
    flare = 0.006 * math.exp(-((s - 0.97) / 0.04) ** 2)
    seg = 1.0 + 0.07 * abs(math.sin(math.pi * x / 0.024)) ** 0.6  # segmentos (anéis) da carapaça
    r = (base + flare) * seg
    ry, rz = r * 0.82, r * 1.05
    # crista dorsal na metade de trás
    crest = 0.55 * math.exp(-((math.degrees(ang) - 90) / 16) ** 2) * max(0.0, 1.0 - s / 0.55)
    # quilha inferior suave
    keel = 0.18 * math.exp(-((math.degrees(ang) - 270) / 25) ** 2)
    return ry * (1 + keel * 0.3), rz * (1 + crest + keel)


def build():
    spec, glow = Mesh(), Mesh()
    xs = np.linspace(X0, X1, 90)
    path = np.array([body_center(x) for x in xs])
    frames = (np.tile([1.0, 0, 0], (len(xs), 1)), np.tile([0, 1.0, 0], (len(xs), 1)), np.tile([0, 0, 1.0], (len(xs), 1)))
    body = loft(path, lambda i, s, a: body_radius(xs[i], a), 40, True, True, frames=frames)
    spec.add(*body_parts(body))

    # Empunhadura inclinada para trás, com sulcos para os dedos na frente
    gp = np.array([(-0.030 - 0.034 * t, 0.0, 0.020 - 0.135 * t) for t in np.linspace(0, 1, 40)])

    def grip_r(i, s, ang):
        front = max(0.0, math.cos(ang))  # lado do dedo (normal aponta para +X)
        groove = 1.0 - 0.16 * front * abs(math.sin(3.2 * math.pi * s)) ** 2
        taper = 1.0 - 0.18 * s
        end = math.sqrt(max(0.0, 1.0 - ((s - 0.9) / 0.1) ** 2)) if s > 0.9 else 1.0
        return 0.017 * groove * taper * end + 1e-4, 0.0125 * taper * end + 1e-4
    spec.add(*body_parts(loft(gp, grip_r, 28, False, True)))

    # Guarda-mato em arco e gatilho curvo
    guard = np.array([(0.004 + 0.058 * math.sin(a) * 0.9, 0.0, 0.006 - 0.034 * math.sin(a)) for a in np.linspace(0.05, math.pi - 0.05, 30)])
    guard[:, 0] = np.linspace(-0.018, 0.064, 30)
    spec.add(*body_parts(loft(guard, lambda i, s, a: (0.0035, 0.0028), 12, True, True)))
    trig = np.array([(0.018 - 0.008 * t * t, 0.0, 0.010 - 0.026 * t) for t in np.linspace(0, 1, 14)])
    spec.add(*body_parts(loft(trig, lambda i, s, a: (0.0045 * (1 - 0.4 * s), 0.0018), 10, True, True)))

    # Garras do emissor: 3 pinças que avançam, abrem e se fecham (coroa alienígena)
    ring_x, ring_r = X1 + 0.002, 0.019
    tips = []
    for k, th in enumerate((math.radians(90), math.radians(210), math.radians(330))):
        pts = []
        for t in np.linspace(0, 1, 30):
            out = ring_r * (1 + 0.65 * math.sin(math.pi * t) - 0.55 * t * t)
            x = ring_x + 0.100 * t
            c = body_center(min(x, X1))
            pts.append((x, c[1] + out * math.cos(th), c[2] + out * math.sin(th)))
        pts = np.array(pts)
        spec.add(*body_parts(loft(pts, lambda i, s, a: (0.0055 * (1 - 0.75 * s) + 0.0006, 0.0040 * (1 - 0.7 * s) + 0.0005), 12, True, False)))
        tips.append(pts[-1])

    # Espinhos traseiros
    for sy in (-1, 1):
        sp = np.array([(X0 + 0.006 - 0.030 * t, sy * (0.006 + 0.010 * t), 0.050 + 0.012 * t) for t in np.linspace(0, 1, 12)])
        spec.add(*body_parts(loft(sp, lambda i, s, a: (0.0045 * (1 - s) + 0.0004, 0.0035 * (1 - s) + 0.0004), 10, True, False)))

    # ---- partes que brilham (emissivas, azul) ----
    glow.add(*body_parts(ellipsoid((0.006, 0.0, 0.072), (0.026, 0.0145, 0.0135))))   # núcleo de energia (o "olho")
    glow.add(*body_parts(torus((ring_x, 0.0, body_center(X1)[2]), ring_r, 0.0038)))   # anel do emissor
    glow.add(*body_parts(ellipsoid((X1 + 0.030, 0.0, body_center(X1)[2]), (0.010, 0.0075, 0.0075))))  # carga dentro da coroa
    for tp in tips:
        glow.add(*body_parts(ellipsoid(tuple(tp), (0.0042, 0.0042, 0.0042), 14, 10)))
    for sy in (-1, 1):  # veias laterais acompanhando a superfície
        vx = np.linspace(X0 + 0.030, X1 - 0.010, 50)
        ang = math.radians(-20 if sy > 0 else 200)
        vp = []
        for x in vx:
            ry, rz = body_radius(x, ang)
            c = body_center(x)
            vp.append(c + np.array([0.0, math.cos(ang) * ry * 1.02, math.sin(ang) * rz * 1.02 + 0.004 * math.sin(x * 90)]))
        glow.add(*body_parts(loft(np.array(vp), lambda i, s, a: (0.0021, 0.0021), 8, True, True)))
    return spec, glow


def body_parts(mesh):
    return mesh.v, mesh.n, mesh.uv, [tuple(t) for t in mesh.idx]


# ---------------------------------------------------------------------------
# Texturas
# ---------------------------------------------------------------------------
def fbm(size, octaves=5, seed=7):
    rng = np.random.default_rng(seed)
    out = np.zeros((size, size))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        res = 4 * 2 ** o
        grid = rng.random((res + 1, res + 1))
        grid[-1, :], grid[:, -1] = grid[0, :], grid[:, 0]  # repetível
        img = Image.fromarray((grid * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
        out += amp * np.asarray(img, float) / 255
        total += amp
        amp *= 0.5
    return out / total


def textures():
    s = 512
    yy, xx = np.mgrid[0:s, 0:s] / s
    n = fbm(s, 6, 3)
    # veias orgânicas: bordas de um padrão de ruído deformado
    warp = fbm(s, 4, 11)
    veins = np.abs(np.sin((n * 9 + warp * 4) * math.pi))
    veins = np.clip(1 - veins * 6, 0, 1) ** 1.5
    plates = (np.abs(np.sin(xx * math.pi * 10)) ** 0.3)  # costuras entre placas
    base = np.stack([24 + 10 * n, 30 + 14 * n, 44 + 20 * n], -1)  # grafite azulado
    irid = np.stack([12 * np.sin(yy * 6.28 + 1), 18 * np.sin(yy * 6.28 + 2.5), 26 * np.sin(yy * 6.28 + 4)], -1)  # brilho iridescente
    color = base + irid * 0.6 + veins[..., None] * np.array([20, 70, 110])
    color *= (0.75 + 0.25 * plates)[..., None]
    body_d = np.clip(color, 0, 255)
    spec = np.clip(140 + 80 * (1 - veins) * plates - 60 * n, 0, 255)
    body_s = np.stack([spec, spec, spec], -1)

    g = 128
    gy, gx = np.mgrid[0:g, 0:g] / g
    pulse = 0.5 + 0.5 * np.sin(gx * math.pi * 6)
    glow = np.stack([40 + 90 * pulse, 150 + 80 * pulse, 255 + 0 * pulse], -1)
    glow += (fbm(g, 3, 5)[..., None] * 40)
    glow_d = np.clip(glow, 0, 255)
    return {'xeno_body_d': body_d, 'xeno_body_s': body_s, 'xeno_glow_d': glow_d}


def write_dds(path, rgb):
    """DDS A8R8G8B8 (BGRA) com cadeia completa de mipmaps."""
    img = Image.fromarray(rgb.astype(np.uint8), 'RGB').convert('RGBA')
    w, h = img.size
    levels = []
    while True:
        a = np.asarray(img)
        levels.append(a[..., [2, 1, 0, 3]].tobytes())
        if img.size == (1, 1) or min(img.size) == 1:
            break
        img = img.resize((max(1, img.size[0] // 2), max(1, img.size[1] // 2)), Image.LANCZOS)
    flags = 0x1 | 0x2 | 0x4 | 0x8 | 0x1000 | 0x20000
    header = struct.pack('<4s7I44x', b'DDS ', 124, flags, h, w, w * 4, 0, len(levels))
    pf = struct.pack('<8I', 32, 0x41, 0, 32, 0x00FF0000, 0x0000FF00, 0x000000FF, 0xFF000000)
    caps = struct.pack('<4I4x', 0x1000 | 0x400000 | 0x8, 0, 0, 0)
    with open(path, 'wb') as f:
        f.write(header + pf + caps + b''.join(levels))
    return len(levels)


# ---------------------------------------------------------------------------
# XML do CodeWalker
# ---------------------------------------------------------------------------
def fmt(x):
    return ('%.6f' % x).rstrip('0').rstrip('.') if abs(x) > 1e-9 else '0'


def geometry_xml(shader_index, mesh):
    v, n, uv, idx = mesh.arrays()
    lo, hi = v.min(0), v.max(0)
    lines = []
    for p, q, t in zip(v, n, uv):
        lines.append('       %s %s %s   %s %s %s   255 255 255 255   %s %s' % (
            fmt(p[0]), fmt(p[1]), fmt(p[2]), fmt(q[0]), fmt(q[1]), fmt(q[2]), fmt(t[0]), fmt(t[1])))
    flat = idx.reshape(-1)
    if len(v) > 65535:
        raise SystemExit('geometria com mais de 65535 vértices: %d' % len(v))
    ilines = ['       ' + ' '.join(str(i) for i in flat[k:k + 24]) for k in range(0, len(flat), 24)]
    return '\n'.join([
        '    <Item>',
        '     <ShaderIndex value="%d" />' % shader_index,
        '     <BoundingBoxMin x="%s" y="%s" z="%s" w="0" />' % tuple(fmt(c) for c in lo),
        '     <BoundingBoxMax x="%s" y="%s" z="%s" w="0" />' % tuple(fmt(c) for c in hi),
        '     <VertexBuffer>',
        '      <Flags value="0" />',
        '      <Layout type="GTAV1">',
        '       <Position />', '       <Normal />', '       <Colour0 />', '       <TexCoord0 />',
        '      </Layout>',
        '      <Data>', *lines, '      </Data>',
        '     </VertexBuffer>',
        '     <IndexBuffer>', '      <Data>', *ilines, '      </Data>', '     </IndexBuffer>',
        '    </Item>',
    ])


def drawable_xml(spec, glow):
    allv = np.vstack([spec.arrays()[0], glow.arrays()[0]])
    lo, hi = allv.min(0), allv.max(0)
    center = (lo + hi) / 2
    radius = float(np.linalg.norm(allv - center, axis=1).max())
    tex = lambda pname, tname: '     <Item name="%s" type="Texture">\n      <Name>%s</Name>\n     </Item>' % (pname, tname)
    vec = lambda pname, x, y=0, z=0, w=0: '     <Item name="%s" type="Vector" x="%s" y="%s" z="%s" w="%s" />' % (pname, fmt(x), fmt(y), fmt(z), fmt(w))
    shaders = '\n'.join([
        '   <Item>', '    <Name>spec</Name>', '    <FileName>spec.sps</FileName>', '    <RenderBucket value="0" />', '    <Parameters>',
        tex('DiffuseSampler', 'xeno_body_d'), tex('SpecSampler', 'xeno_body_s'),
        vec('specularFresnel', 0.97), vec('specularFalloffMult', 70), vec('specularIntensityMult', 0.9),
        vec('specMapIntMask', 1, 0, 0), vec('wetnessMultiplier', 1), vec('useTessellation', 0), vec('HardAlphaBlend', 1),
        vec('globalAnimUV0', 1, 0, 0), vec('globalAnimUV1', 0, 1, 0),
        '    </Parameters>', '   </Item>',
        '   <Item>', '    <Name>emissivestrong</Name>', '    <FileName>emissivestrong.sps</FileName>', '    <RenderBucket value="0" />', '    <Parameters>',
        tex('DiffuseSampler', 'xeno_glow_d'),
        vec('globalAnimUV0', 1, 0, 0), vec('globalAnimUV1', 0, 1, 0), vec('emissiveMultiplier', 6),
        vec('useTessellation', 0), vec('HardAlphaBlend', 1), vec('matMaterialColorScale', 1, 0, 0, 1),
        '    </Parameters>', '   </Item>',
    ])
    return '\n'.join([
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<Drawable>',
        ' <Name>%s</Name>' % NAME,
        ' <BoundingSphereCenter x="%s" y="%s" z="%s" />' % tuple(fmt(c) for c in center),
        ' <BoundingSphereRadius value="%s" />' % fmt(radius),
        ' <BoundingBoxMin x="%s" y="%s" z="%s" />' % tuple(fmt(c) for c in lo),
        ' <BoundingBoxMax x="%s" y="%s" z="%s" />' % tuple(fmt(c) for c in hi),
        ' <LodDistHigh value="500" />', ' <LodDistMed value="9998" />', ' <LodDistLow value="9998" />', ' <LodDistVlow value="9998" />',
        ' <FlagsHigh value="1" />', ' <FlagsMed value="0" />', ' <FlagsLow value="0" />', ' <FlagsVlow value="0" />',
        ' <ShaderGroup>', '  <Shaders>', shaders, '  </Shaders>', ' </ShaderGroup>',
        ' <DrawableModelsHigh>', '  <Item>',
        '   <RenderMask value="255" />', '   <Flags value="0" />', '   <HasSkin value="0" />', '   <BoneIndex value="0" />', '   <Unknown1 value="0" />',
        '   <Geometries>', geometry_xml(0, spec), geometry_xml(1, glow), '   </Geometries>',
        '  </Item>', ' </DrawableModelsHigh>',
        ' <Lights />',
        '</Drawable>', '',
    ])


def ytd_xml(entries):
    items = []
    for name, (w, h, mips) in entries.items():
        items.append('\n'.join([
            ' <Item>', '  <Name>%s</Name>' % name, '  <Unk32 value="0" />', '  <Usage>UNKNOWN</Usage>', '  <UsageFlags>0</UsageFlags>',
            '  <ExtraFlags value="0" />', '  <Width value="%d" />' % w, '  <Height value="%d" />' % h, '  <MipLevels value="%d" />' % mips,
            '  <Format>D3DFMT_A8R8G8B8</Format>', '  <FileName>%s.dds</FileName>' % name, ' </Item>']))
    return '<?xml version="1.0" encoding="UTF-8"?>\n<TextureDictionary>\n' + '\n'.join(items) + '\n</TextureDictionary>\n'


# ---------------------------------------------------------------------------
# Prévia
# ---------------------------------------------------------------------------
def preview(spec, glow, path, elev, azim, title):
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    from mpl_toolkits.mplot3d.art3d import Poly3DCollection
    fig = plt.figure(figsize=(9, 6), dpi=140)
    ax = fig.add_subplot(111, projection='3d')
    ax.set_facecolor('#1b222c')
    fig.patch.set_facecolor('#1b222c')
    light = normalize(np.array([0.4, -0.6, 0.7]))
    polys, cols = [], []
    for mesh, kind in ((spec, 'spec'), (glow, 'glow')):
        v, n, _, idx = mesh.arrays()
        for a, b, c in idx:
            tri = v[[a, b, c]]
            fn = normalize(np.cross(tri[1] - tri[0], tri[2] - tri[0]))
            d = max(0.0, float(np.dot(fn, light)))
            if kind == 'spec':
                col = np.array([0.30, 0.37, 0.48]) * (0.30 + 0.70 * d) + np.array([0.45, 0.65, 0.8]) * d ** 10
            else:
                col = np.array([0.35, 0.75, 1.0]) * (0.85 + 0.15 * d)
            polys.append(tri)
            cols.append(np.clip(col, 0, 1))
    ax.add_collection3d(Poly3DCollection(polys, facecolors=cols, edgecolors='none'))
    allv = np.vstack([spec.arrays()[0], glow.arrays()[0]])
    c, r = (allv.min(0) + allv.max(0)) / 2, (allv.max(0) - allv.min(0)).max() / 2
    ax.set_xlim(c[0] - r, c[0] + r); ax.set_ylim(c[1] - r, c[1] + r); ax.set_zlim(c[2] - r, c[2] + r)
    ax.set_box_aspect((1, 1, 1), zoom=1.7)
    ax.view_init(elev=elev, azim=azim)
    ax.axis('off')
    ax.set_title(title, color='#9fd8ff')
    fig.savefig(path, bbox_inches='tight', facecolor=fig.get_facecolor())
    plt.close(fig)


def main():
    os.makedirs(OUT, exist_ok=True)
    spec, glow = build()
    tex = textures()
    entries = {}
    for name, rgb in tex.items():
        mips = write_dds(os.path.join(OUT, name + '.dds'), rgb)
        entries[name] = (rgb.shape[1], rgb.shape[0], mips)
        Image.fromarray(rgb.astype(np.uint8)).save(os.path.join(OUT, name + '.png'))
    with open(os.path.join(OUT, NAME + '.ydr.xml'), 'w') as f:
        f.write(drawable_xml(spec, glow))
    with open(os.path.join(OUT, NAME + '.ytd.xml'), 'w') as f:
        f.write(ytd_xml(entries))
    sv, gv = len(spec.v), len(glow.v)
    print('vertices: corpo=%d brilho=%d | triangulos: corpo=%d brilho=%d' % (sv, gv, len(spec.idx), len(glow.idx)))
    if '--no-preview' not in sys.argv:
        preview(spec, glow, os.path.join(OUT, 'preview_lado.png'), 8, -90, 'Pistola Xeno — lateral')
        preview(spec, glow, os.path.join(OUT, 'preview_34.png'), 22, -55, 'Pistola Xeno — 3/4')
        preview(spec, glow, os.path.join(OUT, 'preview_frente.png'), 12, -5, 'Pistola Xeno — emissor')


if __name__ == '__main__':
    main()
