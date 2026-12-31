"""Modela os bichos da primeira área, com esqueleto.

Uso, na pasta do projeto:
    blender --background --python tools/build_fauna_models.py

No Blender, a frente é +Y; no Godot, -Z. Medidas em metros.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector, noise

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath("tools"))
from build_provisional_environment import UP, MeshBuilder, branch, tube  # noqa: E402

OUTPUT = os.path.abspath("assets/models/fauna")


class SkinnedBuilder(MeshBuilder):
    """MeshBuilder com pesos: cada vértice segue um ou mais ossos."""

    def __init__(self):
        super().__init__()
        self.weights = []

    def add(self, position, uv=(0, 0), normal=None, color=(1, 1, 1), bones=None):
        self.weights.append(bones or {})
        return super().add(position, uv, normal, color)

    def build(self, name, armature):
        given, self.normals = self.normals, [None] * len(self.verts)
        item = super().build(name)
        if any(given):
            # Quem não trouxe normal própria usa a suave, calculada pela malha.
            smooth = [v.normal.copy() for v in item.data.vertices]
            item.data.normals_split_custom_set_from_vertices([g or s for g, s in zip(given, smooth)])
        for index, bones in enumerate(self.weights):
            for bone, weight in bones.items():
                group = item.vertex_groups.get(bone) or item.vertex_groups.new(name=bone)
                group.add([index], weight, "REPLACE")
        item.parent = armature
        item.modifiers.new("Armature", "ARMATURE").object = armature
        return item


def build_armature(bones):
    """bones: nome -> (início, fim, pai)."""
    data = bpy.data.armatures.new("Rig")
    armature = bpy.data.objects.new("Rig", data)
    bpy.context.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent) in bones.items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def resize(factor, armature, *meshes):
    """Muda o tamanho do bicho inteiro, com o esqueleto."""
    for item in (armature, *meshes):
        item.data.transform(Matrix.Scale(factor, 4))


def export(name, armature, *meshes, animated=False):
    bpy.ops.object.select_all(action="DESELECT")
    for item in (armature, *meshes):
        item.select_set(True)
    path = os.path.join(OUTPUT, name + ".glb")
    options = {"export_animation_mode": "NLA_TRACKS", "export_force_sampling": True} if animated else {"export_animations": False}
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_materials="NONE", **options)
    faces = sum(len(p.vertices) - 2 for m in meshes for p in m.data.polygons)
    print(f"MODELO {name}: {faces} triangulos, {os.path.getsize(path) // 1024} KB")
    for item in (armature, *meshes):
        bpy.data.objects.remove(item)


def grid_faces(builder, rows, flip=False):
    for a, b in zip(rows, rows[1:]):
        for k in range(len(a) - 1):
            face = (a[k], a[k + 1], b[k + 1], b[k])
            builder.faces.append(face[::-1] if flip else face)


# --- Jararaca ---------------------------------------------------------------

SNAKE_LENGTH, SNAKE_BONES = 1.25, 30


# A caninana tem a cabeça estreita, pouco mais larga que o pescoço.
SLIM_HEAD = [
    (0.000, 0.004, 0.004, -0.002), (0.004, 0.0075, 0.0070, -0.003), (0.014, 0.0100, 0.0095, -0.004), (0.026, 0.0118, 0.0112, -0.005),
    (0.040, 0.0128, 0.0118, -0.006), (0.050, 0.0122, 0.0112, -0.007), (0.062, 0.0108, 0.0102, -0.009), (0.075, 0.0106, 0.0100, -0.0095),
    (0.13, 0.0130, 0.0135, -0.011), (0.30, 0.0180, 0.0195, -0.015), (0.55, 0.0205, 0.0220, -0.017), (0.80, 0.0185, 0.0195, -0.015),
    (1.00, 0.0120, 0.0120, -0.010), (1.12, 0.0075, 0.0075, -0.006), (1.20, 0.0040, 0.0040, -0.004), (1.25, 0.0008, 0.0008, -0.0008),
]


def snake_profile(y, keys=None):
    """Meia largura, altura do dorso e do ventre a certa distância do focinho."""
    keys = keys or [
        (0.000, 0.004, 0.004, -0.002), (0.004, 0.0085, 0.0075, -0.003), (0.014, 0.0125, 0.0105, -0.003), (0.026, 0.0165, 0.0115, -0.003),
        (0.040, 0.0205, 0.0115, -0.004), (0.050, 0.0200, 0.0110, -0.006), (0.062, 0.0125, 0.0100, -0.009), (0.075, 0.0108, 0.0100, -0.0095),
        (0.13, 0.0145, 0.0140, -0.012), (0.30, 0.0215, 0.0205, -0.017), (0.55, 0.0250, 0.0240, -0.019), (0.80, 0.0225, 0.0210, -0.017),
        (1.02, 0.0140, 0.0130, -0.011), (1.08, 0.0095, 0.0090, -0.008), (1.20, 0.0042, 0.0040, -0.004), (1.25, 0.0008, 0.0008, -0.0008),
    ]
    for a, b in zip(keys, keys[1:]):
        if y <= b[0]:
            t = (y - a[0]) / (b[0] - a[0])
            return [p + (q - p) * t for p, q in zip(a[1:], b[1:])]
    return keys[-1][1:]


def snake(name, keys=None):
    spacing = SNAKE_LENGTH / SNAKE_BONES
    bones = {f"B{k:02d}": (Vector((0, -k * spacing, 0)), Vector((0, -(k + 1) * spacing, 0)), None) for k in range(SNAKE_BONES)}
    # Mandíbula e presas ficam presas ao primeiro osso, o da cabeça.
    bones["Jaw"] = (Vector((0, -0.044, -0.004)), Vector((0, -0.004, -0.004)), "B00")
    # O interior da boca encolhe até a articulação quando ela se fecha.
    bones["Palate"] = (Vector((0, -0.044, -0.003)), Vector((0, -0.004, -0.003)), "B00")
    bones["Gum"] = (Vector((0, -0.044, -0.003)), Vector((0, -0.004, -0.003)), "Jaw")
    bones["Tongue"] = (Vector((0, -0.012, -0.0038)), Vector((0, 0.008, -0.0038)), "B00")
    bones["Fangs"] = (Vector((0, -0.010, -0.002)), Vector((0, -0.010, -0.014)), "B00")
    armature = build_armature(bones)

    def weights(y):
        # A cabeça é rígida: até 5 cm, tudo segue o primeiro osso.
        if y < 0.052:
            return {"B00": 1.0}
        t = y / spacing - 0.5
        k = max(0, min(SNAKE_BONES - 1, math.floor(t)))
        f = max(0.0, min(1.0, t - k))
        return {f"B{k:02d}": 1 - f, f"B{min(k + 1, SNAKE_BONES - 1):02d}": f} if f > 0 else {f"B{k:02d}": 1.0}

    skin = SkinnedBuilder()
    sides, rows = 18, []
    ys = [0.0, 0.002, 0.005] + [0.009 + 0.0045 * k for k in range(16)] + [0.085 + 0.0115 * k for k in range(102)]
    for y in [y for y in ys if y <= SNAKE_LENGTH]:
        half, top, low = snake_profile(y, keys)
        row = []
        for k in range(sides + 1):
            a = -math.pi / 2 + math.tau * k / sides
            c, s = math.cos(a), math.sin(a)
            x = half * math.copysign(abs(c) ** 0.85, c)
            z = top * abs(s) ** (1.15 if y > 0.07 else 0.8) if s > 0 else low * abs(s) ** 0.7
            if keys is None and 0.010 < y < 0.034 and s > 0.35:
                # Crista acima dos olhos, que dá o olhar "zangado".
                z += 0.0016 * math.sin((y - 0.010) / 0.024 * math.pi) * (abs(c) > 0.3)
            row.append(skin.add((x, -y, z), (k / sides, y / SNAKE_LENGTH), None, (1, 1, 1), weights(y)))
        rows.append(row)
    grid_faces(skin, rows, flip=True)

    # Mandíbula: casca rasa por baixo da cabeça.
    rows = []
    for i in range(12):
        y = 0.003 + 0.044 * i / 11
        half = snake_profile(y, keys)[0] * 0.95
        rows.append([skin.add((half * math.cos(a), -y, -0.0024 + math.sin(a) * 0.0070 * min(1, 0.4 + i / 4)), (0.02 + 0.02 * k, y / SNAKE_LENGTH + 0.1), None, (1, 1, 1), {"Jaw": 1.0}) for k, a in enumerate([math.pi + math.pi * k / 10 for k in range(11)])])
    grid_faces(skin, rows, flip=True)

    # Boca por dentro, presas, olhos e a fosseta loreal.
    detail = SkinnedBuilder()
    flesh = (0.55, 0.22, 0.20)
    for bone, z, way in (("Palate", -0.0030, -1), ("Gum", -0.0034, 1)):
        rows = []
        for i in range(8):
            y = 0.004 + 0.036 * i / 7
            half = snake_profile(y, keys)[0] * 0.72
            rows.append([detail.add((half * t, -y, z + way * 0.0008 * (1 - t * t)), (0, 0), None, flesh, {bone: 1.0}) for t in (-1, -0.5, 0, 0.5, 1)])
        grid_faces(detail, rows, flip=way > 0)
    # Os olhos acompanham a largura da cabeça.
    slim = 1.0 if keys is None else 0.70
    for side in (-1, 1):
        base = Vector((side * 0.0062, -0.010, -0.002))
        rows = []
        for i in range(6):
            t = i / 5
            center = base + Vector((0, -0.0035 * t * t, -0.012 * t))
            rows.append([detail.add(center + Vector((math.cos(a), math.sin(a), 0)) * 0.0010 * (1 - t * 0.95), (0, 0), None, (0.85, 0.80, 0.68), {"Fangs": 1.0}) for a in [math.tau * k / 6 for k in range(7)]])
        grid_faces(detail, rows)
        ball(detail, Vector((side * 0.0121 * slim, -0.0215, 0.0052)), 0.0026, (0.17, 0.10, 0.03), {"B00": 1.0})
        ball(detail, Vector((side * 0.0143 * slim, -0.0210, 0.0055)), 0.0008, (0.004, 0.004, 0.004), {"B00": 1.0}, (0.5, 0.6, 2.0))
        ball(detail, Vector((side * 0.0104 * slim * slim, -0.0125, 0.0030)), 0.0011, (0.01, 0.008, 0.006), {"B00": 1.0})
    for side in (-1, 1):
        # Língua bífida, guardada dentro da boca até o Godot projetá-la.
        rows = [[detail.add((side * 0.0012 * max(0, t - 0.5) * 3 + e * 0.0006, -0.012 + 0.020 * t, -0.0038), (0, 0), None, (0.02, 0.012, 0.015), {"Tongue": 1.0}) for e in (-1, 1)] for t in (0, 0.5, 0.75, 1.0)]
        grid_faces(detail, rows)
    parts = armature, skin.build("Skin", armature), detail.build("Detail", armature)
    # Modelada com 1,25 m; a adulta do jogo tem 1,50 m.
    resize(1.2, *parts)
    export(name, *parts)


def ball(builder, center, radius, color, bones, stretch=(1, 1, 1), steps=8):
    rows = []
    for i in range(steps + 1):
        a = math.pi * i / steps
        rows.append([builder.add(center + Vector((math.sin(a) * math.cos(b) * stretch[0], math.sin(a) * math.sin(b) * stretch[1], math.cos(a) * stretch[2])) * radius, (0, 0), None, color, bones) for b in [math.tau * k / (steps + 2) for k in range(steps + 3)]])
    grid_faces(builder, rows, flip=True)


# --- Aranha-golias ----------------------------------------------------------

# Cada parte é modelada apontando para +Y, a partir da origem. No jogo, o
# script põe cada osso no lugar: por isso as partes se sobrepõem no arquivo.
FEMUR, TIBIA, FOOT = 0.044, 0.050, 0.052


def hair(builder, rng, point, outward, length, bones, tone):
    """Um pelo: triângulo fino, inclinado para trás."""
    lean = (outward + Vector((rng.gauss(0, 0.35), rng.gauss(-0.25, 0.35), rng.gauss(0, 0.35)))).normalized()
    side = lean.orthogonal().normalized() * 0.00035
    ids = [builder.add(p, (rng.random(), rng.random()), outward, tone, bones) for p in (point - side, point + side, point + lean * length)]
    builder.faces.append(tuple(ids))


def lump(builder, rng, center, radii, bones, hairs, hair_length, tones, uv_scale=6.0, steps=16):
    """Volume ovalado e peludo."""
    rows = []
    for i in range(steps + 1):
        a = math.pi * i / steps
        row = []
        for k in range(steps * 2 + 1):
            b = math.tau * k / (steps * 2)
            unit = Vector((math.sin(a) * math.cos(b), math.cos(a), math.sin(a) * math.sin(b)))
            bump = 1 + 0.03 * noise.noise(unit * 3 + center * 40)
            row.append(builder.add(center + Vector([u * r * bump for u, r in zip(unit, radii)]), (k / (steps * 2) * uv_scale * radii[0] * 20, a * uv_scale * radii[1] * 7), None, tones[0], bones))
        rows.append(row)
    grid_faces(builder, rows)
    for _ in range(hairs):
        unit = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0.15, 1))).normalized()
        point = center + Vector([u * r * 0.98 for u, r in zip(unit, radii)])
        hair(builder, rng, point, unit, hair_length * rng.uniform(0.5, 1.2), bones, rng.choice(tones))


def segment(builder, rng, bone, length, radius_at, hairs, tones, start=0.0):
    """Parte de uma perna, com pelos compridos."""
    rows, count, sides = [], 9, 10
    for i in range(count + 1):
        t = i / count
        r = radius_at(t)
        rows.append([builder.add((r * math.cos(a), start + t * length, r * math.sin(a)), (k / sides, t * length * 14), None, tones[0], {bone: 1.0}) for k, a in enumerate([math.tau * k / sides for k in range(sides + 1)])])
    grid_faces(builder, rows, flip=True)
    for _ in range(hairs):
        a, t = rng.uniform(0, math.tau), rng.random()
        out = Vector((math.cos(a), 0.25, math.sin(a)))
        hair(builder, rng, Vector((math.cos(a), 0, math.sin(a))) * radius_at(t) * 0.95 + Vector((0, start + t * length, 0)), out, rng.uniform(0.004, 0.0105), {bone: 1.0}, rng.choice(tones))


def goliath():
    rng = random.Random(12)
    bones = {"Body": (Vector((0, -0.01, 0)), Vector((0, 0.03, 0)), None), "Abdomen": (Vector((0, -0.018, 0.002)), Vector((0, -0.07, 0.006)), "Body")}
    for leg in range(8):
        for part, length in zip("ABC", (FEMUR, TIBIA, FOOT)):
            bones[f"L{leg}{part}"] = (Vector((0, 0, 0)), Vector((0, length, 0)), None)
    for side in "LR":
        bones[f"Fang{side}"] = (Vector((0.007 if side == "R" else -0.007, 0.040, -0.004)), Vector((0.007 if side == "R" else -0.007, 0.046, -0.016)), "Body")
    armature = build_armature(bones)
    skin = SkinnedBuilder()
    dark, brown, rust = (0.42, 0.38, 0.35), (0.66, 0.58, 0.50), (1.05, 0.82, 0.64)
    # Cefalotórax com carapaça lisa; abdome grande e muito peludo.
    lump(skin, rng, Vector((0, 0.010, 0.002)), (0.0245, 0.029, 0.0125), {"Body": 1.0}, 240, 0.004, (brown, dark, rust))
    lump(skin, rng, Vector((0, -0.046, 0.008)), (0.0270, 0.036, 0.0235), {"Abdomen": 1.0}, 1500, 0.0105, (dark, brown, rust))
    lump(skin, rng, Vector((0, 0.022, 0.0135)), (0.0045, 0.004, 0.0028), {"Body": 1.0}, 0, 0, (dark,), steps=8)
    for side in (-1, 1):
        # Quelíceras, palpos e presas.
        lump(skin, rng, Vector((side * 0.0072, 0.038, 0.001)), (0.0066, 0.012, 0.0085), {"Body": 1.0}, 90, 0.005, (dark, rust), steps=10)
        path = [Vector((side * 0.013, 0.030, 0.0)), Vector((side * 0.024, 0.050, 0.010)), Vector((side * 0.027, 0.070, 0.002)), Vector((side * 0.024, 0.084, -0.012))]
        for a, b, r in zip(path, path[1:], (0.0052, 0.0050, 0.0046)):
            for i in range(5):
                lump(skin, rng, a.lerp(b, i / 4), (r, r * 1.15, r), {"Body": 1.0}, 14, 0.006, (dark, brown, rust), steps=6)
        for k, (x, y) in enumerate(((0.0012, 0.0255), (0.0030, 0.0245), (0.0032, 0.0225))):
            ball(skin, Vector((side * x, y, 0.0162)), 0.0010, (0.01, 0.01, 0.01), {"Body": 1.0}, steps=5)
        fang, rows = f"Fang{'R' if side > 0 else 'L'}", []
        for i in range(8):
            t = i / 7
            center = Vector((side * 0.0072, 0.046 - 0.006 * t * t, -0.004 - 0.017 * t))
            rows.append([skin.add(center + Vector((math.cos(a), math.sin(a), 0)) * 0.0019 * (1 - t * 0.95), (0, 0), None, (0.05, 0.02, 0.015), {fang: 1.0}) for a in [math.tau * k / 7 for k in range(8)]])
        grid_faces(skin, rows)
    for leg in range(8):
        # As juntas engrossam um pouco; o pé termina em almofada larga.
        segment(skin, rng, f"L{leg}A", FEMUR, lambda t: 0.0056 + 0.0010 * math.sin(math.pi * t), 95, (dark, brown, rust))
        segment(skin, rng, f"L{leg}B", TIBIA, lambda t: 0.0056 - 0.0008 * t + 0.0009 * math.exp(-((t - 0.28) / 0.07) ** 2), 150, (brown, dark, rust))
        segment(skin, rng, f"L{leg}C", FOOT, lambda t: 0.0044 - 0.0010 * t + 0.0010 * math.exp(-((t - 0.92) / 0.08) ** 2), 150, (brown, rust, rust))
    parts = armature, skin.build("Skin", armature)
    # Adulta grande: 30 cm de ponta a ponta das pernas.
    resize(1.08, *parts)
    export("goliath", *parts)


def burrow():
    """Toca: um monte baixo de terra e folhas com a boca escura."""
    builder = MeshBuilder()
    rows, sides = [], 28
    for r, z, tone in ((0.36, -0.03, 1.0), (0.26, 0.015, 1.0), (0.17, 0.045, 0.95), (0.115, 0.040, 0.8), (0.092, 0.012, 0.4), (0.085, -0.06, 0.08), (0.08, -0.22, 0.0), (0.0, -0.24, 0.0)):
        rows.append([builder.add((r * math.cos(a) * (1 + 0.14 * noise.noise(Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, 4)))), r * math.sin(a), z + 0.02 * noise.noise(Vector((math.cos(a) * r * 14, math.sin(a) * r * 14, 1))) * (r > 0.09)), (r * math.cos(a) * 1.6, r * math.sin(a) * 1.6), None, (tone, tone, tone)) for a in [math.tau * k / sides for k in range(sides + 1)]])
    grid_faces(builder, rows)
    item = builder.build("Soil")
    bpy.ops.object.select_all(action="DESELECT")
    item.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUTPUT, "burrow.glb"), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="NONE")
    bpy.data.objects.remove(item)


# --- Macaco-prego -----------------------------------------------------------

UPPER_ARM, FOREARM, THIGH, SHIN, TAIL_BONES, TAIL_STEP = 0.105, 0.110, 0.120, 0.120, 11, 0.042


def loft(builder, rings, tone_at, weights_at, sides=16, uv=9.0):
    """Corpo contínuo. rings: (y, centro z, meia largura, meia altura)."""
    rows = []
    for y, z, half, tall in rings:
        rows.append([builder.add((half * math.cos(a), y, z + tall * math.sin(a)), (k / sides * 3, y * uv), None, tone_at(y, math.sin(a)), weights_at(y)) for k, a in enumerate([math.tau * k / sides for k in range(sides + 1)])])
    grid_faces(builder, rows, flip=True)


def smooth_rings(keys, count):
    """Interpola as seções do corpo sem quinas."""
    rings = []
    for i in range(count + 1):
        t = i / count * (len(keys) - 1)
        k = min(int(t), len(keys) - 2)
        p = [keys[max(0, min(len(keys) - 1, k + d))] for d in (-1, 0, 1, 2)]
        f = t - k
        rings.append([0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f**3) for a, b, c, d in zip(*p)])
    return rings


def fur_on(builder, rng, rings, count, length, tone_at, weights_at):
    """Pelos deitados para trás sobre o corpo."""
    for _ in range(count):
        y, z, half, tall = rng.choice(rings)
        y += rng.uniform(-0.008, 0.008)
        a = rng.uniform(0, math.tau)
        out = Vector((math.cos(a), -1.1, math.sin(a)))
        hair_wide(builder, rng, Vector((half * math.cos(a) * 0.97, y, z + tall * math.sin(a) * 0.97)), out, length * rng.uniform(0.6, 1.3), weights_at(y), tone_at(y, math.sin(a)))


def hair_wide(builder, rng, point, outward, length, bones, tone, width=0.0022):
    lean = (outward + Vector((rng.gauss(0, 0.2), rng.gauss(0, 0.2), rng.gauss(0, 0.2)))).normalized()
    side = lean.cross(Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1)))).normalized() * width
    u = rng.random()
    normal = Vector((outward.x, 0, outward.z)).normalized() if abs(outward.x) + abs(outward.z) > 0.01 else UP
    ids = [builder.add(p, (u + d, u), normal, tone, bones) for p, d in ((point - side, 0), (point + side, 0.03), (point + lean * length, 0.015))]
    builder.faces.append(tuple(ids))


def capuchin():
    rng = random.Random(31)
    bones = {
        "Hips": (Vector((0, -0.10, 0)), Vector((0, 0.0, 0)), None),
        "Chest": (Vector((0, 0.07, 0)), Vector((0, 0.16, 0)), None),
        "Head": (Vector((0, 0.19, 0.035)), Vector((0, 0.27, 0.035)), None),
    }
    for limb in ("ArmL", "ArmR", "LegL", "LegR"):
        lengths = (UPPER_ARM, FOREARM) if limb.startswith("Arm") else (THIGH, SHIN)
        for part, length in zip("ABC", (*lengths, 0.05)):
            bones[limb + part] = (Vector((0, 0, 0)), Vector((0, length, 0)), None)
    for k in range(TAIL_BONES):
        bones[f"T{k:02d}"] = (Vector((0, 0, 0)), Vector((0, TAIL_STEP, 0)), None)
    armature = build_armature(bones)
    skin = SkinnedBuilder()
    brown, pale, black, face = (0.27, 0.165, 0.09), (0.50, 0.36, 0.20), (0.045, 0.032, 0.026), (0.50, 0.35, 0.27)

    def blend(a, b, t):
        t = max(0.0, min(1.0, t))
        return tuple(p + (q - p) * t for p, q in zip(a, b))

    def body_tone(y, s):
        return blend(blend(brown, black, (-0.09 - y) / 0.08), pale, (y - 0.03) / 0.10 * (0.75 - 0.25 * s))

    def body_weights(y):
        t = max(0.0, min(1.0, (y + 0.08) / 0.15))
        t = t * t * (3 - 2 * t)
        neck = max(0.0, min(1.0, (y - 0.135) / 0.055))
        return {b: w for b, w in (("Hips", (1 - t)), ("Chest", t * (1 - neck)), ("Head", t * neck)) if w > 0}

    torso = smooth_rings([(-0.168, 0.004, 0.004, 0.004), (-0.150, 0.004, 0.040, 0.040), (-0.105, 0.0, 0.054, 0.055), (-0.045, -0.004, 0.050, 0.054), (0.020, -0.006, 0.054, 0.062), (0.075, -0.002, 0.058, 0.066), (0.115, 0.006, 0.050, 0.055), (0.150, 0.018, 0.036, 0.038), (0.190, 0.030, 0.032, 0.033)], 30)
    loft(skin, torso, body_tone, body_weights)
    fur_on(skin, rng, torso, 1500, 0.022, body_tone, body_weights)

    # Cabeça: crânio redondo, gorro preto, costeletas e rosto claro.
    head = {"Head": 1.0}
    center = Vector((0, 0.222, 0.045))
    steps, rows = 20, []

    def head_tone(unit):
        front = unit.y
        cap = unit.z - 0.42 + max(0, front - 0.55) * 0.35
        if cap > 0:
            return blend(brown, black, cap * 12)
        cheek = abs(unit.x)
        if front > 0.45 and cheek < 0.62:
            return blend(pale, face, (front - 0.45) * 5)
        return blend(pale, black, (cheek - 0.55) * 4 * (front > -0.2))

    for i in range(steps + 1):
        a = math.pi * i / steps
        row = []
        for k in range(steps + 1):
            b = math.tau * k / steps
            unit = Vector((math.sin(a) * math.cos(b), -math.cos(a), math.sin(a) * math.sin(b)))
            p = Vector((unit.x * 0.040, unit.y * 0.044, unit.z * 0.041))
            if unit.y > 0.3:
                # Órbitas recuadas e sobrancelha saliente.
                for side in (-1, 1):
                    d = (unit.x - side * 0.36) ** 2 + (unit.z - 0.10) ** 2
                    p.y -= 0.0055 * math.exp(-d / 0.035)
                p.y += 0.0035 * math.exp(-((unit.z - 0.36) / 0.13) ** 2)
            row.append(skin.add(center + p, (k / steps * 2, i / steps), None, head_tone(unit), head))
        rows.append(row)
    grid_faces(skin, rows, flip=True)
    for _ in range(620):
        unit = Vector((rng.gauss(0, 1), rng.gauss(-0.25, 1), rng.gauss(0.1, 1))).normalized()
        if unit.y > 0.42 and unit.z < 0.45 and abs(unit.x) < 0.62:
            continue
        point = center + Vector((unit.x * 0.039, unit.y * 0.043, unit.z * 0.040))
        tuft = 0.017 if unit.z > 0.55 else 0.013
        hair_wide(skin, rng, point, unit * 0.8 + Vector((0, -0.7, 0.35 if unit.z > 0.5 else -0.2)), tuft, head, head_tone(unit), 0.0018)
    lump(skin, rng, center + Vector((0, 0.036, -0.014)), (0.0185, 0.021, 0.0145), head, 0, 0, (blend(face, pale, 0.2),), steps=10)
    lump(skin, rng, center + Vector((0, 0.056, -0.0075)), (0.0062, 0.0035, 0.0042), head, 0, 0, ((0.10, 0.06, 0.05),), steps=6)
    for side in (-1, 1):
        lump(skin, rng, center + Vector((side * 0.040, 0.002, 0.002)), (0.004, 0.008, 0.011), head, 0, 0, (face,), steps=8)
        ball(skin, center + Vector((side * 0.0145, 0.0345, 0.0045)), 0.0063, (0.055, 0.026, 0.012), head, steps=10)
        ball(skin, center + Vector((side * 0.0150, 0.0400, 0.0060)), 0.0012, (2.2, 2.2, 2.2), head, steps=5)
    # Boca: um sulco escuro.
    rows = [[skin.add(center + Vector((0.014 * t, 0.0365 + 0.0205 * math.sqrt(max(0, 1 - (0.75 * t) ** 2)), -0.0185 + dz)), (0, 0), None, (0.08, 0.035, 0.03), head) for t in (-1, -0.5, 0, 0.5, 1)] for dz in (-0.0006, 0.0006)]
    grid_faces(skin, rows)

    def limb(name, radii, lengths, tones):
        for part, (r0, r1), length, tone in zip("AB", radii, lengths, tones):
            keys = [(-r0 * 0.75, 0, r0 * 0.2, r0 * 0.2), (-r0 * 0.35, 0, r0 * 0.85, r0 * 0.85), (length * 0.2, 0, r0 * 1.06, r0 * 1.06), (length * 0.6, 0, (r0 + r1) / 2, (r0 + r1) / 2), (length, 0, r1, r1), (length + r1 * 0.6, 0, r1 * 0.3, r1 * 0.3)]
            rings = smooth_rings(keys, 12)
            weights = {name + part: 1.0}
            loft(skin, rings, lambda y, s, tone=tone, length=length: blend(tone[0], tone[1], y / length), lambda y, w=weights: w, sides=10)
            # O pelo corre para a mão.
            for _ in range(170):
                y, _z, half, tall = rng.choice(rings[2:-1])
                a = rng.uniform(0, math.tau)
                hair_wide(skin, rng, Vector((half * math.cos(a), y, tall * math.sin(a))) * 0.97, Vector((math.cos(a) * 0.7, 1.0, math.sin(a) * 0.7)), rng.uniform(0.009, 0.018), weights, blend(tone[0], tone[1], y / length), 0.0018)
        # Mão ou pé: palma e cinco dedos.
        hand = {name + "C": 1.0}
        size = 1.0 if name.startswith("Arm") else 1.35
        lump(skin, rng, Vector((0, 0.014 * size, 0)), (0.0105, 0.019 * size, 0.0065), hand, 0, 0, (black,), steps=8)
        for f in range(5):
            spread = (f - 2) * 0.24 + (0.55 if f == 4 else 0)
            way = Vector((math.sin(spread), math.cos(spread), -0.10))
            for j in range(4):
                lump(skin, rng, Vector((0, 0.022 * size, 0)) + way * (0.006 + 0.0065 * j) * size, (0.0033, 0.0052 * size, 0.0032), hand, 0, 0, (black,), steps=5)

    for side in "LR":
        limb("Arm" + side, ((0.0215, 0.0150), (0.0155, 0.0095)), (UPPER_ARM, FOREARM), ((pale, brown), (brown, black)))
        limb("Leg" + side, ((0.0320, 0.0185), (0.0190, 0.0105)), (THIGH, SHIN), ((brown, brown), (brown, black)))
    for k in range(TAIL_BONES):
        r0, r1 = 0.0150 * (1 - 0.045 * k), 0.0150 * (1 - 0.045 * (k + 1))
        rings = smooth_rings([(-r0 * 0.7, 0, r0 * 0.5, r0 * 0.5), (0, 0, r0, r0), (TAIL_STEP * 0.5, 0, (r0 + r1) / 2, (r0 + r1) / 2), (TAIL_STEP, 0, r1, r1), (TAIL_STEP + r1 * 0.7, 0, r1 * 0.3, r1 * 0.3)], 8)
        weights, tone = {f"T{k:02d}": 1.0}, blend(brown, black, k / 5)
        loft(skin, rings, lambda y, s, tone=tone: tone, lambda y, w=weights: w, sides=9)
        for _ in range(80):
            a, y = rng.uniform(0, math.tau), rng.uniform(0, TAIL_STEP)
            hair_wide(skin, rng, Vector((r0 * math.cos(a), y, r0 * math.sin(a))) * 0.95, Vector((math.cos(a) * 0.8, 1.0, math.sin(a) * 0.8)), rng.uniform(0.012, 0.022), weights, tone, 0.0020)
    export("capuchin", armature, skin.build("Skin", armature))


# --- Araracanga -------------------------------------------------------------

SCARLET, YELLOW, BLUE, DEEP_BLUE = (0.72, 0.035, 0.022), (0.86, 0.53, 0.03), (0.035, 0.18, 0.56), (0.025, 0.09, 0.34)


def plume(builder, root, direction, up, length, width, tones, bones, curve=0.0):
    """Uma pena: lâmina arredondada, com a haste mais escura."""
    direction = direction.normalized()
    side = direction.cross(up).normalized()
    rows = []
    for i in range(7):
        t = i / 6
        half = width * (0.45 + 0.55 * math.sin(min(1, t * 1.6) * math.pi / 2)) * math.sqrt(max(0.0, 1 - max(0, (t - 0.72) / 0.28) ** 2)) + 0.0004
        center = root + direction * length * t - up * curve * t * t
        tone = tones[0] if len(tones) == 1 else tuple(a + (b - a) * min(1, max(0, t * 1.8 - 0.4)) for a, b in zip(tones[0], tones[1]))
        rows.append([builder.add(center + side * half * s + up * (0.0016 * (1 - s * s)), (0, 0), up, tuple(c * (0.62 if s == 0 else 1.0) for c in tone), bones) for s in (-1, -0.45, 0, 0.45, 1)])
    grid_faces(builder, rows)


def macaw():
    rng = random.Random(8)
    bones = {
        "Body": (Vector((0, 0, 0)), Vector((0, 0.10, 0)), None),
        "Head": (Vector((0, 0.150, 0.020)), Vector((0, 0.20, 0.020)), None),
        "Tail": (Vector((0, -0.110, 0.004)), Vector((0, -0.30, 0.004)), None),
        "Folded": (Vector((0, 0.05, 0.02)), Vector((0, 0.0, 0.02)), None),
    }
    for side, name in ((-1, "L"), (1, "R")):
        bones[f"Wing{name}A"] = (Vector((side * 0.040, 0.070, 0.035)), Vector((side * 0.230, 0.070, 0.035)), None)
        bones[f"Wing{name}B"] = (Vector((side * 0.230, 0.070, 0.035)), Vector((side * 0.500, 0.070, 0.035)), None)
        bones[f"Leg{name}"] = (Vector((0, 0, 0)), Vector((0, 0, -0.05)), None)
    armature = build_armature(bones)
    skin, plumes = SkinnedBuilder(), SkinnedBuilder()

    def weights(y):
        neck = max(0.0, min(1.0, (y - 0.085) / 0.065))
        return {b: w for b, w in (("Body", 1 - neck), ("Head", neck)) if w > 0}

    rings = smooth_rings([(-0.150, 0.004, 0.006, 0.006), (-0.120, 0.003, 0.028, 0.026), (-0.060, -0.003, 0.050, 0.050), (0.010, -0.006, 0.060, 0.062), (0.070, 0.0, 0.055, 0.056), (0.115, 0.012, 0.040, 0.040), (0.150, 0.020, 0.036, 0.037), (0.185, 0.024, 0.038, 0.039), (0.215, 0.023, 0.030, 0.031), (0.232, 0.020, 0.012, 0.013)], 30)
    loft(skin, rings, lambda y, s: SCARLET, weights, sides=20, uv=6)
    # Penas pequenas soltas quebram o contorno liso.
    for _ in range(420):
        y, z, half, tall = rng.choice(rings[3:-6])
        a = rng.uniform(0, math.tau)
        up = Vector((math.cos(a), 0, math.sin(a)))
        shade = rng.uniform(0.75, 1.15)
        plume(plumes, Vector((half * math.cos(a), y, z + tall * math.sin(a))) * 0.985, Vector((0, -1, 0)) + up * 0.10, up, rng.uniform(0.018, 0.028), 0.0065, (tuple(c * shade for c in SCARLET),), weights(y))
    head = {"Head": 1.0}
    for side in (-1, 1):
        # Pele clara e nua em volta dos olhos.
        lump(plumes, rng, Vector((side * 0.0265, 0.205, 0.022)), (0.0095, 0.021, 0.0185), head, 0, 0, ((0.80, 0.74, 0.68),), steps=10)
        ball(plumes, Vector((side * 0.0335, 0.203, 0.030)), 0.0052, (0.78, 0.66, 0.30), head, steps=8)
        ball(plumes, Vector((side * 0.0372, 0.203, 0.030)), 0.0026, (0.005, 0.005, 0.005), head, steps=6)
    # Bico: parte de cima clara e em gancho; a de baixo, preta.
    for tone, path in (((0.80, 0.72, 0.58), [(0.218, 0.036, 0.0165, 0.0165), (0.238, 0.034, 0.0150, 0.0160), (0.255, 0.024, 0.0115, 0.0135), (0.264, 0.008, 0.0072, 0.0090), (0.263, -0.010, 0.0030, 0.0045), (0.259, -0.021, 0.0006, 0.0008)]),
                       ((0.018, 0.016, 0.016), [(0.212, 0.008, 0.0150, 0.0110), (0.232, 0.000, 0.0125, 0.0100), (0.246, -0.004, 0.0085, 0.0070), (0.254, 0.000, 0.0020, 0.0030)])):
        centers = [Vector((0, y, z)) for y, z, _a, _b in path]
        rows = []
        for i, (y, z, half, tall) in enumerate(path):
            axis = (centers[min(i + 1, len(path) - 1)] - centers[max(i - 1, 0)]).normalized()
            up = Vector((1, 0, 0)).cross(axis)
            rows.append([plumes.add(centers[i] + Vector((1, 0, 0)) * half * math.cos(a) + up * tall * math.sin(a), (0, 0), None, tone, head) for a in [math.tau * k / 12 for k in range(13)]])
        grid_faces(plumes, rows, flip=True)
    # Cauda: penas longas em degraus; as do meio são as maiores.
    tail = {"Tail": 1.0}
    for k in range(12):
        s = (k - 5.5) / 5.5
        length = 0.46 - 0.27 * abs(s) ** 0.8
        plume(plumes, Vector((s * 0.018, -0.105, 0.004 - abs(s) * 0.005)), Vector((s * 0.10, -1, 0)), UP, length, 0.0125, (SCARLET, tuple(c * 0.75 for c in SCARLET)) if abs(s) < 0.75 else (SCARLET, BLUE), tail, 0.02)
    for k in range(8):
        s = (k - 3.5) / 3.5
        plume(plumes, Vector((s * 0.024, -0.075, 0.018 - abs(s) * 0.008)), Vector((s * 0.12, -1, -0.05)), UP, 0.115, 0.013, ((0.10, 0.36, 0.68),), tail)
    for side, name in ((-1, "L"), (1, "R")):
        inner, outer = {f"Wing{name}A": 1.0}, {f"Wing{name}B": 1.0}
        # Voo aberto: secundárias para trás, primárias em leque.
        for k in range(10):
            x = 0.035 + 0.021 * k
            plume(plumes, Vector((side * x, 0.055, 0.031)), Vector((side * 0.06, -1, 0)), UP, 0.185, 0.0165, (BLUE, DEEP_BLUE), inner, 0.008)
        for k in range(11):
            t = k / 10
            angle = 0.10 + 1.18 * t
            plume(plumes, Vector((side * (0.240 + 0.095 * t), 0.058 + 0.010 * t, 0.031 + 0.0006 * k)), Vector((side * math.sin(angle), -math.cos(angle), 0)), UP, 0.195 + 0.085 * math.sin(t * 2.4), 0.0165, (BLUE, DEEP_BLUE), outer, 0.010)
        for count, start, length, z, tone in ((13, 0.050, 0.095, 0.036, YELLOW), (14, 0.066, 0.068, 0.040, SCARLET), (15, 0.078, 0.036, 0.043, SCARLET)):
            for k in range(count):
                x = 0.030 + 0.325 * k / (count - 1)
                bone = inner if x < 0.232 else outer
                angle = 0.05 + max(0, x - 0.23) * 5.0
                tones = (tone, (0.12, 0.34, 0.16)) if tone is YELLOW else (tone,)
                plume(plumes, Vector((side * x, start, z)), Vector((side * math.sin(angle), -math.cos(angle), 0)), UP, length, 0.0165, tones, bone, 0.006)
        # Asa fechada contra o corpo, com a ponta cruzando a base da cauda.
        folded = {"Folded": 1.0}
        for row, (count, y, length, width, tones) in enumerate(((6, 0.000, 0.245, 0.015, (BLUE, DEEP_BLUE)), (7, 0.030, 0.140, 0.015, (YELLOW, (0.12, 0.34, 0.16))), (7, 0.062, 0.085, 0.015, (SCARLET,)), (7, 0.082, 0.050, 0.014, (SCARLET,)))):
            for k in range(count):
                a = 0.95 - 1.35 * k / (count - 1)
                up = Vector((side * math.cos(a), 0, math.sin(a)))
                root = Vector((up.x * (0.058 + 0.0028 * row), y - 0.012 * k * (row == 0), up.z * (0.058 + 0.0028 * row) - 0.002))
                way = Vector((-up.x * 0.14, -1, 0.05 - up.z * 0.14)) if row < 2 else Vector((0, -1, 0)) + up * 0.05
                plume(plumes, root, way, up, length, width, tones, folded)
        # Perna curta e dedos: dois para a frente, dois para trás.
        leg = {f"Leg{name}": 1.0}
        lump(skin, rng, Vector((0, 0, 0.004)), (0.0155, 0.0175, 0.022), leg, 0, 0, (SCARLET,), steps=8)
        lump(plumes, rng, Vector((0, 0, -0.026)), (0.0062, 0.0062, 0.016), leg, 0, 0, ((0.07, 0.06, 0.055),), steps=6)
        for x, way in ((-0.007, 1), (0.007, 1), (-0.006, -1), (0.006, -1)):
            for j in range(5):
                a = j / 4 * 1.7
                lump(plumes, rng, Vector((x * (1 + j * 0.2), way * 0.022 * math.sin(a), -0.040 - 0.016 * (1 - math.cos(a)))), (0.0038, 0.0062, 0.0040), leg, 0, 0, ((0.07, 0.06, 0.055),), steps=5)
    export("macaw", armature, skin.build("Skin", armature), plumes.build("Detail", armature))


def snag():
    """Árvore morta em pé, com galhos nus. Cada Perch é um poleiro."""
    rng = random.Random(77)
    builder = MeshBuilder()
    path = [Vector((0.10 * math.sin(k * 0.7), 0.08 * math.sin(k * 0.5 + 1), 0.9 * k - 0.3)) for k in range(12)]
    tube(builder, path, lambda i, a: (0.27 - 0.018 * i) * (1 + 0.10 * math.sin(a * 3 + i * 0.4) + (0.55 * (1 - i) * (0.6 + 0.4 * math.sin(a * 5)) if i < 1 else 0)) * (0.55 if i == 11 else 1), 14)
    perches = []
    for k, (height, angle, length) in enumerate(((5, 0.4, 2.6), (6, 2.6, 2.3), (7, 4.5, 2.4), (8, 1.4, 1.9), (9, 3.4, 1.7))):
        way = Vector((math.cos(angle), math.sin(angle), 0.32))
        points = branch(builder, path[height], way, length, 0.085 - 0.006 * k, rng, steps=7)
        for twig in range(2):
            turn = way.copy()
            turn.rotate(Matrix.Rotation((-1) ** twig * 0.8, 3, "Z"))
            branch(builder, points[3 + twig], turn + UP * 0.25, length * 0.4, 0.028, rng, steps=5)
        perches.append(points[5])
    wood = builder.build("Wood")
    solid = MeshBuilder()
    tube(solid, [path[0], path[5], path[11]], lambda i, a: 0.30 - 0.06 * i, 8)
    solid.faces += [tuple(range(7, -1, -1)), tuple(range(18, 26))]
    items = [wood, solid.build("Trunk-convcolonly")]
    for k, point in enumerate(perches):
        mark = bpy.data.objects.new(f"Perch{k + 1}", None)
        mark.location = point
        bpy.context.collection.objects.link(mark)
        items.append(mark)
    bpy.ops.object.select_all(action="DESELECT")
    for item in items:
        item.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUTPUT, "snag.glb"), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="NONE")
    for item in items:
        bpy.data.objects.remove(item)


# --- Insetos ----------------------------------------------------------------
# Sem esqueleto: o shader bate as asas. U vale 1 nas asas e 0 no corpo.

def export_insect(name, builder):
    item = builder.build("Insect")
    bpy.ops.object.select_all(action="DESELECT")
    item.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUTPUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="NONE", export_animations=False)
    print(f"MODELO {name}: {sum(len(p.vertices) - 2 for p in item.data.polygons)} triangulos")
    bpy.data.objects.remove(item)


def bead(builder, center, radii, color, steps=6):
    """Elipsoide de poucas faces."""
    rows = []
    for i in range(steps + 1):
        a = math.pi * i / steps
        rows.append([builder.add(center + Vector((radii[0] * math.sin(a) * math.cos(b), radii[1] * math.cos(a), radii[2] * math.sin(a) * math.sin(b))), (0, 0), None, color)
                     for b in [math.tau * k / steps for k in range(steps + 1)]])
    grid_faces(builder, rows, flip=True)


def wing(builder, side, outline, color_at):
    """Leque de faces a partir da junta. outline: pontos (x, y), da frente para trás."""
    root = Vector((side * outline[0][0] * 0.05, sum(p[1] for p in outline) / len(outline) * 0.3, 0))
    rows = []
    for t in (0.0, 0.45, 0.8, 1.0):
        rows.append([builder.add(root + (Vector((side * x, y, 0)) - root) * t, (1, 0), UP, color_at(t, k / (len(outline) - 1))) for k, (x, y) in enumerate(outline)])
    grid_faces(builder, rows, flip=side < 0)


def dragonfly():
    """Libélula de 8 cm, com 12 cm de envergadura. O corpo é claro: a cor vem do bando."""
    builder = MeshBuilder()
    bead(builder, Vector((0, 0.004, 0)), (0.0052, 0.0105, 0.0062), (0.62, 0.62, 0.60))
    for side in (-1, 1):
        bead(builder, Vector((side * 0.0036, 0.0165, 0.0012)), (0.0038, 0.0036, 0.0040), (0.30, 0.24, 0.20))
    for k in range(9):
        bead(builder, Vector((0, -0.0095 - 0.0062 * k, -0.0002 * k)), (0.0024 - 0.0001 * k, 0.0038, 0.0023), (1.0, 1.0, 1.0) if k % 2 else (0.72, 0.72, 0.72), 5)
    clear = lambda t, k: (0.75, 0.80, 0.82) if t < 1 or k > 0.35 else (0.10, 0.07, 0.05)
    for side in (-1, 1):
        wing(builder, side, [(0.030, 0.0125), (0.052, 0.0135), (0.060, 0.0095), (0.056, 0.0050), (0.034, 0.0030)], clear)
        wing(builder, side, [(0.028, 0.0000), (0.050, -0.0005), (0.056, -0.0050), (0.050, -0.0115), (0.026, -0.0130)], clear)
    export_insect("dragonfly", builder)


def butterfly():
    """Borboleta-azul (Morpho): 14 cm de envergadura, com a borda preta."""
    builder = MeshBuilder()
    bead(builder, Vector((0, 0, 0)), (0.0032, 0.0150, 0.0034), (0.06, 0.05, 0.045))
    bead(builder, Vector((0, 0.0170, 0.0008)), (0.0030, 0.0032, 0.0030), (0.05, 0.04, 0.035), 5)

    def tone(t, k):
        return (1.0, 1.0, 1.0) if t < 0.9 else (0.03, 0.03, 0.04)

    for side in (-1, 1):
        wing(builder, side, [(0.018, 0.024), (0.045, 0.044), (0.068, 0.048), (0.072, 0.036), (0.064, 0.014), (0.036, 0.002)], tone)
        wing(builder, side, [(0.030, 0.004), (0.054, 0.004), (0.060, -0.012), (0.050, -0.034), (0.030, -0.044), (0.008, -0.030)], tone)
    export_insect("butterfly", builder)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    goliath()
    burrow()
    capuchin()
    macaw()
    snag()
    snake("lancehead")
    snake("caninana", SLIM_HEAD)
    dragonfly()
    butterfly()
