#!/usr/bin/env python3
"""
Gerador procedural dos objetos próprios do Projeto ET (Fort Zancudo v2). Spec: fort-zancudo-projeto-et.md §4, §8.

Objetos (nome do modelo = nome do ydr/ytd):
  spc_z_throne      trono dos líderes (1,1 x 0,9 x 2,3 m), metal escuro com veios verdes que brilham, com colisão
  spc_z_crown       coroa (anel + 7 pontas + gema), dourada; presa no osso da cabeça do líder
  spc_z_cape        capa de rei (roxa com barra dourada), presa no osso do tronco
  spc_z_flyer       panfleto A4 colado em poste, com texto legível
  spc_z_page        página rasgada no chão do hangar, com texto legível
  spc_z_chalkboard  lousa "PLANEJAMENTO PROS ETs" com cavalete, com colisão
  spc_z_footprints  trilha de pegadas de 3 dedos (geometria rente ao chão)

Saída em build/: <nome>.ydr.xml, <nome>.ytd.xml, texturas .dds (+ .png para revisão), spc_zancudo_props.ytyp.xml
e prévias. Depois, tools/cwconvert gera os binários Gen9 (ver build.sh).

Eixos: +Z = cima, -Y = frente do objeto (para onde o trono "olha" e o lado legível do papel e da lousa), origem = chão no centro. Metros.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'xeno-pistol'))
import generate as xg  # noqa: E402  (Mesh, loft, ellipsoid, smooth_normals, fmt, geometry_xml, write_dds, ytd_xml, fbm)

OUT = os.path.join(HERE, 'build')
Mesh, fmt = xg.Mesh, xg.fmt
YTYP_NAME = 'spc_zancudo_props'


# ---------------------------------------------------------------------------
# Primitivas
# ---------------------------------------------------------------------------
def box(lo, hi, uv_scale=1.0):
    """Caixa com normais por face (bordas vivas) e UV por face."""
    lo, hi = np.array(lo, float), np.array(hi, float)
    m = Mesh()
    faces = [  # normal, eixo u, eixo v
        ((1, 0, 0), 1, 2), ((-1, 0, 0), 1, 2), ((0, 1, 0), 0, 2), ((0, -1, 0), 0, 2), ((0, 0, 1), 0, 1), ((0, 0, -1), 0, 1),
    ]
    for n, ua, va in faces:
        n = np.array(n, float)
        ax = int(np.argmax(np.abs(n)))
        fixed = hi[ax] if n[ax] > 0 else lo[ax]
        corners = []
        for a, b in ((0, 0), (1, 0), (1, 1), (0, 1)):
            p = np.zeros(3)
            p[ax] = fixed
            p[ua] = lo[ua] if a == 0 else hi[ua]
            p[va] = lo[va] if b == 0 else hi[va]
            corners.append(p)
        uvs = [((c[ua] - lo[ua]) * uv_scale, (c[va] - lo[va]) * uv_scale) for c in corners]
        # ordem anti-horária vista de fora
        tri = [(0, 1, 2), (0, 2, 3)]
        test = np.cross(corners[1] - corners[0], corners[2] - corners[0])
        if np.dot(test, n) < 0:
            tri = [(0, 2, 1), (0, 3, 2)]
        m.add(corners, [n] * 4, uvs, tri)
    return m


def cone(base_center, radius, height, segs=12, axis=(0, 0, 1)):
    c = np.array(base_center, float)
    ax = np.array(axis, float) / np.linalg.norm(axis)
    side = np.cross(ax, [1, 0, 0]) if abs(ax[0]) < 0.9 else np.cross(ax, [0, 1, 0])
    side /= np.linalg.norm(side)
    up = np.cross(ax, side)
    path = [c + ax * height * t for t in np.linspace(0, 1, 6)]
    frames = (np.tile(ax, (6, 1)), np.tile(side, (6, 1)), np.tile(up, (6, 1)))
    return xg.loft(path, lambda i, s, a: (radius * (1 - s) + 1e-4, radius * (1 - s) + 1e-4), segs, True, False, frames=frames)


def merge(*meshes):
    out = Mesh()
    for m in meshes:
        v, n, uv, idx = m.arrays()
        out.add(v, n, uv, [tuple(t) for t in idx])
    return out


def transform(m, rot_z=0.0, offset=(0, 0, 0), scale=1.0):
    v, n, uv, idx = m.arrays()
    c, s = math.cos(rot_z), math.sin(rot_z)
    R = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    out = Mesh()
    out.add(v @ R.T * scale + np.array(offset), n @ R.T, uv, [tuple(t) for t in idx])
    return out


def quad(w, h, center=(0, 0, 0), facing='y', double=True):
    """Retângulo (papel, lousa). facing='y' = em pé olhando para -Y; 'z' = deitado olhando para cima."""
    cx, cy, cz = center
    if facing == 'y':
        pts = [(cx - w / 2, cy, cz - h / 2), (cx + w / 2, cy, cz - h / 2), (cx + w / 2, cy, cz + h / 2), (cx - w / 2, cy, cz + h / 2)]
        n = (0, -1, 0)
    else:
        pts = [(cx - w / 2, cy - h / 2, cz), (cx + w / 2, cy - h / 2, cz), (cx + w / 2, cy + h / 2, cz), (cx - w / 2, cy + h / 2, cz)]
        n = (0, 0, 1)
    uvs = [(0, 1), (1, 1), (1, 0), (0, 0)]
    m = Mesh()
    pts = [np.array(p, float) for p in pts]
    tri = [(0, 1, 2), (0, 2, 3)]
    if np.dot(np.cross(pts[1] - pts[0], pts[2] - pts[0]), n) < 0:
        tri = [(0, 2, 1), (0, 3, 2)]
    m.add(pts, [n] * 4, uvs, tri)
    if double:  # verso (mesma textura espelhada): papel visto por trás não some
        back = [p - np.array(n) * 0.0005 for p in pts]
        m.add(back, [tuple(-np.array(n))] * 4, [(1 - u, v) for u, v in uvs], [(a, c, b) for a, b, c in tri])
    return m


# ---------------------------------------------------------------------------
# Texturas
# ---------------------------------------------------------------------------
FONT_DIRS = ['/usr/share/fonts/truetype/dejavu', '/usr/share/fonts/truetype/liberation', '/usr/share/fonts/TTF', 'C:/Windows/Fonts']


def font(names, size):
    for d in FONT_DIRS:
        for n in names:
            p = os.path.join(d, n)
            if os.path.exists(p):
                return ImageFont.truetype(p, size)
    raise SystemExit('fonte não encontrada (instale DejaVu ou Liberation): %s' % names)


def noise(size, seed, octaves=5):
    return xg.fbm(size, octaves=octaves, seed=seed)


def wrap(draw, text, fnt, width):
    lines = []
    for para in text.split('\n'):
        words, cur = para.split(' '), ''
        for w in words:
            t = (cur + ' ' + w).strip()
            if draw.textlength(t, font=fnt) <= width:
                cur = t
            else:
                lines.append(cur)
                cur = w
        lines.append(cur)
    return lines


def paper_texture(seed, title, body, size=(512, 724), torn=False, stain=0.0):
    w, h = size
    n = noise(max(w, h), seed)[:h, :w]
    base = np.stack([232 + 14 * n, 226 + 12 * n, 205 + 10 * n], -1)
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), 'RGB')
    d = ImageDraw.Draw(img)
    big = font(['DejaVuSans-Bold.ttf', 'LiberationSans-Bold.ttf'], 54)
    txt = font(['DejaVuSans.ttf', 'LiberationSans-Regular.ttf'], 30)
    y = 46
    for line in wrap(d, title, big, w - 70):
        tw = d.textlength(line, font=big)
        d.text(((w - tw) / 2, y), line, font=big, fill=(150, 18, 18))
        y += 62
    y += 20
    d.line((40, y, w - 40, y), fill=(60, 60, 60), width=3)
    y += 26
    for line in wrap(d, body, txt, w - 80):
        d.text((40, y), line, font=txt, fill=(28, 28, 28))
        y += 38
    if stain > 0:
        s = noise(max(w, h), seed + 3, 4)[:h, :w]
        a = np.asarray(img).astype(float)
        mask = np.clip((s - (1 - stain)) * 4, 0, 1)[..., None]
        a = a * (1 - 0.35 * mask) + np.array([120, 100, 60]) * 0.35 * mask
        img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    if torn:  # borda inferior rasgada (cor de fundo escura: o pedaço "falta")
        a = np.asarray(img).copy()
        edge = (noise(w, seed + 9, 3)[0] * 40 + 40).astype(int)
        for x in range(w):
            a[h - edge[x]:, x] = (40, 36, 30)
        img = Image.fromarray(a)
    return np.asarray(img.filter(ImageFilter.GaussianBlur(0.4))).astype(float)


def fit(draw, text, names, size, width):
    """Maior fonte (a partir de `size`) em que o texto cabe na largura."""
    while size > 12:
        f = font(names, size)
        if draw.textlength(text, font=f) <= width:
            return f
        size -= 2
    return font(names, size)


def chalkboard_texture():
    w, h = 1024, 683
    n = noise(1024, 41)[:h, :w]
    base = np.stack([34 + 10 * n, 52 + 12 * n, 40 + 10 * n], -1)
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), 'RGB')
    d = ImageDraw.Draw(img)
    chalk = (236, 236, 226)
    title = 'PLANEJAMENTO PROS ETs'
    head = fit(d, title, ['DejaVuSans-Bold.ttf', 'LiberationSans-Bold.ttf'], 74, w - 120)
    d.text(((w - d.textlength(title, font=head)) / 2, 40), title, font=head, fill=chalk)
    d.line((90, 132, w - 90, 132), fill=chalk, width=4)
    items = ['1. Adaptação ao ar', '2. Condicionamento físico', '3. Disciplina e obediência', '4. Treino com armamento XR-9',
             '5. "Super alienígenas" a serviço da nação']
    longest = max(items, key=len)
    txt = fit(d, longest, ['DejaVuSans.ttf', 'LiberationSans-Regular.ttf'], 46, w - 200)
    y = 165
    for it in items:
        d.text((100, y), it, font=txt, fill=chalk)
        y += 76
    # desenho de giz: cabeça de alienígena no canto inferior direito, abaixo da lista
    cx, cy = w - 150, h - 95
    d.ellipse((cx - 55, cy - 75, cx + 55, cy + 75), outline=chalk, width=5)
    d.ellipse((cx - 38, cy - 25, cx - 8, cy + 12), outline=chalk, width=4)
    d.ellipse((cx + 8, cy - 25, cx + 38, cy + 12), outline=chalk, width=4)
    a = np.asarray(img.filter(ImageFilter.GaussianBlur(0.8))).astype(float)
    a = a + noise(1024, 43, 3)[:h, :w, None] * 10  # poeira de giz
    return np.clip(a, 0, 255)


def metal_texture(seed, tint, vein=None, size=512):
    n = noise(size, seed)
    base = np.stack([tint[0] + 30 * n, tint[1] + 30 * n, tint[2] + 30 * n], -1)
    if vein is not None:
        v = noise(size, seed + 1, 3)
        lines = np.exp(-((v - 0.5) ** 2) / 0.0008)
        base = base * (1 - lines[..., None]) + np.array(vein) * lines[..., None]
    return np.clip(base, 0, 255)


def solid(rgb, size=64, seed=1, var=12):
    n = noise(size, seed, 3)
    return np.clip(np.stack([rgb[0] + var * n, rgb[1] + var * n, rgb[2] + var * n], -1), 0, 255)


def fabric_texture(seed, color, trim):
    size = 512
    n = noise(size, seed, 4)
    yy, xx = np.mgrid[0:size, 0:size]
    weave = (np.sin(xx * 0.9) * np.sin(yy * 0.9)) * 6
    base = np.stack([color[0] + 22 * n + weave, color[1] + 18 * n + weave, color[2] + 22 * n + weave], -1)
    band = (yy > size - 46)
    base[band] = np.array(trim) + 30 * n[band][..., None]
    return np.clip(base, 0, 255)


# ---------------------------------------------------------------------------
# Objetos
# ---------------------------------------------------------------------------
def throne():
    w, d = 1.10, 0.90
    parts_metal = [
        box((-w / 2, -d / 2, 0.0), (w / 2, d / 2, 0.12)),                 # base
        box((-0.42, -0.38, 0.12), (0.42, 0.30, 0.52)),                    # assento
        box((-w / 2, -0.40, 0.12), (-0.40, 0.34, 0.86)),                  # braço esquerdo
        box((0.40, -0.40, 0.12), (w / 2, 0.34, 0.86)),                    # braço direito
        box((-0.46, 0.30, 0.12), (0.46, 0.44, 2.05)),                     # encosto
    ]
    crest = []
    for k in range(7):  # pontas no alto do encosto, a do meio mais alta
        x = -0.40 + k * (0.80 / 6)
        hgt = 0.18 + 0.22 * (1 - abs(k - 3) / 3)
        crest.append(cone((x, 0.37, 2.05), 0.06, hgt, 10))
    cushion = box((-0.38, -0.36, 0.52), (0.38, 0.28, 0.58))
    veins = [box((-0.43, 0.295, 0.30 + k * 0.42), (0.43, 0.30, 0.33 + k * 0.42)) for k in range(4)]
    gem = xg.ellipsoid((0.0, 0.295, 1.85), (0.09, 0.03, 0.12), 16, 10)
    geoms = [
        ('metal', merge(*parts_metal, *crest)),
        ('cushion', cushion),
        ('glow', merge(*veins, gem)),
    ]
    textures = {
        'spc_z_throne_metal': metal_texture(11, (38, 40, 48), vein=(60, 120, 70)),
        'spc_z_throne_cushion': fabric_texture(12, (70, 20, 90), (200, 160, 60)),
        'spc_z_throne_glow': solid((90, 255, 140), seed=13),
    }
    shaders = {'metal': ('spec', 'spc_z_throne_metal'), 'cushion': ('normal', 'spc_z_throne_cushion'), 'glow': ('emissive', 'spc_z_throne_glow')}
    bounds = [((-w / 2, -d / 2, 0.0), (w / 2, d / 2, 0.58)), ((-0.46, 0.30, 0.58), (0.46, 0.44, 2.3))]
    return geoms, shaders, textures, bounds


def crown():
    band = xg.torus((0, 0, 0), 0.105, 0.012, 48, 10)  # o torus do gerador fica no plano YZ: girar para ficar deitado
    v, n, uv, idx = band.arrays()
    R = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], float)  # YZ → XY
    ring = Mesh(); ring.add(v @ R.T, n @ R.T, uv, [tuple(t) for t in idx])
    wall = xg.loft([(0, 0, 0.0), (0, 0, 0.055)], lambda i, s, a: (0.105, 0.105), 40, False, False,
                   frames=(np.tile([0, 0, 1.0], (2, 1)), np.tile([1.0, 0, 0], (2, 1)), np.tile([0, 1.0, 0], (2, 1))))
    spikes = []
    for k in range(7):
        a = 2 * math.pi * k / 7
        hgt = 0.075 if k % 2 == 0 else 0.055
        spikes.append(cone((0.100 * math.cos(a), 0.100 * math.sin(a), 0.05), 0.018, hgt, 8))
    gems = [xg.ellipsoid((0.108 * math.cos(2 * math.pi * k / 7), 0.108 * math.sin(2 * math.pi * k / 7), 0.03), (0.010, 0.010, 0.010), 10, 6) for k in range(7)]
    geoms = [('gold', merge(ring, transform(ring, offset=(0, 0, 0.055)), wall, *spikes)), ('glow', merge(*gems))]
    textures = {'spc_z_crown_gold': metal_texture(21, (190, 150, 50)), 'spc_z_crown_glow': solid((110, 255, 150), seed=22)}
    shaders = {'gold': ('spec', 'spc_z_crown_gold'), 'glow': ('emissive', 'spc_z_crown_glow')}
    return geoms, shaders, textures, []


def cape():
    """Folha curva: de um ombro ao outro (0,52 m), descendo 1,25 m e abrindo na barra. Frente e verso."""
    cols, rows = 18, 24
    verts, uvs = [], []
    for r in range(rows + 1):
        t = r / rows
        width = 0.52 + 0.38 * t
        depth = 0.10 + 0.10 * t
        for c in range(cols + 1):
            s = c / cols
            ang = math.pi * (s - 0.5)
            x = math.sin(ang) * width / 2
            y = -math.cos(ang) * depth - 0.02 * math.sin(t * 9 + s * 5) * t  # ondas leves
            verts.append((x, y, -1.25 * t))
            uvs.append((s, t))
    verts = np.array(verts)
    tris = []
    row = cols + 1
    for r in range(rows):
        for c in range(cols):
            a, b, cc, d = r * row + c, r * row + c + 1, (r + 1) * row + c, (r + 1) * row + c + 1
            tris += [(a, cc, b), (b, cc, d)]
    front = Mesh(); front.add(verts, xg.smooth_normals(verts, tris), uvs, tris)
    back = Mesh(); back.add(verts + np.array([0, 0.004, 0]), -xg.smooth_normals(verts, tris), uvs, [(a, c, b) for a, b, c in tris])
    collar = xg.torus((0, -0.02, 0), 0.0, 0.0, 4, 4) if False else None
    geoms = [('cloth', merge(front, back))]
    textures = {'spc_z_cape_cloth': fabric_texture(31, (92, 20, 110), (210, 170, 60))}
    shaders = {'cloth': ('normal', 'spc_z_cape_cloth')}
    return geoms, shaders, textures, []


def flyer():
    geoms = [('paper', quad(0.21, 0.297, (0, 0, 0.0), 'y'))]
    tex = paper_texture(51, 'ALIENÍGENAS NO FORT ZANCUDO',
                        'ELES ESTÃO ENTRE NÓS. NÃO ACREDITE NO EXÉRCITO.\n\nLuzes saindo do chão perto dos hangares. '
                        'Sirene que não é daqui. Soldados que somem.\n\nPROCURE ONDE A GRAMA NÃO CRESCE.', stain=0.25)
    return geoms, {'paper': ('normal', 'spc_z_flyer_d')}, {'spc_z_flyer_d': tex}, []


def page():
    geoms = [('paper', quad(0.21, 0.26, (0, 0, 0.003), 'z'))]
    tex = paper_texture(61, 'RECRUTAS — SETOR 4', 'X-01 (apto)\nX-02 (agressivo)\nX-03 (aprendeu bilhar)\nX-04 (fugiu? NÃO RELATAR)',
                        size=(512, 634), torn=True, stain=0.4)
    return geoms, {'paper': ('normal', 'spc_z_page_d')}, {'spc_z_page_d': tex}, []


def chalkboard():
    bw, bh, z0 = 1.80, 1.20, 0.75
    board = quad(bw, bh, (0, -0.025, z0 + bh / 2), 'y', double=False)
    frame = [box((-bw / 2 - 0.05, -0.02, z0 - 0.05), (bw / 2 + 0.05, 0.03, z0)),
             box((-bw / 2 - 0.05, -0.02, z0 + bh), (bw / 2 + 0.05, 0.03, z0 + bh + 0.05)),
             box((-bw / 2 - 0.05, -0.02, z0), (-bw / 2, 0.03, z0 + bh)),
             box((bw / 2, -0.02, z0), (bw / 2 + 0.05, 0.03, z0 + bh)),
             box((-bw / 2, -0.06, z0 - 0.04), (bw / 2, -0.02, z0 - 0.01))]       # aparador do giz
    legs = [box((x - 0.03, -0.30, 0.0), (x + 0.03, 0.30, 0.04)) for x in (-0.8, 0.8)]
    legs += [box((x - 0.025, -0.02, 0.0), (x + 0.025, 0.03, z0)) for x in (-0.8, 0.8)]
    back = box((-bw / 2, 0.0, z0), (bw / 2, 0.02, z0 + bh))
    geoms = [('board', board), ('wood', merge(*frame, *legs, back))]
    textures = {'spc_z_chalkboard_d': chalkboard_texture(), 'spc_z_chalkboard_wood': metal_texture(71, (96, 64, 38))}
    shaders = {'board': ('normal', 'spc_z_chalkboard_d'), 'wood': ('normal', 'spc_z_chalkboard_wood')}
    bounds = [((-bw / 2 - 0.05, -0.30, 0.0), (bw / 2 + 0.05, 0.30, z0 + bh + 0.05))]
    return geoms, shaders, textures, bounds


def footprints():
    prints = []
    for k in range(10):  # trilha de 4,5 m em direção à escotilha (+Y); pés alternados
        side = -0.13 if k % 2 == 0 else 0.13
        y = -2.2 + k * 0.48
        rot = math.radians(6 if k % 2 == 0 else -6)
        heel = xg.ellipsoid((0, -0.06, 0.0), (0.045, 0.06, 0.006), 12, 6)
        toes = [xg.ellipsoid((dx, 0.06 + dy, 0.0), (0.018, 0.05, 0.005), 10, 6) for dx, dy in ((-0.045, 0.0), (0.0, 0.02), (0.045, 0.0))]
        prints.append(transform(merge(heel, *toes), rot, (side, y, 0.004)))
    geoms = [('mud', merge(*prints))]
    return geoms, {'mud': ('normal', 'spc_z_footprints_d')}, {'spc_z_footprints_d': solid((52, 40, 28), 128, 81, 18)}, []


OBJECTS = {
    'spc_z_throne': (throne, 120.0),
    'spc_z_crown': (crown, 60.0),
    'spc_z_cape': (cape, 60.0),
    'spc_z_flyer': (flyer, 40.0),
    'spc_z_page': (page, 30.0),
    'spc_z_chalkboard': (chalkboard, 80.0),
    'spc_z_footprints': (footprints, 40.0),
}


# ---------------------------------------------------------------------------
# XML
# ---------------------------------------------------------------------------
def shader_xml(kind, tex):
    t = lambda p, n: '     <Item name="%s" type="Texture">\n      <Name>%s</Name>\n     </Item>' % (p, n)
    v = lambda p, x, y=0, z=0, w=0: '     <Item name="%s" type="Vector" x="%s" y="%s" z="%s" w="%s" />' % (p, fmt(x), fmt(y), fmt(z), fmt(w))
    if kind == 'emissive':
        params = [t('DiffuseSampler', tex), v('globalAnimUV0', 1), v('globalAnimUV1', 0, 1), v('emissiveMultiplier', 4),
                  v('useTessellation', 0), v('HardAlphaBlend', 1), v('matMaterialColorScale', 1, 0, 0, 1)]
        name = 'emissivestrong'
    elif kind == 'spec':
        params = [t('DiffuseSampler', tex), t('SpecSampler', tex), v('specularFresnel', 0.97), v('specularFalloffMult', 60),
                  v('specularIntensityMult', 0.8), v('specMapIntMask', 1, 0, 0), v('wetnessMultiplier', 1), v('useTessellation', 0),
                  v('HardAlphaBlend', 1), v('globalAnimUV0', 1), v('globalAnimUV1', 0, 1)]
        name = 'spec'
    else:
        params = [t('DiffuseSampler', tex), v('useTessellation', 0), v('HardAlphaBlend', 1), v('globalAnimUV0', 1), v('globalAnimUV1', 0, 1)]
        name = 'default'
    return '\n'.join(['   <Item>', '    <Name>%s</Name>' % name, '    <FileName>%s.sps</FileName>' % name, '    <RenderBucket value="0" />',
                      '    <Parameters>', *params, '    </Parameters>', '   </Item>'])


def v3(tag, p):
    return '<%s x="%s" y="%s" z="%s" />' % (tag, fmt(p[0]), fmt(p[1]), fmt(p[2]))


def bounds_xml(boxes):
    """Colisão embutida: Composite com caixas (objeto dinâmico que colide com mapa, veículos, peds e tiros)."""
    if not boxes:
        return ''
    lo = np.min([b[0] for b in boxes], 0)
    hi = np.max([b[1] for b in boxes], 0)
    c = (lo + hi) / 2
    r = float(np.linalg.norm(hi - c))

    def common(blo, bhi, ind):
        bc = (np.array(blo) + np.array(bhi)) / 2
        size = np.array(bhi) - np.array(blo)
        vol = float(size[0] * size[1] * size[2])
        pad = ' ' * ind
        return '\n'.join(pad + x for x in [
            v3('BoxMin', blo), v3('BoxMax', bhi), v3('BoxCenter', bc), v3('SphereCenter', bc),
            '<SphereRadius value="%s" />' % fmt(float(np.linalg.norm(size) / 2)), '<Margin value="0.04" />',
            '<Volume value="%s" />' % fmt(vol), v3('Inertia', (1, 1, 1)), '<MaterialIndex value="0" />', '<MaterialColourIndex value="0" />',
            '<ProceduralID value="0" />', '<RoomID value="0" />', '<PedDensity value="0" />', '<UnkFlags value="0" />',
            '<PolyFlags value="0" />', '<UnkType value="1" />'])
    children = []
    for blo, bhi in boxes:
        children.append('\n'.join([
            '   <Item type="Box">', common(blo, bhi, 4),
            '    <CompositeTransform>\n     1 0 0 0\n     0 1 0 0\n     0 0 1 0\n     0 0 0 1\n    </CompositeTransform>',
            '    <CompositeFlags1>OBJECT</CompositeFlags1>',
            '    <CompositeFlags2>MAP_WEAPON, MAP_DYNAMIC, MAP_ANIMAL, MAP_COVER, MAP_VEHICLE, VEHICLE_NOT_BVH, VEHICLE_BVH, PED, RAGDOLL, ANIMAL, '
            'ANIMAL_RAGDOLL, OBJECT, PLANT, PROJECTILE, EXPLOSION, FORKLIFT_FORKS, TEST_WEAPON, TEST_CAMERA, TEST_AI, TEST_SCRIPT, TEST_VEHICLE_WHEEL, GLASS</CompositeFlags2>',
            '   </Item>']))
    return '\n'.join([' <Bounds type="Composite">', common(tuple(lo), tuple(hi), 2).replace('<UnkType value="1" />', '<UnkType value="1" />'),
                      '  <Children>', *children, '  </Children>', ' </Bounds>'])


def drawable_xml(name, geoms, shaders, lod):
    order = list(dict.fromkeys(k for k, _ in geoms))
    allv = np.vstack([m.arrays()[0] for _, m in geoms])
    lo, hi = allv.min(0), allv.max(0)
    center = (lo + hi) / 2
    radius = float(np.linalg.norm(allv - center, axis=1).max())
    sh = '\n'.join(shader_xml(*shaders[k]) for k in order)
    gx = '\n'.join(xg.geometry_xml(order.index(k), m) for k, m in geoms)
    return lo, hi, center, radius, '\n'.join([
        '<?xml version="1.0" encoding="UTF-8"?>', '<Drawable>', ' <Name>%s</Name>' % name,
        ' ' + v3('BoundingSphereCenter', center), ' <BoundingSphereRadius value="%s" />' % fmt(radius),
        ' ' + v3('BoundingBoxMin', lo), ' ' + v3('BoundingBoxMax', hi),
        ' <LodDistHigh value="%s" />' % fmt(lod), ' <LodDistMed value="9998" />', ' <LodDistLow value="9998" />', ' <LodDistVlow value="9998" />',
        ' <FlagsHigh value="1" />', ' <FlagsMed value="0" />', ' <FlagsLow value="0" />', ' <FlagsVlow value="0" />',
        ' <ShaderGroup>', '  <Shaders>', sh, '  </Shaders>', ' </ShaderGroup>',
        ' <DrawableModelsHigh>', '  <Item>', '   <RenderMask value="255" />', '   <Flags value="0" />', '   <HasSkin value="0" />',
        '   <BoneIndex value="0" />', '   <Unknown1 value="0" />', '   <Geometries>', gx, '   </Geometries>', '  </Item>', ' </DrawableModelsHigh>',
    ])


def ytyp_xml(archs):
    items = []
    for a in archs:
        items.append('\n'.join([
            '  <Item type="CBaseArchetypeDef">',
            '   <lodDist value="%s" />' % fmt(a['lod']), '   <flags value="32" />', '   <specialAttribute value="0" />',
            '   ' + v3('bbMin', a['lo']), '   ' + v3('bbMax', a['hi']), '   ' + v3('bsCentre', a['center']),
            '   <bsRadius value="%s" />' % fmt(a['radius']), '   <hdTextureDist value="%s" />' % fmt(min(a['lod'], 30.0)),
            '   <name>%s</name>' % a['name'], '   <textureDictionary>%s</textureDictionary>' % a['name'],
            '   <clipDictionary />', '   <drawableDictionary />', '   <physicsDictionary />',
            '   <assetType>ASSET_TYPE_DRAWABLE</assetType>', '   <assetName>%s</assetName>' % a['name'],
            '   <extensions />', '  </Item>']))
    return '\n'.join(['<?xml version="1.0" encoding="UTF-8"?>', '<CMapTypes>', ' <extensions />', ' <archetypes>', *items, ' </archetypes>',
                      ' <name>%s</name>' % YTYP_NAME, ' <dependencies />', ' <compositeEntityTypes />', '</CMapTypes>', ''])


# ---------------------------------------------------------------------------
# Prévia
# ---------------------------------------------------------------------------
def preview(name, geoms, textures, shaders, path):
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    from mpl_toolkits.mplot3d.art3d import Poly3DCollection
    fig = plt.figure(figsize=(6, 6), facecolor='#202024')
    ax = fig.add_subplot(111, projection='3d', facecolor='#202024')
    allv = []
    for key, m in geoms:
        v, n, uv, idx = m.arrays()
        tex = textures[shaders[key][1]]
        col = tex.reshape(-1, 3).mean(0) / 255
        light = np.clip(n[idx].mean(1) @ np.array([0.4, -0.6, 0.7]) * 0.6 + 0.5, 0.15, 1.0)
        ax.add_collection3d(Poly3DCollection(v[idx], facecolors=np.clip(col[None] * light[:, None], 0, 1), linewidths=0))
        allv.append(v)
    allv = np.vstack(allv)
    c = (allv.min(0) + allv.max(0)) / 2
    r = (allv.max(0) - allv.min(0)).max() / 2
    ax.set_xlim(c[0] - r, c[0] + r); ax.set_ylim(c[1] - r, c[1] + r); ax.set_zlim(c[2] - r, c[2] + r)
    ax.view_init(18, -60); ax.set_axis_off()
    ax.set_title(name, color='white')
    fig.savefig(path, bbox_inches='tight', facecolor=fig.get_facecolor())
    plt.close(fig)


def pot(rgb):
    """Textura em potência de 2 (o UV estica de volta para a proporção do objeto)."""
    h, w = rgb.shape[:2]
    p2 = lambda x: 1 << max(2, round(math.log2(x)))
    W, H = p2(w), p2(h)
    if (W, H) == (w, h):
        return rgb
    return np.asarray(Image.fromarray(rgb.astype(np.uint8)).resize((W, H), Image.LANCZOS)).astype(float)


def main():
    os.makedirs(OUT, exist_ok=True)
    archs = []
    for name, (fn, lod) in OBJECTS.items():
        geoms, shaders, textures, boxes = fn()
        entries = {}
        for tname, rgb in textures.items():
            rgb = pot(rgb)
            mips = xg.write_dds(os.path.join(OUT, tname + '.dds'), rgb)
            entries[tname] = (rgb.shape[1], rgb.shape[0], mips)
            Image.fromarray(rgb.astype(np.uint8)).save(os.path.join(OUT, tname + '.png'))
        lo, hi, center, radius, head = drawable_xml(name, geoms, shaders, lod)
        body = head + '\n' + (bounds_xml(boxes) + '\n' if boxes else '') + ' <Lights />\n</Drawable>\n'
        with open(os.path.join(OUT, name + '.ydr.xml'), 'w') as f:
            f.write(body)
        with open(os.path.join(OUT, name + '.ytd.xml'), 'w') as f:
            f.write(xg.ytd_xml(entries))
        archs.append({'name': name, 'lod': lod, 'lo': lo, 'hi': hi, 'center': center, 'radius': radius})
        nv = sum(len(m.v) for _, m in geoms)
        nt = sum(len(m.idx) for _, m in geoms)
        size = hi - lo
        print('%s: %.2f x %.2f x %.2f m | vertices=%d triangulos=%d | colisao=%d caixa(s)' % (name, size[0], size[1], size[2], nv, nt, len(boxes)))
        if '--no-preview' not in sys.argv:
            preview(name, geoms, textures, shaders, os.path.join(OUT, name + '_preview.png'))
    with open(os.path.join(OUT, YTYP_NAME + '.ytyp.xml'), 'w') as f:
        f.write(ytyp_xml(archs))


if __name__ == '__main__':
    main()
