"""Desenha a lona costurada da faixa de itens.

Uso, na pasta do projeto:
    python3 tools/build_canvas_texture.py
"""
import numpy as np
from PIL import Image, ImageDraw

SIZE = 96
EDGE = 14
#: Um ponto de costura a cada 17 pixels: cabe 4 vezes no miolo repetido.
STITCH = 17

rng = np.random.default_rng(12)
y, x = np.mgrid[0:SIZE, 0:SIZE]
# Trama: fios que passam por cima e por baixo, com grão irregular.
weave = np.where((x // 2 + y // 2) % 2 == 0, 7, -7) + rng.normal(0, 4, (SIZE, SIZE))
color = np.array([88, 78, 52])[None, None] + weave[..., None] * np.array([1.0, 0.95, 0.7])
border = np.minimum.reduce([x, y, SIZE - 1 - x, SIZE - 1 - y])
color *= np.clip(0.62 + border / 14, 0.62, 1.0)[..., None]
image = Image.fromarray(np.clip(color, 0, 255).astype(np.uint8)).convert("RGBA")
draw = ImageDraw.Draw(image)
for k in range(4):
    at = EDGE + k * STITCH + 4
    for line in (6, SIZE - 8):
        draw.rectangle([at, line, at + 8, line + 1], fill=(196, 178, 124, 235))
        draw.rectangle([line, at, line + 1, at + 8], fill=(196, 178, 124, 235))
mask = Image.new("L", (SIZE * 4, SIZE * 4), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, SIZE * 4 - 1, SIZE * 4 - 1], 44, fill=240)
image.putalpha(mask.resize((SIZE, SIZE), Image.LANCZOS))
image.save("assets/textures/ui/canvas.png")
