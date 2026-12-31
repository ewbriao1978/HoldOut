"""Pinta as texturas dos bichos. Tudo é calculado; não há fotos de terceiros.

Uso, na pasta do projeto (requer numpy e Pillow):
    python3 tools/build_fauna_textures.py
"""
import math

import numpy as np
from PIL import Image

OUT = "assets/textures/fauna/"
random = np.random.default_rng(23)


def noise(height, width, scale_y, scale_x, slope=1.8):
    fy = np.fft.fftfreq(height)[:, None] * height / scale_y
    fx = np.fft.rfftfreq(width)[None, :] * width / scale_x
    power = 1 / (1 + fx**2 + fy**2) ** (slope / 2)
    power[0, 0] = 0
    field = np.fft.irfft2(np.fft.rfft2(random.normal(size=(height, width))) * power, (height, width))
    low, high = np.percentile(field, (1, 99))
    return np.clip((field - low) / (high - low), 0, 1)


def mix(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, color, height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    normal = np.dstack([-dx, dy, np.ones_like(height)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    Image.fromarray((np.clip(color, 0, 1) * 255).astype("uint8")).save(f"{OUT}{name}_albedo.png")
    Image.fromarray(((normal * 0.5 + 0.5) * 255).astype("uint8")).save(f"{OUT}{name}_normal.png")


def lancehead():
    """Jararaca: U dá a volta no corpo (0,5 = dorso) e V vai do focinho à cauda."""
    h, w = 2048, 256
    v, u = np.mgrid[0:h, 0:w]
    v, u = (v + 0.5) / h, (u + 0.5) / w
    side = np.abs(u - 0.5) * 2  # 0 no dorso, 1 no ventre
    # Escamas em losango, com quilha no meio.
    rows, columns = 210, 26
    a, b = u * columns, v * rows
    even = np.floor(b) % 2
    cx, cy = (a + even * 0.5) % 1 - 0.5, b % 1 - 0.5
    scale = np.clip(1.15 - np.hypot(cx * 1.5, cy * 1.1) * 1.5, 0, 1)
    keel = np.exp(-(cx / 0.09) ** 2) * 0.5
    ventral = np.abs((v * 150) % 1 - 0.5) * 2
    is_belly = step(0.80, 0.86, side)
    height = (scale + keel) * (1 - is_belly) + np.clip(ventral * 3, 0, 1) * 0.6 * is_belly

    mottle, broad = noise(h, w, 90, 18), noise(h, w, 14, 3)
    color = mix((0.33, 0.265, 0.17), (0.47, 0.39, 0.265), mottle * 0.6 + broad * 0.4)
    # Manchas triangulares de cada lado, desencontradas, com borda clara.
    count = 19
    for flank in (-1, 1):
        phase = (v * count + (0.22 if flank > 0 else 0.0)) % 1 - 0.5
        here = (np.sign(u - 0.5) == flank)
        reach = 0.16 + 0.36 * np.clip(side / 0.78, 0, 1) + (mottle - 0.5) * 0.10
        shape = reach * 0.72 - np.abs(phase)
        inside = step(0.0, 0.035, shape) * here * step(0.055, 0.075, v)
        border = np.exp(-((shape + 0.012) / 0.022) ** 2) * here * step(0.055, 0.075, v)
        color = mix(color, (0.60, 0.53, 0.39), border * 0.75)
        core = mix((0.155, 0.105, 0.060), (0.24, 0.17, 0.10), np.clip(shape / 0.2, 0, 1))
        color = color * (1 - inside[..., None] * 0.92) + core * inside[..., None] * 0.92
    # Faixa escura do olho até o canto da boca; alto da cabeça liso.
    stripe = np.exp(-((side - 0.50 - (v - 0.018) * 4) / 0.055) ** 2) * step(0.014, 0.020, v) * (1 - step(0.052, 0.060, v))
    color = mix(color, (0.09, 0.055, 0.035), stripe * 0.95)
    belly = mix((0.62, 0.57, 0.44), (0.36, 0.31, 0.22), step(0.62, 0.72, noise(h, w, 120, 12)))
    color = mix(color, belly, is_belly)
    color = mix(color, (0.60, 0.55, 0.40), step(0.965, 0.985, v) * 0.55)
    save("lancehead", color * (0.72 + 0.34 * np.clip(height, 0, 1))[..., None], height, 2.2)



def caninana():
    """Caninana: preta-azulada, com faixas amarelas irregulares e ventre amarelo."""
    h, w = 2048, 256
    v, u = np.mgrid[0:h, 0:w]
    v, u = (v + 0.5) / h, (u + 0.5) / w
    side = np.abs(u - 0.5) * 2
    rows, columns = 150, 18
    a, b = u * columns, v * rows
    even = np.floor(b) % 2
    cx, cy = (a + even * 0.5) % 1 - 0.5, b % 1 - 0.5
    height = np.clip(1.15 - np.hypot(cx * 1.6, cy * 1.1) * 1.4, 0, 1)
    ragged, patches = noise(h, w, 60, 8), noise(h, w, 34, 3)
    black = mix((0.020, 0.022, 0.030), (0.055, 0.058, 0.070), ragged)
    yellow = mix((0.74, 0.50, 0.07), (0.86, 0.68, 0.20), ragged)
    # Faixas oblíquas, mais largas embaixo; na cauda, quase tudo é preto.
    wave = np.abs((v * 24 + side * 0.55 + (patches - 0.5) * 0.9) % 1 - 0.5) * 2
    bands = step(0.62, 0.70, wave + side * 0.38 + (ragged - 0.5) * 0.25)
    amount = bands * (1 - step(0.76, 0.86, v)) * step(0.012, 0.03, v)
    amount = np.maximum(amount, step(0.74, 0.82, side) * (1 - step(0.80, 0.9, v)))
    color = mix(black, yellow, amount)
    save("caninana", color * (0.66 + 0.40 * height)[..., None], height, 1.8)


def spider_hair():
    """Pelagem curta da aranha-golias, com brilho avermelhado."""
    size = 512
    strands = noise(size, size, 6, 150, 1.2) * 0.65 + noise(size, size, 14, 60, 1.4) * 0.35
    patches = noise(size, size, 5, 5)
    color = mix((0.17, 0.105, 0.070), (0.50, 0.315, 0.20), strands)
    save("spider_hair", color * (0.75 + 0.4 * patches)[..., None], strands, 5)



def fur():
    """Pelo curto e liso; a cor de cada bicho vem do vértice."""
    size = 512
    strands = noise(size, size, 7, 120, 1.3) * 0.6 + noise(size, size, 16, 45, 1.5) * 0.4
    save("fur", mix((0.45, 0.42, 0.40), (1.0, 1.0, 1.0), strands), strands, 5)


def feather():
    """Penas sobrepostas, como telhas, com a haste no meio."""
    size = 512
    v, u = np.mgrid[0:size, 0:size] / size
    height = np.zeros((size, size))
    for row in range(-1, 9):
        # As fileiras de cima cobrem as de baixo; todas se repetem sem emenda.
        x = (u * 8 + (row % 2) * 0.5) % 1 - 0.5
        y = v * 8 - row
        inside = (y > 0) & (y < 2.0) & (np.abs(x) < 0.5 * np.sqrt(np.clip(1 - (np.clip(y - 1.1, 0, 1) / 0.9) ** 2, 0, 1)))
        barbs = 0.10 * np.sin((np.abs(x) * 1.6 + y) * 60)
        shaft = np.exp(-(x / 0.035) ** 2) * 0.25
        height = np.where(inside & (y < 2.0), 0.35 + 0.30 * y + barbs + shaft, height)
    height = np.clip(height, 0, 1.3) / 1.3
    save("feather", mix((0.50, 0.48, 0.48), (1.0, 1.0, 1.0), height), height, 2.5)


lancehead()
spider_hair()
fur()
feather()
caninana()
