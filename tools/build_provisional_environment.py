"""Gera as árvores e a escada de pedra provisórias.

Uso, na pasta do projeto:
    blender --background --python tools/build_provisional_environment.py

Os sufixos -colonly e -convcolonly pedem ao Godot que crie a colisão
a partir da peça, sem desenhá-la.
"""
import math
import os
import random

import bpy
from mathutils import Vector, noise

OUTPUT = os.path.abspath("assets/models/environment")
UP = Vector((0, 0, 1))


class MeshBuilder:
    """Acumula faces com UV, cor e normal antes de criar o objeto."""

    def __init__(self):
        self.verts, self.faces, self.uvs, self.normals, self.colors = [], [], [], [], []

    def add(self, position, uv=(0, 0), normal=None, color=(1, 1, 1)):
        self.verts.append(Vector(position))
        self.uvs.append(uv)
        self.normals.append(normal)
        self.colors.append(color)
        return len(self.verts) - 1

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        uv = mesh.uv_layers.new(name="UVMap")
        color = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for loop in mesh.loops:
            uv.data[loop.index].uv = self.uvs[loop.vertex_index]
        for i, value in enumerate(self.colors):
            color.data[i].color = (*value, 1.0)
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        mesh.validate()
        if any(self.normals):
            mesh.normals_split_custom_set_from_vertices([n or UP for n in self.normals])
        item = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(item)
        return item


def tube(builder, path, radius_at, sides, uv_scale=(2, 0.5)):
    """Tubo ao longo de um caminho. radius_at(i, ângulo) define a seção."""
    rows, distance = [], 0.0
    for i, point in enumerate(path):
        ahead = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        axis = ahead.normalized()
        side = axis.cross(Vector((0, 1, 0)) if abs(axis.y) < 0.9 else Vector((1, 0, 0))).normalized()
        front = axis.cross(side)
        if i:
            distance += (point - path[i - 1]).length
        row = []
        for k in range(sides + 1):
            angle = 2 * math.pi * k / sides
            offset = (side * math.cos(angle) + front * math.sin(angle)) * radius_at(i, angle)
            row.append(builder.add(point + offset, (uv_scale[0] * k / sides, distance * uv_scale[1])))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            # Nesta ordem, a face olha para fora. Ao contrário, o Godot só
            # desenha o lado de dentro, e o tronco parece oco.
            builder.faces.append((a[k], a[k + 1], b[k + 1], b[k]))


def branch(builder, start, direction, length, radius, rng, droop=0.0, steps=6):
    """Galho sinuoso, que afina até a ponta. Devolve os pontos do caminho."""
    path, heading = [start.copy()], direction.normalized()
    for _ in range(steps):
        wander = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.6, 0.8) - droop)) * 0.22
        heading = (heading + wander).normalized()
        path.append(path[-1] + heading * length / steps)
    tube(builder, path, lambda i, a: radius * (1 - 0.82 * i / steps), 7, (1, 0.5))
    return path


def leaf_card(builder, center, size, crown_center, rng):
    """Dois planos cruzados. A normal aponta para fora da copa, para a luz
    envolver a folhagem como um volume, e não folha por folha."""
    normal = ((center - crown_center).normalized() + UP * 0.5).normalized()
    along = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.5, 0.9))).normalized()
    across = along.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))).normalized()
    shade = rng.uniform(0.72, 1.12)
    tint = (shade * rng.uniform(0.92, 1.1), shade, shade * rng.uniform(0.8, 1.0))
    for direction in (across, along.cross(across)):
        corners = [(-0.5, 0), (0.5, 0), (0.5, 1), (-0.5, 1)]
        ids = [builder.add(center + (direction * u + along * (v - 0.35)) * size, (u + 0.5, v), normal, tint) for u, v in corners]
        builder.faces.append(ids)


def broadleaf(name, seed, height, radius, fork, crown, cards, buttress, vines):
    """Árvore de folhas largas. buttress: (altura, alcance, quantidade) das sapopemas."""
    rng = random.Random(seed)
    wood, leaves, solid = MeshBuilder(), MeshBuilder(), MeshBuilder()
    fins = [2 * math.pi * (k + rng.uniform(-0.22, 0.22)) / buttress[2] for k in range(buttress[2])]
    reach = [buttress[1] * rng.uniform(0.7, 1.15) for _ in fins]

    def trunk_path(heights):
        return [Vector((noise.noise(Vector((seed, z * 0.16, 0))) * 0.5 * min(1, z / 3),
                        noise.noise(Vector((0, seed, z * 0.16))) * 0.5 * min(1, z / 3), z)) for z in heights]

    def section(heights, detail):
        def radius_at(i, angle):
            z = heights[i]
            base = radius * (1 - 0.45 * max(z, 0) / height)
            base *= 1 + detail * noise.noise(Vector((math.cos(angle) * 2, math.sin(angle) * 2, z * 0.7 + seed)))
            rise = max(0.0, 1 - max(z, 0) / buttress[0])
            for fin, length in zip(fins, reach):
                base += length * rise**1.9 * max(0.0, math.cos(angle - fin)) ** 22
            return base
        return radius_at

    levels = [-0.3, 0, 0.12, 0.3, 0.5, 0.75, 1.05, 1.4, 1.8, 2.3, 2.9]
    levels += [2.9 + (fork - 2.9) * (i + 1) / 7 for i in range(7)]
    path = trunk_path(levels)
    tube(wood, path, section(levels, 0.16), 48, (3, 0.45))
    rough = [-0.3, 0.12, 0.5, 1.05, 1.8, 2.9, fork]
    tube(solid, trunk_path(rough), section(rough, 0.0), 24)

    top, tips = path[-1], []
    crown_center = Vector((top.x, top.y, fork + (height - fork) * 0.55))
    main = rng.randint(5, 6)
    for k in range(main):
        angle = 2 * math.pi * (k + rng.uniform(-0.25, 0.25)) / main
        lean = rng.uniform(0.55, 1.15)
        direction = Vector((math.cos(angle) * lean, math.sin(angle) * lean, 1))
        limb = branch(wood, top - UP * rng.uniform(0.0, 0.5), direction, (height - fork) * rng.uniform(0.7, 1.0), radius * 0.42, rng)
        tips += limb[3:]
        for start in limb[2:6]:
            turn = angle + rng.uniform(-1.3, 1.3)
            twig = branch(wood, start, Vector((math.cos(turn), math.sin(turn), rng.uniform(0.1, 0.8))), crown * rng.uniform(0.4, 0.7), radius * 0.15, rng, steps=4)
            tips += twig[1:]
    for _ in range(cards):
        spread = Vector((rng.gauss(0, 0.45), rng.gauss(0, 0.45), rng.gauss(0.1, 0.30)))
        leaf_card(leaves, rng.choice(tips) + spread, rng.uniform(0.8, 1.35), crown_center, rng)

    for k in range(vines):
        start = rng.choice([t for t in tips if t.z < fork + (height - fork) * 0.7])
        ground = Vector((top.x + rng.uniform(-1.3, 1.3), top.y + rng.uniform(-1.3, 1.3), -0.05))
        steps, sway = 16, rng.uniform(0.15, 0.4)
        hang = []
        for i in range(steps + 1):
            t = i / steps
            point = start.lerp(ground, t**0.8)
            point.z = start.z + (ground.z - start.z) * t
            hang.append(point + Vector((math.sin(t * 9 + k), math.cos(t * 7 + k), 0)) * sway * math.sin(math.pi * t))
        tube(wood, hang, lambda i, a: 0.022, 6, (1, 1.5))
    export(name, wood.build("Wood"), leaves.build("Leaves"), solid.build("Trunk-colonly"))


def palm(name, seed, stems):
    """Touceira de açaí: estipes finos e copas de folhas longas em pena."""
    rng = random.Random(seed)
    wood, leaves, solid = MeshBuilder(), MeshBuilder(), MeshBuilder()
    for k in range(stems):
        angle = 2 * math.pi * k / stems + rng.uniform(-0.4, 0.4)
        base = Vector((math.cos(angle), math.sin(angle), 0)) * rng.uniform(0.22, 0.38)
        lean = Vector((math.cos(angle), math.sin(angle), 0)) * rng.uniform(0.5, 1.3)
        height = rng.uniform(6.0, 9.5)
        path = [base + lean * (i / 14) ** 1.7 + UP * (height * i / 14 - 0.15) for i in range(15)]
        tube(wood, path, lambda i, a: 0.075 - 0.025 * i / 14 + 0.05 * max(0, 1 - i / 1.5), 12, (1, 0.6))
        tube(solid, [path[0], path[4], path[9], path[14]], lambda i, a: 0.08, 8)
        crown = path[-1]
        count = rng.randint(10, 12)
        for f in range(count):
            turn = 2 * math.pi * f / count + rng.uniform(-0.2, 0.2)
            out = Vector((math.cos(turn), math.sin(turn), 0))
            across = Vector((-out.y, out.x, 0))
            length, lift = rng.uniform(2.0, 2.7), rng.uniform(0.25, 1.15)
            shade = rng.uniform(0.8, 1.1)
            rows = []
            for i in range(9):
                t = i / 8
                center = crown + out * length * t * (1 - 0.12 * t) + UP * (lift * t - (0.75 + lift) * 1.25 * t**2)
                # As duas metades caem em V a partir da nervura.
                fall = UP * -0.16 * math.sin(math.pi * min(1, t + 0.15))
                normal = (UP + out * t * 0.8).normalized()
                rows.append([leaves.add(center + across * x + fall * abs(x) * 2.4, (0.5 + x / 0.84, t), normal, (shade, shade, shade * 0.9)) for x in (-0.42, 0, 0.42)])
            for a, b in zip(rows, rows[1:]):
                for i in range(2):
                    leaves.faces.append((a[i], a[i + 1], b[i + 1], b[i]))
    export(name, wood.build("Wood"), leaves.build("Leaves"), solid.build("Trunk-colonly"))


def stone_block(builder, low, high, rng):
    """Pedra lavrada à mão: cantos gastos, faces tortas e musgo em cima."""
    center, half = (low + high) / 2, (high - low) / 2
    seed = Vector((rng.uniform(0, 99), rng.uniform(0, 99), rng.uniform(0, 99)))
    round_edge = min(half) * rng.uniform(0.35, 0.6)
    tone = rng.uniform(0.75, 1.1)
    cuts = 5
    for axis in range(3):
        for sign in (-1, 1):
            u_axis, v_axis = (axis + 1) % 3, (axis + 2) % 3
            ids = []
            for i in range(cuts + 1):
                for j in range(cuts + 1):
                    point = Vector()
                    point[axis] = half[axis] * sign
                    point[u_axis] = half[u_axis] * (2 * i / cuts - 1)
                    point[v_axis] = half[v_axis] * (2 * j / cuts - 1)
                    # Arredonda os cantos e irregulariza a superfície.
                    core = Vector([max(-(h - round_edge), min(h - round_edge, p)) for p, h in zip(point, half)])
                    outward = (point - core).normalized()
                    bump = noise.noise(point * 7 + seed) * 0.010 + noise.noise(point * 22 + seed) * 0.004 - 0.004
                    point = core + outward * (round_edge + bump)
                    world = center + point
                    moss = max(0.0, noise.noise(world * 2.1) + 0.12) * 2.2 * max(0.15, outward.z)
                    moss = min(1.0, moss + max(0.0, 0.25 - world.z) * 0.9)
                    grey, green = Vector((1, 0.98, 0.94)) * tone, Vector((0.42, 0.56, 0.22))
                    ids.append(builder.add(world, (0, 0), outward, tuple(grey.lerp(green, moss * 0.75))))
            for i in range(cuts):
                for j in range(cuts):
                    a = i * (cuts + 1) + j
                    face = (ids[a], ids[a + cuts + 1], ids[a + cuts + 2], ids[a + 1])
                    builder.faces.append(face if sign > 0 else face[::-1])


def stairs(name, seed, steps=6, rise=0.18, run=0.32, width=2.0, landing=2.0):
    """Escada de pedras assentadas. Sobe na direção -Z do Godot (+Y aqui)."""
    rng = random.Random(seed)
    stones, parts = MeshBuilder(), []
    back = run * (steps - 1) + landing
    for level in range(steps):
        front, y = run * level, run * level
        while y < back - 0.05:
            depth = run + 0.06 if y == front else rng.uniform(0.38, 0.62)
            if back - (y + depth) < 0.25:
                depth = back - y
            x = -width / 2
            while x < width / 2 - 0.05:
                size = rng.uniform(0.42, 0.85)
                if width / 2 - (x + size) < 0.32:
                    size = width / 2 - x
                stone_block(stones, Vector((x + 0.006, y + 0.006, rise * level)), Vector((x + size - 0.006, y + depth - 0.006, rise * (level + 1) + 0.004)), rng)
                x += size
            y += depth
        solid = MeshBuilder()
        corners = [solid.add((x, y, z)) for z in (0, rise * (level + 1)) for y in (front, back) for x in (-width / 2, width / 2)]
        solid.faces = [tuple(corners[i] for i in f) for f in ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5))]
        parts.append(solid.build(f"Step{level + 1}-convcolonly"))
    export(name, stones.build("Stones"), *parts)


def export(name, *objects):
    bpy.ops.object.select_all(action="DESELECT")
    for item in objects:
        item.select_set(True)
    path = os.path.join(OUTPUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="NONE")
    faces = sum(len(p.vertices) - 2 for o in objects if "col" not in o.name for p in o.data.polygons)
    print(f"MODELO {name}: {faces} triangulos, {os.path.getsize(path) // 1024} KB")
    for item in objects:
        bpy.data.objects.remove(item)


# Só ao executar este arquivo: build_forest_models.py importa as funções acima.
if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    broadleaf("emergent_tree", 3, height=19, radius=0.46, fork=12.5, crown=3.6, cards=620, buttress=(2.6, 1.0, 6), vines=4)
    broadleaf("canopy_tree", 8, height=11, radius=0.25, fork=5.6, crown=2.6, cards=420, buttress=(0.9, 0.28, 5), vines=1)
    palm("acai_palm", 5, stems=5)
    stairs("stone_stairs", 2)
