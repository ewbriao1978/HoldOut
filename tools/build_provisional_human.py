"""Gera o personagem humano provisório (malha, texturas, esqueleto e animações).

Uso, na pasta do projeto:
    blender --background --python tools/build_provisional_human.py

O personagem olha para -Y no Blender, que vira +Z no Godot.
Os ossos usam os nomes do SkeletonProfileHumanoid do Godot, para que o
modelo definitivo possa reaproveitar as animações.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.abspath("tools"))
import human_textures  # noqa: E402

OUTPUT = os.path.abspath("assets/models/player/provisional_human.glb")
FPS = 30

# Velocidades para as quais as passadas foram desenhadas (m/s).
WALK_SPEED = 1.5
RUN_SPEED = 4.5
CROUCH_SPEED = 1.0
CRAWL_SPEED = 0.45
# Duração exata em quadros, para o ciclo fechar sem salto.
WALK_PERIOD = 26 / FPS
RUN_PERIOD = 20 / FPS
CROUCH_PERIOD = 28 / FPS
CRAWL_PERIOD = 26 / FPS
# Agachamento antes do pulo e tempo no ar em um pulo de 0,5 m (s).
JUMP_WINDUP = 0.1
JUMP_FLIGHT = 0.64

HIP_Z, KNEE_Z, ANKLE_Z = 0.93, 0.50, 0.09
SHOULDER_Z = 1.44
# Altura do centro do crânio. Baixar este valor encurta o pescoço.
HEAD_Z = 1.64
# Proporção: quanto encurtar as pernas (m) e a escala que devolve a altura.
# As medidas da malha abaixo são as originais; proportion() as converte.
LEG_CUT = 0.06
BODY_SCALE = 1.73 / (1.73 - LEG_CUT)


def proportion(point):
    """Encurta as pernas entre a bota e o quadril e reescala o corpo."""
    x, y, z = point
    z -= LEG_CUT * min(1.0, max(0.0, (z - 0.20) / (0.90 - 0.20)))
    return Vector((x, y, z)) * BODY_SCALE


# nome: (início, fim, pai)
BONES = {
    "Hips": ((0, 0, 0.96), (0, 0, 1.06), None),
    "Spine": ((0, 0, 1.06), (0, 0, 1.18), "Hips"),
    "Chest": ((0, 0, 1.18), (0, 0, 1.30), "Spine"),
    "UpperChest": ((0, 0, 1.30), (0, 0, 1.47), "Chest"),
    "Neck": ((0, 0, 1.47), (0, -0.01, 1.525), "UpperChest"),
    "Head": ((0, -0.01, 1.525), (0, -0.01, 1.74), "Neck"),
}
for _side, _s in (("Left", 1), ("Right", -1)):
    BONES.update({
        _side + "Shoulder": ((0.03 * _s, 0, 1.43), (0.17 * _s, 0, SHOULDER_Z), "UpperChest"),
        _side + "UpperArm": ((0.17 * _s, 0, SHOULDER_Z), (0.45 * _s, 0, SHOULDER_Z), _side + "Shoulder"),
        _side + "LowerArm": ((0.45 * _s, 0, SHOULDER_Z), (0.70 * _s, 0, SHOULDER_Z), _side + "UpperArm"),
        _side + "Hand": ((0.70 * _s, 0, SHOULDER_Z), (0.785 * _s, 0, SHOULDER_Z - 0.002), _side + "LowerArm"),
        # Um par de ossos dobra os quatro dedos juntos.
        _side + "MiddleProximal": ((0.785 * _s, 0, SHOULDER_Z - 0.002), (0.827 * _s, 0, SHOULDER_Z - 0.005), _side + "Hand"),
        _side + "MiddleIntermediate": ((0.827 * _s, 0, SHOULDER_Z - 0.005), (0.875 * _s, 0, SHOULDER_Z - 0.010), _side + "MiddleProximal"),
        _side + "UpperLeg": ((0.095 * _s, 0, HIP_Z), (0.095 * _s, 0, KNEE_Z), "Hips"),
        _side + "LowerLeg": ((0.095 * _s, 0, KNEE_Z), (0.095 * _s, 0, ANKLE_Z), _side + "UpperLeg"),
        _side + "Foot": ((0.095 * _s, 0, ANKLE_Z), (0.095 * _s, -0.12, 0.03), _side + "LowerLeg"),
        _side + "Toes": ((0.095 * _s, -0.12, 0.03), (0.095 * _s, -0.19, 0.03), _side + "Foot"),
    })

BONES = {name: (proportion(head), proportion(tail), parent) for name, (head, tail, parent) in BONES.items()}
# A animação usa as pernas já encurtadas.
HIP_Z, KNEE_Z, ANKLE_Z = (proportion((0, 0, z)).z for z in (HIP_Z, KNEE_Z, ANKLE_Z))
THIGH, SHIN = HIP_Z - KNEE_Z, KNEE_Z - ANKLE_Z


# --- Malha -----------------------------------------------------------------

def add_limb(bm, *blobs, segments=20):
    """Une elipsoides (centro, raio, centro, raio...) por um envoltório convexo."""
    verts = []
    for center, radii in zip(blobs[::2], blobs[1::2]):
        radii = (radii,) * 3 if isinstance(radii, (int, float)) else radii
        matrix = Matrix.Translation(center) @ Matrix.Diagonal((*radii, 1.0))
        verts += bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=segments * 3 // 5, radius=1.0, matrix=matrix)["verts"]
    hull = bmesh.ops.convex_hull(bm, input=verts)
    inside = [g for g in hull["geom_interior"] + hull["geom_unused"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.delete(bm, geom=list(set(inside)), context="VERTS")


def build_body():
    bm = bmesh.new()
    # Tronco, com a barra da camisa solta sobre a calça
    add_limb(bm, (0, 0.005, 0.95), (0.165, 0.115, 0.10), (0, 0, 1.12), (0.150, 0.104, 0.08))
    add_limb(bm, (0, 0, 1.12), (0.150, 0.104, 0.08), (0, 0, 1.33), (0.176, 0.120, 0.12))
    add_limb(bm, (0, 0.004, 0.895), (0.194, 0.136, 0.012), (0, 0, 1.06), (0.162, 0.114, 0.05))
    add_limb(bm, (-0.13, 0.005, 1.41), 0.069, (0.13, 0.005, 1.41), 0.069)
    # Pescoço e trapézio
    add_limb(bm, (0, 0.012, 1.42), (0.085, 0.07, 0.06), (0, 0.004, 1.54), (0.061, 0.064, 0.04))
    for s in (1, -1):
        add_limb(bm, (0.025 * s, 0.022, 1.495), (0.045, 0.045, 0.03), (0.15 * s, 0.012, 1.437), (0.05, 0.055, 0.045))
    # Crânio, mandíbula, testa e nariz
    add_limb(bm, (0, 0.005, HEAD_Z), (0.076, 0.094, 0.088), (0, -0.030, HEAD_Z - 0.090), (0.052, 0.058, 0.036))
    add_limb(bm, (-0.034, -0.074, HEAD_Z + 0.014), 0.012, (0.034, -0.074, HEAD_Z + 0.014), 0.012)
    add_limb(bm, (0, -0.090, HEAD_Z - 0.006), (0.009, 0.011, 0.012), (0, -0.107, HEAD_Z - 0.043), (0.016, 0.015, 0.012))
    for s in (1, -1):
        add_limb(bm, (0.050 * s, -0.052, HEAD_Z - 0.026), 0.018, (0.058 * s, -0.020, HEAD_Z - 0.020), 0.016)
        add_limb(bm, (0.077 * s, 0.005, HEAD_Z - 0.010), (0.010, 0.019, 0.026), (0.077 * s, 0.003, HEAD_Z - 0.040), (0.008, 0.012, 0.015))
        # Braço, com a manga curta da polo e o punho de malha
        add_limb(bm, (0.17 * s, 0, 1.435), 0.069, (0.30 * s, 0, 1.44), 0.060)
        add_limb(bm, (0.300 * s, 0, 1.44), (0.014, 0.0605, 0.0605), (0.328 * s, 0, 1.44), (0.012, 0.0600, 0.0600))
        add_limb(bm, (0.29 * s, 0, 1.44), 0.049, (0.37 * s, 0, 1.44), 0.0475)
        add_limb(bm, (0.37 * s, 0, 1.44), 0.0475, (0.45 * s, 0, 1.44), 0.041)
        add_limb(bm, (0.44 * s, 0, 1.44), 0.041, (0.53 * s, 0, 1.44), 0.044)
        add_limb(bm, (0.53 * s, 0, 1.44), 0.044, (0.69 * s, 0, 1.44), 0.029)
        # Mão
        add_limb(bm, (0.71 * s, 0, 1.44), (0.03, 0.031, 0.019), (0.775 * s, 0, 1.438), (0.022, 0.042, 0.016))
        for finger, (y, tip) in enumerate(((-0.031, 0.858), (-0.0105, 0.870), (0.0105, 0.864), (0.031, 0.846))):
            add_limb(bm, (0.782 * s, y * 0.95, 1.438), 0.0105, (0.826 * s, y, 1.436), 0.0098)
            add_limb(bm, (0.826 * s, y, 1.436), 0.0098, (tip * s, y * 0.95, 1.430), 0.0082)
        add_limb(bm, (0.725 * s, -0.026, 1.434), 0.016, (0.765 * s, -0.053, 1.424), 0.0115)
        add_limb(bm, (0.765 * s, -0.053, 1.424), 0.0115, (0.800 * s, -0.060, 1.414), 0.0095)
        # Perna
        add_limb(bm, (0.092 * s, 0.005, 0.90), (0.090, 0.098, 0.09), (0.095 * s, 0, 0.52), (0.060, 0.064, 0.05))
        add_limb(bm, (0.095 * s, 0, 0.52), (0.060, 0.064, 0.05), (0.095 * s, 0.012, 0.36), (0.059, 0.066, 0.06))
        add_limb(bm, (0.095 * s, 0.012, 0.36), (0.059, 0.066, 0.06), (0.095 * s, 0.005, 0.13), (0.049, 0.053, 0.04))
        # Bota
        add_limb(bm, (0.095 * s, 0.005, 0.20), (0.055, 0.059, 0.02), (0.095 * s, 0.012, 0.05), (0.047, 0.062, 0.05))
        add_limb(bm, (0.095 * s, 0.02, 0.040), (0.045, 0.055, 0.040), (0.100 * s, -0.125, 0.034), (0.050, 0.068, 0.034))
    mesh = bpy.data.meshes.new("Body")
    bm.to_mesh(mesh)
    bm.free()
    body = bpy.data.objects.new("Body", mesh)
    bpy.context.collection.objects.link(body)
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    for kind, settings in (
        ("REMESH", {"mode": "VOXEL", "voxel_size": 0.006}),
        ("SMOOTH", {"factor": 0.5, "iterations": 4}),
        ("DECIMATE", {"ratio": 0.15}),
    ):
        modifier = body.modifiers.new(kind, kind)
        for key, value in settings.items():
            setattr(modifier, key, value)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    return body


def material(name, color, roughness=0.85):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    return mat


def cut_clothes(body):
    """Cria arestas retas nas divisas das roupas, para a cor não serrilhar."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    cuts = [((0, 0, z), (0, 0, 1)) for z in (0.19, 0.882, 1.487)]
    cuts += [((x, 0, 0), (1, 0, 0)) for x in (-0.341, -0.064, 0.064, 0.341)]
    for point, normal in cuts:
        geometry = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geometry, dist=0.0005, plane_co=point, plane_no=normal)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(body.data)
    bm.free()


# Cores aproximadas, vistas só no Blender. A pintura fica em human_textures.py.
PALETTE = {
    "Skin": (0.44, 0.25, 0.165),
    "Hair": (0.045, 0.028, 0.018),
    "Beard": (0.085, 0.060, 0.045),
    "Lips": (0.30, 0.13, 0.10),
    "EyeWhite": (0.62, 0.58, 0.53),
    "EyeDark": (0.03, 0.018, 0.012),
    "Shirt": (0.26, 0.26, 0.26),
    "ShirtTrim": (0.24, 0.24, 0.24),
    "Trousers": (0.05, 0.08, 0.16),
    "Button": (0.02, 0.02, 0.02),
    "Boots": (0.075, 0.042, 0.024),
    "Dark": (0.02, 0.018, 0.016),
}


def paint(body):
    names = ["Skin", "Shirt", "Trousers", "Boots"]
    for name in names:
        body.data.materials.append(material(name, PALETTE[name]))
    for polygon in body.data.polygons:
        x, _, z = polygon.center
        x = abs(x)
        if x > 0.341 or z > 1.545 or (z > 1.487 and x < 0.064):
            slot = "Skin"
        elif z > 0.882:
            slot = "Shirt"
        elif z > 0.19:
            slot = "Trousers"
        else:
            slot = "Boots"
        polygon.material_index = names.index(slot)
        polygon.use_smooth = True


def single_material(item):
    """Com a cor na textura, um material basta: o Godot desenha de uma vez."""
    item.data.materials.clear()
    item.data.materials.append(material(item.name, (1, 1, 1)))
    for polygon in item.data.polygons:
        polygon.material_index = 0


def detail_parts():
    """Peças rígidas: (osso, cor, centro, raio, centro, raio...)."""
    h = HEAD_Z
    parts = [
        # Cabelo penteado para trás
        ("Head", "Hair", (0, 0.016, h + 0.022), (0.081, 0.098, 0.080), (0, 0.030, h + 0.014), (0.080, 0.090, 0.076)),
        ("Head", "Hair", (0, 0.055, h - 0.022), (0.066, 0.046, 0.045), (0, 0.045, h - 0.050), (0.056, 0.036, 0.022)),
        # Barba curta
        ("Head", "Beard", (0, -0.074, h - 0.100), (0.030, 0.019, 0.020), (0, -0.045, h - 0.116), (0.036, 0.034, 0.014)),
        ("Head", "Lips", (-0.014, -0.0885, h - 0.0725), (0.006, 0.006, 0.0040), (0.014, -0.0885, h - 0.0725), (0.006, 0.006, 0.0040)),
        # Relógio, no pulso esquerdo
        ("LeftLowerArm", "Dark", (0.655, 0, 1.44), (0.009, 0.0335, 0.0335), (0.668, 0, 1.44), (0.009, 0.033, 0.033)),
        ("LeftLowerArm", "EyeWhite", (0.6615, 0, 1.472), (0.012, 0.014, 0.004), (0.6615, 0, 1.473), (0.012, 0.014, 0.004)),
    ]
    for i, x in enumerate((-0.040, -0.021, 0.0, 0.021, 0.040)):
        lift = 0.010 - abs(x) * 0.28
        parts.append(("Head", "Hair", (x * 0.9 + 0.006, -0.052, h + 0.062 + lift), (0.019, 0.020, 0.012),
                      (x * 1.15, 0.050, h + 0.078 + lift), (0.021, 0.034, 0.012)))
    for s in (1, -1):
        parts += [
            ("Head", "Hair", (0.071 * s, -0.008, h + 0.012), (0.009, 0.018, 0.022), (0.071 * s, -0.010, h - 0.018), (0.008, 0.012, 0.014)),
            ("Head", "Beard", (0.070 * s, -0.010, h - 0.030), (0.008, 0.013, 0.018), (0.056 * s, -0.030, h - 0.078), (0.013, 0.022, 0.022)),
            ("Head", "Beard", (0.056 * s, -0.030, h - 0.078), (0.013, 0.022, 0.022), (0.018 * s, -0.074, h - 0.098), (0.022, 0.019, 0.021)),
            ("Head", "Beard", (0.006 * s, -0.095, h - 0.060), (0.009, 0.008, 0.006), (0.030 * s, -0.080, h - 0.070), (0.007, 0.010, 0.007)),
            ("Head", "Beard", (0.032 * s, -0.076, h - 0.070), (0.007, 0.011, 0.008), (0.030 * s, -0.074, h - 0.092), (0.010, 0.013, 0.010)),
            # Olhos fundos, com pálpebra e sobrancelha
            ("Head", "EyeWhite", (0.030 * s, -0.0775, h - 0.007), (0.0118, 0.007, 0.0060), (0.030 * s, -0.0775, h - 0.007), (0.0118, 0.007, 0.0060)),
            ("Head", "EyeDark", (0.030 * s, -0.0818, h - 0.007), (0.0050, 0.004, 0.0054), (0.030 * s, -0.0818, h - 0.007), (0.0050, 0.004, 0.0054)),
            ("Head", "Skin", (0.021 * s, -0.0785, h - 0.0005), (0.006, 0.0085, 0.0042), (0.039 * s, -0.0745, h - 0.0015), (0.006, 0.0085, 0.0042)),
            ("Head", "Hair", (0.017 * s, -0.086, h + 0.014), (0.006, 0.005, 0.0045), (0.046 * s, -0.076, h + 0.017), (0.006, 0.005, 0.0035)),
            # Gola
            # Aba da gola: do pescoço até a ponta, caída sobre a pala.
            ("UpperChest", "ShirtTrim", (0.018 * s, -0.080, 1.466), (0.006, 0.005, 0.006), (0.052 * s, -0.096, 1.408), (0.005, 0.004, 0.005),
             (0.074 * s, -0.040, 1.462), (0.006, 0.008, 0.008), (0.070 * s, -0.026, 1.505), (0.006, 0.010, 0.010), (0.044 * s, -0.064, 1.480), (0.006, 0.006, 0.006)),
            ("UpperChest", "ShirtTrim", (0.072 * s, -0.030, 1.496), (0.007, 0.014, 0.019), (0.074 * s, 0.040, 1.503), (0.009, 0.016, 0.022)),
            ("UpperChest", "ShirtTrim", (0.074 * s, 0.040, 1.503), (0.009, 0.016, 0.022), (0.040 * s, 0.083, 1.500), (0.016, 0.009, 0.024)),
            ("UpperChest", "ShirtTrim", (0.040 * s, 0.083, 1.500), (0.016, 0.009, 0.024), (0, 0.089, 1.498), (0.010, 0.008, 0.024)),
        ]
    # A polo tem só dois botões, no alto
    for z, y in ((1.418, -0.100), (1.365, -0.1175)):
        parts.append(("UpperChest", "Button", (0, y, z), (0.0055, 0.003, 0.0055), (0, y, z), (0.0055, 0.003, 0.0055)))
    return parts


def build_details():
    """Cabelo, barba, olhos, gola, botões e relógio, presos a um só osso cada."""
    verts, faces, colors, names, bones = [], [], [], [], []
    for bone, color, *blobs in detail_parts():
        if color not in names:
            names.append(color)
        # Cada peça é montada à parte: unir peças em um só bmesh muda a
        # ordem dos vértices e prenderia alguns ao osso errado.
        part = bmesh.new()
        add_limb(part, *blobs, segments=14)
        part.verts.index_update()
        start = len(verts)
        verts += [v.co.copy() for v in part.verts]
        faces += [[start + v.index for v in f.verts] for f in part.faces]
        colors += [names.index(color)] * len(part.faces)
        bones += [bone] * len(part.verts)
        part.free()
    mesh = bpy.data.meshes.new("Details")
    mesh.from_pydata(verts, [], faces)
    for polygon, color in zip(mesh.polygons, colors):
        polygon.material_index = color
        polygon.use_smooth = True
    for name in names:
        shine = 0.4 if name.startswith("Eye") else 0.85
        mesh.materials.append(material(name + ".Detail", PALETTE[name], shine))
    details = bpy.data.objects.new("Details", mesh)
    bpy.context.collection.objects.link(details)
    for bone in sorted(set(bones)):
        group = details.vertex_groups.new(name=bone)
        group.add([i for i, owner in enumerate(bones) if owner == bone], 1.0, "REPLACE")
    return details


# --- Esqueleto -------------------------------------------------------------

def build_armature():
    data = bpy.data.armatures.new("Skeleton")
    armature = bpy.data.objects.new("Skeleton", data)
    bpy.context.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent) in BONES.items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for bone in armature.pose.bones:
        bone.rotation_mode = "QUATERNION"
    return armature


def bind(body, details, armature):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    armature.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    loose = sum(1 for v in body.data.vertices if sum(g.weight for g in v.groups) < 0.01)
    if loose:
        raise RuntimeError(f"{loose} vértices sem peso no esqueleto")
    details.parent = armature
    details.modifiers.new("Armature", "ARMATURE").object = armature


# --- Animação --------------------------------------------------------------
# As rotações usam os eixos do corpo em repouso: X negativo leva a perna
# para a frente; a inclinação do tronco para a frente é X positivo.

def rot(x=0.0, y=0.0, z=0.0):
    return Euler([math.radians(a) for a in (x, y, z)], "XYZ").to_matrix()


def leg_pose(hip_y, hip_z, foot_y, foot_z, pitch):
    """Cinemática inversa: leva o tornozelo a (foot_y, foot_z).

    pitch é a inclinação do pé no mundo (positivo abaixa a ponta).
    """
    dy, dz = foot_y - hip_y, foot_z - hip_z
    dist = min(math.hypot(dy, dz), (THIGH + SHIN) * 0.998)
    aim = math.degrees(math.atan2(dy, -dz))
    at_hip = math.degrees(math.acos((THIGH**2 + dist**2 - SHIN**2) / (2 * THIGH * dist)))
    knee = 180 - math.degrees(math.acos((THIGH**2 + SHIN**2 - dist**2) / (2 * THIGH * SHIN)))
    thigh = aim - at_hip
    return thigh, knee, pitch - thigh - knee


def smooth(t):
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def foot_path(phase, front, back, duty, lift, toe_off, heel_rise, strike):
    """Trajetória do tornozelo. No apoio, o pé recua em velocidade constante."""
    if phase < duty:
        t = phase / duty
        y = mix(front, back, t)
        land = max(0.0, 1 - t / 0.18)
        push = smooth(max(0.0, (t - 0.55) / 0.45))
        return y, ANKLE_Z + 0.02 * land + heel_rise * push, strike * land + toe_off * push
    t = (phase - duty) / (1 - duty)
    y = mix(back, front, smooth(t))
    z = mix(ANKLE_Z + heel_rise, ANKLE_Z + 0.02, smooth(t)) + lift * math.sin(math.pi * t) ** 1.3
    return y, z, mix(toe_off, strike, smooth(min(1.0, t * 1.15)))


def arm(pose, side, swing, elbow, lower=78.0, inward=14.0, wrist=6.0, reach=0.0, curl=22.0):
    """Posiciona um braço, do ombro aos dedos. Ângulos em graus.

    swing: braço para trás (positivo) ou para a frente (negativo)
    elbow: dobra do cotovelo
    lower: quanto o braço desce a partir da horizontal
    inward: giro que leva o antebraço para a frente do corpo
    wrist: dobra do punho; reach: avanço do ombro; curl: dobra dos dedos
    """
    s = 1 if side == "Left" else -1
    pose[side + "Shoulder"] = rot(z=-reach * s) @ rot(y=7 * s)
    pose[side + "UpperArm"] = rot(x=swing) @ rot(y=(lower - 5) * s) @ rot(x=inward)
    pose[side + "LowerArm"] = rot(z=-elbow * s)
    pose[side + "Hand"] = rot(y=wrist * s)
    pose[side + "MiddleProximal"] = rot(y=curl * s)
    pose[side + "MiddleIntermediate"] = rot(y=curl * 1.35 * s)


def swinging_arm(pose, side, phase, style):
    """Braço em movimento, como uma corrente puxada pelo ombro.

    O ombro lidera; braço, cotovelo e punho o seguem com atraso crescente.
    O cotovelo fecha quando o braço avança e abre quando ele recua.
    """
    if side == "Right":
        phase += 0.5

    def forward(lag):
        """0 com o braço todo atrás, 1 com o braço todo à frente."""
        return (1 - math.cos(2 * math.pi * (phase - lag))) / 2

    upper = forward(0.03)
    arm(pose, side,
        swing=mix(style["back"], -style["front"], upper),
        elbow=mix(style["elbow_back"], style["elbow_front"], forward(0.09)),
        lower=mix(style["lower_back"], style["lower_front"], upper),
        inward=mix(style["inward_back"], style["inward_front"], forward(0.06)),
        wrist=mix(style["wrist_back"], style["wrist_front"], forward(0.17)),
        reach=mix(-style["reach"], style["reach"], forward(0.0)),
        curl=style["curl"])


# Andando, o braço fica quase reto e o cotovelo dobra pouco.
WALK_ARMS = {
    "back": 21, "front": 15, "elbow_back": 9, "elbow_front": 33, "lower_back": 77, "lower_front": 80,
    "inward_back": 6, "inward_front": 17, "wrist_back": 12, "wrist_front": -4, "reach": 5, "curl": 24,
}
# Correndo, o cotovelo fica perto de 90 graus e a mão vai do quadril ao peito.
RUN_ARMS = {
    "back": 50, "front": 20, "elbow_back": 80, "elbow_front": 106, "lower_back": 68, "lower_front": 77,
    "inward_back": 8, "inward_front": 34, "wrist_back": 10, "wrist_front": -6, "reach": 9, "curl": 52,
}


# Agachado, os braços ficam dobrados à frente, prontos para se apoiar.
CROUCH_ARMS = {
    "back": 2, "front": 34, "elbow_back": 48, "elbow_front": 66, "lower_back": 74, "lower_front": 76,
    "inward_back": 14, "inward_front": 24, "wrist_back": 8, "wrist_front": -4, "reach": 4, "curl": 30,
}


def legs(pose, hips, targets):
    for side, (y, z, pitch) in targets.items():
        thigh, knee, foot = leg_pose(hips.y, HIP_Z + hips.z, y, z, pitch - pose["_lean"])
        pose[side + "UpperLeg"] = rot(x=thigh)
        pose[side + "LowerLeg"] = rot(x=knee)
        pose[side + "Foot"] = rot(x=foot)
    pose["_hips"] = hips


def gait(period, speed, front, duty, lift, toe_off, heel_rise, strike, drop, bob, lean, arms, twist):
    """Cria uma função de pose para caminhada ou corrida."""
    back = front + speed * duty * period

    def pose_at(phase):
        pose = {"_lean": 0.0}
        hips = Vector((0, 0, -drop + bob * math.cos(4 * math.pi * (phase - duty / 2))))
        targets = {
            "Left": foot_path(phase, front, back, duty, lift, toe_off, heel_rise, strike),
            "Right": foot_path((phase + 0.5) % 1, front, back, duty, lift, toe_off, heel_rise, strike),
        }
        legs(pose, hips, targets)
        wave = math.cos(2 * math.pi * phase)
        pose["Hips"] = rot(z=-twist * 0.5 * wave)
        pose["Spine"] = rot(x=lean * 0.4, z=twist * 0.6 * wave)
        pose["Chest"] = rot(x=lean * 0.3, z=twist * 0.5 * wave)
        pose["UpperChest"] = rot(x=lean * 0.3, z=twist * 0.4 * wave)
        pose["Neck"] = rot(x=-lean * 0.4, z=-twist * 0.5 * wave)
        pose["Head"] = rot(x=-lean * 0.4, z=-twist * 0.5 * wave)
        for side in ("Left", "Right"):
            swinging_arm(pose, side, phase, arms)
        return pose

    return pose_at


def standing(drop=0.007, lean=0.0, breath=0.0, swing=0.0, elbow=17.0, foot_z=ANKLE_Z, pitch=0.0, head=0.0, spread=79.0,
             foot_y=(-0.01, 0.03)):
    """Pose com o tronco ereto. foot_z e pitch aceitam um valor ou (esquerdo, direito)."""
    foot_z = foot_z if isinstance(foot_z, tuple) else (foot_z, foot_z)
    pitch = pitch if isinstance(pitch, tuple) else (pitch, pitch)
    pose = {"_lean": 0.0}
    legs(pose, Vector((0, 0, -drop)), {
        "Left": (foot_y[0], foot_z[0], pitch[0]), "Right": (foot_y[1], foot_z[1], pitch[1])})
    pose["Spine"] = rot(x=lean * 0.4)
    pose["Chest"] = rot(x=lean * 0.35 - breath)
    pose["UpperChest"] = rot(x=lean * 0.25 - breath)
    pose["Neck"] = rot(x=-lean * 0.3 + breath + head * 0.5)
    pose["Head"] = rot(x=-lean * 0.3 + breath + head * 0.5)
    # Uma leve diferença entre os lados evita a aparência de boneco.
    arm(pose, "Left", swing - 2, elbow + 3, spread - breath * 0.5, inward=20, reach=breath * 0.6)
    arm(pose, "Right", swing + 2, elbow - 2, spread - breath * 0.5, inward=15, reach=breath * 0.6, curl=28)
    return pose


def tilted(pose, angle):
    """Inclina a bacia para a frente, sem mover as pernas nem o olhar."""
    pose["Hips"] = rot(x=angle) @ pose.get("Hips", Matrix.Identity(3))
    for bone, share in (("LeftUpperLeg", 1), ("RightUpperLeg", 1), ("Neck", 0.5), ("Head", 0.5)):
        pose[bone] = rot(x=-angle * share) @ pose[bone]
    return pose


# --- Posturas no chão ------------------------------------------------------
# De bruços, mãos e pés são levados a pontos do chão, em três dimensões.

def turn(rest_a, rest_b, a, b):
    """Rotação que leva os eixos perpendiculares rest_a, rest_b a a, b."""
    rest = Matrix((rest_a, rest_b, rest_a.cross(rest_b))).transposed()
    return Matrix((a, b, a.cross(b))).transposed() @ rest.inverted()


def world(pose, name):
    """Rotação e posição de um osso, somando as dos pais."""
    head, _, parent = BONES[name]
    if parent is None:
        return pose.get(name, Matrix.Identity(3)), head + pose["_hips"]
    rotation, position = world(pose, parent)
    return rotation @ pose.get(name, Matrix.Identity(3)), position + rotation @ (head - BONES[parent][0])


def reach(pose, upper, lower, end, target, pole, rest_axis, rest_hinge, sign):
    """Dobra um membro até o alvo, com a junta apontada para pole."""
    parent = world(pose, BONES[upper][2])[0]
    root = world(pose, upper)[1]
    first = (BONES[lower][0] - BONES[upper][0]).length
    second = (BONES[end][0] - BONES[lower][0]).length
    axis = (target - root).normalized()
    distance = min((first + second) * 0.995, max(abs(first - second) + 0.02, (target - root).length))
    side = (pole - axis * pole.dot(axis)).normalized()
    cosine = (first**2 + distance**2 - second**2) / (2 * first * distance)
    a = axis * cosine + side * math.sqrt(max(0.0, 1 - cosine**2))
    b = (axis * distance - a * first).normalized()
    hinge = a.cross(b).normalized() * sign
    upper_world, lower_world = turn(rest_axis, rest_hinge, a, hinge), turn(rest_axis, rest_hinge, b, hinge)
    pose[upper] = parent.inverted() @ upper_world
    pose[lower] = upper_world.inverted() @ lower_world
    return lower_world


def on_ground(hips_y, hips_z, tilt, arch, look, hands, feet, sway=0.0, knee_pole=(1, 0, 0.1), elbow_pole=(1, 0.3, -0.1), point=62):
    """Corpo apoiado no chão. hands e feet: (x, y, z) do lado esquerdo e do direito."""
    pose = {"_hips": Vector((0, hips_y, hips_z)) - BONES["Hips"][0]}
    pose["Hips"] = rot(z=sway) @ rot(x=tilt)
    pose["Spine"] = rot(x=-arch * 0.3, y=sway * 0.8)
    pose["Chest"] = rot(x=-arch * 0.35, y=sway * 0.8)
    pose["UpperChest"] = rot(x=-arch * 0.35, y=sway * 0.6)
    pose["Neck"] = rot(x=-look * 0.4, y=-sway * 0.6)
    pose["Head"] = rot(x=-look * 0.6, y=-sway * 0.6)
    for side, s, hand, foot in (("Left", 1, hands[0], feet[0]), ("Right", -1, hands[1], feet[1])):
        outward = lambda v: Vector((v[0] * s, v[1], v[2]))
        forearm = reach(pose, side + "UpperArm", side + "LowerArm", side + "Hand", outward(hand), outward(elbow_pole),
                        Vector((s, 0, 0)), Vector((0, 0, 1)), -s)
        # Palma no chão, dedos para a frente.
        flat = turn(Vector((s, 0, 0)), Vector((0, 0, 1)), Vector((0, -1, 0)), Vector((0, 0, 1)))
        pose[side + "Hand"] = forearm.inverted() @ flat
        pose[side + "MiddleProximal"] = rot(y=6 * s)
        pose[side + "MiddleIntermediate"] = rot(y=8 * s)
        reach(pose, side + "UpperLeg", side + "LowerLeg", side + "Foot", outward(foot), outward(knee_pole),
              Vector((0, 0, -1)), Vector((1, 0, 0)), 1)
        pose[side + "Foot"] = rot(x=point)
    return pose


def forearm_down(pose, side, elbow, hand, curl=34):
    """Apoia o antebraço: leva o cotovelo ao ponto do chão e deita o antebraço."""
    s = 1 if side == "Left" else -1
    upper, lower = side + "UpperArm", side + "LowerArm"
    parent = world(pose, side + "Shoulder")[0]
    root = world(pose, upper)[1]
    a = (elbow - root).normalized()
    actual = root + a * (BONES[lower][0] - BONES[upper][0]).length
    b = (hand - actual).normalized()
    hinge = a.cross(b).normalized() * -s
    rest_axis, rest_hinge = Vector((s, 0, 0)), Vector((0, 0, 1))
    upper_world, lower_world = turn(rest_axis, rest_hinge, a, hinge), turn(rest_axis, rest_hinge, b, hinge)
    pose[upper] = parent.inverted() @ upper_world
    pose[lower] = upper_world.inverted() @ lower_world
    # Palma para baixo, na direção do antebraço, com os dedos relaxados.
    ahead = Vector((b.x * 0.6, b.y, 0)).normalized()
    pose[side + "Hand"] = lower_world.inverted() @ turn(rest_axis, rest_hinge, ahead, Vector((0, 0, 1)))
    pose[side + "MiddleProximal"] = rot(y=curl * s)
    pose[side + "MiddleIntermediate"] = rot(y=curl * 1.3 * s)


def pull_and_return(p, duty):
    """1 à frente, 0 atrás. No apoio, recua em ritmo constante; na volta,
    parte e chega na mesma velocidade do apoio, sem tranco. Devolve também
    a altura do gesto."""
    p %= 1
    if p < duty:
        return 1 - p / duty, 0.0
    t = (p - duty) / (1 - duty)
    slope = -(1 - duty) / duty
    value = slope * (t**3 - 2 * t**2 + t) + (3 * t**2 - 2 * t**3) + slope * (t**3 - t**2)
    return value, math.sin(math.pi * t) ** 1.5


CRAWL_CYCLE = CRAWL_SPEED * CRAWL_PERIOD  # avanço por ciclo, em metros
# Parte do ciclo em que o apoio fica no chão. Nela, o ponto de apoio recua,
# em relação ao corpo, na velocidade do rastejo: no mundo, fica parado.
ELBOW_DUTY = 0.60
LEG_DUTY = 0.44
LEG_DELAY = 2.0  # quanto maior, mais tarde a perna se recolhe
LEG_DRAW = CRAWL_CYCLE * LEG_DUTY
LEG_LIFT = 0.055


def leg_stroke(p):
    """1 recolhida, 0 estendida; e a altura do pé. No apoio, empurra em ritmo
    constante. Na volta, segue estendida e erguida, e só se recolhe no fim,
    quando a outra perna já esticou: as duas nunca ficam abertas juntas."""
    p %= 1
    if p < LEG_DUTY:
        return 1 - p / LEG_DUTY, 0.0
    t = (p - LEG_DUTY) / (1 - LEG_DUTY)
    return smooth(t**LEG_DELAY), math.sin(math.pi * t) ** 0.8


def plant_elbow(pose, side, target):
    """Move a escápula até o cotovelo alcançar o ponto pedido no chão.

    O braço tem comprimento fixo; sem isto, o cotovelo erraria o ponto e
    deslizaria. Entre os giros que servem, fica o menor.
    """
    s = 1 if side == "Left" else -1
    length = (BONES[side + "LowerArm"][0] - BONES[side + "UpperArm"][0]).length
    base = pose[side + "Shoulder"]

    def cost(ahead, up):
        pose[side + "Shoulder"] = rot(z=-ahead * s) @ rot(y=-up * s) @ base
        error = (target - world(pose, side + "UpperArm")[1]).length - length
        return (error * 1000) ** 2 + 0.004 * (ahead**2 + up**2)

    best, step = (0.0, 0.0), 8.0
    value = cost(*best)
    while step > 0.05:
        options = [(best[0] + i * step, best[1] + j * step) for i in (-1, 0, 1) for j in (-1, 0, 1)]
        options = [o for o in options if abs(o[0]) <= 32 and abs(o[1]) <= 32]
        lowest = min(options, key=lambda o: cost(*o))
        if cost(*lowest) < value - 1e-9:
            best, value = lowest, cost(*lowest)
        else:
            step /= 2
    cost(*best)


def plant_foot(pose, side, toe, pole, bend):
    """Leva a base dos dedos, que é o que toca o chão, ao ponto pedido."""
    ankle = toe + Vector((0, -0.10, 0.01))
    for _ in range(12):
        reach(pose, side + "UpperLeg", side + "LowerLeg", side + "Foot", ankle, pole,
              Vector((0, 0, -1)), Vector((1, 0, 0)), 1)
        pose[side + "Foot"] = rot(x=bend)
        ankle = ankle + (toe - world(pose, side + "Toes")[1])


def prone(phase=None, breath=0.0):
    """De bruços, sobre os antebraços. Com phase, rasteja.

    O cotovelo avança com o joelho oposto. As pernas se alternam: uma
    empurra, fincada no chão, enquanto a outra volta à frente, erguida. Ombros e bacia giram em sentidos
    contrários, o que curva a coluna e aumenta o alcance do braço.
    """
    moving = phase is not None
    phase = phase if moving else 0.0
    # 1 com o cotovelo esquerdo à frente, -1 com o direito.
    lead = math.cos(2 * math.pi * (phase + 0.02)) if moving else 0.25
    roll = math.sin(2 * math.pi * (phase + 0.10)) if moving else 0.0
    surge = math.cos(4 * math.pi * (phase - 0.12)) if moving else 0.0

    pose = {"_hips": Vector((0.012 * roll, 0.15, 0.138 + 0.005 * surge)) - BONES["Hips"][0]}
    pose["Hips"] = rot(z=6 * lead) @ rot(x=81) @ rot(z=-5 * roll)
    arch = 24 + breath + 1.5 * surge
    for bone, share in (("Spine", 0.30), ("Chest", 0.35), ("UpperChest", 0.35)):
        pose[bone] = rot(x=-arch * share, y=-15 * share * lead, z=9 * share * roll)
    # O olhar fica à frente, com um leve atraso em relação aos ombros.
    late = math.cos(2 * math.pi * (phase - 0.06)) if moving else 0.0
    pose["Neck"] = rot(x=-13, y=5 * lead)
    pose["Head"] = rot(x=-22 + 1.5 * surge, y=4 * late, z=-3 * roll)

    for side, s, offset in (("Left", 1, 0.0), ("Right", -1, 0.5)):
        if moving:
            pull, lift = pull_and_return(phase + offset, ELBOW_DUTY)
            draw, step = leg_stroke(phase + offset + 0.5)
        else:
            pull, lift, draw, step = (0.62, 0.0, 0.1, 0.0) if side == "Left" else (0.45, 0.0, 0.45, 0.0)
        # A escápula acompanha o braço.
        pose[side + "Shoulder"] = rot(y=-(mix(-6, 16, pull) + 5 * lift) * s)
        stance = CRAWL_CYCLE * ELBOW_DUTY
        elbow = Vector(((0.215 + 0.03 * lift) * s, -0.315 - stance * (pull - 0.5), 0.048 + 0.055 * lift))
        hand = elbow + Vector((-0.055 * s, -0.25, -0.006 + 0.012 * lift))
        plant_elbow(pose, side, elbow)
        forearm_down(pose, side, elbow, hand, curl=34 + 10 * lift)

        # O pé finca, empurra o corpo e só volta à frente fora do chão.
        toe = Vector((0.165 * s, 1.155 - LEG_DRAW * draw, 0.045 + LEG_LIFT * step))
        # Recolhida, a perna deita de lado; estendida, o joelho volta ao chão.
        pole = Vector((mix(0.7, 1.0, draw) * s, 0, mix(-0.15, 0.05, draw) + 0.12 * step))
        plant_foot(pose, side, toe, pole, mix(56, 38, draw))
    return pose


def all_fours():
    """Passagem entre agachado e deitado."""
    return on_ground(0.16, 0.53, 74, 6, 40, [(0.17, -0.40, 0.05)] * 2, [(0.11, 0.55, 0.095)] * 2,
                     knee_pole=(0.1, -0.6, -1), elbow_pole=(0.4, 1, 0), point=48)


def kneeling():
    """Primeiro gesto ao deitar: as mãos buscam o chão."""
    return on_ground(0.07, 0.53, 55, 14, 34, [(0.17, -0.38, 0.14)] * 2, [(0.10, 0.30, 0.12)] * 2,
                     knee_pole=(0.1, -1, -0.3), elbow_pole=(0.4, 1, 0), point=62)


def grounded(keys):
    """Passa de uma pose a outra quadro a quadro, sem afundar os pés.

    Entre duas poses, cada junta gira por conta própria e o pé pode descer
    abaixo do chão. Aqui, o corpo sobe o quanto for preciso para evitar isso.
    """
    frames = []
    for (start, a), (end, b) in zip(keys, keys[1:]):
        count = max(1, round((end - start) * FPS))
        for i in range(count + (end == keys[-1][0])):
            t = smooth(i / count)
            pose = {"_hips": a["_hips"].lerp(b["_hips"], t)}
            for bone in BONES:
                first, last = (p.get(bone, Matrix.Identity(3)).to_quaternion() for p in (a, b))
                pose[bone] = first.slerp(last, t).to_matrix()
            lowest = min(world(pose, side + "Toes")[1].z for side in ("Left", "Right"))
            pose["_hips"].z += max(0.0, 0.03 - lowest)
            frames.append((mix(start, end, i / count), pose))
    return frames


def apply_pose(armature, pose, frame):
    for bone in armature.pose.bones:
        rest = bone.bone.matrix_local.to_3x3()
        delta = pose.get(bone.name, Matrix.Identity(3))
        rotation = (rest.inverted() @ delta @ rest).to_quaternion()
        # Uma rotação tem dois quatérnions. Usar o mais próximo do anterior
        # evita que o membro dê a volta entre dois quadros-chave.
        rotation.make_compatible(bone.rotation_quaternion)
        bone.rotation_quaternion = rotation
        bone.keyframe_insert("rotation_quaternion", frame=frame)
    hips = armature.pose.bones["Hips"]
    hips.location = hips.bone.matrix_local.to_3x3().inverted() @ pose["_hips"]
    hips.keyframe_insert("location", frame=frame)


def add_animation(armature, name, keys):
    """keys: lista de (segundos, pose)."""
    armature.animation_data_create()
    action = bpy.data.actions.new(name)
    armature.animation_data.action = action
    for seconds, pose in keys:
        apply_pose(armature, pose, seconds * FPS)
    track = armature.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    track.mute = True
    armature.animation_data.action = None


def cycle(pose_at, period, samples):
    return [(period * i / samples, pose_at((i / samples) % 1)) for i in range(samples + 1)]


# --- Pegar itens -----------------------------------------------------------
# A mão direita vai a um ponto típico de cada altura. No jogo, a cinemática
# inversa do Godot corrige a diferença até o item real.

PICK_TIME, PICK_GRAB = 1.2, 0.5


def right_hand(pose, wrist, pole=(-0.8, 0.5, -0.4), curl=30):
    forearm = reach(pose, "RightUpperArm", "RightLowerArm", "RightHand", Vector(wrist), Vector(pole),
                    Vector((-1, 0, 0)), Vector((0, 0, 1)), 1)
    pose["RightHand"] = rot(y=-8)
    pose["RightMiddleProximal"] = rot(y=-curl)
    pose["RightMiddleIntermediate"] = rot(y=-curl * 1.3)
    return forearm


def looking_down(pose, angle):
    pose["Neck"] = rot(x=angle * 0.4) @ pose["Neck"]
    pose["Head"] = rot(x=angle * 0.6) @ pose["Head"]
    return pose


def squat_reach():
    """Joelhos dobrados, uma mão no joelho e a outra no chão."""
    pose = tilted(standing(drop=0.51, lean=52, foot_y=(-0.19, 0.20), foot_z=(ANKLE_Z, ANKLE_Z + 0.09), pitch=(0, 42)), 36)
    # O ombro direito avança e desce na direção do item.
    pose["UpperChest"] = pose["UpperChest"] @ rot(y=9, z=12)
    pose["RightShoulder"] = rot(z=12) @ rot(y=-8)
    knee = world(pose, "LeftLowerLeg")[1]
    reach(pose, "LeftUpperArm", "LeftLowerArm", "LeftHand", knee + Vector((0.02, 0.02, 0.09)), Vector((1, 0.6, 0)),
          Vector((1, 0, 0)), Vector((0, 0, 1)), -1)
    right_hand(pose, (-0.05, -0.52, 0.11))
    return looking_down(pose, 26)


def pick_animation(rest, reaching, stowing):
    return grounded([(0.0, rest), (PICK_GRAB, reaching), (0.62, reaching), (0.95, stowing), (PICK_TIME, rest)])


def build_picking(armature, crouched):
    def upright(wrist, lean, down, shrug=0):
        pose = standing(drop=0.02, lean=lean, foot_y=(-0.13, 0.12))
        pose["RightShoulder"] = rot(z=8) @ rot(y=shrug)
        right_hand(pose, wrist)
        return looking_down(pose, down)

    # Guardar: a mão leva o item ao bolso de trás.
    stow = standing(lean=4)
    right_hand(stow, (-0.23, 0.07, 0.94), pole=(-0.5, 1, 0.1), curl=45)
    looking_down(stow, 8)
    low_stow = crouched()
    right_hand(low_stow, (-0.24, 0.02, 0.56), pole=(-0.6, 1, 0.2), curl=45)

    add_animation(armature, "pick_low", pick_animation(standing(), squat_reach(), stow))
    add_animation(armature, "pick_mid", pick_animation(standing(), upright((-0.06, -0.45, 0.98), 20, 16), stow))
    add_animation(armature, "pick_high", pick_animation(standing(), upright((-0.09, -0.44, 1.56), 6, -8, shrug=20), stow))
    add_animation(armature, "pick_crouch", pick_animation(crouched(), squat_reach(), low_stow))

    ahead, tucked = prone(), prone()
    right_hand(ahead, (-0.10, -0.86, 0.07), pole=(-1, 0.2, 0.1))
    right_hand(tucked, (-0.10, -0.50, 0.07), pole=(-1, 0.3, 0.0), curl=45)
    add_animation(armature, "pick_crawl", pick_animation(prone(), ahead, tucked))


def check_crawl():
    """Mostra a altura de cada junta e quanto o apoio desliza por ciclo."""
    for name, duty, offset in (("LeftLowerArm", ELBOW_DUTY, 0.0), ("LeftHand", ELBOW_DUTY, 0.0),
                               ("LeftToes", LEG_DUTY, 0.5), ("LeftLowerLeg", 0, 0), ("LeftFoot", LEG_DUTY, 0.5)):
        count = 52
        points = [world(prone(i / count), name)[1] - Vector((0, CRAWL_CYCLE * i / count, 0)) for i in range(count + 1)]
        slip = sum((b - a).length for i, (a, b) in enumerate(zip(points, points[1:]))
                   if (i / count + offset) % 1 + 1 / count <= duty)
        heights = [p.z for p in points]
        print(f"RASTEJO {name}: altura {min(heights):.3f} a {max(heights):.3f} m, desliza {slip * 100:.1f} cm")
    bends = []
    for i in range(26):
        pose = prone(i / 26)
        bends.append(tuple(math.degrees(pose[side + "LowerLeg"].to_quaternion().angle) for side in ("Left", "Right")))
    print("RASTEJO joelhos:", " ".join(f"{a:.0f}/{b:.0f}" for a, b in bends))


def build_animations(armature):
    walk = gait(period=WALK_PERIOD, speed=WALK_SPEED, front=-0.31, duty=0.58, lift=0.05, toe_off=38, heel_rise=0.10,
                strike=-16, drop=0.035, bob=0.013, lean=3, arms=WALK_ARMS, twist=8)
    run = gait(period=RUN_PERIOD, speed=RUN_SPEED, front=-0.34, duty=0.31, lift=0.24, toe_off=55, heel_rise=0.19,
               strike=-8, drop=0.075, bob=-0.030, lean=13, arms=RUN_ARMS, twist=13)
    add_animation(armature, "walk-loop", cycle(walk, WALK_PERIOD, 26))
    add_animation(armature, "run-loop", cycle(run, RUN_PERIOD, 20))

    def breathing(period, amount, **pose):
        return cycle(lambda p: standing(breath=amount * math.sin(2 * math.pi * p), **pose), period, 16)

    add_animation(armature, "idle-loop", breathing(3.6, 1.2))
    add_animation(armature, "idle_tired-loop", breathing(1.5, 3.5, drop=0.05, lean=24, swing=-14, elbow=16, head=4))
    # Pulo: agacha com os braços para trás, estica o corpo ao sair do chão,
    # encolhe as pernas no ponto mais alto e as estende antes de pousar.
    # A perna esquerda vai à frente, como ao passar por cima de um tronco.
    load = standing(drop=0.17, lean=28, swing=34, elbow=22, head=-6)
    add_animation(armature, "jump_windup", [(0.0, standing(drop=0.05, lean=8, swing=8)), (JUMP_WINDUP, load)])
    add_animation(armature, "jump_flight", [
        (0.00, standing(drop=0.0, lean=8, swing=-14, elbow=35, foot_z=(0.14, 0.15), pitch=(38, 46), foot_y=(0.02, 0.07))),
        (0.13, standing(drop=0.0, lean=12, swing=-52, elbow=55, foot_z=(0.36, 0.30), pitch=(18, 48), foot_y=(-0.16, 0.13), spread=66)),
        (0.30, standing(drop=0.0, lean=22, swing=-46, elbow=62, foot_z=(0.53, 0.46), pitch=(6, 40), foot_y=(-0.24, 0.08), spread=58)),
        (0.47, standing(drop=0.0, lean=16, swing=-30, elbow=48, foot_z=(0.30, 0.26), pitch=(-4, 18), foot_y=(-0.24, -0.02), spread=54)),
        (JUMP_FLIGHT, standing(drop=0.02, lean=10, swing=-16, elbow=34, foot_z=(0.115, 0.12), pitch=(8, 14), foot_y=(-0.10, 0.02), spread=60)),
    ])
    falling = standing(drop=0.0, lean=8, swing=-24, elbow=42, foot_z=(0.20, 0.24), pitch=(12, 24), spread=50, foot_y=(-0.16, 0.08))
    add_animation(armature, "fall-loop", [(0.0, falling), (0.5, falling)])
    rest, crouch = standing(), standing(drop=0.17, lean=22, swing=18, elbow=28)
    add_animation(armature, "land", [(0.0, standing(drop=0.10, lean=14, swing=-10, elbow=30)),
                                     (0.10, standing(drop=0.21, lean=26, swing=10, elbow=30)), (0.40, rest)])
    # Agachar e rastejar
    sneak = gait(period=CROUCH_PERIOD, speed=CROUCH_SPEED, front=-0.27, duty=0.62, lift=0.07, toe_off=32, heel_rise=0.09,
                 strike=-6, drop=0.37, bob=0.010, lean=30, arms=CROUCH_ARMS, twist=7)
    add_animation(armature, "crouch_walk-loop", cycle(lambda p: tilted(sneak(p), 26), CROUCH_PERIOD, 28))

    def crouched(breath=0.0):
        return tilted(standing(drop=0.41, lean=32, breath=breath, swing=-34, elbow=58, foot_z=(ANKLE_Z, ANKLE_Z + 0.06),
                               pitch=(0, 30), foot_y=(-0.17, 0.17)), 28)

    add_animation(armature, "crouch_idle-loop", cycle(lambda p: crouched(1.4 * math.sin(2 * math.pi * p)), 3.2, 16))
    add_animation(armature, "crawl-loop", cycle(prone, CRAWL_PERIOD, 26))
    add_animation(armature, "crawl_idle-loop", cycle(lambda p: prone(breath=1.5 * math.sin(2 * math.pi * p)), 3.2, 16))
    add_animation(armature, "lie_down", grounded([(0.0, crouched()), (0.17, kneeling()), (0.35, all_fours()), (0.5, all_fours()), (0.9, prone())]))
    add_animation(armature, "get_up", grounded([(0.0, prone()), (0.4, all_fours()), (0.55, all_fours()), (0.73, kneeling()), (0.9, crouched())]))
    build_picking(armature, crouched)
    # Tenta pular, estica o corpo, não sai do chão e perde o fôlego.
    strain = standing(drop=0.0, lean=2, swing=-26, elbow=30, foot_z=ANKLE_Z + 0.02, pitch=8)
    slump = standing(drop=0.08, lean=30, swing=-16, elbow=14, head=10)
    add_animation(armature, "jump_denied", [(0.0, rest), (0.18, crouch), (0.34, strain), (0.55, slump),
                                            (0.85, slump), (1.1, rest)])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    body = build_body()
    cut_clothes(body)
    paint(body)
    details = build_details()
    # As texturas usam as medidas originais; por isso, vêm antes de proportion().
    human_textures.bake(body, "body", 2048)
    human_textures.bake(details, "details", 1024, margin=0.004, repack=False)
    for part in (body, details):
        single_material(part)
        for vertex in part.data.vertices:
            vertex.co = proportion(vertex.co)
    armature = build_armature()
    bind(body, details, armature)
    check_crawl()
    build_animations(armature)
    bpy.ops.export_scene.gltf(filepath=OUTPUT, export_format="GLB", export_animation_mode="NLA_TRACKS",
                              export_yup=True, export_force_sampling=True, export_optimize_animation_size=False)
    triangles = sum(len(p.vertices) - 2 for p in body.data.polygons)
    height = max(v.co.z for v in body.data.vertices)
    print(f"PERSONAGEM altura={height:.2f} m triangulos={triangles} arquivo={os.path.getsize(OUTPUT) // 1024} KB")


main()
