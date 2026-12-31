"""Gera as texturas provisórias da floresta e do acidente.

Uso, na pasta do projeto (requer numpy e Pillow):
    python3 tools/build_environment_textures.py
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = "assets/textures/environment/"
random = np.random.default_rng(11)


def noise(size, scale_x, scale_y, slope=1.6):
    """Ruído que se repete sem emenda, esticável em cada eixo. Resultado de 0 a 1."""
    fy = np.fft.fftfreq(size)[:, None] * size / scale_y
    fx = np.fft.rfftfreq(size)[None, :] * size / scale_x
    power = 1 / (1 + (fx**2 + fy**2)) ** (slope / 2)
    power[0, 0] = 0
    field = np.fft.irfft2(np.fft.rfft2(random.normal(size=(size, size))) * power, (size, size))
    low, high = np.percentile(field, (1, 99))
    return np.clip((field - low) / (high - low), 0, 1)


def blend(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def save_surface(name, height, color, strength):
    """Salva a cor e o mapa normal calculado a partir do relevo."""
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    normal = np.dstack([-dx, dy, np.ones_like(height)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    Image.fromarray((np.clip(color, 0, 1) * 255).astype("uint8")).save(f"{OUT}{name}_albedo.png")
    Image.fromarray(((normal * 0.5 + 0.5) * 255).astype("uint8")).save(f"{OUT}{name}_normal.png")


def bark():
    size = 512
    plates = 1 - np.abs(noise(size, 9, 1.6, 2.2) * 2 - 1)
    height = np.clip(plates * 1.5, 0, 1) * 0.75 + noise(size, 30, 8) * 0.25
    color = blend((0.13, 0.095, 0.07), (0.40, 0.33, 0.26), height)
    lichen = np.clip((noise(size, 4, 3, 2.0) - 0.66) * 5, 0, 1) * (0.4 + 0.6 * height)
    color = blend(color, (0.47, 0.50, 0.42), lichen * 0.6)
    moss = np.clip((noise(size, 3, 2, 2.0) - 0.68) * 5, 0, 1)
    save_surface("bark", height, blend(color, (0.17, 0.22, 0.08), moss * 0.55), 7)


def stone():
    size = 512
    height = noise(size, 4, 4, 2.0) * 0.6 + noise(size, 26, 26, 1.4) * 0.4
    cracks = np.clip(1 - np.abs(noise(size, 5, 5, 2.4) - 0.5) * 38, 0, 1)
    height = np.clip(height - cracks * 0.35, 0, 1)
    color = blend((0.27, 0.26, 0.235), (0.56, 0.54, 0.49), height)
    stain = np.clip((noise(size, 3, 3, 2.0) - 0.6) * 3, 0, 1)
    save_surface("stone", height, blend(color, (0.33, 0.27, 0.19), stain * 0.5), 5)


def leaf_shape(base, angle, length, width, bend):
    """Contorno de uma folha pontuda, levemente curva."""
    left, right, spine = [], [], []
    for i in range(13):
        t = i / 12
        turn = angle + bend * t
        x = base[0] + math.cos(turn) * length * t
        y = base[1] + math.sin(turn) * length * t
        half = width * math.sin(math.pi * t**0.8) ** 0.85 * (1 - 0.35 * t)
        nx, ny = -math.sin(turn), math.cos(turn)
        left.append((x + nx * half, y + ny * half))
        right.append((x - nx * half, y - ny * half))
        spine.append((x, y))
    return left + right[::-1], spine


def save_cutout(name, size, background, paint):
    """Desenha em resolução dobrada; o fundo verde evita bordas claras."""
    big = (size[0] * 2, size[1] * 2)
    color, alpha = Image.new("RGB", big, background), Image.new("L", big, 0)
    paint(ImageDraw.Draw(color), ImageDraw.Draw(alpha), big)
    soft = np.asarray(color.filter(ImageFilter.GaussianBlur(1)), dtype=float)
    grain = 0.88 + 0.24 * noise(big[0] if big[0] == big[1] else max(big), 20, 20)[:big[1], :big[0]]
    color = Image.fromarray(np.clip(soft * grain[..., None], 0, 255).astype("uint8"))
    image = Image.merge("RGBA", (*color.split(), alpha))
    image.resize(size, Image.LANCZOS).save(f"{OUT}{name}.png")


def leaves():
    def paint(color, alpha, size):
        w, h = size
        stem = [(w * 0.5, h * 0.98), (w * 0.48, h * 0.6), (w * 0.53, h * 0.2)]
        color.line(stem, fill=(74, 58, 38), width=10)
        alpha.line(stem, fill=255, width=10)
        spots = []
        for i in range(30):
            t = random.uniform(0.05, 1.0)
            side = 1 if i % 2 else -1
            base = (w * (0.5 + side * random.uniform(0.0, 0.20) * (1 - t * 0.5)), h * (0.92 - t * 0.72))
            spots.append((t, base, -math.pi / 2 + side * random.uniform(0.35, 1.45) * (1.1 - t * 0.6)))
        for t, base, angle in sorted(spots, key=lambda s: random.random()):
            length = w * random.uniform(0.20, 0.29)
            shade = random.uniform(0.62, 1.12)
            green = tuple(int(c * shade) for c in (74, 108, 44))
            outline, spine = leaf_shape(base, angle, length, length * random.uniform(0.17, 0.23), random.uniform(-0.4, 0.4))
            color.polygon(outline, fill=green)
            alpha.polygon(outline, fill=255)
            color.line(spine, fill=tuple(int(c * 1.3) for c in green), width=4)

    save_cutout("leaves", (512, 512), (58, 84, 36), paint)


def frond():
    def paint(color, alpha, size):
        w, h = size
        for i in range(74):
            t = i / 73
            y = h * (0.97 - 0.93 * t)
            reach = w * 0.47 * math.sin(math.pi * min(1, 0.16 + t * 0.86)) ** 0.6
            for side in (-1, 1):
                shade = random.uniform(0.7, 1.1)
                green = tuple(int(c * shade) for c in (78, 116, 46))
                tip = (w / 2 + side * reach * random.uniform(0.88, 1.0), y - h * random.uniform(0.045, 0.075))
                outline = [(w / 2, y + 7), ((w / 2 + tip[0]) / 2, (y + tip[1]) / 2 + 9), tip,
                           ((w / 2 + tip[0]) / 2, (y + tip[1]) / 2 - 5), (w / 2, y - 6)]
                color.polygon(outline, fill=green)
                alpha.polygon(outline, fill=255)
        color.line([(w / 2, h), (w / 2, h * 0.03)], fill=(120, 126, 62), width=10)
        alpha.line([(w / 2, h), (w / 2, h * 0.03)], fill=255, width=9)

    save_cutout("palm_frond", (256, 1024), (62, 92, 38), paint)


def soil():
    size = 1024
    height = noise(size, 7, 7, 2.0) * 0.55 + noise(size, 60, 60, 1.3) * 0.45
    color = blend((0.15, 0.105, 0.065), (0.36, 0.265, 0.17), height)
    pebbles = np.clip((noise(size, 90, 90, 2.6) - 0.80) * 9, 0, 1)
    save_surface("soil", np.clip(height + pebbles * 0.25, 0, 1), blend(color, (0.42, 0.37, 0.30), pebbles * 0.6), 6)


def leaf_litter():
    """Folhas secas em camadas. Cada folha é repetida nas bordas, para não haver emenda."""
    size = 1024
    base = noise(size, 12, 12, 1.8)
    color = Image.fromarray((blend((0.09, 0.065, 0.04), (0.20, 0.145, 0.085), base) * 255).astype("uint8"))
    height = Image.fromarray((base * 50).astype("uint8"))
    paint, relief = ImageDraw.Draw(color), ImageDraw.Draw(height)
    tones = ((96, 66, 38), (118, 84, 48), (80, 54, 33), (134, 104, 64), (70, 58, 36), (92, 92, 48))
    count = 1500
    for i in range(count):
        x, y = random.uniform(0, size, 2)
        length = random.uniform(38, 92)
        layer = i / count
        shade = random.uniform(0.6, 1.0) * (0.55 + 0.45 * layer)
        tone = tuple(int(c * shade) for c in tones[random.integers(len(tones))])
        shape = leaf_shape((0, 0), random.uniform(0, math.tau), length, length * random.uniform(0.15, 0.26), random.uniform(-0.5, 0.5))
        level = int(60 + 150 * layer + random.uniform(-20, 20))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                if not (-100 < x + ox < size + 100 and -100 < y + oy < size + 100):
                    continue
                outline, spine = ([(px + x + ox, py + y + oy) for px, py in part] for part in shape)
                paint.polygon(outline, fill=tone)
                paint.line(spine, fill=tuple(int(c * 0.72) for c in tone), width=2)
                relief.polygon(outline, fill=level)
                relief.line(spine, fill=max(level - 30, 0), width=2)
    grain = 0.85 + 0.3 * noise(size, 50, 50, 1.4)
    save_surface("leaf_litter", np.asarray(height, dtype=float) / 255, np.asarray(color, dtype=float) / 255 * grain[..., None], 3)


def fern():
    """Folha de samambaia: folíolos estreitos, cada um recortado em dentes."""
    def paint(color, alpha, size):
        w, h = size
        for i in range(46):
            t = i / 45
            y = h * (0.96 - 0.92 * t)
            reach = w * 0.47 * math.sin(math.pi * min(1, 0.22 + t * 0.80)) ** 0.8
            for side in (-1, 1):
                green = tuple(int(c * random.uniform(0.75, 1.1)) for c in (84, 124, 48))
                slope = -h * 0.018
                teeth = 9
                for k in range(teeth):
                    a, b = k / teeth, (k + 1.25) / teeth
                    half = h * 0.0105 * (1 - 0.75 * a)
                    x0, x1 = w / 2 + side * reach * a, w / 2 + side * reach * min(b, 1)
                    y0, y1 = y + slope * a, y + slope * min(b, 1)
                    outline = [(x0, y0 - half), (x1, y1), (x0, y0 + half)]
                    color.polygon(outline, fill=green)
                    alpha.polygon(outline, fill=255)
        for layer, fill in ((color, (96, 92, 48)), (alpha, 255)):
            layer.line([(w / 2, h), (w / 2, h * 0.04)], fill=fill, width=8)

    save_cutout("fern", (256, 1024), (66, 98, 38), paint)


def broad_leaf():
    """Folha única, larga, com nervuras; serve a helicônias e filodendros."""
    def paint(color, alpha, size):
        w, h = size
        outline, _ = leaf_shape((w / 2, h * 0.99), -math.pi / 2, h * 0.98, w * 0.46, 0.0)
        color.polygon(outline, fill=(64, 104, 42))
        alpha.polygon(outline, fill=255)
        for i in range(26):
            y = h * (0.95 - 0.90 * i / 25)
            for side in (-1, 1):
                color.line([(w / 2, y), (w / 2 + side * w * 0.5, y - h * 0.10)], fill=(52, 88, 36), width=5)
                color.line([(w / 2, y - 7), (w / 2 + side * w * 0.5, y - h * 0.10 - 7)], fill=(76, 118, 50), width=3)
        color.line([(w / 2, h), (w / 2, h * 0.03)], fill=(116, 138, 70), width=12)

    save_cutout("broad_leaf", (256, 1024), (62, 98, 40), paint)


bark()
stone()
leaves()
frond()
soil()
leaf_litter()
fern()
broad_leaf()


def contact_shadow(size=128):
    """Mancha escura e macia que fica sob o personagem (contact_shadow.gd)."""
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size * 2 - 1
    fall = np.clip((1 - np.hypot(x, y)) / 0.8, 0, 1)
    image = np.zeros((size, size, 4), np.uint8)
    image[..., 3] = 250 * fall * fall * (3 - 2 * fall)
    Image.fromarray(image).save("assets/textures/player/contact_shadow.png")


def smoke(size=128):
    """Tufo de fumaça, para as partículas do motor."""
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size * 2 - 1
    rng, cloud = np.random.default_rng(9), np.zeros((size, size))
    for _ in range(38):
        a, r, w = rng.uniform(0, 6.28), rng.uniform(0, 0.5), rng.uniform(0.12, 0.34)
        cloud += rng.uniform(0.3, 1) * np.exp(-((x - r * np.cos(a)) ** 2 + (y - r * np.sin(a)) ** 2) / w**2)
    cloud = cloud / cloud.max() * np.clip((1 - np.hypot(x, y)) * 2.5, 0, 1)
    image = np.full((size, size, 4), 255, np.uint8)
    image[..., 3] = 255 * cloud
    Image.fromarray(image).save("assets/textures/environment/smoke.png")


contact_shadow()
smoke()


def cells(size, count):
    """Distância à borda entre células irregulares, sem emenda (0 na borda)."""
    points = random.random((count, 2)) * size
    y, x = np.mgrid[0:size, 0:size]
    near = np.full((size, size), 1e9)
    second = near.copy()
    for px, py in points:
        dx, dy = np.abs(x - px), np.abs(y - py)
        d = np.hypot(np.minimum(dx, size - dx), np.minimum(dy, size - dy))
        second = np.where(d < near, near, np.minimum(second, d))
        near = np.minimum(near, d)
    return (second - near) / (size / math.sqrt(count))


def broken_wood():
    """Madeira rasgada: fibras ao longo de V, claras, com veios escuros."""
    size = 512
    fibers = noise(size, 60, 1.6, 1.5) * 0.6 + noise(size, 150, 5, 1.2) * 0.4
    height = fibers**1.3
    color = blend((0.38, 0.29, 0.20), (0.88, 0.79, 0.64), height)
    color = blend(color, (0.55, 0.41, 0.28), np.clip((noise(size, 7, 1.0, 2.0) - 0.55) * 3, 0, 1) * 0.6)
    gaps = np.clip((0.26 - noise(size, 45, 1.2, 1.6)) * 6, 0, 1)
    save_surface("broken_wood", np.clip(height - gaps * 0.5, 0, 1), blend(color, (0.10, 0.055, 0.03), gaps * 0.8), 9)


def char():
    """Carvão: blocos rachados, com cinza nas quinas."""
    size = 512
    edge = np.clip(cells(size, 150) * 3.2, 0, 1)
    grain = noise(size, 60, 60, 1.2)
    height = edge**0.6 * 0.75 + grain * 0.25
    color = blend((0.008, 0.007, 0.006), (0.075, 0.070, 0.066), height * grain)
    ash = np.clip((noise(size, 5, 5, 1.8) - 0.66) * 4, 0, 1) * grain
    save_surface("char", height, blend(color, (0.42, 0.40, 0.38), ash * 0.7), 10)


def metal():
    """Metal usado: riscos em várias direções, amassados e ferrugem leve."""
    size = 512
    scratch = np.maximum(np.clip((noise(size, 170, 4, 1.0) - 0.80) * 6, 0, 1), np.clip((noise(size, 5, 190, 1.0) - 0.84) * 6, 0, 1))
    dents = noise(size, 5, 5, 2.4)
    grime = noise(size, 12, 7, 1.6)
    color = blend((0.62, 0.60, 0.57), (1.0, 1.0, 1.0), grime)
    color = blend(color, (1.0, 1.0, 1.0), scratch * 0.8)
    rust = np.clip((noise(size, 9, 9, 1.5) - 0.74) * 6, 0, 1)
    save_surface("worn_metal", dents * 0.8 - scratch * 0.06 - rust * 0.05, blend(color, (0.42, 0.20, 0.09), rust * 0.75), 7)


def leather():
    """Couro ressecado: grão fino e vincos claros."""
    size = 512
    grain = np.clip(cells(size, 1500) * 2.2, 0, 1)
    crease = np.clip(1 - np.abs(noise(size, 6, 6, 2.2) - 0.5) * 30, 0, 1)
    height = grain * 0.35 + noise(size, 6, 6, 2.0) * 0.5 - crease * 0.25
    color = blend((0.55, 0.52, 0.50), (1.0, 0.98, 0.95), noise(size, 8, 8, 1.6) * 0.6 + grain * 0.4)
    save_surface("leather", height, blend(color, (1.0, 0.93, 0.82), crease * 0.6), 6)


def fabric():
    """Tecido de trama aberta, com manchas de barro."""
    size = 512
    y, x = np.mgrid[0:size, 0:size] * (math.tau * 64 / size)
    weave = np.where((np.sin(x / 2) * np.sin(y / 2)) > 0, np.abs(np.sin(x)), np.abs(np.sin(y)))
    height = weave * 0.25 + noise(size, 7, 7, 2.0) * 0.75
    color = blend((0.68, 0.68, 0.68), (1.0, 1.0, 1.0), weave * 0.5 + noise(size, 20, 20) * 0.5)
    mud = np.clip((noise(size, 4, 4, 1.7) - 0.60) * 4, 0, 1)
    save_surface("fabric", height, blend(color, (0.42, 0.30, 0.19), mud * 0.75), 6)


def cracked_glass():
    """Vidro escuro com duas batidas: raios e anéis partidos."""
    size = 512
    y, x = np.mgrid[0:size, 0:size] / size
    lines = np.zeros((size, size))
    for cx, cy in ((0.31, 0.36), (0.74, 0.69)):
        r, a = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx)
        bend = (noise(size, 6, 6) - 0.5) * 0.35
        for turn in np.linspace(-math.pi, math.pi, 15)[:-1] + random.uniform(-0.15, 0.15, 14):
            off = np.abs((a - turn + bend + math.pi) % math.tau - math.pi) * r
            lines = np.maximum(lines, np.clip(1 - off / 0.0028, 0, 1) * np.clip(1.4 - r * 3.4, 0, 1))
        for ring in (0.05, 0.11, 0.19):
            off = np.abs(r + (np.abs(np.sin(a * 7)) - 0.5) * 0.02 - ring)
            lines = np.maximum(lines, np.clip(1 - off / 0.003, 0, 1) * (noise(size, 9, 9) > 0.45))
    dust = noise(size, 4, 6, 1.6)
    image = np.dstack([blend((0.05, 0.06, 0.06), (0.30, 0.27, 0.21), dust**3), 0.50 + 0.35 * dust**2])
    image = image * (1 - lines[..., None]) + np.array([0.80, 0.88, 0.86, 0.95]) * lines[..., None]
    Image.fromarray((np.clip(image, 0, 1) * 255).astype("uint8")).save(f"{OUT}cracked_glass.png")


def scorch():
    """Chão queimado, para o Decal: carvão no centro, cinza e brasas."""
    size = 512
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size * 2 - 1
    reach = np.hypot(x, y) + (noise(size, 5, 5, 1.8) - 0.5) * 0.55
    fine = noise(size, 70, 70, 1.2)
    alpha = np.clip((0.86 - reach) * 2.4 + (fine - 0.5) * 0.5, 0, 1) * np.clip((1 - np.hypot(x, y)) * 6, 0, 1)
    ash = np.clip((noise(size, 9, 9, 1.6) - 0.55) * 4, 0, 1) * np.clip((0.55 - reach) * 4, 0, 1) * fine
    color = blend(blend((0.012, 0.010, 0.009), (0.06, 0.05, 0.042), fine), (0.46, 0.44, 0.42), ash * 0.8)
    Image.fromarray((np.dstack([color, alpha * 0.96]) * 255).astype("uint8")).save(f"{OUT}scorch.png")
    glow = np.clip((noise(size, 90, 90, 1.0) - 0.80) * 7, 0, 1) * np.clip((0.42 - reach) * 5, 0, 1) * (noise(size, 14, 14) > 0.55)
    ember = np.dstack([glow, glow**2 * 0.30, glow**4 * 0.04, np.ones_like(glow)])
    Image.fromarray((ember * 255).astype("uint8")).save(f"{OUT}scorch_embers.png")


broken_wood()
char()
metal()
leather()
fabric()
cracked_glass()
scorch()
