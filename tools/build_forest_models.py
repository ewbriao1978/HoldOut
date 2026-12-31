"""Gera as árvores e plantas da floresta.

Uso, na pasta do projeto:
    blender --background --python tools/build_forest_models.py

Cada árvore tem quatro malhas: Wood e Leaves, para perto, e WoodFar e
LeavesFar, simplificadas. O sufixo -convcolonly pede ao Godot uma colisão
convexa, sem desenho. Quem distribui tudo é tools/build_forest.gd.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector, noise

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath("tools"))
from build_provisional_environment import UP, MeshBuilder, export, leaf_card, tube  # noqa: E402

# Até esta altura o tronco sobe reto, para coincidir com a colisão.
STRAIGHT = 5.0


def flat(angle):
    return Vector((math.cos(angle), math.sin(angle), 0))


def solid(name, *points):
    """Peça de colisão: basta uma nuvem de pontos, o Godot calcula o contorno."""
    builder = MeshBuilder()
    for point in points:
        builder.add(point)
    count = len(points)
    builder.faces = [(i, (i + 1) % count, (i + 2) % count) for i in range(count)]
    return builder.build(name + "-convcolonly")


def column(name, low, high, low_radius, high_radius, sides=8):
    """Peça de colisão em forma de tronco."""
    ring = [flat(2 * math.pi * k / sides) for k in range(sides)]
    return solid(name, *[low + p * low_radius for p in ring], *[high + p * high_radius for p in ring])


def limb_path(start, direction, length, rng, steps, bend=0.2):
    path, heading = [start.copy()], direction.normalized()
    for _ in range(steps):
        heading = (heading + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.5, 0.7))) * bend).normalized()
        path.append(path[-1] + heading * length / steps)
    return path


def tree(name, seed, height, radius, fork, limbs, spread, cards, card, sides=16, buttress=None, vines=0):
    """Árvore de folhas largas.

    fork: altura do primeiro galho; spread: alcance da copa, em metros;
    card: tamanho dos ramos de folhas; buttress: (altura, alcance, quantidade).
    """
    rng = random.Random(seed)
    wood, leaves, far_wood, far_leaves = (MeshBuilder() for _ in range(4))
    fins = []
    if buttress:
        fins = [(2 * math.pi * (k + rng.uniform(-0.2, 0.2)) / buttress[2], buttress[1] * rng.uniform(0.7, 1.15)) for k in range(buttress[2])]

    def center(z):
        sway = max(0.0, z - STRAIGHT) / 10
        return Vector((noise.noise(Vector((seed, z * 0.11, 0))) * sway, noise.noise(Vector((0, seed, z * 0.11))) * sway, z))

    def section(heights, detail):
        def radius_at(i, angle):
            z = max(heights[i], 0)
            base = radius * (1 - 0.5 * z / height) * (1 + 0.35 * math.exp(-z / (radius * 2.5)))
            base *= 1 + detail * noise.noise(Vector((math.cos(angle) * 1.6, math.sin(angle) * 1.6, z * 0.5 + seed)))
            if buttress:
                rise = max(0.0, 1 - z / buttress[0])
                for fin, length in fins:
                    base += length * rise**1.8 * max(0.0, math.cos(angle - fin)) ** 26
            return base
        return radius_at

    low = [-0.6, 0.0, 0.25, 0.6, 1.1, 1.7, 2.4, 3.3, STRAIGHT] if buttress else [-0.6, 0.0, 0.4, 1.2, STRAIGHT]
    levels = low + [STRAIGHT + (fork - STRAIGHT) * (i + 1) / 6 for i in range(6)]
    path = [center(z) for z in levels]
    tube(wood, path, section(levels, 0.14), sides, (max(1, round(radius * 7)), 0.35))
    rough = [-0.6, 0.0, 0.6, 2.4, STRAIGHT, (fork + STRAIGHT) / 2, fork] if buttress else [-0.6, STRAIGHT, fork]
    tube(far_wood, [center(z) for z in rough], section(rough, 0.0), 14 if buttress else 6, (max(1, round(radius * 7)), 0.35))

    top, tips = path[-1], []
    crown = height - fork
    for k in range(limbs):
        # Os de baixo se abrem; o último continua o tronco.
        t = k / max(1, limbs - 1)
        out = flat(k * 2.4 + rng.uniform(-0.3, 0.3)) * (1 - t * 0.85)
        reach = Vector((out.x * spread, out.y * spread, crown * (0.35 + 0.5 * t)))
        limb = limb_path(top - UP * rng.uniform(0, 1.2) * (1 - t), reach, reach.length, rng, 5)
        thick = radius * 0.36
        tube(wood, limb, lambda i, a: thick * (1 - 0.82 * i / 5), 6, (1, 0.35))
        tube(far_wood, limb[::2] + [limb[-1]], lambda i, a: thick * (1 - 0.27 * i), 3, (1, 0.35))
        tips += limb[2:]
        for start in limb[1:5]:
            turn = math.atan2(out.y, out.x) + rng.uniform(-1.4, 1.4)
            direction = flat(turn) + UP * rng.uniform(0.0, 0.8)
            twig = limb_path(start, direction, spread * rng.uniform(0.35, 0.65), rng, 3)
            tube(wood, twig, lambda i, a: thick * 0.32 * (1 - 0.28 * i), 4, (1, 0.35))
            tips += twig[1:] * 2
    middle = Vector((top.x, top.y, fork + crown * 0.4))
    for n in range(cards):
        point = rng.choice(tips) + Vector((rng.gauss(0, 0.5), rng.gauss(0, 0.5), rng.gauss(0.1, 0.35))) * card * 0.5
        size = card * rng.uniform(0.75, 1.25)
        state = rng.getstate()
        leaf_card(leaves, point, size, middle, rng)
        # De longe, um em cada quatro ramos, com o dobro do tamanho.
        if n % 4 == 0:
            rng.setstate(state)
            leaf_card(far_leaves, point, size * 1.95, middle, rng)

    for k in range(vines):
        start = rng.choice([p for p in tips if p.z < fork + crown * 0.6])
        foot = flat(rng.uniform(0, 7)) * rng.uniform(radius + 0.5, radius + 2.0) - UP * 0.4
        hang = []
        for i in range(15):
            t = i / 14
            point = start.lerp(foot, t**0.7)
            point.z = start.z + (foot.z - start.z) * t
            hang.append(point + Vector((math.sin(t * 9 + k), math.cos(t * 7 + k), 0)) * 0.5 * math.sin(math.pi * t))
        tube(wood, hang, lambda i, a: 0.028, 5, (1, 1.5))
    parts = [column("Trunk", UP * -0.6, UP * 7, radius * 1.12, radius * 0.95, 12)]
    for k, (fin, length) in enumerate(fins):
        # Dois blocos por sapopema acompanham a curva para dentro.
        out, across = flat(fin), flat(fin + math.pi / 2) * 0.10
        edge = [(z, radius + length * max(0.0, 1 - max(z, 0) / buttress[0]) ** 1.8) for z in (-0.6, 0.0, buttress[0] * 0.33, buttress[0] * 0.8)]
        for j, pair in enumerate((edge[:3], edge[2:])):
            corners = [out * d + UP * z + across * s for z, reach in pair for d in (0.3, reach) for s in (-1, 1)]
            parts.append(solid(f"Fin{k}{j}", *corners))
    export(name, wood.build("Wood"), leaves.build("Leaves"), far_wood.build("WoodFar"), far_leaves.build("LeavesFar"), *parts)


def frond(builder, start, turn, length, lift, fall, half, rows, shade):
    """Folha em pena, arqueada."""
    out, across, lines = flat(turn), flat(turn + math.pi / 2), []
    for i in range(rows + 1):
        t = i / rows
        middle = start + out * length * t * (1 - 0.12 * t) + UP * length * (lift * t - fall * t**2)
        normal = (UP + out * t * 0.7).normalized()
        drop = UP * -0.35 * half * math.sin(math.pi * min(1, t + 0.15))
        lines.append([builder.add(middle + across * x * half + drop * abs(x), (0.5 + x / 2, t), normal, (shade, shade, shade * 0.9)) for x in (-1, 0, 1)])
    for a, b in zip(lines, lines[1:]):
        for i in range(2):
            builder.faces.append((a[i], a[i + 1], b[i + 1], b[i]))


def palm_top(near, far, top, rng, count, length, half):
    for f in range(count):
        turn = 2 * math.pi * f / count + rng.uniform(-0.2, 0.2)
        shape = (turn, length * rng.uniform(0.85, 1.1), rng.uniform(0.2, 0.75), rng.uniform(0.7, 1.0), half)
        shade = rng.uniform(0.8, 1.1)
        frond(near, top, *shape, 7, shade)
        frond(far, top, *shape, 3, shade)


def acai(name, seed, stems):
    """Touceira de açaí: vários estipes finos, que se abrem com a altura."""
    rng = random.Random(seed)
    wood, leaves, far_wood, far_leaves = (MeshBuilder() for _ in range(4))
    parts = []
    for k in range(stems):
        out = flat(2 * math.pi * k / stems + rng.uniform(-0.4, 0.4))
        base, lean, height = out * rng.uniform(0.2, 0.36), out * rng.uniform(0.7, 2.0), rng.uniform(8, 14)
        stem = [base + lean * (i / 10) ** 2 + UP * (height * i / 10 - 0.3) for i in range(11)]
        tube(wood, stem, lambda i, a: 0.08 - 0.003 * i + 0.05 * max(0, 1 - i), 8, (1, 0.5))
        tube(far_wood, stem[::5], lambda i, a: 0.08 - 0.013 * i, 4, (1, 0.5))
        parts.append(column(f"Stem{k}", stem[0], stem[5], 0.09, 0.08, 6))
        palm_top(leaves, far_leaves, stem[-1], rng, rng.randint(9, 11), 2.5, 0.42)
    export(name, wood.build("Wood"), leaves.build("Leaves"), far_wood.build("WoodFar"), far_leaves.build("LeavesFar"), *parts)


def paxiuba(name, seed):
    """Paxiúba: o tronco se apoia em um cone de raízes-escora."""
    rng = random.Random(seed)
    wood, leaves, far_wood, far_leaves = (MeshBuilder() for _ in range(4))
    height, collar = 13.0, 1.9
    trunk = [Vector((0, 0, collar - 0.6 + (height - collar + 0.6) * i / 6)) for i in range(7)]
    tube(wood, trunk, lambda i, a: 0.06 if i == 0 else 0.11 - 0.006 * i, 10, (1, 0.5))
    tube(far_wood, [trunk[0], trunk[-1]], lambda i, a: 0.10 - 0.025 * i, 5, (1, 0.5))
    for k in range(15):
        out, reach = flat(k * 2.4 + rng.uniform(-0.2, 0.2)), rng.uniform(0.42, 0.72)
        start = collar * rng.uniform(0.72, 1.0)
        root = [out * reach * (i / 4) ** 0.8 + UP * (start - (start + 0.3) * (i / 4) ** 1.15) for i in range(5)]
        tube(wood, root, lambda i, a: 0.035, 5, (1, 0.8))
        if k % 2:
            tube(far_wood, [root[0], root[-1]], lambda i, a: 0.05, 3, (1, 0.8))
    palm_top(leaves, far_leaves, trunk[-1], rng, 8, 2.3, 0.75)
    parts = [column("Roots", UP * -0.3, UP * collar, 0.58, 0.12), column("Stem", UP * collar, UP * 7, 0.12, 0.10, 6)]
    export(name, wood.build("Wood"), leaves.build("Leaves"), far_wood.build("WoodFar"), far_leaves.build("LeavesFar"), *parts)


def fern(name, seed):
    rng, leaves = random.Random(seed), MeshBuilder()
    for f in range(10):
        frond(leaves, Vector((0, 0, -0.04)), f * 2.4 + rng.uniform(-0.3, 0.3), rng.uniform(0.65, 0.95), rng.uniform(0.7, 1.3), rng.uniform(0.9, 1.2), 0.15, 4, rng.uniform(0.75, 1.1))
    export(name, leaves.build("Leaves"))


def broad_plant(name, seed):
    """Folhas largas em hastes, como helicônias jovens."""
    rng, leaves = random.Random(seed), MeshBuilder()
    for f in range(8):
        turn, lift = f * 2.4 + rng.uniform(-0.3, 0.3), rng.uniform(0.9, 1.9)
        foot = flat(turn) * 0.05 - UP * 0.05
        neck = foot + (flat(turn) * 0.35 + UP * lift).normalized() * rng.uniform(0.25, 0.65)
        side = flat(turn + math.pi / 2) * 0.012
        # A haste usa a faixa da nervura central da textura.
        ids = [leaves.add(p, (u, v), UP, (0.8, 0.8, 0.7)) for p, u, v in ((foot - side, 0.49, 0.1), (foot + side, 0.51, 0.1), (neck + side, 0.51, 0.3), (neck - side, 0.49, 0.3))]
        leaves.faces.append(ids)
        frond(leaves, neck, turn, rng.uniform(0.6, 0.85), lift * 0.55, rng.uniform(0.7, 1.1), 0.13, 5, rng.uniform(0.75, 1.1))
    export(name, leaves.build("Leaves"))


def shrub(name, seed, height, cards, card):
    """Arbusto ou muda: ramos de folhas em volta de hastes finas."""
    rng, wood, leaves = random.Random(seed), MeshBuilder(), MeshBuilder()
    tips = []
    for k in range(4 if height > 1 else 2):
        stem = limb_path(Vector((0, 0, -0.1)), flat(k * 1.7) * rng.uniform(0.3, 0.6) + UP, height * rng.uniform(0.7, 1.0), rng, 4)
        tube(wood, stem, lambda i, a: 0.011 * height * (1 - 0.2 * i), 4, (1, 1))
        tips += stem[1:]
    for _ in range(cards):
        leaf_card(leaves, rng.choice(tips), card * rng.uniform(0.7, 1.2), Vector((0, 0, height * 0.3)), rng)
    export(name, wood.build("Wood"), leaves.build("Leaves"))


# Só ao executar este arquivo: build_crash_models.py importa as funções acima.
if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    tree("angelim", 4, height=38, radius=0.85, fork=23, limbs=9, spread=9.5, cards=620, card=2.5, sides=40, buttress=(3.4, 1.3, 6), vines=4)
    tree("tall_tree_a", 8, height=21, radius=0.30, fork=12.5, limbs=7, spread=4.8, cards=330, card=1.9, vines=1)
    tree("tall_tree_b", 15, height=17, radius=0.21, fork=9, limbs=6, spread=4.2, cards=280, card=1.8)
    tree("slender_tree", 23, height=8.5, radius=0.07, fork=5.2, limbs=4, spread=1.9, cards=80, card=1.15, sides=8)
    acai("acai_tall", 5, stems=5)
    paxiuba("paxiuba", 9)
    fern("fern", 2)
    broad_plant("broad_plant", 6)
    shrub("shrub", 12, height=1.7, cards=26, card=0.75)
    shrub("seedling", 31, height=0.45, cards=7, card=0.36)
