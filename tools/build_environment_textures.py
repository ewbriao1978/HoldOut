"""Gera as texturas provisórias de casca, pedra e folhas.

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


bark()
stone()
leaves()
frond()
