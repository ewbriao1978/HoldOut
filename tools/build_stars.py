"""Gera o céu estrelado, em projeção panorâmica, com uma faixa de Via Láctea.

Uso, na pasta do projeto (requer numpy e Pillow):
    python3 tools/build_stars.py

As estrelas são sorteadas; não reproduzem o céu real.
"""
import numpy as np
from PIL import Image, ImageFilter

WIDTH, HEIGHT = 2048, 1024
random = np.random.default_rng(4)

sky = np.zeros((HEIGHT, WIDTH, 3))
# Sorteio uniforme na esfera; sem isso, haveria estrelas demais no alto.
points = random.normal(size=(5200, 3))
# Um terço delas se concentra em um plano inclinado: a Via Láctea.
axis = np.array([0.55, 0.45, 0.70])
axis /= np.linalg.norm(axis)
band = slice(0, 2400)
points[band] -= np.outer(points[band] @ axis, axis) * random.uniform(0.75, 1.0, (2400, 1))
points /= np.linalg.norm(points, axis=1, keepdims=True)
x = ((np.arctan2(points[:, 0], points[:, 2]) / (2 * np.pi) + 0.5) * WIDTH).astype(int) % WIDTH
y = (np.arccos(points[:, 1]) / np.pi * HEIGHT).astype(int).clip(0, HEIGHT - 2)
light = random.random(len(points)) ** 7 * 0.95 + 0.10
tint = np.array([1.0, 0.92, 0.80]) + random.random((len(points), 1)) * np.array([-0.2, 0.0, 0.2])
np.maximum.at(sky, (y, x), light[:, None] * tint)
bright = light > 0.55
for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
    np.maximum.at(sky, (y[bright] + dy, (x[bright] + dx) % WIDTH), light[bright, None] * tint[bright] * 0.4)
# Brilho difuso das estrelas pequenas demais para se ver.
v, u = np.mgrid[0:HEIGHT, 0:WIDTH]
theta, phi = v / HEIGHT * np.pi, (u / WIDTH - 0.5) * 2 * np.pi
across = np.sin(theta) * np.sin(phi) * axis[0] + np.cos(theta) * axis[1] + np.sin(theta) * np.cos(phi) * axis[2]
patchy = Image.fromarray((random.random((32, 64)) * 255).astype("uint8")).resize((WIDTH, HEIGHT), Image.BICUBIC).filter(ImageFilter.GaussianBlur(12))
sky += (np.exp(-(across / 0.13) ** 2) * (0.03 + 0.09 * np.asarray(patchy) / 255))[..., None] * np.array([0.85, 0.92, 1.0])
Image.fromarray((np.clip(sky, 0, 1) * 255).astype("uint8")).save("assets/textures/environment/stars.png")
