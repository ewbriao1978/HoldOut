"""Desenha as marcas discretas no chão do abrigo: a da fogueira e a da cama.

Uso, na pasta do projeto:
    python3 tools/build_spot_textures.py
"""
import numpy as np
from PIL import Image, ImageFilter

rng = np.random.default_rng(4)


def noise(w, h, cells):
    small = Image.fromarray((rng.random((max(2, h // cells), max(2, w // cells))) * 255).astype(np.uint8))
    return np.asarray(small.resize((w, h), Image.BICUBIC), float) / 255


def save(name, line, w, h):
    """Um risco de terra clara, falhado, como feito com um graveto."""
    worn = np.clip(noise(w, h, 9) * 0.9 + noise(w, h, 28) * 0.7 - 0.25, 0, 1)
    alpha = Image.fromarray((np.clip(line * worn, 0, 1) * 235).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    tone = 0.85 + 0.15 * noise(w, h, 6)
    color = np.dstack([c * tone for c in (232, 208, 160)]).astype(np.uint8)
    Image.fromarray(np.dstack([color, np.asarray(alpha)]), "RGBA").save(f"assets/textures/environment/{name}.png")


def stroke(distance, width):
    return np.clip(1.5 - np.abs(distance) / width, 0, 1)


n = 256
y, x = np.mgrid[0:n, 0:n] / (n / 2) - 1
r, a = np.hypot(x, y), np.arctan2(y, x)
ring = stroke(r - 0.8 - 0.015 * np.sin(a * 5), 0.03)
cross = np.maximum(stroke(x - y, 0.03), stroke(x + y, 0.03)) * (r < 0.26)
save("spot_fire", np.maximum(ring, cross), n, n)

w, h = 256, 512
y, x = np.mgrid[0:h, 0:w]
x, y = (x / w * 2 - 1) * 0.55, (y / h * 2 - 1) * 1.1
q = np.hypot(np.maximum(np.abs(x) - 0.34, 0), np.maximum(np.abs(y) - 0.88, 0)) + np.minimum(np.maximum(np.abs(x) - 0.34, np.abs(y) - 0.88), 0)
save("spot_bed", stroke(q - 0.12, 0.014), w, h)
