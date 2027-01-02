"""Pinta o avião de busca: branco, com faixas laranja, janelas e chapas.

Uso, na pasta do projeto (requer numpy e Pillow):
    python3 tools/build_plane_texture.py

As faixas seguem search_plane(), em build_crash_models.py. Em V, o Blender
conta de baixo para cima; a imagem, de cima para baixo.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H, BIG = 2048, 1024, 2
WHITE, ORANGE, DARK, GREY = (222, 224, 222), (226, 84, 22), (26, 32, 40), (150, 155, 158)
image = Image.new("RGB", (W * BIG, H * BIG), WHITE)
draw = ImageDraw.Draw(image)


def box(u0, v0, u1, v1, color, round_by=0):
    draw.rounded_rectangle([u0 * W * BIG, (1 - v1) * H * BIG, u1 * W * BIG, (1 - v0) * H * BIG], round_by * BIG, color)


def text(words, u, v, size, color):
    font = ImageFont.load_default(size * BIG)
    draw.text((u * W * BIG, (1 - v) * H * BIG), words, color, font, anchor="mm", stroke_width=2 * BIG, stroke_fill=color)


# Fuselagem: barriga em V 0, dorso em V 0,5.
box(0, 0, 1, 0.13, (92, 100, 108))
box(0, 0.13, 1, 0.155, ORANGE)
box(0.50, 0.13, 0.60, 0.5, ORANGE)
box(0.62, 0.13, 0.635, 0.5, ORANGE)
box(0, 0.0, 0.045, 0.5, DARK)
for k in range(4):
    box(0.095 + 0.016 * k, 0.345, 0.108 + 0.016 * k, 0.42, DARK, 6)
for k in range(9):
    box(0.2 + 0.031 * k, 0.285, 0.213 + 0.031 * k, 0.335, DARK, 10)
# Asa: V de 0,5 (bordo de fuga) a 0,75 (bordo de ataque).
box(0, 0.5, 0.1, 0.75, ORANGE)
box(0.9, 0.5, 1, 0.75, ORANGE)
box(0, 0.735, 1, 0.75, GREY)
text("SAR", 0.22, 0.62, 120, DARK)
text("SAR", 0.78, 0.62, 120, DARK)
# Empenagens e naceles.
box(0.02, 0.76, 0.08, 0.98, ORANGE)
box(0.24, 0.76, 0.30, 0.98, ORANGE)
box(0.46, 0.76, 0.62, 0.98, ORANGE)
box(0.66, 0.76, 0.69, 0.98, DARK)
box(0.86, 0.76, 0.98, 0.98, GREY)
image = image.resize((W, H), Image.LANCZOS)

rng = np.random.default_rng(3)
pixels = np.asarray(image, float)
# Emendas das chapas, rebites e sujeira que escorre para trás.
lines = np.ones((H, W))
for u in np.arange(0.06, 1, 0.0625):
    lines[:, int(u * W):int(u * W) + 2] *= 0.72
for v in (0.08, 0.22, 0.45, 0.535, 0.7):
    y = int((1 - v) * H)
    lines[y:y + 2] *= 0.72
    lines[y + 7:y + 9, ::12] *= 0.8
stain = Image.fromarray((rng.random((H // 8, W // 64)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
stain = 0.86 + 0.16 * np.asarray(stain.filter(ImageFilter.GaussianBlur(3)), float) / 255
soot = np.ones((H, W))
for u in (0.5 - 3.5 / 24.4, 0.5 + 3.5 / 24.4):
    x = np.arange(W) / W
    soot[int(0.25 * H):int(0.42 * H) + 1] -= 0.28 * np.exp(-((x - u) / 0.012) ** 2)
pixels *= (lines * stain * soot)[..., None]
Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8)).save("assets/textures/environment/search_plane.png")

# Disco da hélice: quase transparente, mais visível perto da ponta amarela.
y, x = np.mgrid[0:256, 0:256] / 127.5 - 1
r = np.hypot(x, y)
alpha = np.where(r < 1, 0.10 + 0.10 * r, 0) * np.clip((1 - r) / 0.03, 0, 1)
tip = np.clip(1 - np.abs(r - 0.93) / 0.04, 0, 1)
color = np.array([40, 42, 46]) * (1 - tip[..., None]) + np.array([225, 180, 40]) * tip[..., None]
Image.fromarray(np.dstack([color, 255 * np.clip(alpha + 0.16 * tip * (r < 1), 0, 1)]).astype(np.uint8), "RGBA").save("assets/textures/environment/propeller.png")
