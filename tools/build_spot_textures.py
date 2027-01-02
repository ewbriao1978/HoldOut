"""Desenha o corte de facão que marca os troncos: dois talhos na casca, com a
madeira clara à vista. Gera a cor, com transparência, e o relevo.

Uso, na pasta do projeto (requer numpy e Pillow):
    python3 tools/build_spot_textures.py
"""
import numpy as np
from PIL import Image, ImageFilter

rng = np.random.default_rng(4)
N = 256


def noise(wide, high):
    small = Image.fromarray((rng.random((max(2, N // high), max(2, N // wide))) * 255).astype(np.uint8))
    return np.asarray(small.resize((N, N), Image.BICUBIC), float) / 255


y, x = np.mgrid[0:N, 0:N] / (N / 2) - 1
depth = np.zeros((N, N))
for middle, half, size in ((-0.34, 0.25, 0.82), (0.34, 0.21, 0.72)):
    # Talho inclinado: reto em cima, onde a lâmina entrou, e lascado embaixo.
    across = y - middle - 0.38 * x
    edge = half * np.clip(1 - (np.abs(x) / size) ** 2.6, 0, 1) * (0.96 + 0.16 * (noise(4, 40) - 0.5))
    cut = np.clip((edge - np.abs(across)) / 0.035, 0, 1)
    depth = np.maximum(depth, cut * np.clip(1.0 - (across + half) / (2.3 * half), 0.15, 1))
# Fibras finas ao longo do tronco e manchas: o corte é antigo, já escureceu.
grain = 0.62 + 0.24 * noise(3, 90) + 0.2 * noise(40, 50) + 0.1 * noise(2, 30)
fresh = np.clip(depth / 0.15, 0, 1)
shadow = (1 - 0.5 * np.clip((depth - 0.78) / 0.22, 0, 1)) * (0.45 + 0.55 * np.clip(depth / 0.4, 0, 1))
tone = (grain * shadow)[..., None] * np.array([205, 163, 112])
alpha = Image.fromarray((fresh * 250).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.9))
rgba = np.dstack([np.clip(tone, 0, 255).astype(np.uint8), np.asarray(alpha)])
Image.fromarray(rgba, "RGBA").save("assets/textures/environment/machete_cut.png")
relief = np.asarray(Image.fromarray((depth * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5)), float) / 255
dy, dx = np.gradient(-relief * 9)
normal = np.dstack([-dx, dy, np.ones_like(dx)])
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
Image.fromarray(((normal * 0.5 + 0.5) * 255).astype(np.uint8)).save("assets/textures/environment/machete_cut_normal.png")
