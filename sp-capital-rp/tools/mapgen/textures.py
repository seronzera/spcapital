# Texturas procedurais da Locadora Capital (todas desenhadas por código, nada copiado).
import numpy as np
from lib import noise, rgb, solid

S = 512


def grid_lines(img, step, width, color, offset=0):
    h, w = img.shape[:2]
    for k in range(offset, h, step): img[k:k + width, :, :] = color
    for k in range(offset, w, step): img[:, k:k + width, :] = color
    return img


def tile_floor():
    n = noise(S, S, 3, 5); v = noise(S, S, 10, 3, seed=5)
    base = rgb('cfd0d0')[None, None] * (0.94 + 0.08 * n[..., None])
    vein = np.abs(np.sin((np.arange(S)[None, :] * 0.03 + 9 * v))) < 0.04
    base[vein] *= 0.88
    return grid_lines(base, 256, 2, rgb('9a9c9e'))


def wood_floor():
    img = np.zeros((S, S, 3)); g = noise(S, S, 2, 4, seed=8)
    rows = 8; ph = S // rows
    for r in range(rows):
        tone = rgb('9b6a3f') * (0.85 + 0.3 * np.random.default_rng(r).random())
        ys = slice(r * ph, (r + 1) * ph)
        grain = 0.9 + 0.1 * np.sin(np.arange(S)[None, :] * 0.11 + 5 * g[ys])
        img[ys] = tone[None, None] * grain[..., None]
        img[r * ph:r * ph + 2] = rgb('3a2614')
        cut = (r * 137) % S
        img[ys, cut:cut + 2] = rgb('3a2614')
    return img


def carpet():
    n = noise(S, S, 64, 2); m = noise(S, S, 4, 3, seed=3)
    return rgb('77706a')[None, None] * (0.8 + 0.25 * n[..., None] + 0.1 * m[..., None])


def plaster():
    return solid(256, rgb('ecebe6'), 0.025, 5)


def concrete_panel():
    n = noise(S, S, 6, 5); img = rgb('c9c6bf')[None, None] * (0.88 + 0.16 * n[..., None])
    img[:3, :] = img[:, :3] = rgb('7d7a74')
    for cy in (S // 4, 3 * S // 4):
        for cx in (S // 4, 3 * S // 4):
            yy, xx = np.ogrid[:S, :S]
            img[(yy - cy) ** 2 + (xx - cx) ** 2 < 36] = rgb('8e8b85')
    return img


def dark_panel():
    n = noise(256, 256, 8, 3); img = rgb('22252a')[None, None] * (0.9 + 0.15 * n[..., None])
    img[:, ::64] = rgb('121316')
    return img


def walnut_slats():
    img = np.zeros((S, S, 3)); g = noise(S, S, 2, 4, seed=11)
    for k in range(0, S, 32):
        tone = rgb('5a3920') * (0.85 + 0.3 * np.random.default_rng(k).random())
        grain = 0.9 + 0.12 * np.sin(np.arange(S)[:, None] * 0.09 + 4 * g[:, k:k + 32])
        img[:, k:k + 32] = tone[None, None] * grain[..., None]
        img[:, k + 26:k + 32] = rgb('140c07')
    return img


def oak():
    g = noise(S, S, 2, 4, seed=21)
    grain = 0.88 + 0.12 * np.sin(np.arange(S)[None, :] * 0.09 + 5 * g)
    return rgb('b8895a')[None, None] * grain[..., None]


def metal():
    n = noise(256, 256, 2, 3); streak = noise(256, 256, 64, 1, seed=4)
    streak = np.repeat(streak[:, :1], 256, 1)
    return rgb('9aa0a6')[None, None] * (0.85 + 0.1 * n[..., None] + 0.08 * streak[..., None])


def fabric(col):
    n = noise(256, 256, 4, 3); y, x = np.mgrid[:256, :256]
    weave = 0.92 + 0.08 * ((x // 2 + y // 2) % 2)
    return rgb(col)[None, None] * (weave * (0.9 + 0.15 * n))[..., None]


def leaves():
    n = noise(256, 256, 16, 3); m = noise(256, 256, 4, 2, seed=9)
    a, b = rgb('2f6b2a'), rgb('6fa245')
    return a[None, None] * (1 - n[..., None]) + b[None, None] * n[..., None] * (0.8 + 0.3 * m[..., None])


def bath_tile():
    img = solid(256, rgb('f2f3f3'), 0.02, 8)
    return grid_lines(img, 32, 1, rgb('b8bcbf'))


def ceiling():
    img = solid(256, rgb('eeeeec'), 0.03, 32)
    return grid_lines(img, 128, 2, rgb('b9b9b6'))


def paver():
    n = noise(S, S, 48, 2); m = noise(S, S, 4, 3, seed=2)
    img = rgb('8f9092')[None, None] * (0.85 + 0.2 * n[..., None] + 0.08 * m[..., None])
    for k in range(0, S, 128): img[k:k + 3] = rgb('5d5e60')
    for r in range(4):
        off = 0 if r % 2 == 0 else 128
        for k in range(off, S, 256): img[r * 128:(r + 1) * 128, k:k + 3] = rgb('5d5e60')
    return img


def flat(col, size=64):
    return np.ones((size, size, 3)) * rgb(col)[None, None]


def screen_brand():
    h = w = S; y, x = np.mgrid[:h, :w] / S
    img = np.stack([0.05 + 0.1 * x, 0.08 + 0.12 * x, 0.18 + 0.35 * (1 - y)], -1)
    band = (y > 0.62) & (y < 0.70); img[band] = rgb('ffcc33')
    # silhuetas de carro (formas próprias) em branco
    for cx in (0.2, 0.5, 0.8):
        body = (np.abs(x - cx) < 0.12) & (y > 0.44) & (y < 0.55)
        roof = (np.abs(x - cx) < 0.06) & (y > 0.36) & (y < 0.45)
        img[body | roof] = rgb('f4f4f4')
        for wx in (cx - 0.07, cx + 0.07):
            img[((x - wx) ** 2 + (y - 0.56) ** 2) < 0.0009] = rgb('11131c')
    img[(y > 0.12) & (y < 0.2) & (x > 0.1) & (x < 0.9)] = rgb('ffffff') * 0.92
    return img


def screen_info():
    y, x = np.mgrid[:S, :S] / S
    img = np.stack([0.95 - 0.1 * y, 0.95 - 0.1 * y, 0.97 - 0.05 * y], -1)
    img[(y < 0.18)] = rgb('11131c'); img[(y < 0.18) & (x < 0.3) & (x > 0.05) & (y > 0.06) & (y < 0.12)] = rgb('ffcc33')
    for i, yy in enumerate((0.3, 0.48, 0.66)):
        row = (y > yy) & (y < yy + 0.12)
        img[row & (x > 0.06) & (x < 0.62)] = rgb('d8dbe2')
        img[row & (x > 0.7) & (x < 0.94)] = rgb('ffcc33') if i == 2 else rgb('2a2f42')
    return img


def art(seed):
    rng = np.random.default_rng(seed); y, x = np.mgrid[:256, :256] / 256
    pal = [rgb(c) for c in ('ffcc33', 'ff8a3d', '2a2f42', '4f8fa8', 'f2efe8', '1b1d26')]
    img = np.ones((256, 256, 3)) * pal[4]
    for _ in range(7):
        c = pal[rng.integers(0, len(pal))]
        if rng.random() < 0.5:
            cx, cy, r = rng.random(3) * (1, 1, 0.3)
            img[((x - cx) ** 2 + (y - cy) ** 2) < r * r] = c
        else:
            x0, y0 = rng.random(2) * 0.8; img[(x > x0) & (x < x0 + rng.random() * 0.4) & (y > y0) & (y < y0 + rng.random() * 0.4)] = c
    return img


def books():
    img = np.zeros((256, 256, 3)); rng = np.random.default_rng(4)
    pal = [rgb(c) for c in ('7a2e2e', '2e4a7a', 'c9a227', '2e6b4a', 'e8e2d0', '3b3b3b', '8a5a2b')]
    x = 0
    while x < 256:
        wdt = int(rng.integers(6, 16)); c = pal[rng.integers(0, len(pal))]
        top = int(rng.integers(10, 50))
        img[top:, x:x + wdt] = c; img[top:, x + wdt - 1:x + wdt] = c * 0.5
        x += wdt
    return img


def cardboard():
    return solid(128, rgb('b08a5a'), 0.06, 8)


def keys_board():
    img = solid(256, rgb('2a2f42'), 0.03)
    for yy in range(16, 256, 32):
        for xx in range(12, 256, 24):
            img[yy:yy + 3, xx:xx + 3] = rgb('d0d4da')
            img[yy + 6:yy + 18, xx - 2:xx + 6] = rgb('ffcc33') if (xx + yy) % 3 else rgb('e8e2d0')
    return img


def whiteboard():
    img = solid(256, rgb('f7f7f5'), 0.01)
    img[40:44, 30:200] = rgb('2e4a7a'); img[70:73, 30:150] = rgb('7a2e2e'); img[100:103, 30:180] = rgb('2e4a7a')
    return img


def grass():
    return leaves() * 0.8


def soil():
    return solid(128, rgb('3b2a1e'), 0.15, 16)


# ---------------------------------------------------------------- v1.5: branco, porcelanato polido, vidros, telas
def porcelain():
    """Porcelanato branco polido 1,2 x 1,2 m (uma placa por textura), veios bem leves e rejunte fino."""
    n = noise(S, S, 2, 4, seed=21); v = noise(S, S, 6, 4, seed=22)
    base = rgb('f4f4f2')[None, None] * (0.985 + 0.02 * n[..., None])
    vein = np.abs(np.sin(np.arange(S)[None, :] * 0.012 + np.arange(S)[:, None] * 0.007 + 7 * v)) < 0.025
    base[vein] *= 0.965
    base[:2, :, :] = rgb('d9d9d6'); base[:, :2, :] = rgb('d9d9d6')
    return np.clip(base, 0, 1)


def porcelain_spec():
    img = np.ones((64, 64, 3)) * 0.95
    img[:1, :, :] = 0.2; img[:, :1, :] = 0.2           # rejunte fosco
    return img


def white_wall():
    return solid(256, rgb('f6f6f4'), 0.008, 5)


def white_gloss():
    """Marcenaria branca laqueada (armários, balcões): liso, com leve variação."""
    return solid(128, rgb('f7f7f5'), 0.006, 3)


def glass_out():
    """Vidro espelhado visto de fora: azul-acinzentado escuro com reflexo de céu em degradê."""
    y = np.linspace(0, 1, S)[:, None, None]
    top, bot = rgb('7d93a3'), rgb('26323c')
    img = top[None, None] * (1 - y) + bot[None, None] * y
    n = noise(S, S, 3, 3, seed=31)
    img = img * (0.95 + 0.08 * n[..., None])
    band = (np.abs(np.arange(S)[None, :] - np.arange(S)[:, None] * 0.6 - 140) < 22)
    img[band] = img[band] * 0.8 + 0.2 * rgb('dfe8ee')
    return np.clip(img, 0, 1)


def mirror():
    """Espelho: fora de interior (MLO) o GTA não reflete de verdade, então a textura imita o banheiro refletido,
    meio desfocado: teto claro com a faixa de LED, parede clara, rodapé de porcelanato e o vão da porta;
    tudo prateado e limpo, com um brilho diagonal leve."""
    yy = np.linspace(0, 1, S)[:, None]; xx = np.linspace(0, 1, S)[None, :]
    wall, ceil, floor = rgb('dfe3e4'), rgb('f2f3f2'), rgb('b9bec1')
    img = np.zeros((S, S, 3)) + wall[None, None]
    t = np.clip((0.16 - yy) / 0.05, 0, 1)[..., None]                  # teto (parte de cima)
    img = img * (1 - t) + ceil[None, None] * t
    f = np.clip((yy - 0.86) / 0.04, 0, 1)[..., None]                  # piso refletido embaixo
    img = img * (1 - f) + floor[None, None] * f
    led = np.exp(-((yy - 0.1) / 0.012) ** 2)[..., None] * (0.15 + 0.85 * ((xx > 0.18) & (xx < 0.82)))[..., None]
    img = img + 0.25 * led                                             # faixa de luz do teto
    door = ((xx > 0.58) & (xx < 0.78) & (yy > 0.22)).astype(float)    # vão da porta (mais escuro)
    img = img * (1 - 0.18 * door[..., None])
    for gy in (0.38, 0.6):                                             # juntas do revestimento
        img = img * (1 - 0.06 * np.exp(-((yy - gy) / 0.006) ** 2))[..., None]
    img = img * (1.0 - 0.06 * yy)[..., None]                           # leve degradê
    img = img * (0.985 + 0.02 * noise(S, S, 4, 4, seed=7)[..., None])
    for off, w, a in ((0.15, 0.05, 0.10), (0.42, 0.02, 0.07)):      # brilho do vidro em diagonal
        band = np.exp(-((xx - yy * 0.6 - off) / w) ** 2)[..., None]
        img = img * (1 - a * band) + a * band
    return np.clip(img * rgb('eef3f6')[None, None] / rgb('eef3f6').max(), 0, 1)


def screen_default(w=512, h=256, portrait=False):
    """Tela de reserva (antes da animação carregar): fundo preto, faixa amarela e a marca."""
    if portrait: w, h = h, w
    img = np.zeros((h, w, 3)) + rgb('0c0d10')[None, None]
    yy = np.linspace(0, 1, h)[:, None, None]
    img = img * (1 - 0.4 * yy) + rgb('1d2128')[None, None] * 0.4 * yy
    img[int(h * 0.62):int(h * 0.62) + max(2, h // 60), int(w * 0.12):int(w * 0.88), :] = rgb('ffc72c')
    return img
