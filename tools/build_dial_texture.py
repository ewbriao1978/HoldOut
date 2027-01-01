"""Grava o mostrador do relógio de dia e noite: sol e lua em relevo.

Uso, na pasta do projeto:
    python3 tools/build_dial_texture.py

Cada parte soma altura a um mapa de relevo. A inclinação desse mapa, com a luz
vinda do alto à esquerda, clareia um lado das formas e escurece o outro.
"""
import numpy as np
from PIL import Image

SIZE, SCALE = 256, 4
BIG = SIZE * SCALE
rng = np.random.default_rng(7)
y, x = np.mgrid[0:BIG, 0:BIG] / (BIG / 2) - 1 + 1 / BIG
r = np.hypot(x, y)


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(cells):
    """Manchas suaves, de 0 a 1."""
    small = Image.fromarray((rng.random((cells, cells)) * 255).astype(np.uint8))
    return np.asarray(small.resize((BIG, BIG), Image.BICUBIC), float) / 255


def paint(color, new, mask):
    return color * (1 - mask[..., None]) + np.array(new, float).reshape(1, 1, 3) * mask[..., None]


grain = 0.5 * noise(24) + 0.3 * noise(60) + 0.2 * noise(140)
height = 0.008 * grain

# Fundo: céu claro em cima; noite embaixo.
down = np.clip((y + 1) / 2, 0, 1)
day = np.array([92, 148, 184.]) + (np.array([178, 205, 205.]) - [92, 148, 184]) * np.clip(down * 2, 0, 1)[..., None]
night = np.array([40, 50, 92.]) + (np.array([12, 15, 36.]) - [40, 50, 92]) * np.clip(down * 2 - 1, 0, 1)[..., None]
color = np.where((y < 0)[..., None], day, night) * (0.9 + 0.2 * grain)[..., None]

# Estrelas, longe da lua e da borda.
for sx, sy, s in ((-.62, .2, .022), (-.48, .52, .028), (.52, .58, .022), (.66, .24, .028), (-.36, .18, .016), (.38, .16, .018), (-.2, .84, .018), (.28, .8, .016)):
    d = np.abs(x - sx) ** 0.6 + np.abs(y - sy) ** 0.6
    star = 1 - step(0.6, 1.0, d / (s * 2.4) ** 0.6)
    color = paint(color, (226, 232, 255), star)
    height += 0.01 * star

# Sol: disco abaulado, com anel gravado, e raios longos e curtos.
sx, sy, sr = 0.0, -0.50, 0.19
d, a = np.hypot(x - sx, y - sy), np.arctan2(y - sy, x - sx)
wave = np.abs(((a / (2 * np.pi) * 16) % 1) - 0.5) * 2
is_long = np.floor(a / (2 * np.pi) * 16) % 2 == 0
length = np.where(is_long, 0.17, 0.10)
along = np.clip((d - sr - 0.025) / length, 0, 1)
ray = (1 - step(0.62, 0.78, wave + along * 0.75)) * step(sr + 0.02, sr + 0.035, d) * (d < sr + 0.025 + length)
color = paint(color, (238, 172, 62), ray)
height += 0.035 * ray * (1 - wave * 0.6)
disc = 1 - step(sr - 0.012, sr, d)
glow = np.clip(1 - d / sr, 0, 1)
boil = noise(40) * 0.6 + noise(90) * 0.4
color = paint(color, (232, 150, 44), disc)
color += (disc * (glow * 0.9 + (boil - 0.5) * 0.7))[..., None] * np.array([26, 82, 62.])
height += disc * (0.11 * np.sqrt(np.clip(1 - (d / sr) ** 2, 0, 1)) + 0.016 * boil)
height -= 0.014 * np.exp(-((d - sr * 0.74) / 0.012) ** 2)

# Lua: crescente abaulado, com crateras.
mx, my, mr = -0.02, 0.50, 0.25
d = np.hypot(x - mx, y - my)
bite = np.hypot(x - mx - 0.14, y - my + 0.06)
moon = (1 - step(mr - 0.012, mr, d)) * step(0.196, 0.21, bite)
color = paint(color, (198, 208, 232), moon)
color *= (1 - moon * 0.35 * (noise(18) - 0.3))[..., None]
height += moon * (0.10 * np.sqrt(np.clip(1 - (d / mr) ** 2, 0, 1)) + 0.02 + 0.01 * boil)
for cx, cy, c in ((-.17, .46, .038), (-.12, .61, .045), (-.03, .68, .026), (-.20, .55, .02), (-.11, .35, .026), (.07, .70, .02)):
    q = np.hypot(x - cx, y - cy) / c
    height += moon * (0.022 * np.exp(-((q - 1) / 0.28) ** 2) - 0.026 * (1 - step(0.3, 1.0, q)))
    color *= (1 - 0.16 * moon * (1 - step(0.6, 1.0, q)))[..., None]

# Horizonte e aro de latão, com um entalhe a cada três horas.
line = np.exp(-(y / 0.012) ** 2) * (r < 0.84)
color = paint(color, (176, 142, 84), line)
height += 0.02 * line
rim = step(0.835, 0.85, r)
color = paint(color, (184, 148, 86), rim)
color *= (1 - rim * 0.35 * (grain - 0.4))[..., None]
height += rim * 0.10 * np.sqrt(np.clip(1 - ((r - 0.915) / 0.085) ** 2, 0, 1))
notch = np.abs(((np.arctan2(y, x) / (2 * np.pi) * 8 + 0.5) % 1) - 0.5) * 2 * np.pi / 8 * r
height -= 0.04 * np.exp(-(notch / 0.02) ** 2) * rim
# Sombra do aro sobre o fundo.
color *= (1 - 0.35 * step(0.66, 0.84, r) * (1 - rim))[..., None]

gy, gx = np.gradient(height * BIG / 2)
normal = np.dstack([-gx, -gy, np.ones_like(gx)])
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
light = np.array([-0.5, -0.62, 0.6]) / np.linalg.norm([-0.5, -0.62, 0.6])
lit = np.clip(normal @ light, 0, 1)
shine = np.clip(normal @ ((light + [0, 0, 1]) / np.linalg.norm(light + [0, 0, 1])), 0, 1) ** 40
flat = light[2]
color = color * (0.42 + 0.58 * lit / flat)[..., None] + (shine - 0.15).clip(0)[..., None] * (rim * 70 + 22)[..., None]
alpha = (1 - step(0.985, 1.0, r)) * 255
image = Image.fromarray(np.dstack([color.clip(0, 255), alpha]).astype(np.uint8), "RGBA")
image.resize((SIZE, SIZE), Image.LANCZOS).save("assets/textures/ui/day_dial.png")
