"""Gera o que se usa e se constrói no acampamento.

Uso, na pasta do projeto:
    blender --background --python tools/build_camp_models.py

Cada malha tem o nome do material que recebe na cena: Wood, Rock, Leaves
Cloth, Leather ou Metal.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector, noise

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath("tools"))
import build_provisional_environment as environment  # noqa: E402
from build_crash_models import box, cushion, garment  # noqa: E402
from build_provisional_environment import UP, MeshBuilder, export, tube  # noqa: E402

environment.OUTPUT = os.path.abspath("assets/models/camp")

DRY = (1.55, 1.05, 0.55)
FRESH = (1.05, 0.95, 0.6)
BARK = (0.75, 0.66, 0.55)


def leaf(builder, start, along, up, length, half, sag, color):
    """Folha de palmeira, da base à ponta, com as abas um pouco caídas."""
    along, up = along.normalized(), up.normalized()
    across, rows = along.cross(up).normalized(), 8
    lines = []
    for i in range(rows + 1):
        t = i / rows
        middle = start + along * length * t + up * (sag * math.sin(math.pi * t))
        lines.append([builder.add(middle + across * x * half - up * abs(x) * half * 0.28, (0.5 + x / 2, t), up, color) for x in (-1, 0, 1)])
    for a, b in zip(lines, lines[1:]):
        for i in range(2):
            builder.faces.append((a[i], a[i + 1], b[i + 1], b[i]))


def shade(color, rng, spread=0.18):
    k = rng.uniform(1 - spread, 1 + spread)
    return tuple(c * k for c in color)


def stick(builder, a, b, radius, rng, color=BARK):
    """Galho quase reto, com nós, mais fino em uma ponta."""
    a, b = Vector(a), Vector(b)
    path = [a.lerp(b, i / 6) + Vector([rng.uniform(-1, 1) for _ in range(3)]) * radius * (0.45 if 0 < i < 6 else 0) for i in range(7)]
    first = len(builder.colors)
    tube(builder, path, lambda i, angle: radius * (1.08 - 0.05 * i) * (1 + 0.12 * math.sin(3 * angle + i)), 8, (1, 1.5))
    builder.colors[first:] = [color] * (len(builder.colors) - first)
    for end, way in ((path[0], a - b), (path[-1], b - a)):
        side = way.orthogonal().normalized()
        other = way.normalized().cross(side)
        builder.faces.append(tuple(builder.add(end + (side * math.cos(k) + other * math.sin(k)) * radius * 0.95, (0, 0), way.normalized(), (0.9, 0.75, 0.5)) for k in [math.tau * i / 8 for i in range(8)]))


def pebble(builder, center, size, seed, color):
    """Pedra arredondada e irregular."""
    rings, around, ids = 7, 10, []
    for i in range(rings + 1):
        a = math.pi * i / rings
        row = []
        for k in range(around):
            b = math.tau * k / around
            p = Vector((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)))
            p *= 1 + 0.45 * noise.noise(p * 1.3 + Vector((seed * 7.1, 0, 0)))
            row.append(builder.add(Vector(center) + Vector([p[j] * size[j] for j in range(3)]), (0, 0), None, color))
        ids.append(row)
    for a, b in zip(ids, ids[1:]):
        for k in range(around):
            builder.faces.append((a[k], b[k], b[(k + 1) % around], a[(k + 1) % around]))


def palm_leaf():
    rng, leaves = random.Random(2), MeshBuilder()
    for turn, lift in ((0.0, 0.0), (0.16, 0.012)):
        way = Vector((math.cos(turn), math.sin(turn), 0))
        leaf(leaves, way * -0.5 + UP * (lift - 0.03), way, UP, 1.0, 0.17, 0.05, shade(DRY, rng))
    export("palm_leaf", leaves.build("Leaves"))


def campfire():
    rng, rock, wood = random.Random(8), MeshBuilder(), MeshBuilder()
    for k in range(10):
        a = math.tau * k / 10 + rng.uniform(-0.08, 0.08)
        size = [rng.uniform(0.062, 0.085) for _ in range(2)] + [rng.uniform(0.05, 0.072)]
        tone = rng.uniform(0.5, 0.8)
        pebble(rock, (math.cos(a) * 0.29, math.sin(a) * 0.29, 0.03), size, k, (tone, tone * 0.97, tone * 0.93))
    # Galhos em pé, encostados uns nos outros, e dois deitados embaixo.
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        stick(wood, (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.02), (math.cos(a + 2.7) * 0.06, math.sin(a + 2.7) * 0.06, rng.uniform(0.3, 0.38)), 0.021, rng, (0.55, 0.48, 0.4))
    stick(wood, (-0.2, 0.05, 0.03), (0.2, -0.04, 0.035), 0.026, rng, (0.4, 0.35, 0.3))
    stick(wood, (0.05, 0.2, 0.05), (-0.06, -0.2, 0.05), 0.024, rng, (0.4, 0.35, 0.3))
    export("campfire", rock.build("Rock"), wood.build("Wood"))


def torch():
    """Galho com folha seca enrolada e amarrada na ponta; o fogo fica em cima."""
    rng, wood, leaves = random.Random(5), MeshBuilder(), MeshBuilder()
    stick(wood, (0, 0, -0.22), (0.01, 0, 0.40), 0.017, rng)
    for turn in range(7):
        z = 0.25 + 0.022 * turn
        loop = [Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, z + 0.02 * a / math.tau)) for a in [math.tau * k / 9 for k in range(10)]]
        color = shade(DRY, rng)
        first = len(leaves.colors)
        tube(leaves, loop, lambda i, angle: 0.015, 6, (1, 1))
        leaves.colors[first:] = [tuple(c * (1 - 0.1 * turn) for c in color)] * (len(leaves.colors) - first)
    export("torch", wood.build("Wood"), leaves.build("Leaves"))


def leaf_bed():
    """Cama de 0,9 m por 2 m, com as folhas atravessadas e um apoio para a cabeça."""
    rng, leaves = random.Random(12), MeshBuilder()
    rows = [(-0.86 + 1.72 * k / 12, layer) for layer in range(4) for k in range(13)]
    rows += [(0.78 + 0.05 * k, 4 + k) for k in range(4)]
    for k, (y, layer) in enumerate(rows):
        way = 1 if (k + layer) % 2 else -1
        turn = rng.uniform(-0.16, 0.16)
        along = Vector((way * math.cos(turn), math.sin(turn), 0))
        start = Vector((-way * 0.44, y + rng.uniform(-0.03, 0.03), 0.02 + layer * 0.02 + rng.uniform(0, 0.01)))
        leaf(leaves, start, along, UP + Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 0)), rng.uniform(0.84, 0.92), 0.13, 0.03, shade(DRY if layer != 3 else FRESH, rng))
    export("leaf_bed", leaves.build("Leaves"))


def pilot_coat():
    def jacket(u, v):
        body = abs(u) < 0.42 and -0.8 < v < 0.7
        sleeve = 0.35 < abs(u) < 0.62 + 0.2 * (0.6 - v) and -0.55 < v < 0.62
        open_front = abs(u) < 0.03 + 0.05 * max(0, v) and v > -0.6
        return (body or sleeve) and not open_front

    cloth = MeshBuilder()
    garment(cloth, (0, 0, 0), 0.46, 0.0, (0.17, 0.14, 0.09), jacket, False, 23)
    export("pilot_coat", cloth.build("Cloth"))



def band(builder, points, width, thick, color):
    """Correia chata por uma linha curva. Cada ponto traz o lado de fora."""
    line = []
    for i in range(len(points) - 1):
        around = [Vector(points[min(max(k, 0), len(points) - 1)][0]) for k in range(i - 1, i + 3)]
        for step in range(6):
            t = step / 6
            a, b, c, d = around
            place = 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
            line.append((place, Vector(points[i][1]).lerp(Vector(points[i + 1][1]), t)))
    line.append((Vector(points[-1][0]), Vector(points[-1][1])))
    rows = []
    for i, (place, out) in enumerate(line):
        along = (line[min(i + 1, len(line) - 1)][0] - line[max(i - 1, 0)][0]).normalized()
        across = along.cross(out).normalized()
        out = across.cross(along).normalized()
        rows.append([builder.add(place + across * width * x / 2 + out * thick * z, (x, i * 0.1), out * (1 if z else -1), color) for x, z in ((-1, 1), (1, 1), (1, 0), (-1, 0))])
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            builder.faces.append((a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4]))


def backpack():
    """Mochila de lona. Nas costas, a origem fica 1,04 m acima do chão e 20 cm atrás do corpo; +Y é para trás."""
    cloth, leather, metal = MeshBuilder(), MeshBuilder(), MeshBuilder()
    canvas, dark, hide = (0.30, 0.27, 0.15), (0.24, 0.215, 0.12), (0.20, 0.115, 0.06)
    flat = Matrix.Identity(3)
    cushion(cloth, (0, 0, 0.20), (0.30, 0.17, 0.40), canvas, flat)
    cushion(cloth, (0, 0.005, 0.37), (0.315, 0.19, 0.12), dark, flat)
    cushion(cloth, (0, 0.085, 0.135), (0.20, 0.075, 0.19), dark, flat)
    for side in (-1, 1):
        cushion(cloth, (side * 0.145, 0.005, 0.12), (0.06, 0.12, 0.17), dark, flat)
        # Fechos da tampa, na frente da mochila.
        band(leather, [((side * 0.065, 0.02, 0.432), (0, 0, 1)), ((side * 0.065, 0.085, 0.405), (0, 0.8, 0.6)), ((side * 0.065, 0.103, 0.35), (0, 1, 0)), ((side * 0.065, 0.098, 0.29), (0, 1, 0)), ((side * 0.065, 0.118, 0.23), (0, 1, 0.2))], 0.022, 0.004, hide)
        box(metal, (side * 0.065, 0.108, 0.305), (0.03, 0.006, 0.024), (0.7, 0.62, 0.45), flat)
        # Alça: por cima do ombro, pela frente do peito e por baixo do braço.
        band(leather, [((side * 0.07, -0.07, 0.40), (0, 0, 1)), ((side * 0.088, -0.135, 0.462), (0, 0.3, 1)), ((side * 0.098, -0.195, 0.476), (0, 0, 1)), ((side * 0.103, -0.262, 0.435), (0, -0.7, 0.7)),
            ((side * 0.106, -0.306, 0.36), (0, -1, 0.2)), ((side * 0.110, -0.317, 0.26), (0.1 * side, -1, 0)), ((side * 0.128, -0.302, 0.16), (0.4 * side, -1, 0)), ((side * 0.168, -0.235, 0.09), (side, -0.4, 0)),
            ((side * 0.168, -0.15, 0.06), (side, 0.2, 0)), ((side * 0.125, -0.06, 0.05), (side, 0.3, 0))], 0.042, 0.009, hide)
    band(leather, [((-0.04, -0.03, 0.425), (0, 0, 1)), ((-0.03, -0.04, 0.462), (-0.5, 0, 1)), ((0.03, -0.04, 0.462), (0.5, 0, 1)), ((0.04, -0.03, 0.425), (0, 0, 1))], 0.02, 0.006, hide)
    export("backpack", cloth.build("Cloth"), leather.build("Leather"), metal.build("Metal"))


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(environment.OUTPUT, exist_ok=True)
    palm_leaf()
    campfire()
    leaf_bed()
    pilot_coat()
    backpack()
    torch()
