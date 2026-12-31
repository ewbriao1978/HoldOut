"""Desenha os ícones de dor, frio, calor e cansaço da interface.

Uso, na pasta do projeto:
    python3 tools/build_condition_icons.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

SIZE = 96
BIG = SIZE * 4
FOLDER = "assets/textures/ui/"
os.makedirs(FOLDER, exist_ok=True)


def at(angle, radius):
    return (BIG / 2 + math.cos(angle) * radius * BIG, BIG / 2 + math.sin(angle) * radius * BIG)


def pain(draw, color):
    """Um raio, como uma pontada."""
    points = [(0.58, 0.08), (0.26, 0.55), (0.47, 0.55), (0.38, 0.92), (0.74, 0.42), (0.52, 0.42)]
    draw.polygon([(x * BIG, y * BIG) for x, y in points], fill=color)


def cold(draw, color):
    """Um floco de neve."""
    width = int(BIG * 0.06)
    for k in range(6):
        angle = math.tau * k / 6 + math.pi / 6
        draw.line([at(angle, 0), at(angle, 0.4)], fill=color, width=width)
        for side in (-1, 1):
            x, y = at(angle, 0.24)
            tip = angle + side * 0.8
            draw.line([(x, y), (x + math.cos(tip) * BIG * 0.14, y + math.sin(tip) * BIG * 0.14)], fill=color, width=width)


def heat(draw, color):
    """Um sol."""
    r = BIG * 0.19
    draw.ellipse([BIG / 2 - r, BIG / 2 - r, BIG / 2 + r, BIG / 2 + r], fill=color)
    for k in range(8):
        angle = math.tau * k / 8
        draw.line([at(angle, 0.27), at(angle, 0.42)], fill=color, width=int(BIG * 0.07))


def fatigue(draw, color):
    """Um olho quase fechado."""
    draw.arc([BIG * 0.1, BIG * 0.05, BIG * 0.9, BIG * 0.65], 20, 160, fill=color, width=int(BIG * 0.08))
    for angle in (50, 90, 130):
        x = BIG * 0.5 + math.cos(math.radians(angle)) * BIG * 0.4
        y = BIG * 0.35 + math.sin(math.radians(angle)) * BIG * 0.3
        turn = math.radians(angle)
        draw.line([(x, y), (x + math.cos(turn) * BIG * 0.16, y + math.sin(turn) * BIG * 0.16)], fill=color, width=int(BIG * 0.07))


for icon, color in ((pain, (232, 96, 72)), (cold, (150, 205, 235)), (heat, (244, 178, 70)), (fatigue, (205, 196, 226))):
    glyph = Image.new("RGBA", (BIG, BIG), (*color, 0))
    icon(ImageDraw.Draw(glyph), (*color, 255))
    # Contorno escuro, para aparecer sobre qualquer fundo.
    edge = glyph.getchannel("A").filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(5))
    image = Image.new("RGBA", (BIG, BIG), (10, 12, 10, 0))
    image.putalpha(edge.point(lambda v: int(v * 0.75)))
    image.alpha_composite(glyph)
    image.resize((SIZE, SIZE), Image.LANCZOS).save(FOLDER + icon.__name__ + ".png")
