"""Gera os destroços do avião, as árvores quebradas e as rochas do abrigo e da fenda.

Uso, na pasta do projeto:
    blender --background --python tools/build_crash_models.py

O monomotor é inventado: asa alta, sem marca, modelo nem matrícula.
No Blender, o nariz aponta para +Y; no Godot, para -Z. Cada malha tem o
nome do material que recebe na cena: Paint, Glass, Metal, Leather, Cloth,
Burnt, Wood, Broken, Leaves e Rock.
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
from build_forest_models import column, limb_path, solid  # noqa: E402
from build_provisional_environment import UP, MeshBuilder, export, leaf_card, tube  # noqa: E402

environment.OUTPUT = os.path.abspath("assets/models/crash")

CREAM, ORANGE, METAL = (0.60, 0.57, 0.48), (0.50, 0.13, 0.03), (0.17, 0.175, 0.18)
WHITE = (1, 1, 1)
LINING, LEATHER, RUBBER = (0.11, 0.10, 0.085), (0.10, 0.055, 0.035), (0.02, 0.02, 0.022)

# Seções da fuselagem: posição, meia largura, base e topo, em metros.
SECTIONS = [
    (3.30, 0.10, 0.56, 0.78), (3.05, 0.36, 0.36, 0.95), (2.20, 0.50, 0.18, 1.08), (1.70, 0.55, 0.12, 1.14),
    (1.25, 0.58, 0.10, 1.38), (0.75, 0.60, 0.10, 1.62), (0.20, 0.60, 0.10, 1.66), (-0.90, 0.58, 0.12, 1.62),
    (-1.60, 0.48, 0.22, 1.45), (-3.20, 0.28, 0.52, 1.12), (-4.60, 0.12, 0.78, 0.98), (-5.00, 0.05, 0.84, 0.94),
]
BREAK = -1.6
AROUND = 44


def section(y):
    for a, b in zip(SECTIONS, SECTIONS[1:]):
        if y >= b[0]:
            t = (a[0] - y) / (a[0] - b[0])
            return [p + (q - p) * t for p, q in zip(a[1:], b[1:])]
    return SECTIONS[-1][1:]


def skin_point(y, angle, scale=1.0):
    """Ponto da fuselagem; ângulo 0 à direita, um quarto de volta em cima."""
    half, low, high = section(y)
    c, s = math.cos(angle), math.sin(angle)
    # Um pouco quadrada, como a cabine de um avião pequeno.
    x = half * math.copysign(abs(c) ** 0.78, c) * scale
    z = (low + high) / 2 + (high - low) / 2 * math.copysign(abs(s) ** 0.78, s) * scale
    return Vector((x, y, z))


def dent(p, amount, seed):
    return Vector([noise.noise(p * 2.3 + Vector((seed + k * 31, 0, 0))) + 0.5 * noise.noise(p * 6 + Vector((seed + k * 17, 5, 0))) for k in range(3)]) * amount


def on_door(p):
    return p.x > 0.2 and -0.12 < p.y < 0.78 and 0.28 < p.z < 1.50


def on_glass(p):
    if p.y > 1.16:
        return p.y < 1.72 and p.z > 1.10 and abs(p.x) > 0.035
    frame = min(abs(p.y - 0.86), abs(p.y + 0.18))
    return -0.90 < p.y and 1.02 < p.z < 1.46 and abs(p.x) > 0.3 and frame > 0.045


def on_engine(p):
    """Trecho do capô que o choque arrancou, deixando o motor à vista."""
    return 2.10 < p.y < 3.0 and p.z > 0.66 and p.x < 0.34 and noise.noise(p * 2.6 + Vector((3, 0, 0))) > -0.22


def side_point(y, z, side, out=0.004):
    """Ponto da lateral da fuselagem em certa altura."""
    half, low, high = section(y)
    s = min(1, abs(z - (low + high) / 2) / ((high - low) / 2)) ** (1 / 0.78)
    return Vector((side * (half * math.sqrt(1 - s * s) ** 0.78 + out), y, z))


def shell(front, back, crumple, seed):
    """Casca da fuselagem entre dois pontos, com vidros e interior."""
    paint, glass, lining = MeshBuilder(), MeshBuilder(), MeshBuilder()
    count = round((front - back) / 0.045)
    rows, inner = [], []
    for i in range(count + 1):
        y = front + (back - front) * i / count
        row, inside = [], []
        for k in range(AROUND + 1):
            angle = math.tau * k / AROUND - math.pi / 2
            # A linha do rompimento é irregular.
            torn = noise.noise(Vector((math.cos(angle) * 2.1, math.sin(angle) * 2.1, 7))) * 0.26
            at = y + torn * max(0, 1 - abs(y - BREAK) / 0.5) if abs(y - BREAK) < 0.5 else y
            p = skin_point(at, angle)
            p += dent(p, crumple(p), seed)
            q = skin_point(at, angle, 0.955)
            q += dent(p, crumple(p), seed)
            row.append(p)
            inside.append(q)
        rows.append(row)
        inner.append(inside)
    for i in range(count):
        for k in range(AROUND):
            quad = [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
            middle = sum(quad, Vector()) / 4
            if on_door(middle) or on_engine(middle):
                continue
            is_glass = on_glass(middle)
            # O lado do piloto, à esquerda, perdeu parte do para-brisa.
            if is_glass and middle.x < 0.05 and middle.y > 1.16 and noise.noise(middle * 5) > -0.18:
                continue
            target = glass if is_glass else paint
            color = CREAM
            if 0.70 < middle.z - (0.10 if middle.y > -1.6 else 0.02) * (middle.y < 0) < 0.90 or middle.y < -3.9:
                color = ORANGE
            elif middle.z < section(middle.y)[1] + 0.16:
                color = METAL
            if is_glass:
                color = (0.035, 0.045, 0.045)
            ids = []
            for p, (di, dk) in zip(quad, ((0, 0), (0, 1), (1, 1), (1, 0))):
                y = front + (back - front) * (i + di) / count
                ids.append(target.add(p, (y, (k + dk) * 0.085), None, color))
            target.faces.append(tuple(ids))
            # À frente do painel fica o motor, sem forro.
            if not is_glass and middle.y < 1.6:
                back_quad = [inner[i][k], inner[i + 1][k], inner[i + 1][k + 1], inner[i][k + 1]]
                lining.faces.append(tuple(lining.add(p, (0, 0), None, tuple(c * max(0.18, 1 - abs(p.y - BREAK) * 0.8) for c in LINING)) for p in back_quad))
    # Cavernas: os arcos de metal que dão forma à fuselagem.
    ribs = [front - 0.9 - 0.5 * k for k in range(int((front - back - 1.0) / 0.5) + 1)]
    for y in ribs:
        if on_door(Vector((0.5, y, 1.0))):
            continue
        hoop = [skin_point(y, math.tau * k / 28, 0.925) for k in range(29)]
        shade = max(0.25, 1 - abs(y - BREAK) * 0.5)
        pipe(lining, hoop, 0.016, tuple(c * shade * 0.6 for c in METAL), 5)
    return paint, glass, lining


def box(builder, center, size, color, turn=None, uv=0.0):
    """Caixa de cantos vivos, com normais próprias em cada face."""
    half = Vector(size) / 2
    turn = turn or Matrix.Identity(3)
    for axis in range(3):
        for sign in (-1, 1):
            u, v = Vector(), Vector()
            u[(axis + 1) % 3], v[(axis + 2) % 3] = half[(axis + 1) % 3], half[(axis + 2) % 3]
            out = Vector()
            out[axis] = half[axis] * sign
            ids = [builder.add(Vector(center) + turn @ (out + u * a + v * b), (a * uv, b * uv), turn @ out.normalized(), color) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            builder.faces.append(tuple(ids if sign > 0 else ids[::-1]))


def weld(item):
    """Une vértices repetidos, para o sombreado ficar liso."""
    import bmesh
    mesh = bmesh.new()
    mesh.from_mesh(item.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.0004)
    mesh.to_mesh(item.data)
    mesh.free()
    return item


def wing_surface(builder, spans, chord, thickness, place, color, tip_color, torn=0.0):
    """Perfil de asa ao longo de spans; place(s, x, z) leva ao lugar final."""
    profile = [(1 - k / 9, 1) for k in range(10)] + [(k / 9, -1) for k in range(1, 10)]
    rows, first = [], len(builder.faces)
    for s in spans:
        row = []
        width = chord(s)
        for t, side in profile:
            thick = thickness * width * (2.9 * math.sqrt(max(t, 0)) - 1.2 * t - 3.4 * t * t + 1.7 * t ** 3) * 0.55
            z = thick * (1.0 if side > 0 else -0.45)
            edge = noise.noise(Vector((t * 6, side, 3))) * torn * max(0, 1 - (s - spans[0]) / 0.5)
            row.append((place(s + edge, 0.3 * width - t * width, z), (s, t * width)))
        rows.append(row)
    for i in range(len(rows) - 1):
        for k in range(len(profile)):
            j = (k + 1) % len(profile)
            tone = tip_color if spans[i] > spans[-1] - 0.7 else color
            ids = [builder.add(p, uv, None, tone) for p, uv in (rows[i][k], rows[i][j], rows[i + 1][j], rows[i + 1][k])]
            builder.faces.append(tuple(ids))
    cap = [builder.add(p, uv, None, tip_color) for p, uv in rows[-1]]
    builder.faces.append(tuple(cap))
    # Conforme o lado, a peça sai do avesso: o volume negativo denuncia.
    middle = sum((p for row in rows for p, _ in row), Vector()) / sum(len(row) for row in rows)
    corner = lambda i: builder.verts[i] - middle
    if sum(corner(q[0]).dot(corner(q[1]).cross(corner(q[2]))) for q in builder.faces[first:-1]) < 0:
        builder.faces[first:] = [q[::-1] for q in builder.faces[first:]]
    return [[p for p, _ in row] for row in rows]


def cushion(builder, center, size, color, turn):
    """Almofada: um bloco de cantos bem redondos."""
    cuts = 6
    for axis in range(3):
        for sign in (-1, 1):
            ids = []
            for i in range(cuts + 1):
                for j in range(cuts + 1):
                    unit = Vector()
                    unit[axis], unit[(axis + 1) % 3], unit[(axis + 2) % 3] = sign, 2 * i / cuts - 1, 2 * j / cuts - 1
                    soft = unit * 0.60 + unit.normalized() * 0.42
                    tone = 0.75 + 0.5 * noise.noise(Vector(center) * 3 + unit * 1.7)
                    ids.append(builder.add(Vector(center) + turn @ Vector([a * b / 2 for a, b in zip(soft, size)]), (0, 0), turn @ unit.normalized(), tuple(c * tone for c in color)))
            for i in range(cuts):
                for j in range(cuts):
                    a = i * (cuts + 1) + j
                    face = (ids[a], ids[a + cuts + 1], ids[a + cuts + 2], ids[a + 1])
                    builder.faces.append(face if sign > 0 else face[::-1])


def pipe(builder, path, radius, color, sides=8):
    """Tubo de uma cor só: trem de pouso, montantes e fios."""
    first = len(builder.colors)
    tube(builder, path, lambda i, a: radius, sides)
    builder.colors[first:] = [color] * (len(builder.colors) - first)


def ribbon(builder, path, half, color, uv=1.0):
    """Fita estreita: cinto, alça ou casca solta. half é a meia largura."""
    rows, distance = [], 0.0
    for i, p in enumerate(path):
        distance += (p - path[i - 1]).length if i else 0
        rows.append([builder.add(p - half, (0, distance * uv), None, color), builder.add(p + half, (half.length * 2 * uv, distance * uv), None, color)])
    for a, b in zip(rows, rows[1:]):
        builder.faces.append((a[0], a[1], b[1], b[0]))


def engine(builder):
    """Motor de quatro cilindros opostos, carbonizado."""
    box(builder, (0, 2.62, 0.62), (0.26, 0.74, 0.30), WHITE)
    box(builder, (0, 2.45, 0.83), (0.18, 0.34, 0.12), WHITE)
    for y in (2.44, 2.76):
        for side in (-1, 1):
            for k in range(9):
                # Aletas de refrigeração.
                x, r = side * (0.13 + k * 0.021), 0.098 if k % 2 == 0 else 0.074
                pipe(builder, [Vector((x, y, 0.66)), Vector((x + side * 0.011, y, 0.66))], r, WHITE, 14)
                ring = [builder.add((x + side * 0.011, y + math.cos(a) * r, 0.66 + math.sin(a) * r), (0, 0), Vector((side, 0, 0)), WHITE) for a in [math.tau * j / 14 for j in range(14)]]
                builder.faces.append(tuple(ring if side > 0 else ring[::-1]))
            pipe(builder, [Vector((side * 0.10, 2.45, 0.86)), Vector((side * 0.22, (y + 2.45) / 2, 0.88)), Vector((side * 0.29, y, 0.76))], 0.022, WHITE, 8)
            pipe(builder, [Vector((side * 0.30, y, 0.60)), Vector((side * 0.31, y - 0.06, 0.45)), Vector((side * 0.22, 2.35, 0.36))], 0.026, WHITE, 8)
    rng = random.Random(7)
    for k in range(6):
        start = Vector((rng.uniform(-0.12, 0.12), 2.36, rng.uniform(0.7, 0.9)))
        pipe(builder, limb_path(start, Vector((rng.uniform(-1, 1), 0.6, 0.5)), 0.4, rng, 6, 0.6), 0.007, WHITE, 5)


def loose_ends(metal, paint, way, seed):
    """No rompimento: tiras de chapa abertas para fora, cabos e longarinas."""
    rng = random.Random(seed)
    for k in range(17):
        a = math.tau * (k + rng.random()) / 17
        start = skin_point(BREAK, a, 0.99)
        out = Vector((math.cos(a), 0, math.sin(a)))
        size, curl = rng.uniform(0.12, 0.34), rng.uniform(0.2, 1.3)
        path = [start + Vector((0, way * 0.10, 0))]
        for i in range(1, 6):
            bend = curl * i / 5
            path.append(path[-1] + (Vector((0, -way, 0)) * math.cos(bend) + out * math.sin(bend)) * size / 5)
        across = Vector((-math.sin(a), 0, math.cos(a)))
        first = len(paint.verts)
        ribbon(paint, path, across * rng.uniform(0.05, 0.12), CREAM)
        for i in range(first, len(paint.verts)):
            middle = path[(i - first) // 2]
            paint.verts[i] = middle + (paint.verts[i] - middle) * (1 - 0.6 * ((i - first) // 2) / 5)
    for k in range(9):
        a = rng.uniform(0, math.tau)
        start = skin_point(BREAK + way * 0.3, a, 0.9)
        path = limb_path(start, Vector((0, -way, 0.1)), rng.uniform(0.45, 0.8), rng, 8, 0.3)
        path = [p - UP * 0.5 * (i / 8) ** 2 for i, p in enumerate(path)]
        path = [Vector((p.x, p.y, max(p.z, section(BREAK)[1] - 0.05))) for p in path]
        pipe(metal, path, rng.choice((0.005, 0.007, 0.010)), rng.choice((RUBBER, (0.25, 0.03, 0.02), (0.03, 0.06, 0.20), (0.35, 0.24, 0.03), METAL)), 5)
    for a in (0.5, 1.2, 1.9, 2.6, 3.9, 5.5):
        points = [skin_point(BREAK + way * (0.4 - 0.13 * k), a, 0.93) for k in range(6)]
        pipe(metal, points, 0.014, METAL, 5)


def wing_bones(metal, place, start, chord):
    """Longarinas e nervura à mostra na ponta rasgada da asa."""
    for y, length in ((0.10, 0.42), (-0.45, 0.25)):
        for z in (0.018, 0.075):
            pipe(metal, [place(start - 0.5, y, z), place(start + length * 0.6, y, z), place(start + length, y - 0.05, z - 0.05)], 0.016, METAL, 6)
        for k in range(5):
            s = start - 0.3 + 0.12 * k
            pipe(metal, [place(s, y, 0.018), place(s + 0.06, y, 0.075)], 0.007, METAL, 5)
    for k in range(4):
        pipe(metal, [place(start - 0.2, 0.2 - k * 0.2, 0.04), place(start + 0.2 + 0.07 * k, 0.15 - k * 0.2, 0.0 - 0.05 * k)], 0.006, (0.25, 0.03, 0.02) if k % 2 else RUBBER, 5)


def seat(builder, metal, center, turn):
    c = Vector(center)
    cushion(builder, c + turn @ Vector((0, 0, 0.12)), (0.48, 0.48, 0.17), LEATHER, turn)
    cushion(builder, c + turn @ Vector((0, -0.22, 0.44)), (0.46, 0.15, 0.62), LEATHER, turn @ Matrix.Rotation(0.16, 3, "X"))
    for x in (-0.17, 0.17):
        pipe(metal, [c + turn @ Vector(p) for p in ((x, 0.20, -0.06), (x, 0.19, 0.05), (x, -0.20, 0.05), (x, -0.27, 0.72))], 0.014, METAL)
        pipe(metal, [c + turn @ Vector((x, y, -0.06)) for y in (-0.24, 0.22)], 0.014, METAL)
    # Costuras do estofado e o cinto, solto para um lado.
    for x in (-0.09, 0.09):
        pipe(builder, [c + turn @ Vector(p) for p in ((x, 0.20, 0.200), (x, 0, 0.207), (x, -0.13, 0.205), (x, -0.15, 0.4), (x, -0.155, 0.68))], 0.005, (0.045, 0.025, 0.018), 5)
    for side in (-1, 1):
        path = [Vector((side * 0.23, -0.10, 0.10)), Vector((side * 0.20, -0.02, 0.215)), Vector((side * 0.10, 0.06, 0.222)), Vector((side * 0.04, 0.22, 0.20)), Vector((side * 0.05, 0.28, 0.06))]
        ribbon(builder, [c + turn @ p for p in path], turn @ Vector((0.012, 0.022, 0)), (0.06, 0.065, 0.05))
        box(metal, c + turn @ path[-1], (0.055, 0.012, 0.045), METAL, turn)


def spans(start, end, count):
    return [start + (end - start) * i / (count - 1) for i in range(count)]


def cabin():
    """Nariz amassado, cabine com o vão da porta e a asa direita dobrada."""
    def crumple(p):
        return 0.012 + 0.17 * max(0, p.y - 2.0) + 0.05 * max(0, 0.5 - p.z)

    paint, glass, lining = shell(3.30, BREAK, crumple, 4)
    box(lining, (0, -0.1, 0.24), (1.0, 2.9, 0.04), LINING)
    box(lining, (0, 1.50, 0.86), (1.02, 0.10, 0.52), (0.035, 0.035, 0.04))
    for x in (-0.30, -0.10, 0.10, 0.30):
        for z in (0.82, 0.98):
            box(lining, (x, 1.44, z), (0.11, 0.02, 0.11), (0.09, 0.09, 0.085))
    leather = MeshBuilder()
    seat(leather, lining, (-0.27, 0.45, 0.30), Matrix.Rotation(0.05, 3, "Z"))
    seat(leather, lining, (0.27, -0.75, 0.30), Matrix.Rotation(-0.10, 3, "Z"))

    # Asa direita: presa à cabine, dobrada até a ponta tocar o chão.
    def bent(s, y, z):
        fall = max(0, s - 2.3)
        return Vector((s - fall * 0.10, y + 0.15 - fall * 0.12, 1.68 + z - fall * 0.53 + dent(Vector((s, y, 0)), 0.05, 9).z * (s > 1.8)))
    right = wing_surface(paint, spans(0.0, 5.2, 34), lambda s: 1.45 - 0.07 * s, 0.15, bent, CREAM, ORANGE)
    # Da asa esquerda ficou só um toco rasgado.
    wing_surface(paint, spans(0.0, 0.85, 7)[::-1], lambda s: 1.45, 0.15, lambda s, y, z: Vector((-s, y + 0.15, 1.68 + z)), CREAM, METAL, 0.35)
    pipe(paint, [Vector((0.52, 0.35, 0.25)), Vector((1.3, 0.35, 0.95)), Vector((2.15, 0.30, 1.62))], 0.028, METAL)
    pipe(paint, [Vector((-0.52, 0.35, 0.25)), Vector((-0.95, 0.42, 0.42)), Vector((-1.25, 0.60, 0.30))], 0.028, METAL)
    # Hélice: uma pá dobrada para trás e outra partida.
    for blade, (turn, length) in enumerate(((0.6, 0.86), (0.6 + math.pi, 0.42))):
        direction = Vector((math.cos(turn), 0, math.sin(turn)))
        for i in range(8):
            a, b = i / 8, (i + 1) / 8
            points = []
            for t in (a, b):
                back = -0.55 * t * t if blade == 0 else -0.1 * t * t
                middle = Vector((0, 3.28 + back, 0.67)) + direction * (0.08 + t * length)
                across = Vector((-direction.z, 0.35, direction.x)) * (0.075 * (1 - 0.35 * t))
                points += [middle - across, middle + across]
            for flip in (False, True):
                ids = [paint.add(points[k] + Vector((0, -0.012 if flip else 0.012, 0)), (0, 0), None, RUBBER) for k in (0, 1, 3, 2)]
                paint.faces.append(tuple(ids[::-1] if flip else ids))
    ring = lambda y, s=1.0: [skin_point(y, math.tau * k / 12, s) for k in range(12)]
    def slab(i, j):
        return [p for row in (right[i], right[j]) for p in row[::2]]
    burnt = MeshBuilder()
    engine(burnt)
    # Borrachas em volta das janelas e do vão da porta.
    for side in (-1, 1):
        openings = [(-0.86, -0.20, 1.03, 1.45)] + ([(-0.16, 0.82, 1.03, 1.45)] if side < 0 else [(-0.11, 0.77, 0.30, 1.49)])
        for back, front, low, high in openings:
            corners = [(back, low), (front, low), (front, high), (back, high), (back, low)]
            path = [side_point(a[0] + (b[0] - a[0]) * k / 6, a[1] + (b[1] - a[1]) * k / 6, side) for a, b in zip(corners, corners[1:]) for k in range(6)]
            pipe(lining, path + path[:1], 0.013, RUBBER, 6)
    pipe(lining, [Vector((0.0, -0.7, 1.66)), Vector((0.02, -0.78, 1.86)), Vector((0.10, -0.95, 2.02))], 0.007, RUBBER, 5)
    pipe(burnt, [Vector((0.25, 2.5, 0.40)), Vector((0.36, 2.3, 0.22)), Vector((0.40, 1.9, 0.10))], 0.035, WHITE, 10)
    loose_ends(lining, paint, 1, 31)
    wing_bones(lining, lambda s, y, z: Vector((-s, y + 0.15, 1.68 + z)), 0.85, 1.45)
    export("plane_cabin", weld(paint.build("Paint")), weld(glass.build("Glass")), lining.build("Metal"), leather.build("Leather"), burnt.build("Burnt"),
           solid("Nose", *ring(3.2), *ring(2.2), *ring(1.6)), solid("Cabin", *ring(1.6), *ring(0.7), *ring(-0.9), *ring(-1.6)),
           solid("WingIn", *slab(0, 15)), solid("WingOut", *slab(15, 33)))


def tail():
    """Cauda arrancada, com a deriva laranja, que se vê de longe."""
    paint, glass, lining = shell(BREAK, -5.0, lambda p: 0.012 + 0.05 * max(0, p.y + 2.2), 12)
    fin = lambda s, y, z: Vector((z, -4.25 + y - (s - 0.9) * 0.45, s))
    rows = wing_surface(paint, spans(0.85, 2.25, 14), lambda s: 1.15 - 0.35 * (s - 0.85), 0.10, fin, ORANGE, ORANGE)
    pieces = [solid("Fin", *rows[0][::2], *rows[-1][::2])]
    for side in (-1, 1):
        def flat(s, y, z, side=side):
            lift = -0.55 * max(0, s - 0.5) if side > 0 else 0.0
            return Vector((s * side, -4.35 + y, 0.92 + z + lift))
        order = spans(0.0, 1.65, 12)
        rows = wing_surface(paint, order, lambda s: 0.85 - 0.12 * s, 0.10, flat, CREAM, ORANGE)
        pieces.append(solid("Stab%d" % side, *rows[0][::2], *rows[-1][::2]))
    ring = lambda y: [skin_point(y, math.tau * k / 12) for k in range(12)]
    loose_ends(lining, paint, -1, 32)
    pipe(lining, [Vector((0, -4.75, 2.2)), Vector((0, -4.95, 2.32))], 0.006, RUBBER, 5)
    export("plane_tail", weld(paint.build("Paint")), lining.build("Metal"), solid("Tail", *ring(-1.7), *ring(-3.2), *ring(-4.9)), *pieces)


def loose_wing():
    paint = MeshBuilder()
    place = lambda s, y, z: Vector((s - 2.5, y, z + dent(Vector((s, y, 0)), 0.05, 21).z - 0.03 * max(0, s - 3) ** 2))
    rows = wing_surface(paint, spans(0.3, 5.2, 34), lambda s: 1.45 - 0.07 * s, 0.15, place, CREAM, ORANGE, 0.5)
    bones = MeshBuilder()
    wing_bones(bones, lambda s, y, z: place(1.1 - s, y, z), 0.8, 1.45)
    box(bones, (2.72, 0.12, -0.13), (0.05, 0.12, 0.05), (0.35, 0.02, 0.015))
    export("plane_wing", weld(paint.build("Paint")), bones.build("Metal"), solid("Wing", *rows[2][::2], *rows[-1][::2]))


def disc(builder, center, axis, radius, color, sides=16):
    """Disco voltado para axis: botão, mostrador ou tampa."""
    axis = Vector(axis).normalized()
    side = axis.orthogonal().normalized()
    other = axis.cross(side)
    builder.faces.append(tuple(builder.add(Vector(center) + (side * math.cos(a) + other * math.sin(a)) * radius, (0, 0), axis, color) for a in [math.tau * k / sides for k in range(sides)]))


def garment(builder, center, size, turn, color, inside, stripes, seed):
    """Roupa largada: recorte de camisa ou calça, com dobras."""
    steps, ids = 30, {}
    rotation = Matrix.Rotation(turn, 3, "Z")
    for i in range(steps):
        for j in range(steps):
            if not inside((i + 0.5) / steps * 2 - 1, (j + 0.5) / steps * 2 - 1):
                continue
            face = []
            for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                key = (i + di, j + dj)
                if key not in ids:
                    u, v = key[0] / steps * 2 - 1, key[1] / steps * 2 - 1
                    q = Vector((u * 1.7 + seed, v * 1.7, 0.3))
                    ridge = 1 - abs(noise.noise(q) * 2.6)
                    fold = max(0, ridge) ** 2 * 0.075 + abs(noise.noise(q * 3.1)) * 0.035
                    shift = Vector((noise.noise(q * 0.8 + Vector((9, 0, 0))), noise.noise(q * 0.8 + Vector((0, 9, 0))), 0)) * 0.22
                    place = rotation @ (Vector((u, v, 0)) + shift) * size
                    shade = max(0.4, min(1.1, 0.55 + fold * 7))
                    if stripes and (abs(u * 7 % 1 - 0.5) < 0.12 or abs(v * 7 % 1 - 0.5) < 0.12):
                        shade *= 0.45
                    ids[key] = builder.add(Vector(center) + place + UP * (0.012 + fold), (0, 0), None, tuple(c * shade for c in color))
                face.append(ids[key])
            builder.faces.append(tuple(face))


def small_parts():
    door, glass, metal = MeshBuilder(), MeshBuilder(), MeshBuilder()
    box(door, (0, 0, 0.02), (0.88, 0.76, 0.035), CREAM, uv=1.0)
    box(door, (0, -0.21, 0.040), (0.88, 0.17, 0.006), ORANGE, uv=1.0)
    box(glass, (0, 0.20, 0.022), (0.72, 0.30, 0.045), WHITE)
    frame = [Vector((x, y, 0.045)) for x, y in ((-0.37, 0.04), (0.37, 0.04), (0.37, 0.36), (-0.37, 0.36), (-0.37, 0.04))]
    pipe(metal, frame, 0.012, RUBBER, 6)
    pipe(metal, [Vector(p) for p in ((0.20, -0.06, 0.04), (0.20, -0.06, 0.075), (0.36, -0.06, 0.075), (0.36, -0.06, 0.04))], 0.009, METAL, 6)
    for x in (-0.25, 0.25):
        box(metal, (x, -0.39, 0.03), (0.09, 0.05, 0.03), METAL)
    export("plane_door", door.build("Paint"), glass.build("Glass"), metal.build("Metal"))

    chair, metal = MeshBuilder(), MeshBuilder()
    seat(chair, metal, (0, 0, 0.06), Matrix.Identity(3))
    export("plane_seat", chair.build("Leather"), metal.build("Metal"), solid("Seat", *[Vector((x, y, z)) for x in (-0.22, 0.22) for y, z in ((-0.3, 0), (0.22, 0), (0.22, 0.25), (-0.36, 0.72))]))

    tyre, metal = MeshBuilder(), MeshBuilder()
    around = 48
    path = [Vector((math.cos(a) * 0.15, math.sin(a) * 0.15, 0.075)) for a in [math.tau * k / around for k in range(around + 1)]]
    # Sulcos do pneu: alguns gomos ficam mais fundos.
    tube(tyre, path, lambda i, a: 0.075 - 0.007 * (i % 2), 14)
    tyre.colors = [RUBBER] * len(tyre.colors)
    pipe(metal, [Vector((0, 0, 0.03)), Vector((0, 0, 0.12))], 0.085, METAL, 18)
    for z, way in ((0.12, 1), (0.03, -1)):
        disc(metal, (0, 0, z), (0, 0, way), 0.085, METAL, 18)
    for k in range(5):
        a = math.tau * k / 5
        pipe(metal, [Vector((math.cos(a) * 0.055, math.sin(a) * 0.055, z)) for z in (0.118, 0.130)], 0.009, (0.12, 0.12, 0.12), 6)
    pipe(metal, [Vector((0, 0, 0.1)), Vector((0.1, 0.1, 0.2)), Vector((0.5, 0.35, 0.28)), Vector((0.85, 0.5, 0.1))], 0.026, METAL, 10)
    pipe(metal, [Vector((0.05, 0.06, 0.17)), Vector((0.45, 0.30, 0.31)), Vector((0.70, 0.52, 0.24))], 0.006, RUBBER, 5)
    export("plane_wheel", tyre.build("Leather"), metal.build("Metal"))

    # Mala de couro aberta: a tampa caiu para trás e as roupas saíram.
    case, metal, cloth = MeshBuilder(), MeshBuilder(), MeshBuilder()
    brown, dark, lining = (0.21, 0.095, 0.040), (0.09, 0.045, 0.022), (0.30, 0.24, 0.16)
    for y, turn in ((0, 0.0), (0.44, -0.22)):
        r = Matrix.Rotation(turn, 3, "X")
        o = Vector((0, y, 0.0 if not turn else 0.03))
        at = lambda x, y, z: o + r @ Vector((x, y, z))
        box(case, at(0, 0, 0.012), (0.62, 0.40, 0.020), brown, r)
        box(cloth, at(0, 0, 0.025), (0.58, 0.36, 0.006), lining, r)
        rim = [(-0.31, -0.20), (0.31, -0.20), (0.31, 0.20), (-0.31, 0.20), (-0.31, -0.20)]
        for (x0, y0), (x1, y1) in zip(rim, rim[1:]):
            box(case, at((x0 + x1) / 2, (y0 + y1) / 2, 0.065), (abs(x1 - x0) + 0.018, abs(y1 - y0) + 0.018, 0.115), brown, r)
        pipe(case, [at(x, y, 0.123) for x, y in rim], 0.009, dark, 6)
        for x in (-0.31, 0.31):
            for y0 in (-0.20, 0.20):
                pipe(metal, [at(x, y0, z) for z in (0.0, 0.05, 0.127)], 0.017, (0.20, 0.13, 0.04), 8)
    for x in (-0.17, 0.17):
        ribbon(case, [Vector(p) for p in ((x, -0.215, 0.10), (x, -0.217, 0.02), (x + 0.01, -0.28, 0.012), (x + 0.03, -0.38, 0.02), (x + 0.02, -0.46, 0.010))], Vector((0.018, 0, 0)), dark)
        box(metal, (x, -0.216, 0.085), (0.05, 0.012, 0.045), (0.20, 0.13, 0.04))
    pipe(case, [Vector(p) for p in ((-0.07, -0.21, 0.07), (-0.06, -0.25, 0.075), (0.06, -0.25, 0.075), (0.07, -0.21, 0.07))], 0.011, dark, 8)
    shirt = lambda u, v: (abs(u) < 0.46 and v < 0.86 and not (abs(u) < 0.14 and v > 0.74)) or (0.28 < v < 0.86 and abs(u) < 0.98 - (0.86 - v) * 0.25)
    trousers = lambda u, v: abs(u) < 0.40 and (v > 0.45 or abs(u) > 0.06)
    bundle = lambda u, v: u * u + v * v < 0.9
    garment(cloth, (-0.12, 0.0, 0.05), 0.20, 0.3, (0.40, 0.44, 0.47), bundle, False, 1)
    garment(cloth, (0.14, 0.01, 0.05), 0.18, 1.0, (0.50, 0.44, 0.30), bundle, False, 5)
    garment(cloth, (0.72, -0.30, 0.0), 0.38, 0.5, (0.36, 0.10, 0.07), shirt, True, 9)
    garment(cloth, (-0.78, 0.45, 0.0), 0.46, -0.9, (0.13, 0.19, 0.30), trousers, False, 14)
    export("suitcase", case.build("Leather"), metal.build("Metal"), cloth.build("Cloth"), solid("Case", *[Vector((x, y, z)) for x in (-0.31, 0.31) for y in (-0.2, 0.62) for z in (0, 0.11)]))

    # Rádio: mostradores, grade, botões e vidro rachado; a tampa de trás abriu.
    radio, glass = MeshBuilder(), MeshBuilder()
    shell_color, face = (0.10, 0.115, 0.095), (0.035, 0.037, 0.035)
    box(radio, (0, 0, 0.075), (0.36, 0.20, 0.15), shell_color)
    box(radio, (0, 0.101, 0.075), (0.33, 0.008, 0.125), face)
    for x in (-0.18, 0.18):
        for z in (0.0, 0.15):
            pipe(radio, [Vector((x, -0.10, z)), Vector((x, 0.108, z))], 0.009, METAL, 8)
    disc(radio, (-0.10, 0.107, 0.085), (0, 1, 0), 0.042, (0.62, 0.58, 0.44), 24)
    pipe(radio, [Vector((-0.10 + 0.042 * math.cos(a), 0.108, 0.085 + 0.042 * math.sin(a))) for a in [math.tau * k / 24 for k in range(25)]], 0.004, METAL, 6)
    pipe(radio, [Vector((-0.10, 0.109, 0.085)), Vector((-0.075, 0.109, 0.108))], 0.0015, (0.5, 0.03, 0.02), 4)
    box(glass, (0.045, 0.108, 0.108), (0.12, 0.006, 0.036), WHITE)
    for k in range(7):
        box(radio, (0.045, 0.107, 0.030 + k * 0.008), (0.12, 0.004, 0.0035), (0.12, 0.12, 0.115))
    for x, z, size in ((0.135, 0.105, 0.017), (0.135, 0.055, 0.017), (-0.135, 0.030, 0.010), (-0.10, 0.030, 0.010), (-0.065, 0.030, 0.010)):
        pipe(radio, [Vector((x, 0.10, z)), Vector((x, 0.128, z))], size, (0.02, 0.02, 0.02), 14)
        disc(radio, (x, 0.128, z), (0, 1, 0), size, (0.05, 0.05, 0.05), 14)
        pipe(radio, [Vector((x, 0.129, z)), Vector((x, 0.129, z + size * 0.9))], 0.0015, (0.8, 0.8, 0.75), 4)
    pipe(radio, [Vector(p) for p in ((-0.10, 0.0, 0.15), (-0.09, 0.0, 0.185), (0.09, 0.0, 0.185), (0.10, 0.0, 0.15))], 0.008, RUBBER, 8)
    box(radio, (0.06, -0.17, 0.02), (0.30, 0.15, 0.006), shell_color, Matrix.Rotation(-0.2, 3, "X"))
    for k in range(7):
        start = Vector((-0.12 + k * 0.035, -0.10, 0.05 + 0.02 * (k % 3)))
        pipe(radio, limb_path(start, Vector((random.Random(k).uniform(-0.6, 0.6), -1, 0.3)), 0.26, random.Random(k), 7, 0.7), 0.0035, ((0.30, 0.03, 0.02), RUBBER, (0.35, 0.25, 0.03), (0.03, 0.07, 0.22))[k % 4], 5)
    export("radio", radio.build("Metal"), glass.build("Glass"))

    cap, metal = MeshBuilder(), MeshBuilder()
    navy = (0.030, 0.038, 0.070)
    rows = []
    for i, (r, z) in enumerate(((0.092, 0.0), (0.096, 0.036), (0.112, 0.046), (0.137, 0.062), (0.133, 0.077), (0.10, 0.087), (0.05, 0.080), (0.004, 0.078))):
        rows.append([cap.add((r * math.cos(a), r * math.sin(a) * 1.08, z + (0.014 * math.sin(a) + 0.008 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, r * 9)))) * (i > 2)), (0, 0), None, navy) for a in [math.tau * k / 32 for k in range(32)]])
    for a, b in zip(rows, rows[1:]):
        for k in range(32):
            cap.faces.append((a[k], a[(k + 1) % 32], b[(k + 1) % 32], b[k]))
    band = [Vector((0.098 * math.cos(a), 0.106 * math.sin(a), 0.017)) for a in [math.tau * k / 32 for k in range(33)]]
    ribbon(metal, band, Vector((0, 0, 0.010)), (0.45, 0.32, 0.08))
    arc = [math.radians(30 + 120 * k / 14) for k in range(15)]
    brim = [[metal.add((r * math.cos(a), r * math.sin(a) * 1.08, z), (0, 0), None, (0.012, 0.012, 0.014)) for a in arc] for r, z in ((0.094, 0.008), (0.13, 0.006), (0.158, -0.004))]
    for a, b in zip(brim, brim[1:]):
        for k in range(14):
            metal.faces.append((a[k], b[k], b[k + 1], a[k + 1]))
    # Fones de ouvido, com o microfone e o fio.
    pipe(metal, [Vector((0.30 + 0.085 * math.cos(a), 0.085 * math.sin(a), 0.03 + 0.01 * math.sin(a * 2))) for a in [math.pi * k / 16 for k in range(17)]], 0.008, RUBBER, 8)
    for x, way in ((0.215, 1), (0.385, -1)):
        pipe(metal, [Vector((x, -0.01, 0.040)), Vector((x + way * 0.032, -0.01, 0.040))], 0.038, RUBBER, 16)
        pipe(metal, [Vector((x + way * 0.036, -0.01 + 0.026 * math.cos(a), 0.040 + 0.026 * math.sin(a))) for a in [math.tau * k / 16 for k in range(17)]], 0.012, (0.06, 0.055, 0.05), 8)
        disc(metal, (x - way * 0.001, -0.01, 0.040), (-way, 0, 0), 0.038, METAL, 16)
    pipe(metal, [Vector(p) for p in ((0.215, -0.03, 0.03), (0.225, -0.09, 0.02), (0.27, -0.12, 0.025))], 0.004, METAL, 6)
    rng = random.Random(2)
    pipe(metal, [Vector((p.x, p.y, 0.008)) for p in limb_path(Vector((0.39, -0.04, 0.0)), Vector((0.6, -1, 0)), 0.7, rng, 14, 0.7)], 0.004, RUBBER, 5)
    export("pilot_cap", cap.build("Cloth"), metal.build("Metal"))

    # Caixote de carga arrebentado.
    crate, metal = MeshBuilder(), MeshBuilder()
    rng = random.Random(8)
    def plank(center, size, turn):
        half, axis = Vector(size) / 2, max(range(3), key=lambda k: size[k])
        first = len(crate.verts)
        box(crate, center, size, tuple(rng.uniform(0.55, 0.8) * c for c in (1, 0.95, 0.88)), turn, 1.0)
        # As fibras acompanham o comprimento da tábua.
        shift = rng.random()
        for i in range(first, len(crate.verts)):
            local = turn.transposed() @ (crate.verts[i] - Vector(center))
            crate.uvs[i] = (sum(local[k] for k in range(3) if k != axis) * 2.2 + shift, local[axis] * 1.1 + shift)
    for side in (-1, 1):
        for k in range(4):
            if side > 0 and k == 3:
                continue
            tilt = Matrix.Rotation(rng.uniform(-0.03, 0.03), 3, "Y")
            plank((0, side * 0.24, 0.06 + k * 0.115), (0.66, 0.018, 0.10), tilt)
            plank((side * 0.32, 0, 0.06 + k * 0.115), (0.018, 0.46, 0.10), Matrix.Rotation(rng.uniform(-0.04, 0.04), 3, "X"))
        for y in (-0.21, 0.21):
            plank((side * 0.295, y, 0.23), (0.045, 0.045, 0.45), Matrix.Identity(3))
    for k in range(4):
        plank((0, -0.18 + k * 0.12, 0.012), (0.64, 0.105, 0.018), Matrix.Identity(3))
    for x, y, turn in ((0.62, 0.20, 0.7), (0.55, -0.45, -0.5), (-0.30, 0.62, 1.9), (0.1, 0.75, 0.2)):
        plank((x, y, 0.02), (rng.uniform(0.35, 0.64), 0.10, 0.018), Matrix.Rotation(turn, 3, "Z") @ Matrix.Rotation(rng.uniform(-0.05, 0.05), 3, "Y"))
    for x in (-0.12, 0.05, 0.18):
        # Latas de conserva, sem rótulo.
        lift, y = 0.02, rng.uniform(-0.1, 0.1)
        pipe(metal, [Vector((x, y, lift + z)) for z in (0, 0.004, 0.10, 0.104)], 0.040, (0.55, 0.55, 0.52), 18)
        disc(metal, (x, y, lift + 0.103), (0, 0, 1), 0.038, (0.62, 0.62, 0.60), 18)
    export("crate", crate.build("Broken"), metal.build("Metal"), solid("Crate", *[Vector((x, y, z)) for x in (-0.33, 0.33) for y in (-0.25, 0.25) for z in (0, 0.44)]))


def fracture(wood, ids, broken, place, seed, spike):
    """Quebra de tronco. A borda da casca (ids) fica rasgada, e o miolo é um
    relevo de fibras em pé, com lascas compridas do lado que rasgou por último.
    place leva +Z para fora da quebra."""
    rng, inverse = random.Random(seed), place.inverted()
    lean = rng.uniform(0, math.tau)
    offset = Vector((seed * 3.7, 0, 0))

    def torn(x, y, rim):
        """Altura da fibra naquele ponto da seção."""
        q = Vector((x, y, 0))
        slope = max(0, (x * math.cos(lean) + y * math.sin(lean)) / rim)
        clump = noise.noise(q * 9 + offset)
        fiber = abs(noise.noise(q * 34 + offset))
        return spike * (0.85 * slope ** 2 * (0.6 + clump) + 0.28 * clump + 0.45 * fiber * (0.4 + slope))

    edge = []
    for i in ids:
        p = inverse @ wood.verts[i]
        edge.append((math.atan2(p.y, p.x), math.hypot(p.x, p.y)))
        rim = edge[-1][1]
        p.z += torn(p.x, p.y, rim) * 0.8 - 0.03
        wood.verts[i] = place @ p

    def rim_at(angle):
        return min(edge, key=lambda e: abs((e[0] - angle + math.pi) % math.tau - math.pi))[1]

    rings, around = 13, 56
    rows = []
    for i in range(rings + 1):
        row = []
        for k in range(around):
            a = math.tau * k / around
            rim = rim_at(a)
            r = rim * (i / rings) ** 0.8 * 0.985
            wobble = noise.noise(Vector((i * 2.3, k * 1.7, seed))) * rim * 0.05 * (0 < i < rings)
            x, y = math.cos(a) * (r + wobble), math.sin(a) * (r + wobble)
            z = torn(x, y, rim)
            if i == rings:
                z = z * 0.8 - 0.03
            tone = 0.62 + 0.5 * i / rings + 0.25 * min(1, max(-1, z / spike))
            heart = max(0, 1 - i / rings * 1.6)
            row.append(broken.add(place @ Vector((x, y, z)), (a * rim * 2.2, z * 1.6 + r * 1.4), None, (tone, tone * (1 - 0.10 * heart), tone * (1 - 0.20 * heart))))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(around):
            broken.faces.append((a[k], b[k], b[(k + 1) % around], a[(k + 1) % around]))

    for _ in range(70):
        # Lascas chatas, um pouco curvas: largas na base e em ponta no fim.
        a = lean + rng.gauss(0, 0.9)
        rim = rim_at(a)
        r = rim * math.sqrt(rng.random()) * 0.93
        x, y = math.cos(a) * r, math.sin(a) * r
        base = Vector((x, y, torn(x, y, rim) - 0.08))
        tall = 0.10 + spike * rng.random() ** 2.2 * 1.9 * max(0.25, math.cos(a - lean))
        wide, thick = rng.uniform(0.008, 0.035), rng.uniform(0.004, 0.010)
        turn = a + math.pi / 2 + rng.uniform(-0.5, 0.5)
        across, out = Vector((math.cos(turn), math.sin(turn), 0)), Vector((math.cos(a), math.sin(a), 0))
        bend, tone = rng.uniform(-0.05, 0.22), rng.uniform(0.75, 1.15)
        sections, u = [], rng.random()
        for i in range(5):
            t = i / 4
            middle = base + UP * (tall + 0.08) * t + out * bend * tall * t * t
            w = wide * (1 - t ** 1.6) + 0.0012
            sections.append([broken.add(place @ (middle + across * w * s + out * thick * (1 - t) * o), (u + w * s * 3, t * tall * 1.6), None, (tone, tone * 0.97, tone * 0.92)) for s, o in ((-1, 0), (0, 1), (1, 0), (0, -1))])
        for p, q in zip(sections, sections[1:]):
            for k in range(4):
                broken.faces.append((p[k], p[(k + 1) % 4], q[(k + 1) % 4], q[k]))

    for k in range(4):
        # Tiras de casca arrancadas, penduradas para fora.
        a = lean + math.pi + rng.uniform(-1.3, 1.3)
        rim = rim_at(a)
        out, across = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        length, path = rng.uniform(0.25, 0.75), []
        for i in range(7):
            t = i / 6
            path.append(out * (rim * 1.01 + math.sin(t * 2.2) * length * 0.42) + UP * (-0.05 + 0.10 * math.sin(t * 3.1) - length * t * t))
        for mesh, lift in ((wood, 0.006), (broken, -0.006)):
            first = len(mesh.verts)
            ribbon(mesh, [place @ (p + out * lift) for p in path], place.to_3x3() @ across * rng.uniform(0.03, 0.07), WHITE, 1.5)
            if mesh is broken:
                continue
            for face in range(6):
                mesh.faces[-1 - face] = mesh.faces[-1 - face][::-1]


def snapped(name, seed, height, radius):
    """Tronco partido em pé: casca, nós e a quebra rasgada no topo."""
    wood, broken = MeshBuilder(), MeshBuilder()
    sides = 36
    heights = [-0.5, 0, 0.25, 0.6, 1.0] + [1.0 + (height - 1.0) * k / 8 for k in range(1, 9)]
    path = [Vector((0, 0, z)) for z in heights]
    width = lambda z: radius * (1 - 0.35 * z / max(height, 8)) * (1 + 0.45 * math.exp(-max(z, 0) / 0.5))

    def section_at(i, a):
        z = heights[i]
        q = Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, z * 0.7 + seed))
        ridge = noise.noise(Vector((math.cos(a) * 5, math.sin(a) * 5, z * 0.5 + seed)))
        return width(z) * (1 + 0.16 * noise.noise(q) + 0.06 * ridge)

    tube(wood, path, section_at, sides)
    ids = range(len(wood.verts) - sides - 1, len(wood.verts))
    fracture(wood, ids, broken, Matrix.Translation((0, 0, height)), seed, min(0.55, 0.16 + radius))
    export(name, wood.build("Wood"), broken.build("Broken"), column("Trunk", Vector((0, 0, -0.5)), Vector((0, 0, height)), radius * 1.05, width(height)))


def fallen(name, seed, length, radius):
    """Copa caída: tronco deitado, galhos quebrados e folhas ainda verdes."""
    rng = random.Random(seed)
    wood, leaves, broken = MeshBuilder(), MeshBuilder(), MeshBuilder()
    count = 12
    path = [Vector((noise.noise(Vector((seed, k * 0.3, 0))) * 0.5, length * k / count, radius * (0.75 + 0.5 * k / count))) for k in range(count + 1)]
    tube(wood, path, lambda i, a: radius * (1 - 0.6 * i / count) * (1 + 0.1 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, i * 0.5 + seed)))), 26)
    fracture(wood, range(27), broken, Matrix.Translation(path[0]) @ Matrix.Rotation(math.pi / 2, 4, "X"), seed, min(0.5, 0.14 + radius))
    crown = Vector((0, length * 0.8, 0.6))
    for _ in range(13):
        k = rng.randint(5, count)
        a = rng.uniform(-0.3, math.pi + 0.3)
        direction = Vector((math.cos(a), 0.7, max(0.05, math.sin(a)) * 0.8))
        limb = limb_path(path[k], direction, rng.uniform(1.4, 3.0), rng, 6, 0.22)
        limb = [Vector((p.x, p.y, max(p.z, 0.08))) for p in limb]
        thick = radius * rng.uniform(0.16, 0.30)
        tube(wood, limb, lambda i, a, thick=thick: thick * (1 - 0.8 * i / 6), 7)
        for p in limb[2:]:
            for _ in range(3):
                center = p + Vector((rng.gauss(0, 0.35), rng.gauss(0, 0.35), rng.gauss(0.1, 0.22)))
                center.z = max(center.z, 0.22)
                leaf_card(leaves, center, rng.uniform(0.7, 1.15), crown, rng)
    hull = [path[k] + Vector((math.cos(a), 0, math.sin(a))) * radius * (1 - 0.6 * k / count) for k in (0, 6, count) for a in [math.tau * j / 8 for j in range(8)]]
    export(name, wood.build("Wood"), leaves.build("Leaves"), broken.build("Broken"), solid("Trunk", *hull))


def shelter():
    """Laje inclinada sobre três blocos: um teto natural de dois metros."""
    rock, colliders = MeshBuilder(), []
    grey = Vector((0.86, 0.85, 0.82))

    def block(name, center, size, turn, seed):
        cuts, points = 14, []
        rotation = Matrix.Rotation(turn[0], 3, "X") @ Matrix.Rotation(turn[1], 3, "Y") @ Matrix.Rotation(turn[2], 3, "Z")
        for axis in range(3):
            for sign in (-1, 1):
                ids = []
                for i in range(cuts + 1):
                    for j in range(cuts + 1):
                        unit = Vector()
                        unit[axis], unit[(axis + 1) % 3], unit[(axis + 2) % 3] = sign, 2 * i / cuts - 1, 2 * j / cuts - 1
                        # Entre o cubo e a esfera: um bloco de cantos gastos.
                        soft = unit * 0.62 + unit.normalized() * 0.50
                        local = Vector([a * b / 2 for a, b in zip(soft, size)])
                        q = local * 0.9 + Vector((seed, 0, 0))
                        local += unit.normalized() * (noise.noise(q) * 0.22 + noise.noise(q * 3.1) * 0.07) * min(1, min(size) / 1.2)
                        p = Vector(center) + rotation @ local
                        moss = max(0, min(1, (rotation @ unit.normalized()).z * 1.3 - 0.3 + noise.noise(q * 2)))
                        ids.append(rock.add(p, (0, 0), None, tuple(grey.lerp(Vector((0.42, 0.56, 0.26)), moss * 0.7))))
                        if i % 7 == 0 and j % 7 == 0:
                            points.append(p)
                for i in range(cuts):
                    for j in range(cuts):
                        a = i * (cuts + 1) + j
                        face = (ids[a], ids[a + cuts + 1], ids[a + cuts + 2], ids[a + 1])
                        rock.faces.append(face if sign > 0 else face[::-1])
        colliders.append(solid(name, *points))

    # A entrada fica em -Y, voltada para o sul no jogo.
    block("Left", (-3.0, -0.2, 1.0), (1.9, 4.8, 3.2), (0.0, 0.08, 0.1), 3)
    block("Right", (3.0, 0.0, 0.9), (1.7, 4.4, 3.1), (0.05, -0.1, -0.15), 8)
    block("Back", (0.2, 2.6, 1.0), (4.6, 1.5, 3.4), (0.1, 0.0, 0.05), 14)
    block("Roof", (0.0, 0.0, 3.2), (8.2, 6.8, 1.25), (0.10, 0.05, 0.12), 20)
    export("rock_shelter", weld(rock.build("Rock")), *colliders)


# A passagem entre as regiões 1 e 2, em metros. As curvas são iguais às de
# bend(), em scripts/world/passage.gd.
PASSAGE = 80.0
LEDGE = 2.1


def smoothstep(low, high, value):
    t = max(0.0, min(1.0, (value - low) / (high - low)))
    return t * t * (3 - 2 * t)


def bend(y):
    return (6.5 * smoothstep(9, 18, y) - 13 * smoothstep(23, 34, y) + 12 * smoothstep(39, 50, y)
            - 11 * smoothstep(55, 66, y) + 5.5 * smoothstep(69, 77, y))


def crevice():
    """Túnel no paredão: entra em -Y, faz cinco curvas e sai em +Y, sobre um
    degrau alto demais para subir de volta. De uma ponta não se vê a outra."""
    # Deep é o lado de dentro: o material dele escurece aos poucos para o meio.
    rock, deep, roots, leaves, colliders = MeshBuilder(), MeshBuilder(), MeshBuilder(), MeshBuilder(), []
    grey = Vector((0.80, 0.79, 0.76))
    rings = 212
    # Meia largura e altura; o alto se fecha em ponta, como duas lajes encostadas.
    outline = [(-1.25, -0.3), (-1.12, 0.3), (-1.05, 0.9), (-1.12, 1.4), (-0.92, 1.9), (-0.62, 2.35), (-0.5, 2.9), (-0.1, 3.5),
               (0.18, 3.3), (0.32, 2.75), (0.66, 2.4), (0.82, 1.8), (1.08, 1.3), (1.02, 0.7), (1.2, 0.3), (1.35, -0.3)]
    last = len(outline) - 1

    def middle(y):
        return Vector((bend(y) + 0.25 * math.sin(y * 0.4) * min(1, y / 6, (PASSAGE - y) / 4), y, 0))

    def across(y):
        """Para a direita de quem entra, na perpendicular do caminho."""
        way = (middle(min(PASSAGE, y + 0.2)) - middle(max(0, y - 0.2))).normalized()
        return Vector((way.y, -way.x, 0)) if 0.5 < y < PASSAGE - 0.5 else Vector((1, 0, 0))

    def room(y):
        return sum(math.exp(-((y - at) / 3) ** 2) for at in (20.5, 52.5))

    def wide(y):
        # Duas salas e três apertos, para o caminho não ser sempre igual.
        return 1 + 0.5 * room(y) - 0.1 * sum(math.exp(-((y - at) / 1.8) ** 2) for at in (9.5, 30, 60))

    def tall(y):
        return 0.95 + 0.05 * math.cos(y * 0.9) + 0.35 * room(y)

    def rough(p, much=1.0):
        q = p * 0.8 + Vector((41, 7, 3))
        return Vector([noise.noise(q + Vector((k * 19, 0, 0))) * 0.3 + noise.noise(q * 3.3 + Vector((k * 11, 0, 0))) * 0.13 for k in range(3)]) * much

    def shade_at(p):
        # O musgo só cresce onde a luz chega, perto das pontas.
        edge = min(p.y, PASSAGE - p.y) / 8
        moss = max(0, min(1, 0.5 - edge * 3 + noise.noise(p * 1.6))) * 0.6
        return tuple(grey.lerp(Vector((0.42, 0.56, 0.26)), moss) * (1 - 0.3 * max(0, min(1, edge * 1.5))))

    tunnel = []
    for i in range(rings + 1):
        y = PASSAGE * i / rings
        row = []
        for x, z in outline:
            p = middle(y) + across(y) * x * wide(y) + UP * z * (tall(y) if z > 0 else 1)
            p += rough(p) * (0.25 if i in (0, rings) else 1)
            row.append(deep.add(p, (0, 0), None, shade_at(p)))
        tunnel.append(row)
    for a, b in zip(tunnel, tunnel[1:]):
        for k in range(last):
            deep.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
    # O chão de pedra, rente ao do terreno.
    floor = []
    for i in range(rings + 1):
        y = PASSAGE * i / rings
        row = []
        for k in range(7):
            p = middle(y) + across(y) * (k / 3 - 1) * 1.55 * wide(y)
            # A borda de fora some torta sob a terra e as folhas.
            edge = max(0, 1 - i / 3)
            p.y -= edge * (0.3 + 0.7 * noise.noise(Vector((p.x * 1.3, 4, 0))))
            p.z = 0.03 - 0.1 * edge + noise.noise(p * 1.7) * (0.03 + 0.1 * edge)
            row.append(deep.add(p, (0, 0), None, shade_at(p)))
        floor.append(row)
    for a, b in zip(floor, floor[1:]):
        for k in range(6):
            deep.faces.append((a[k], a[k + 1], b[k + 1], b[k]))

    def face(mouth, base, out):
        """O paredão em volta de uma boca, que sobe com a mesma inclinação dele."""
        edge, steps = mouth[0].y, 12
        rows = [[rock.add(m, (0, 0), None, shade_at(m)) for m in mouth]]
        side = sum(m.x for m in mouth) / len(mouth)
        for s in range(1, steps + 1):
            row, k = [], s / steps
            for j, m in enumerate(mouth):
                a = math.pi * (1 - j / (len(mouth) - 1))
                far = Vector((side + math.cos(a) * 4.2, edge, max(base, math.sin(a) * 17 + base)))
                p = Vector((m.x, edge, m.z)).lerp(far, k ** 1.4)
                back = max(0.0, p.z - 2.4) * 0.34 - 0.25 * math.sin(min(1, k * 3) * math.pi)
                p.y = edge - out * back
                p += rough(p, 2.0 * min(1, k * 3))
                row.append(rock.add(p, (0, 0), None, shade_at(Vector((p.x, edge, p.z)))))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for k in range(len(mouth) - 1):
                rock.faces.append((a[k], b[k], b[k + 1], a[k + 1]) if out < 0 else (a[k], a[k + 1], b[k + 1], b[k]))

    face([Vector(deep.verts[i]) for i in tunnel[0]], -0.6, -1)
    # A saída tem pernas até o chão de baixo, e entre elas o degrau.
    arch = [Vector(deep.verts[i]) for i in tunnel[-1]]
    low = -LEDGE - 0.6
    legs = [[Vector((end.x, PASSAGE, z)) for z in (low, low * 0.6, low * 0.3)] for end in (arch[0], arch[-1])]
    face(legs[0] + arch + legs[1][::-1], low, 1)
    rows = [floor[-1]]
    for s in range(1, 7):
        row = []
        for k in range(7):
            top = Vector(deep.verts[floor[-1][k]])
            p = Vector((top.x * 1.0 + (k - 3) * 0.03 * s, PASSAGE, top.z + (low - top.z) * s / 6))
            p.y += 0.12 * noise.noise(p * 1.9) + 0.06
            row.append(deep.add(p, (0, 0), None, shade_at(p)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(6):
            deep.faces.append((a[k], a[k + 1], b[k + 1], b[k]))

    # Pedras caídas, com musgo em cima das que pegam luz.
    rng = random.Random(6)
    exit_x = middle(PASSAGE).x
    stones = [(-1.75, -0.5, 0, 0.55), (-2.35, -0.9, 0, 0.34), (1.95, -0.45, 0, 0.7), (1.5, -0.95, 0, 0.26), (2.8, -0.8, 0, 0.4), (-1.35, -1.15, 0, 0.18),
              (exit_x - 2.5, PASSAGE + 0.7, -LEDGE, 0.42), (exit_x + 2.7, PASSAGE + 0.6, -LEDGE, 0.5), (exit_x + 1.9, PASSAGE + 1.3, -LEDGE, 0.22)]
    for y, side, size in ((1.6, 1, 0.2), (6.2, -1, 0.22), (13, 1, 0.26), (18.8, -1, 0.5), (20.8, 1, 0.62), (22.4, -1, 0.3), (36.5, 1, 0.26), (44, -1, 0.24), (51.5, 1, 0.6), (53.6, -1, 0.45), (62, 1, 0.24), (73, -1, 0.26)):
        p = middle(y) + across(y) * side * (1.12 * wide(y) - size * 0.25)
        stones.append((p.x, y, 0, size))
    for x, y, ground, size in stones:
        center, ids = Vector((x, y, ground + size * 0.3)), []
        outside = y < 0 or y > PASSAGE
        for i in range(9):
            a = math.pi * i / 8
            row = []
            for k in range(12):
                b = math.tau * k / 12
                way = Vector((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)))
                p = center + Vector((way.x * size, way.y * size * 0.8, way.z * size * 0.7)) * (1 + 0.5 * noise.noise(way * 1.4 + center * 3))
                moss = max(0, way.z - 0.2 + noise.noise(p * 3) * 0.6) * (0.8 if outside else 0)
                row.append((rock if outside else deep).add(p, (0, 0), None, tuple(grey.lerp(Vector((0.42, 0.56, 0.26)), min(0.8, moss)) * (1 if outside else 0.75))))
            ids.append(row)
        for a, b in zip(ids, ids[1:]):
            for k in range(12):
                (rock if outside else deep).faces.append((a[k], b[k], b[(k + 1) % 12], a[(k + 1) % 12]))
        if size > 0.3:
            colliders.append(solid(f"Stone{len(colliders)}", *[center + Vector((a * size * 0.7, b * size * 0.6, c * size * 0.5)) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]))

    # Raízes e cipós. No meio, acabam acima da cabeça: a passagem fica livre.
    def cord(path, radius, tint):
        first = len(roots.colors)
        tube(roots, path, lambda i, angle: radius * (1 - 0.45 * i / len(path)) * (1 + 0.15 * math.sin(i * 2.1)), 6, (1, 1.4))
        roots.colors[first:] = [tint] * (len(roots.colors) - first)

    def sprig(point, size, out):
        leaf_card(leaves, point, size, point - Vector((0, 0.5 * out, 0.5)), rng)

    def creep(points, inward, radius, wave):
        """Raiz colada na parede: curva suave pelos pontos, com as pontas finas e dentro da pedra."""
        path, count = [], len(points)
        for n in range(count - 1):
            a, b, c, d = points[max(0, n - 1)], points[n], points[n + 1], points[min(count - 1, n + 2)]
            for k in range(4):
                t = k / 4
                path.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t**3) * 0.5)
        end = len(path) - 1
        for n, p in enumerate(path):
            path[n] = p + inward * (0.05 * max(0, math.sin(math.pi * n / end)) ** 0.4 - 0.03) + Vector((0, 0.07 * math.sin(n * 0.46 + wave), 0.06 * math.sin(n * 0.36 + wave * 2)))
        first = len(roots.colors)
        tube(roots, path, lambda i, angle: radius * (0.12 + 0.88 * max(0, math.sin(math.pi * min(1, 0.25 + 0.75 * i / end))) ** 0.7), 6, (1, 1.4))
        roots.colors[first:] = [(0.55, 0.48, 0.38)] * (len(roots.colors) - first)

    # Cortinas das bocas: nascem na face do paredão e caem rente a ela.
    for edge, out, count, lowest in ((0, -1, 30, 0.15), (PASSAGE, 1, 34, -LEDGE + 0.3)):
        for _ in range(count):
            x = rng.uniform(-2.6, 2.8)
            top = 3.9 - abs(x) * 0.35 + rng.uniform(0, 1.3)
            free = 2.35 + rng.uniform(0, 0.5) if abs(x) < 0.95 else rng.uniform(lowest, 1.9)
            sway, steps = rng.uniform(0, 6), 11
            path = []
            for i in range(steps):
                z = top + (free - top) * i / (steps - 1)
                away = 0.3 - 0.34 * max(0, z - 2.6) + 0.05 * math.sin(i * 0.6 + sway * 2)
                path.append(Vector((middle(edge).x + x + 0.07 * math.sin(i * 0.8 + sway), edge + out * away, z)))
            cord(path, rng.choice((0.012, 0.016, 0.022, 0.034)), (0.62, 0.55, 0.42))
            for i in range(2, steps, 2):
                if rng.random() < 0.5:
                    sprig(path[i], rng.uniform(0.22, 0.42), out)

    def wall(ring, k):
        return Vector(deep.verts[tunnel[max(0, min(rings, ring))][k]])

    # Raízes que descem pelas paredes: muitas perto das bocas, poucas no meio.
    for _ in range(110):
        ring, side = rng.randrange(1, rings - 3), rng.choice((-1, 1))
        if min(ring, rings - ring) > 26 and rng.random() < 0.3:
            continue
        down = list(range(7, 1, -1) if side < 0 else range(8, 14))[:rng.randint(4, 6)]
        creep([wall(ring + n // 3, k) for n, k in enumerate(down)], across(PASSAGE * ring / rings) * -side, rng.uniform(0.012, 0.026), ring * 1.7)
    # Outras que percorrem as paredes, de um trecho a outro.
    for k, start, count in ((3, 0, 14), (2, 4, 12), (11, 0, 12), (12, 5, 11), (5, 2, 10), (4, 24, 14), (12, 34, 13), (3, 48, 12), (11, 58, 14), (4, 74, 15), (12, 90, 14), (3, 104, 16), (11, 120, 14), (4, 136, 13), (12, 150, 15), (3, 166, 14), (12, 180, 15), (3, 194, 15), (10, 196, 14)):
        creep([wall(start + n, k) for n in range(count)], across(PASSAGE * (start + count / 2) / rings) * (1 if k < 8 else -1), 0.03, k + start)
    # Fios no teto, só até 2,2 m do chão.
    for ring in range(1, rings - 1, 2):
        top = wall(ring, rng.choice((6, 7, 8, 9))) + UP * 0.05
        bottom = max(2.25, top.z - rng.uniform(0.4, 1.2))
        if top.z - bottom > 0.2:
            cord([top + Vector((0.04 * math.sin(i + ring), 0.03 * i / 6, (bottom - top.z) * i / 6)) for i in range(7)], rng.uniform(0.008, 0.016), (0.6, 0.52, 0.42))

    # Colisão: paredes, teto e chão em trechos, que acompanham as curvas.
    parts = 60
    for n in range(parts):
        pair = [PASSAGE * n / parts, PASSAGE * (n + 1) / parts]
        for side in (-1, 1):
            points = []
            for y in pair:
                for out in (0, 1.2):
                    for z, lean in ((-0.5, 1.0), (3.4 * tall(y), 0.55 if out == 0 else 1.0)):
                        points.append(middle(y) + across(y) * side * (0.98 * wide(y) * lean + out) + UP * z)
            colliders.append(solid(f"Wall{n}{'L' if side < 0 else 'R'}", *points))
        # O teto segura a câmera e a chuva; o chão vale onde não há terreno.
        colliders.append(solid(f"Roof{n}", *[middle(max(0.3, y)) + across(y) * x + UP * (3.05 * tall(y) + h) for y in pair for x in (-2.2, 2.2) for h in (0, 0.8)]))
        bottom = low if n >= parts - 2 else -0.6
        colliders.append(solid(f"Floor{n}", *[middle(y) + across(y) * x + UP * z for y in (max(0.6, pair[0]), pair[1]) for x in (-2.2, 2.2) for z in (bottom, 0.03)]))
    # A face do degrau e as laterais, para ninguém entrar por baixo do túnel.
    colliders.append(solid("Foot", *[Vector((exit_x + x, y, z)) for x in (-4.4, 4.4) for y in (PASSAGE - 1.2, PASSAGE + 0.02) for z in (low, -0.02)]))
    for side in (-1, 1):
        colliders.append(solid(f"Side{'L' if side < 0 else 'R'}", *[Vector((exit_x + side * x, y, z)) for x in (1.3, 4.4) for y in (PASSAGE - 1.2, PASSAGE) for z in (-0.1, 6)]))
    export("crevice", rock.build("Rock"), deep.build("Deep"), roots.build("Wood"), leaves.build("Leaves"), *colliders)


def search_plane():
    """Bimotor de busca e salvamento, de asa alta. Inventado, sem matrícula.

    A textura (build_plane_texture.py) tem três faixas, de baixo para cima em
    V: fuselagem, com U do nariz à cauda; asa, com U de ponta a ponta; e as
    empenagens com as naceles."""
    hull, blades = MeshBuilder(), MeshBuilder()
    nose, end = 7.6, -9.6
    # Posição, meia largura, base e topo.
    shape = [(7.6, 0.05, -0.28, -0.18), (7.3, 0.42, -0.68, 0.20), (6.7, 0.78, -0.98, 0.52), (5.9, 1.02, -1.14, 0.98), (5.2, 1.14, -1.2, 1.3),
             (4.0, 1.2, -1.22, 1.38), (1.5, 1.2, -1.22, 1.38), (-1.5, 1.2, -1.22, 1.38), (-3.5, 1.16, -1.02, 1.38), (-5.5, 0.92, -0.42, 1.36),
             (-7.5, 0.58, 0.28, 1.3), (-9.0, 0.28, 0.78, 1.22), (-9.6, 0.06, 0.95, 1.12)]
    smooth = []
    for a, b in zip(shape, shape[1:]):
        smooth += [tuple(p + (q - p) * k / 3 for p, q in zip(a, b)) for k in range(3)]
    smooth.append(shape[-1])
    around, rows = 28, []
    for y, half, low, high in smooth:
        row = []
        for k in range(around + 1):
            a = math.tau * k / around - math.pi / 2
            c, s = math.cos(a), math.sin(a)
            p = Vector((half * math.copysign(abs(c) ** 0.85, c), y, (low + high) / 2 + (high - low) / 2 * math.copysign(abs(s) ** 0.85, s)))
            # V vai da barriga ao dorso: os dois lados usam a mesma pintura.
            row.append(hull.add(p, ((nose - y) / (nose - end), 0.5 * abs(1 - 2 * ((k / around + 0.5) % 1.0)))))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(around):
            hull.faces.append((a[k], a[k + 1], b[k + 1], b[k]))

    def foil(stations, uv):
        """Asa ou leme: cada seção é (posição, corda, sentido da espessura, espessura)."""
        top = [(1.0, 0.0), (0.92, 0.55), (0.7, 1.0), (0.4, 0.85), (0.0, 0.05)]
        bottom = [(0.0, 0.05), (0.4, -0.5), (0.7, -0.6), (0.92, -0.4), (1.0, 0.0)]
        ends = ([], [])
        # Embaixo a pintura é espelhada: do chão, as letras se leem direito.
        for profile, mirrored in ((top, False), (bottom, True)):
            rings = []
            for place, chord, thick_way, thick in stations:
                rings.append([hull.add(Vector(place) + Vector((0, chord * (f - 0.6), 0)) + Vector(thick_way) * thick * t, uv(Vector((-place[0], place[1], place[2])) if mirrored else Vector(place), f)) for f, t in profile])
            for a, b in zip(rings, rings[1:]):
                for k in range(4):
                    hull.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
            ends[0].extend(rings[0])
            ends[1].extend(rings[-1])
        hull.faces.extend([tuple(ends[0]), tuple(ends[1][::-1])])

    span = 12.2
    wing = [((x, 1.0 - 0.02 * abs(x), 1.45 + 0.035 * abs(x)), chord, UP, thick) for x, chord, thick in ((-span, 1.25, 0.10), (-11.6, 1.5, 0.14), (-5, 2.5, 0.25), (0, 2.6, 0.28), (5, 2.5, 0.25), (11.6, 1.5, 0.14), (span, 1.25, 0.10))]
    foil(wing, lambda p, f: (0.5 + p.x / (2 * span), 0.5 + 0.25 * f))
    tail = [((x, -8.3, 1.25), chord, UP, 0.1) for x, chord in ((-4.4, 1.0), (0, 1.8), (4.4, 1.0))]
    foil(tail, lambda p, f: (0.02 + 0.28 * (0.5 + p.x / 8.8), 0.76 + 0.22 * f))
    fin = [((0, y, z), chord, Vector((1, 0, 0)), 0.11) for y, z, chord in ((-7.4, 1.1, 3.2), (-8.3, 2.3, 2.3), (-9.0, 4.3, 1.5))]
    foil(fin, lambda p, f: (0.34 + 0.28 * (p.z - 1.1) / 3.2, 0.76 + 0.22 * f))
    for side in (-1, 1):
        x = side * 3.5
        pods = [(3.1, 0.10), (2.95, 0.30), (2.5, 0.44), (1.6, 0.48), (0.4, 0.46), (-0.8, 0.32), (-1.6, 0.08)]
        ring = []
        for y, r in pods:
            ring.append([hull.add(Vector((x + r * math.cos(math.tau * k / 14), y, 1.28 + r * 1.1 * math.sin(math.tau * k / 14))), (0.66 + 0.32 * (3.1 - y) / 4.7, 0.76 + 0.22 * k / 14)) for k in range(15)])
        for a, b in zip(ring, ring[1:]):
            for k in range(14):
                hull.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
        # A hélice em voo é um disco: girar pás a 60 quadros só cintila.
        middle = blades.add(Vector((x, 3.0, 1.28)), (0.5, 0.5), Vector((0, 1, 0)))
        rim = [blades.add(Vector((x + 1.9 * math.cos(a), 3.0, 1.28 + 1.9 * math.sin(a))), (0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)), Vector((0, 1, 0))) for a in [math.tau * k / 32 for k in range(33)]]
        blades.faces.extend([(middle, rim[k], rim[k + 1]) for k in range(32)])
    export("search_plane", hull.build("Paint"), blades.build("Propellers"))


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(environment.OUTPUT, exist_ok=True)
    cabin()
    tail()
    loose_wing()
    small_parts()
    snapped("snapped_high", 5, 9.0, 0.34)
    snapped("snapped_mid", 9, 4.6, 0.30)
    snapped("snapped_low", 13, 1.7, 0.36)
    fallen("fallen_tree", 6, 8.5, 0.27)
    fallen("fallen_tree_b", 17, 10.0, 0.33)
    shelter()
    crevice()
    search_plane()
