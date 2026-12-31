"""Modela e pinta a cabeça do personagem. É usado por build_provisional_human.py.

A cabeça é uma superfície calculada: um perfil liso, mais relevos somados
(nariz, pálpebras, lábios, maçãs do rosto). Cada ponto dela é dado por um
ângulo em volta do pescoço (0 = frente) e uma altura. A malha é mais densa no
rosto e tem as bordas das pálpebras exatas. Cabelo, barba, sobrancelhas e
cílios são tiras finas com fios pintados.

O rosto é original: não copia pessoa nem personagem de outra obra.
"""
import math
import os

import bpy
import numpy as np
from mathutils import Vector, geometry

import human_textures as paint
from human_textures import bump, mix, noise, spot, step

H = paint.HEAD
random = np.random.default_rng(41)

# altura (a partir do centro do crânio), meia largura, frente e trás.
PROFILE = np.array([
    (-0.175, 0.0400, -0.025, 0.045), (-0.152, 0.0610, -0.055, 0.069), (-0.136, 0.0615, -0.057, 0.068),
    (-0.126, 0.0600, -0.064, 0.066), (-0.119, 0.0590, -0.0760, 0.064), (-0.110, 0.0600, -0.0835, 0.062),
    (-0.098, 0.0625, -0.0865, 0.062), (-0.080, 0.0655, -0.0865, 0.064), (-0.060, 0.0685, -0.0865, 0.070),
    (-0.040, 0.0705, -0.0860, 0.080), (-0.020, 0.0725, -0.0850, 0.090), (0.000, 0.0745, -0.0855, 0.097),
    (0.020, 0.0755, -0.0870, 0.100), (0.040, 0.0735, -0.0830, 0.098), (0.058, 0.0665, -0.0730, 0.090),
    (0.073, 0.0530, -0.0550, 0.074), (0.083, 0.0350, -0.0320, 0.052), (0.0885, 0.0150, -0.0060, 0.026), (0.0900, 0.0020, 0.0080, 0.012)])

EYE = (0.0315, -0.0060)          # centro do olho: x e altura
EYE_RADIUS = 0.0180              # maior que o real, para as pálpebras curvarem pouco
EYE_Y = -0.0772 + EYE_RADIUS
OPEN = ((0.0186, -0.0072), (0.0452, -0.0050))   # cantos de dentro e de fora
UPPER, LOWER = 0.0040, 0.0040    # abertura acima e abaixo da linha dos cantos
MOUTH_Z, MOUTH_HALF = -0.0725, 0.0265


def profile(z):
    """Curva suave (Hermite) pelos pontos de PROFILE."""
    keys = PROFILE[:, 0]
    z = np.clip(z, keys[0], keys[-1])
    i = np.clip(np.searchsorted(keys, z) - 1, 0, len(keys) - 2)
    slope = np.gradient(PROFILE[:, 1:], keys, axis=0)
    span = keys[i + 1] - keys[i]
    t = (z - keys[i]) / span
    t, span = t[:, None], span[:, None]
    a, b, da, db = PROFILE[i, 1:], PROFILE[i + 1, 1:], slope[i] * span, slope[i + 1] * span
    return ((2 * t**3 - 3 * t**2 + 1) * a + (t**3 - 2 * t**2 + t) * da + (3 * t**2 - 2 * t**3) * b + (t**3 - t**2) * db).T


def g(x, z, cx, cz, sx, sz, power=2.0):
    return np.exp(-(np.abs((x - cx) / sx) ** power) - np.abs((z - cz) / sz) ** power)


def lid_line(x):
    """Borda das pálpebras em cada x: altura de cima e de baixo."""
    (x0, z0), (x1, z1) = OPEN
    t = np.clip((x - x0) / (x1 - x0), 0, 1)
    line = z0 + (z1 - z0) * t
    # O ponto mais alto fica para dentro; o mais baixo, para fora.
    return line + UPPER * np.sin(math.pi * t**0.80) ** 0.72, line - LOWER * np.sin(math.pi * t**1.15) ** 0.80


def lid_distance(x, z):
    """0 na borda das pálpebras; cresce para fora. Uma unidade é cerca de 1 cm."""
    top, bottom = lid_line(x)
    beyond = np.maximum(np.maximum(OPEN[0][0] - x, x - OPEN[1][0]), 0)
    above = np.maximum(z - top, 0) / 0.0105
    below = np.maximum(bottom - z, 0) / 0.0095
    return np.sqrt((beyond / 0.0060) ** 2 + (above + below) ** 2)


def surface(a, z):
    """Pontos da pele, em metros, com z a partir do centro do crânio."""
    a, z = np.asarray(a, dtype=float), np.asarray(z, dtype=float)
    half, front, back = profile(z)
    s, c = np.sin(a), np.cos(a)
    # O queixo é mais pontudo que a testa.
    pointed = 1.0 + 0.55 * step(-0.055, -0.105, z) * step(-0.150, -0.125, z)
    x = half * s
    depth = np.abs(c) ** np.where(c > 0, 0.94 * pointed, 1.0)
    middle = 0.004
    y = np.where(c > 0, middle + (front - middle) * depth, middle + (back - middle) * depth)
    u = np.abs(x)
    ahead = step(-0.1, 0.35, c)

    out = np.zeros_like(x)
    def add(cx, cz, sx, sz, amount, power=2.0):
        nonlocal out
        out = out + amount * g(u, z, cx, cz, sx, sz, power)
    # Testa, sobrancelhas e órbitas
    add(0.027, 0.0125, 0.019, 0.0070, 0.0056)
    add(0.000, 0.0100, 0.010, 0.0080, 0.0022)
    add(0.026, 0.0430, 0.020, 0.0160, 0.0016)
    add(0.030, -0.0040, 0.019, 0.0105, -0.0058)
    add(0.0145, -0.0030, 0.0052, 0.0085, -0.0052)
    add(0.0640, 0.0120, 0.010, 0.0180, -0.0030)
    # Maçãs, faces fundas, mandíbula
    add(0.0480, -0.0290, 0.015, 0.0105, 0.0056)
    add(0.0310, -0.0310, 0.012, 0.0090, 0.0018)
    add(0.0500, -0.0620, 0.013, 0.0170, -0.0048)
    add(0.0560, -0.0880, 0.012, 0.0120, 0.0036)
    add(0.0310, -0.0520, 0.0065, 0.0130, 0.0022)
    add(0.0245, -0.0580, 0.0040, 0.0110, -0.0009)
    # Boca e queixo
    add(0.000, -0.0680, 0.024, 0.0170, 0.0040)
    add(0.000, -0.1060, 0.0155, 0.0090, 0.0068)
    add(0.000, -0.0885, 0.0165, 0.0042, -0.0030)
    add(0.000, -0.0610, 0.0024, 0.0052, -0.0013)
    add(0.0046, -0.0610, 0.0018, 0.0052, 0.0007)
    across = np.clip(1 - (u / MOUTH_HALF) ** 2, 0, 1)
    line = MOUTH_Z - 0.0012 * (u / MOUTH_HALF) ** 2 + 0.0007 * np.exp(-((u - 0.006) / 0.004) ** 2)
    out += across**0.6 * (0.0022 * np.exp(-((z - line - 0.0030) / 0.0028) ** 2) + 0.0030 * np.exp(-((z - line + 0.0040) / 0.0034) ** 2))
    out -= across**0.4 * 0.0052 * np.exp(-((z - line) / 0.0010) ** 2)
    add(0.0285, -0.0735, 0.0032, 0.0042, -0.0026)
    # Nariz: ponte com leve calombo, ponta, asas e narinas
    ridge = np.interp(z, (-0.0600, -0.0565, -0.0530, -0.0490, -0.0440, -0.0380, -0.0260, -0.0170, -0.0060, 0.0040, 0.0120), (0, 0.0015, 0.0085, 0.0170, 0.0212, 0.0208, 0.0166, 0.0136, 0.0080, 0.0028, 0))
    width = np.interp(z, (-0.056, -0.044, -0.030, -0.015, 0.004), (0.0105, 0.0112, 0.0092, 0.0078, 0.0076))
    nose = ridge * np.exp(-(u / width) ** 2.3)
    wing = 0.0098 * g(u, z, 0.0138, -0.0468, 0.0052, 0.0060, 2.4)
    out += np.maximum(nose, wing) + 0.25 * np.minimum(nose, wing)
    add(0.0205, -0.0465, 0.0020, 0.0070, -0.0020)
    add(0.0072, -0.0535, 0.0032, 0.0021, -0.0075)
    out *= ahead
    # A frente do rosto cresce para a frente; os lados, para fora.
    sideways = step(0.030, 0.062, u) * 0.75
    x = x + np.sign(x) * out * sideways
    y = y - out * np.sqrt(1 - sideways**2)

    # Pálpebras: acompanham o globo e se fundem ao rosto.
    d = lid_distance(u, z)
    off = np.sqrt(np.maximum(EYE_RADIUS**2 - (u - EYE[0]) ** 2 - (z - EYE[1]) ** 2, 1e-6))
    lid = EYE_Y - off - 0.0011
    near = (1 - step(0.10, 0.95, d)) * ahead * (c > 0)
    y = y * (1 - near) + lid * near
    # Sulco da pálpebra de cima e bolsa embaixo.
    top, bottom = lid_line(u)
    inside = step(OPEN[0][0] - 0.004, OPEN[0][0] + 0.006, u) * step(OPEN[1][0] + 0.008, OPEN[1][0] - 0.002, u) * ahead
    y = y + inside * (0.0017 * np.exp(-((z - top - 0.0048) / 0.0013) ** 2) - 0.0016 * np.exp(-((z - top - 0.0088) / 0.0030) ** 2))
    y = y + inside * (0.0012 * np.exp(-((z - bottom + 0.0100) / 0.0014) ** 2) - 0.0012 * np.exp(-((z - bottom + 0.0062) / 0.0026) ** 2))
    return np.stack([x, y, z + H], 1)


def frames(a, z, delta=0.0004):
    """Ponto e normal da superfície."""
    p = surface(a, z)
    da = surface(a + delta / 0.075, z) - surface(a - delta / 0.075, z)
    dz = surface(a, z + delta) - surface(a, z - delta)
    n = np.cross(da, dz)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    # A frente (a = 0) olha para -Y.
    flip = np.sign(n[:, 0] * np.sin(a) - n[:, 1] * np.cos(a) + 1e-9)
    return p, n * flip[:, None]


def angle_of(x, z):
    """Ângulo que corresponde a um x da frente do rosto."""
    return np.arcsin(np.clip(x / profile(np.atleast_1d(np.asarray(z, float)))[0], -1, 1))


# --- Malha ---------------------------------------------------------------------

FACE_UV = 0.80   # a pele ocupa os 80% de cima da textura


def head_uv(a, z):
    """Mais pixels para a frente do que para a nuca."""
    t = np.abs(a) / math.pi
    u = 0.5 + 0.5 * np.sign(a) * (1.55 * t - 0.55 * t**2)
    v = (z - PROFILE[0, 0]) / (PROFILE[-1, 0] - PROFILE[0, 0])
    return np.stack([0.004 + 0.992 * u, 1 - FACE_UV + 0.004 + (FACE_UV - 0.008) * v], 1)


def lattice(x0, x1, z0, z1, size):
    rows = int((z1 - z0) / (size * 0.866)) + 1
    points = []
    for r in range(rows + 1):
        xs = np.arange(x0 + (r % 2) * size / 2, x1 + 1e-9, size)
        points.append(np.stack([xs, np.full(len(xs), z0 + r * size * 0.866)], 1))
    return np.concatenate(points)


def face_mesh():
    """Triângulos no plano (ângulo × 7,5 cm, altura), com o contorno dos olhos."""
    k = 0.075
    edge = math.pi * k
    low, high = PROFILE[0, 0], PROFILE[-1, 0]
    levels = [(lattice(-edge, edge, low, high, 0.0085), lambda p: np.ones(len(p), bool)),
              (lattice(-0.105, 0.105, -0.130, 0.060, 0.0036), lambda p: (np.abs(p[:, 0]) < 0.100) & (np.abs(p[:, 1] + 0.036) < 0.090)),
              (lattice(-0.056, 0.056, -0.096, 0.018, 0.0017), lambda p: ((np.abs(p[:, 0]) < 0.026) & (p[:, 1] < 0.004) & (p[:, 1] > -0.064))
               | ((np.abs(p[:, 0]) < 0.036) & (np.abs(p[:, 1] + 0.073) < 0.014)) | ((np.abs(np.abs(p[:, 0]) - 0.034) < 0.024) & (np.abs(p[:, 1] + 0.005) < 0.021)))]
    points, taken = np.empty((0, 2)), []
    for index, (grid, rule) in enumerate(levels):
        finer = [later[1] for later in levels[index + 1:]]
        keep = rule(grid)
        for other in finer:
            keep &= ~other(grid)
        points = np.concatenate([points, grid[keep]])
    # Anéis em volta de cada olho: o primeiro é a borda da pálpebra.
    loops, rings = [], []
    t = (1 - np.cos(np.linspace(0, math.pi, 23))) / 2
    xs = OPEN[0][0] + (OPEN[1][0] - OPEN[0][0]) * t
    top, bottom = lid_line(xs)
    outline = np.concatenate([np.stack([xs, top], 1), np.stack([xs, bottom], 1)[-2:0:-1]])
    center = outline.mean(0)
    for grow in (0.0, 0.0010, 0.0022, 0.0036):
        away = outline - center
        away /= np.linalg.norm(away, axis=1, keepdims=True)
        rings.append(outline + away * grow)
    for side in (1, -1):
        ring = [np.stack([side * angle_of(r[:, 0], r[:, 1]) * k, r[:, 1]], 1) for r in rings]
        d = lid_distance(np.abs(np.sin(points[:, 0] / k) * profile(points[:, 1])[0]), points[:, 1])
        here = (np.sign(points[:, 0]) == side) & (np.abs(points[:, 0]) < 0.075)
        points = points[~(here & (d < 0.50))]
        start = len(points)
        points = np.concatenate([points, *ring])
        loops.append(list(range(start, start + len(outline))))
    # Costura reta atrás, no topo e na base.
    zs = np.linspace(low, high, 34)
    border = np.concatenate([np.stack([np.full(34, -edge), zs], 1), np.stack([np.full(34, edge), zs], 1),
                             np.stack([np.linspace(-edge, edge, 60)[1:-1], np.full(58, low)], 1), np.stack([np.linspace(-edge, edge, 40)[1:-1], np.full(38, high)], 1)])
    inner = (np.abs(points[:, 0]) < edge - 0.004) & (points[:, 1] > low + 0.003) & (points[:, 1] < high - 0.002)
    remap = np.cumsum(inner) - 1
    loops = [[int(remap[i]) for i in loop] for loop in loops]
    points = np.concatenate([points[inner], border])
    edges = [(loop[i], loop[(i + 1) % len(loop)]) for loop in loops for i in range(len(loop))]
    verts, _e, faces, origin, *_ = geometry.delaunay_2d_cdt([Vector(p) for p in points], edges, [], 0, 1e-7)
    q = np.array([tuple(v) for v in verts])
    index_of = {old: new for new, olds in enumerate(origin) for old in olds}
    loops = [[index_of[i] for i in loop] for loop in loops]
    a, z = q[:, 0] / k, q[:, 1]
    inside = np.abs(np.sin(a) * profile(z)[0])
    kept = []
    for f in faces:
        cx, cz, ca = inside[list(f)].mean(), z[list(f)].mean(), np.abs(a[list(f)]).mean()
        up, down = lid_line(np.array([cx]))
        if ca < 1.2 and OPEN[0][0] < cx < OPEN[1][0] and down[0] < cz < up[0]:
            continue
        kept.append(tuple(f))
    return a, z, kept, loops


def ear(side):
    """Orelha em grade: anéis do furo até a borda, e o verso."""
    rows, uvs, faces = [], [], []
    rings, count = 12, 28
    for r in range(rings + 5):
        t = min(r / rings, 1.0)
        behind = max(0, r - rings) / 4
        for k in range(count):
            b = math.tau * k / count
            up, ahead = math.sin(b), math.cos(b)
            # Contorno: mais largo em cima, lóbulo estreito embaixo.
            wide = 0.0150 * (1 + 0.20 * up) * (1 - 0.18 * max(0, -up) ** 2)
            tall = 0.0285 if up > 0 else 0.0270
            scale = t * (1 - 0.55 * behind)
            y, z = -ahead * wide * scale, up * tall * scale
            rim = math.exp(-((t - 0.90) / 0.085) ** 2) * (0.35 + 0.65 * (1 if up > -0.45 else 0.2)) * (0.45 if ahead > 0.75 else 1)
            fold = math.exp(-((t - 0.58) / 0.10) ** 2) * (1 if ahead < 0.35 else 0.15) * (1 if up > -0.6 else 0.3)
            bowl = 1 - min(1, (t / 0.42) ** 3)
            relief = 0.0042 * rim + 0.0036 * fold - 0.0075 * bowl - 0.0065 * behind
            # Trago, a saliência que protege o furo.
            relief += 0.0050 * math.exp(-((ahead * t - 0.42) / 0.14) ** 2 - ((up * t + 0.10) / 0.20) ** 2)
            tilt = 0.20
            y, z = y * math.cos(tilt) + z * math.sin(tilt), -y * math.sin(tilt) + z * math.cos(tilt)
            flare = 0.0015 + (y + 0.012) * 0.36
            rows.append((side * (0.0735 + flare + relief), 0.0085 + y, H - 0.0160 + z))
            uvs.append(((0.60 if side > 0 else 0.80) + 0.090 * (1 + 0.92 * math.cos(b) * (t * 0.80 + 0.20 * behind)), 0.098 + 0.088 * math.sin(b) * (t * 0.80 + 0.20 * behind)))
    for r in range(rings + 4):
        for k in range(count):
            q = (r * count + k, r * count + (k + 1) % count, (r + 1) * count + (k + 1) % count, (r + 1) * count + k)
            faces.append(q if side > 0 else q[::-1])
    return rows, uvs, faces


def build_head():
    """Pele, orelhas e olhos em uma malha, com o material de cada parte."""
    a, z, faces, loops = face_mesh()
    points = surface(a, z)
    uv = head_uv(a, z)
    verts, uvs = [tuple(p) for p in points], [tuple(t) for t in uv]
    slots = [0] * len(faces)
    # A borda da pálpebra dobra para dentro, até encostar no olho.
    for loop, side in zip(loops, (1, -1)):
        start = len(verts)
        for i in loop:
            x, y, h = verts[i]
            inward = np.array((side * EYE[0] - x, 0, EYE[1] + H - h)) * -0.02
            verts.append((x + inward[0], y + 0.0040, h + inward[2]))
            uvs.append((uvs[i][0], uvs[i][1]))
        n = len(loop)
        for k in range(n):
            faces.append((loop[k], loop[(k + 1) % n], start + (k + 1) % n, start + k))
            slots.append(1)
    for side in (1, -1):
        rows, places, quads = ear(side)
        start = len(verts)
        verts += rows
        uvs += places
        faces += [tuple(start + i for i in q) for q in quads]
        slots += [2] * len(quads)
        # Olho: calota na frente do globo.
        start, rings, count = len(verts), 14, 32
        for r in range(rings + 1):
            t = r / rings * 1.02
            for k in range(count):
                b = math.tau * k / count
                ox, oz = EYE_RADIUS * math.sin(t) * math.cos(b), EYE_RADIUS * math.sin(t) * math.sin(b)
                # A córnea é um pouco saliente.
                bulge = 0.0007 * math.exp(-((math.sin(t) * EYE_RADIUS) / 0.0052) ** 4)
                # Fora da abertura, o globo recua para não furar a pele.
                hidden = float(lid_distance(np.array([EYE[0] + side * ox]), np.array([EYE[1] + oz]))[0])
                verts.append((side * EYE[0] + ox, EYE_Y - EYE_RADIUS * math.cos(t) - bulge + 0.020 * min(1, max(0, hidden - 0.05)), H + EYE[1] + oz))
                uvs.append(((0.10 if side > 0 else 0.30) + 0.095 * math.sin(t) / math.sin(1.02) * math.cos(b), 0.098 + 0.090 * math.sin(t) / math.sin(1.02) * math.sin(b)))
        for r in range(rings):
            for k in range(count):
                faces.append((start + r * count + k, start + r * count + (k + 1) % count, start + (r + 1) * count + (k + 1) % count, start + (r + 1) * count + k))
                slots.append(3)
    mesh = bpy.data.meshes.new("Face")
    mesh.from_pydata(verts, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    flat = np.array(uvs)
    for loop in mesh.loops:
        layer.data[loop.index].uv = flat[loop.vertex_index]
    for name in ("SkinFace", "SkinLid", "SkinEar", "Eye"):
        mesh.materials.append(bpy.data.materials.new(name))
    for polygon, slot in zip(mesh.polygons, slots):
        polygon.material_index = slot
        polygon.use_smooth = True
    # As faces precisam olhar para fora: compara cada uma com o centro da sua peça.
    mesh.update()
    for p, slot in zip(mesh.polygons, slots):
        side = math.copysign(1, p.center.x)
        if slot == 0:
            outward = p.center - Vector((0, 0.004, p.center.z))
        elif slot == 1:
            outward = Vector((side * EYE[0], p.center.y, H + EYE[1])) - p.center
        elif slot == 3:
            outward = p.center - Vector((side * EYE[0], EYE_Y, H + EYE[1]))
        else:
            continue
        # Dentro das narinas a normal pode apontar para trás; o sinal da malha vale.
        if p.normal.dot(outward) < 0 and (slot != 0 or p.normal.y > 0.3 and p.center.y < -0.06):
            p.flip()
    mesh.update()
    # Não pode se chamar Head: o importador renomearia o osso de mesmo nome.
    item = bpy.data.objects.new("Face", mesh)
    bpy.context.collection.objects.link(item)
    weigh(item)
    return item


def weigh(item):
    """O pescoço divide o movimento entre dois ossos."""
    neck, head = item.vertex_groups.new(name="Neck"), item.vertex_groups.new(name="Head")
    for v in item.data.vertices:
        share = float(step(H - 0.150, H - 0.105, np.array([v.co.z - 0.35 * max(0.0, v.co.y - 0.02)]))[0])
        if share > 0:
            head.add([v.index], share, "REPLACE")
        if share < 1:
            neck.add([v.index], 1 - share, "REPLACE")


# --- Onde há pelos -------------------------------------------------------------

def scalp(a, z):
    """0 na pele, 1 no couro cabeludo."""
    t = np.abs(a)
    line = np.interp(t, (0, 0.30, 0.55, 0.80, 0.98, 1.12, 1.38, 1.50, 1.80, 2.4, math.pi), (0.0535, 0.0545, 0.0610, 0.0520, 0.0300, 0.0080, -0.0060, 0.0180, 0.0000, -0.0700, -0.0800))
    # Na nuca, o cabelo acaba aos poucos.
    soft = 1 + 2.5 * step(1.6, 2.1, t)
    return step(-0.003 * soft, 0.005 * soft, z - line)


def beard_area(a, z):
    """0 na pele, 1 na barba cheia. A boca e o centro da face ficam livres."""
    x, t = np.abs(np.sin(a) * profile(z)[0]), np.abs(a)
    cheek = np.interp(t, (0, 0.40, 0.60, 0.85, 1.05, 1.20, 1.40), (-0.0560, -0.0570, -0.0640, -0.0540, -0.0360, -0.0060, 0.0040))
    under = np.interp(t, (0, 0.6, 1.0, 1.4, 1.7), (-0.127, -0.125, -0.115, -0.090, -0.060))
    full = step(0.003, -0.005, z - cheek) * step(-0.004, 0.004, z - under) * step(1.52, 1.42, t)
    lips = np.exp(-np.maximum(0, (x / (MOUTH_HALF + 0.001)) ** 2 + ((z - MOUTH_Z + 0.0015) / 0.0082) ** 2 - 0.75) * 6)
    philtrum = 0.55 * g(x, z, 0, -0.0615, 0.0022, 0.005)
    # Falha rala abaixo do lábio, dos dois lados.
    bare = 0.7 * g(x, z, 0.0125, -0.0865, 0.0045, 0.0040)
    return np.clip(full * (1 - np.clip(lips, 0, 1)) - philtrum - bare, 0, 1)


def brow_area(x, z):
    arch = 0.0122 + 0.0068 * np.sin(np.clip((x - 0.012) / 0.040, 0, 1) * math.pi * 0.72) - 0.0060 * step(0.040, 0.056, x)
    thick = np.interp(x, (0.010, 0.018, 0.034, 0.054), (0.0040, 0.0046, 0.0036, 0.0011))
    return np.exp(-((z - arch) / thick) ** 2) * step(0.0085, 0.0135, x) * step(0.0560, 0.0500, x)


# --- Pintura da pele -----------------------------------------------------------

def unwrapped(p):
    """Volta do ponto no espaço para ângulo, altura e |x|."""
    z = p[:, 2] - H
    half, front, back = profile(z)
    depth = np.where(p[:, 1] < 0.004, (0.004 - p[:, 1]) / (0.004 - front), (0.004 - p[:, 1]) / (back - 0.004))
    return np.arctan2(p[:, 0] / half, depth), z, np.abs(p[:, 0])


def furrow(value, center, width):
    """Sulco com fundo estreito e bordas largas, como uma ruga real."""
    d = (value - center) / width
    return np.exp(-d * d) + 0.35 * np.exp(-(d / 2.6) ** 2)


def creases(p):
    a, z, x = unwrapped(p)
    front = step(1.25, 0.95, np.abs(a))
    wobble = (noise(p, 0.013, 9.0) - 0.5) * 0.0050 + (noise(p, 0.004, 3.0) - 0.5) * 0.0012
    total = np.zeros(len(p))
    for center, reach, amount in ((0.0265, 0.040, 0.75), (0.0350, 0.046, 1.0), (0.0435, 0.036, 0.65)):
        broken = step(0.30, 0.52, noise(p, (0.018, 0.02, 0.006), center * 900))
        total += amount * broken * furrow(z + wobble * 0.8 + 0.0016 * np.cos(p[:, 0] * 105), center, 0.00085) * step(reach, reach * 0.55, x)
    total += 0.55 * furrow(x + wobble * 0.7, 0.0078 + np.maximum(0, z - 0.012) * 0.12, 0.0009) * step(0.0050, 0.0110, z) * step(0.0250, 0.0160, z)
    total += 0.40 * furrow(z + wobble * 0.4, 0.0020, 0.0007) * step(0.0085, 0.004, x)
    for tilt, amount in ((-0.62, 0.8), (-0.22, 1.0), (0.18, 0.85), (0.55, 0.6)):
        total += amount * 0.75 * furrow(z - (x - 0.0465) * tilt + wobble * 0.35, -0.0052, 0.00055) * step(0.0470, 0.0505, x) * step(0.0640, 0.0560, x)
    _top, bottom = lid_line(x)
    under = step(0.015, 0.021, x) * step(0.052, 0.044, x)
    for drop, amount in ((0.0050, 0.30), (0.0100, 0.75)):
        total += amount * 0.8 * furrow(z - bottom + drop + wobble * 0.7, 0, 0.0007) * under * step(0.25, 0.50, noise(p, 0.006, 47.0))
    smile = 0.0218 + np.maximum(0, -0.0440 - z) * 0.42
    total += 0.55 * furrow(x + wobble * 0.7, smile, 0.0016) * step(-0.0400, -0.0480, z) * step(-0.0860, -0.0720, z)
    neck = step(-0.118, -0.128, z)
    for center in (-0.1360, -0.1500):
        total += 0.35 * furrow(z + wobble, center, 0.0012) * neck
    return np.clip(total, 0, 1.5) * front


def lips(p):
    a, z, x = unwrapped(p)
    line = MOUTH_Z - 0.0012 * (x / MOUTH_HALF) ** 2 + 0.0007 * np.exp(-((x - 0.006) / 0.004) ** 2)
    across = np.clip(1 - (x / (MOUTH_HALF - 0.0005)) ** 2, 0, 1) ** 0.5
    bow = 0.0050 - 0.0011 * np.exp(-(x / 0.0032) ** 2)
    ragged = (noise(p, 0.003, 14.0) - 0.5) * 0.0014
    upper = step(bow * across + 0.0008, bow * across - 0.0008, z - line + ragged) * (z >= line)
    lower = step(0.0074 * across + 0.0008, 0.0074 * across - 0.0008, line - z + ragged) * (z < line)
    return np.maximum(upper, lower) * step(0, 0.25, across) * (np.abs(a) < 1), np.exp(-((z - line) / 0.0009) ** 2) * step(0, 0.2, across) * (np.abs(a) < 1)


def cuts(p):
    """Machucados da queda: arranhões na face direita e corte na testa."""
    marks, halo = np.zeros(len(p)), np.zeros(len(p))
    wobble = (noise(p, 0.0045, 71.0) - 0.5) * 0.0016
    for x0, z0, x1, z1, wide in ((-0.057, -0.0225, -0.041, -0.0300, 0.00090), (-0.054, -0.0268, -0.042, -0.0325, 0.00065), (-0.055, -0.0310, -0.0465, -0.0350, 0.00055),
                                 (0.030, 0.0375, 0.041, 0.0285, 0.0011)):
        d = np.array((x1 - x0, z1 - z0))
        q = np.stack([p[:, 0] - x0, p[:, 2] - H - z0], 1)
        t = np.clip(q @ d / (d @ d), 0, 1)
        away = np.linalg.norm(q - t[:, None] * d, axis=1) + wobble
        thin = wide * (0.35 + 0.65 * np.sin(math.pi * np.clip(t, 0.05, 0.95)))
        here = p[:, 1] < 0
        marks = np.maximum(marks, step(thin * 1.5, thin * 0.5, away) * step(0.22, 0.42, noise(p, 0.0021, 55.0)) * here)
        halo = np.maximum(halo, np.exp(-((away / 0.0052) ** 2)) * here)
    return marks, halo


def stubble(p, stretch=0.0011):
    """Pontos escuros dos fios que nascem na pele."""
    return step(0.62, 0.80, noise(p, (0.00075, 0.00075, stretch), 87.0))


def face_height(p, n):
    a, z, x = unwrapped(p)
    front = step(2.0, 1.4, np.abs(a))
    # Poros: furos separados, maiores no nariz e nas faces.
    big = np.clip(spot(np.stack([x, p[:, 1], p[:, 2]], 1), (0.012, -0.10, H - 0.035), (0.030, 0.04, 0.022)), 0, 1)
    pores = step(0.60, 0.82, noise(p, 0.00115, 5.0)) * (0.55 + 0.75 * big)
    # Rede fina de linhas que ligam os poros.
    mesh = bump(np.abs(noise(p, (0.0026, 0.0026, 0.0019), 51.0) - 0.5), 0, 0.07)
    lumps = (noise(p, 0.0060, 23.0) - 0.5) * 0.00055 + (noise(p, 0.0021, 29.0) - 0.5) * 0.00022
    lip, _line = lips(p)
    lip_lines = np.abs(noise(p, (0.0010, 0.004, 0.0065), 18.0) - 0.5) * 0.00034
    marks, halo = cuts(p)
    skin = lumps - pores * 0.00016 - mesh * 0.00007
    height = skin * (1 - lip) + lip * (lip_lines + noise(p, 0.0016) * 0.00012)
    height -= creases(p) * 0.00085 * front
    height += halo * 0.00025 - marks * 0.00050
    return height + scalp(a, z) * paint.strands(p) * 0.0010


def face_color(p, n):
    a, z, x = unwrapped(p)
    y = p[:, 1]
    q = np.stack([x, y, p[:, 2]], 1)
    front = step(1.35, 1.0, np.abs(a))
    color = np.tile(np.array((0.430, 0.236, 0.157)), (len(p), 1))
    for scale, amount in ((0.040, 0.10), (0.011, 0.075), (0.0032, 0.06), (0.0011, 0.05)):
        color *= (1 + (noise(p, scale, scale * 90) - 0.5) * 2 * amount)[:, None]
    # Zonas do rosto: testa amarelada, meio avermelhado, queixo mais frio.
    color *= mix((1, 1, 1), (1.03, 0.97, 0.86), front * step(0.010, 0.035, z) * 0.8)
    red = 0.75 * spot(q, (0.043, -0.075, H - 0.032), (0.018, 0.04, 0.014)) + 0.85 * spot(q, (0.0, -0.11, H - 0.043), (0.015, 0.03, 0.013))
    red += 0.45 * spot(q, (0.0, -0.09, H + 0.012), (0.012, 0.03, 0.012)) + 0.30 * step(-0.118, -0.135, z)
    red *= 0.70 + 0.6 * noise(p, 0.0075, 61.0)
    color *= mix((1, 1, 1), (1.10, 0.70, 0.64), np.clip(red, 0, 1))
    # Bochechas e nariz têm vasinhos; a testa e o nariz, manchas de sol.
    vessels = bump(np.abs(noise(p, 0.0052, 33.0) - 0.5), 0, 0.022)
    color *= mix((1, 1, 1), (0.98, 0.62, 0.58), vessels * np.clip(red, 0, 1) * 0.6)
    spots = step(0.70, 0.80, noise(p, 0.0050, 77.0)) * step(0.40, 0.62, noise(p, 0.026, 19.0))
    color *= mix((1, 1, 1), (0.76, 0.62, 0.52), spots * 0.50)
    pores = step(0.62, 0.84, noise(p, 0.00115, 5.0))
    color *= (1 - 0.13 * pores)[:, None]
    for center, size in (((0.0490, -0.066, H - 0.046), 0.0013), ((-0.0225, -0.082, H + 0.0300), 0.0010), ((-0.0620, -0.040, H - 0.0180), 0.0011)):
        color = mix(color, np.array((0.095, 0.050, 0.035)), np.clip(spot(p, center, (size, 0.02, size)) * 1.6, 0, 1) * 0.85)
    # Olhos: pálpebra fina e arroxeada, bolsas, cantos escuros, borda úmida.
    top, bottom = lid_line(x)
    d = lid_distance(x, z)
    around = np.exp(-((d / 0.75) ** 2)) * front
    color *= mix((1, 1, 1), (0.80, 0.62, 0.58), around * 0.75)
    hollow = g(x, z, 0.0165, -0.0085, 0.0060, 0.0090) + 0.75 * g(x, z, 0.0290, -0.0215, 0.0140, 0.0050)
    color *= mix((1, 1, 1), (0.74, 0.60, 0.62), np.clip(hollow, 0, 1) * front * 0.75)
    color = mix(color, np.array((0.42, 0.17, 0.13)), np.exp(-((d / 0.09) ** 2)) * front * 0.70)
    fold = np.exp(-((z - top - 0.0048) / 0.0011) ** 2) * step(0.018, 0.024, x) * step(0.052, 0.046, x) * front
    color *= (1 - 0.45 * fold)[:, None]
    # Boca
    lip, line = lips(p)
    lip_tone = mix((0.270, 0.112, 0.090), (0.365, 0.165, 0.130), noise(p, (0.0016, 0.004, 0.0060), 44.0))
    lip_tone *= np.where(z > MOUTH_Z, 0.80, 1.0)[:, None]
    color = mix(color, lip_tone, lip * 0.80)
    color *= (1 - 0.80 * line)[:, None]
    # Narinas e sombras fundas
    nostril = g(x, z, 0.0072, -0.0533, 0.0034, 0.0021, 2.6)
    color *= (1 - 0.90 * np.clip(nostril * 1.2, 0, 1) * front)[:, None]
    color *= (1 - 0.30 * g(x, z, 0.0205, -0.0480, 0.0016, 0.0065) * front)[:, None]
    color *= (1 - 0.30 * g(x, z, 0.0, -0.0590, 0.016, 0.0022) * front)[:, None]
    wrinkle = creases(p)
    color *= mix((1, 1, 1), (0.60, 0.44, 0.38), np.clip(wrinkle, 0, 1) * 0.60)
    # Sombra da barba, com os fios nascendo; ela sobe rala pela face.
    beard = beard_area(a, z)
    shade = np.clip(beard + 0.42 * beard_area(a, z - 0.011) * (1 - lip), 0, 1)
    color *= mix((1, 1, 1), (0.50, 0.45, 0.46), shade * 0.62)
    # Sob a barba cheia, a pele quase some.
    under = mix((0.034, 0.023, 0.017), (0.078, 0.051, 0.035), noise(p, (0.0014, 0.0014, 0.0060), 35.0))
    color = mix(color, under, np.clip(beard * 1.15, 0, 1) * (0.62 + 0.26 * noise(p, 0.0040, 15.0)))
    color = mix(color, np.array((0.060, 0.042, 0.032)), shade * stubble(p) * 0.62)
    brow = brow_area(x, z) * front
    color = mix(color, np.array((0.075, 0.048, 0.034)), brow * 0.70)
    # Couro cabeludo da cor do cabelo, para não aparecer entre as tiras.
    hair = scalp(a, z)
    root = mix((0.022, 0.014, 0.010), (0.060, 0.038, 0.025), paint.strands(p))
    ragged = np.clip(hair * 1.35 - 0.35 * noise(p, 0.0020, 12.0) * (hair < 0.98), 0, 1)
    color = mix(color, root, ragged * 0.94)
    # Sombras de contato: a luz da mata é difusa e não as desenha sozinha.
    shadow = 0.42 * g(x, z, 0.0165, 0.0010, 0.0085, 0.0085) + 0.30 * g(x, z, 0.0310, 0.0030, 0.0180, 0.0060)
    shadow += 0.30 * g(x, z, 0.0175, -0.0300, 0.0050, 0.0160) + 0.34 * g(x, z, 0.0, -0.0580, 0.0170, 0.0040) + 0.30 * g(x, z, 0.0, -0.0850, 0.0150, 0.0032)
    shadow += 0.20 * g(x, z, 0.0500, -0.0560, 0.0120, 0.0160) + 0.22 * g(x, z, 0.0660, 0.0100, 0.0070, 0.0200)
    shadow = shadow * front + 0.42 * step(-0.106, -0.124, z) * step(-0.160, -0.135, z) * step(2.0, 1.2, np.abs(a))
    color *= mix((1, 1, 1), (0.42, 0.34, 0.33), np.clip(shadow, 0, 0.8))
    # Machucados
    marks, halo = cuts(p)
    color *= mix((1, 1, 1), (1.05, 0.55, 0.52), halo * 0.75)
    color = mix(color, mix((0.13, 0.010, 0.008), (0.045, 0.006, 0.005), noise(p, 0.0018, 90.0)), marks * 0.92)
    oily = front * np.clip(step(0.012, 0.030, z) * 0.8 + spot(q, (0, -0.10, H - 0.030), (0.015, 0.04, 0.026)) + 0.4 * spot(q, (0.045, -0.07, H - 0.028), (0.014, 0.04, 0.010)), 0, 1)
    rough = 0.66 - 0.20 * oily + 0.12 * (noise(p, 0.0022, 66.0) - 0.5) + 0.10 * pores
    rough = rough * (1 - lip) + 0.42 * lip - 0.18 * np.exp(-((d / 0.08) ** 2)) * front
    return color, np.clip(rough + hair * 0.15 - marks * 0.2, 0.12, 1)


def face_dirt(p, n):
    where = 0.16 + 0.45 * spot(p, (0.050, -0.06, H - 0.040), (0.018, 0.04, 0.020)) + 0.50 * spot(p, (-0.024, -0.08, H + 0.036), (0.022, 0.04, 0.012))
    _a, z, x = unwrapped(p)
    return (where + 0.35 * step(-0.115, -0.150, z)) * step(0.4, 0.9, lid_distance(x, z))


def lid_color(p, n):
    color = mix((0.40, 0.17, 0.13), (0.48, 0.23, 0.18), noise(p, 0.002))
    return color, np.full(len(p), 0.25)


def ear_color(p, n):
    x = np.abs(p[:, 0])
    color = np.tile(np.array((0.43, 0.225, 0.155)), (len(p), 1))
    color *= (1 + (noise(p, 0.006) - 0.5) * 0.30 + (noise(p, 0.0015) - 0.5) * 0.12)[:, None]
    # O fundo da concha fica escuro; a borda, vermelha.
    deep = step(0.0025, -0.0030, x - 0.0735 - (p[:, 1] - 0.0085 + 0.012) * 0.36)
    color *= mix((1, 1, 1), (0.42, 0.30, 0.27), deep)
    color *= mix((1, 1, 1), (1.08, 0.78, 0.74), step(0.0036, 0.0060, x - 0.0735 - (p[:, 1] + 0.0035) * 0.36) * 0.7)
    return color, 0.60 + 0.1 * noise(p, 0.003)


def eye_color(p, n):
    """Esclera com vasinhos, íris castanho-esverdeada e pupila."""
    dx, dz = np.abs(p[:, 0]) - EYE[0], p[:, 2] - H - EYE[1]
    r = np.hypot(dx, dz)
    turn = np.arctan2(dz, dx)
    ring = np.stack([np.cos(turn) * 0.01, np.sin(turn) * 0.01, r * 0.12 + np.sign(p[:, 0]) * 0.05], 1)
    white = mix((0.47, 0.425, 0.375), (0.38, 0.235, 0.19), np.clip((r - 0.0065) / 0.0085, 0, 1) ** 1.3)
    white *= (1 - 0.35 * bump(np.abs(noise(p, 0.0021, 7.0) - 0.5), 0, 0.03) * np.clip((r - 0.0070) / 0.005, 0, 1))[:, None] * np.array((1.0, 0.98, 0.97))
    fibre = noise(ring, 0.00045, 4.0) * 0.6 + noise(ring, 0.0011, 8.0) * 0.4
    iris = mix((0.026, 0.021, 0.011), (0.125, 0.088, 0.040), fibre)
    iris = mix(iris, np.array((0.110, 0.050, 0.018)), np.exp(-((r - 0.0024) / 0.0011) ** 2) * 0.7)
    iris *= (1 - 0.80 * step(0.0046, 0.0060, r))[:, None]
    color = mix(white, iris, step(0.0062, 0.0056, r))
    color = mix(color, np.array((0.003, 0.003, 0.003)), step(0.0022, 0.0018, r))
    # Sombra da pálpebra de cima sobre o olho.
    top, bottom = lid_line(np.abs(p[:, 0]))
    color *= (1 - 0.72 * step(0.0036, -0.0002, top - dz - EYE[1]) - 0.25 * step(0.0014, 0, dz + EYE[1] - bottom))[:, None]
    # Canto de dentro, rosado.
    color = mix(color, np.array((0.42, 0.17, 0.14)), step(0.0215, 0.0190, np.abs(p[:, 0])) * 0.85)
    return color, np.full(len(p), 0.06)


def flat_zero(p, n):
    return np.zeros(len(p))


def bake_head(item):
    paint.PARTS.update({
        "SkinFace": (face_height, face_color, face_dirt),
        "SkinLid": (flat_zero, lid_color, flat_zero),
        "SkinEar": (lambda p, n: noise(p, 0.0013) * 0.00015 + noise(p, 0.004) * 0.0002, ear_color, lambda p, n: np.full(len(p), 0.15)),
        "Eye": (flat_zero, eye_color, flat_zero),
    })
    paint.bake(item, "head", 2048, keep_uv=True, delta=0.00022)


# --- Fios ----------------------------------------------------------------------

STRIPS = 8


def hair_texture(size=1024):
    """Oito tiras de cabelo em cima e oito de barba embaixo; alfa = fio."""
    color, alpha = np.zeros((size, size, 3), np.float32), np.zeros((size, size), np.float32)
    half, wide = size // 2, size // STRIPS
    v = np.arange(half) / half
    for row, (count, tones, grey) in enumerate(((46, ((0.030, 0.019, 0.013), (0.115, 0.072, 0.045)), 0.10), (30, ((0.040, 0.026, 0.018), (0.165, 0.108, 0.070)), 0.20))):
        for strip in range(STRIPS):
            density = count if strip < 5 else count // 3
            for _ in range(density):
                x0 = random.uniform(0.10, 0.90) * wide
                sway, curl = random.normal(0, 0.09) * wide, random.normal(0, 0.05) * wide
                end = random.uniform(0.62, 1.0)
                tone = np.array(tones[0]) + (np.array(tones[1]) - tones[0]) * random.random() ** 1.3
                if random.random() < grey:
                    tone = np.array((0.33, 0.31, 0.29)) * random.uniform(0.7, 1.1)
                t = np.clip(v / end, 0, 1)
                x = x0 + sway * t**1.5 + curl * np.sin(t * 5 + x0)
                thick = (2.1 if row == 0 else 2.6) * (1 - t**3) * (v < end)
                for k in range(-4, 5):
                    column = np.round(x).astype(int) + k
                    cover = np.clip(thick * 0.5 + 0.5 - np.abs(column - x), 0, 1)
                    valid = (column >= 1) & (column < wide - 1) & (cover > 0)
                    r, c = np.nonzero(valid)[0], strip * wide + column[valid]
                    m = cover[valid]
                    light = 0.55 + 0.75 * t[valid] * (1 - 0.3 * np.abs(k) / 2)
                    r = r + row * half
                    color[r, c] = color[r, c] * (1 - m[:, None]) + tone * light[:, None] * m[:, None]
                    alpha[r, c] = np.maximum(alpha[r, c], m)
    # A cor se espalha para fora dos fios, sem borda clara.
    filled = alpha > 0.05
    color = paint.spread(color, filled, 10)
    srgb = np.clip(color, 0, 1)
    srgb = np.where(srgb <= 0.0031308, srgb * 12.92, 1.055 * srgb ** (1 / 2.4) - 0.055)
    image = bpy.data.images.new("hair_albedo", size, size, alpha=True)
    image.alpha_mode = "CHANNEL_PACKED"
    image.colorspace_settings.name = "Non-Color"
    pixels = np.ones((size, size, 4), np.float32)
    pixels[..., :3], pixels[..., 3] = srgb, alpha
    # Raiz de cada tira no alto da sua metade.
    image.pixels.foreach_set(pixels[::-1].ravel())
    image.filepath_raw = os.path.join(paint.OUT, "hair_albedo.png")
    image.file_format = "PNG"
    image.save()


class Cards:
    def __init__(self):
        self.verts, self.faces, self.uvs, self.normals = [], [], [], []

    def ribbon(self, path, sides, normals, width, row, strip, flat=0.0):
        """Tira ao longo de um caminho; afina na ponta."""
        start, count = len(self.verts), len(path)
        for i, (p, s, n) in enumerate(zip(path, sides, normals)):
            t = i / (count - 1)
            half = width * (1 - 0.35 * t) / 2
            for e in (-1, 1):
                self.verts.append(p + s * half * e)
                self.normals.append(n + s * e * 0.45)
                self.uvs.append(((strip + 0.5 + 0.5 * e) / STRIPS, 1 - (row + 0.01 + 0.98 * t) / 2))
        for i in range(count - 1):
            a = start + i * 2
            self.faces.append((a, a + 1, a + 3, a + 2))

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        layer = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            layer.data[loop.index].uv = self.uvs[loop.vertex_index]
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        normals = np.array(self.normals)
        normals /= np.linalg.norm(normals, axis=1, keepdims=True)
        mesh.normals_split_custom_set_from_vertices([tuple(n) for n in normals])
        mesh.materials.append(bpy.data.materials.new(name))
        item = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(item)
        item.vertex_groups.new(name="Head").add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
        return item


def grow(cards, a, z, flow, length, lift, width, row, segments, spread=0.22, strips=(0, STRIPS)):
    """Fios que seguem flow (direção no espaço) rente à pele."""
    path_a, path_z = np.array(a, float), np.array(z, float)
    p, n = frames(path_a, path_z)
    flow = np.array(flow, float) + random.normal(0, spread, (len(p), 3))
    points, sides, ups = [], [], []
    for i in range(segments + 1):
        t = i / segments
        way = flow - n * (flow * n).sum(1, keepdims=True)
        way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9)
        points.append(p + n * (lift * np.sin(min(1, t * 1.25 + 0.05) * math.pi * 0.62))[:, None])
        sides.append(np.cross(way, n))
        ups.append(n + way * -0.15)
        if i == segments:
            break
        # Anda na superfície: converte o passo em ângulo e altura.
        stride = way * (length / segments)[:, None]
        ea = (surface(path_a + 0.01, path_z) - surface(path_a - 0.01, path_z)) / 0.02
        ez = (surface(path_a, path_z + 0.001) - surface(path_a, path_z - 0.001)) / 0.002
        path_a = path_a + np.clip((stride * ea).sum(1) / np.maximum((ea * ea).sum(1), 2e-4), -0.5, 0.5)
        path_z = np.clip(path_z + (stride * ez).sum(1) / np.maximum((ez * ez).sum(1), 0.2), PROFILE[0, 0], 0.0885)
        p, n = frames(path_a, path_z)
    turn = random.normal(0, 0.28, len(p))
    for k in range(len(turn)):
        tilted = [s[k] * math.cos(turn[k]) + u[k] * math.sin(turn[k]) for s, u in zip(sides, ups)]
        cards.ribbon([q[k] for q in points], tilted, [u[k] for u in ups], width[k], row, int(random.integers(*strips)))


def scatter(count, a_range, z_range, chance):
    """Pontos espalhados por igual na área, aceitos conforme chance."""
    a, z = random.uniform(*a_range, count * 12), random.uniform(*z_range, count * 12)
    weight = chance(a, z) * profile(z)[0] / 0.0755
    keep = random.random(len(a)) < weight
    return a[keep][:count], z[keep][:count]


def build_hair():
    cards = Cards()
    # Cabelo: da camada de baixo para a de cima, penteado para trás.
    for count, lift, length, floor in ((760, 0.0040, 0.036, -0.09), (560, 0.0085, 0.050, 0.005), (380, 0.0150, 0.062, 0.034)):
        a, z = scatter(count, (-math.pi, math.pi), (floor, 0.0880), lambda a, z: (scalp(a, z) > 0.75) * 1.0)
        side = step(0.050, 0.020, z)
        flow = np.stack([np.sin(a) * 0.15 + 0.22 * (1 - side), np.full(len(a), 1.0) * (1 - 0.35 * side) * np.where(np.abs(a) > 2.2, 0.1, 1.0), -0.15 - 0.75 * side - 0.6 * (np.abs(a) > 2.2)], 1)
        size = random.uniform(0.75, 1.2, len(a)) * (1 - 0.42 * side)
        edge = np.where(z < 0.0, 0.85, 1.0)
        grow(cards, a, z, flow, length * size * edge, lift * random.uniform(0.6, 1.25, len(a)) * (1 - 0.45 * side), 0.0115 * random.uniform(0.75, 1.15, len(a)), 0, 4)
    # Franja curta que esconde a linha do cabelo.
    a, z = scatter(230, (-1.15, 1.15), (0.0, 0.070), lambda a, z: ((scalp(a, z) > 0.15) & (scalp(a, z) < 0.80)) * 1.0)
    grow(cards, a, z, np.stack([np.sin(a) * 0.3, np.full(len(a), 1.0), 0.35 + 0 * a], 1), random.uniform(0.016, 0.032, len(a)), random.uniform(0.002, 0.006, len(a)), np.full(len(a), 0.0075), 0, 3, strips=(4, 8))
    # Barba: cai pelo rosto, e o bigode abre para os lados.
    a, z = scatter(2500, (-1.55, 1.55), (-0.130, 0.004), lambda a, z: np.clip(beard_area(a, z) * 1.15 - 0.15, 0, 1))
    x = np.sin(a) * profile(z)[0]
    lip = step(-0.0745, -0.0700, z) * step(0.034, 0.028, np.abs(x))
    flow = np.stack([np.sign(x) * (0.15 + 0.75 * lip) - x * 6 * (1 - lip), 0.10 - 0.40 * step(-0.095, -0.115, z), -1.0 + 0.15 * lip], 1)
    chin = np.exp(-(x / 0.024) ** 2) * step(-0.088, -0.100, z)
    grow(cards, a, z, flow, random.uniform(0.0075, 0.0125, len(a)) * (1 + 0.45 * chin) * (1 - 0.30 * lip), random.uniform(0.0012, 0.0036, len(a)) * (1 + 0.6 * chin), 0.0062 * random.uniform(0.7, 1.2, len(a)), 1, 2, 0.26)
    # Sobrancelhas: sobem no começo e deitam para fora.
    for side in (1, -1):
        x, z = random.uniform(0.0095, 0.0550, 900), random.uniform(0.006, 0.026, 900)
        keep = random.random(900) < brow_area(x, z) ** 1.4
        x, z = x[keep][:230], z[keep][:230]
        out = step(0.010, 0.026, x)
        flow = np.stack([side * (0.25 + 0.9 * out), 0 * x, 0.95 - 1.05 * out], 1)
        grow(cards, side * angle_of(x, z), z, flow, random.uniform(0.0055, 0.0085, len(x)), random.uniform(0.0008, 0.0020, len(x)), np.full(len(x), 0.0023), 1, 2, 0.14)
        # Cílios
        for upper, count, length in ((True, 30, 0.0062), (False, 20, 0.0036)):
            xs = np.linspace(OPEN[0][0] + 0.003, OPEN[1][0] - 0.0005, count)
            zs = lid_line(xs)[0 if upper else 1]
            p, _n = frames(side * angle_of(xs, zs), zs)
            for k in range(count):
                fan = (xs[k] - EYE[0]) / 0.014
                way = np.array((side * fan * 0.45, -1.0, -0.18 if upper else -0.35))
                way /= np.linalg.norm(way)
                tip = p[k] + way * length * 0.6
                end = tip + (way + np.array((0, 0, 0.75 if upper else -0.35))) * length * 0.4
                side_way = np.array((1.0, 0, 0))
                cards.ribbon([p[k], tip, end], [side_way] * 3, [np.array((0, -0.5, 0.8))] * 3, 0.0022, 1, int(random.integers(5, 8)))
    return cards.build("Hair")
