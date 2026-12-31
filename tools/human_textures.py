"""Pinta as texturas do personagem. É usado por build_provisional_human.py.

Cada ponto da textura sabe onde fica no corpo em repouso (braços abertos,
em metros, antes de proportion()). A cor e o relevo são calculados nesse
espaço; por isso não há emendas entre as partes da textura.

Saída, em assets/textures/player/:
    <nome>_albedo.png  cor, sem sujeira
    <nome>_normal.png  relevo do tecido, das dobras e da pele
    <nome>_mask.png    vermelho = onde a sujeira se deposita; verde = aspereza;
                       azul = pele, que recebe poros no shader
"""
import math
import os

import bpy
import numpy as np

OUT = os.path.abspath("assets/textures/player")
# Altura do centro do crânio; precisa ser igual a HEAD_Z do modelo.
HEAD = 1.64


# --- Ferramentas -------------------------------------------------------------

class Noise:
    """Ruído suave em três dimensões, de 0 a 1."""

    def __init__(self, seed=5, size=48):
        self.size = size
        self.grid = np.random.default_rng(seed).random((size, size, size), dtype=np.float32)

    def __call__(self, p, scale, offset=0.0):
        q = p / np.asarray(scale, dtype=np.float32) + offset + 1000.0
        cell = np.floor(q).astype(np.int64)
        f = (q - cell).astype(np.float32)
        f = f * f * (3 - 2 * f)
        a, b = cell % self.size, (cell + 1) % self.size
        result = 0.0
        for ix, wx in ((a[:, 0], 1 - f[:, 0]), (b[:, 0], f[:, 0])):
            for iy, wy in ((a[:, 1], 1 - f[:, 1]), (b[:, 1], f[:, 1])):
                for iz, wz in ((a[:, 2], 1 - f[:, 2]), (b[:, 2], f[:, 2])):
                    result = result + self.grid[ix, iy, iz] * wx * wy * wz
        return result


noise = Noise()


def step(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def bump(value, center, width):
    """1 no centro, 0 a partir de width."""
    return 1 - step(0, width, np.abs(value - center))


def spot(p, center, radius):
    """Mancha macia em volta de um ponto."""
    offset = (p - np.asarray(center)) / np.asarray(radius)
    return np.exp(-np.sum(offset**2, axis=1))


def mix(a, b, t):
    t = np.asarray(t)[:, None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def mirrored(p):
    """O mesmo ponto, trazido para o lado esquerdo do corpo."""
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def cloth_axes(p, n):
    """Direções da trama: u em volta do corpo, v ao longo da peça."""
    sleeve = np.abs(p[:, 0]) > 0.20
    front = np.abs(n[:, 1]) > np.abs(n[:, 0])
    u = np.where(sleeve, np.where(np.abs(n[:, 2]) > np.abs(n[:, 1]), p[:, 1], p[:, 2]), np.where(front, p[:, 0], p[:, 1]))
    return u, np.where(sleeve, p[:, 0], p[:, 2])


# --- Camisa polo -------------------------------------------------------------

GREY_LIGHT, GREY_DARK = (0.29, 0.29, 0.285), (0.135, 0.135, 0.14)
YOKE, PIPING = (0.014, 0.014, 0.017), (0.52, 0.018, 0.014)
GOLD, CREST, THREAD_WHITE = (0.66, 0.36, 0.045), (0.018, 0.050, 0.032), (0.62, 0.61, 0.58)
# Centro do escudo, no lado esquerdo do peito, e metade da largura.
CREST_AT, CREST_HALF = (0.093, 1.366), 0.034


def heather(p):
    """Malha mescla: fios claros e escuros misturados, em traços curtos."""
    threads = noise(p, (0.0034, 0.0034, 0.0013), 4.0) * 0.55 + noise(p, 0.0014, 9.0) * 0.45
    return mix(GREY_DARK, GREY_LIGHT, step(0.18, 0.72, threads))


def yoke(p):
    """Pala da frente, em metros: positiva por dentro, zero na costura curva."""
    x = np.abs(p[:, 0])
    edge = p[:, 2] - (1.300 - 2.8 * np.maximum(x - 0.05, 0) ** 2)
    return np.minimum(np.minimum(edge, 0.166 - x), 0.004 - p[:, 1])


def piping(p):
    """Vivo vermelho: só na costura de baixo da pala."""
    x = np.abs(p[:, 0])
    edge = p[:, 2] - (1.300 - 2.8 * np.maximum(x - 0.05, 0) ** 2)
    return bump(edge, 0, 0.0034) * (x < 0.168) * (p[:, 1] < 0.006)


def triangle(u, v, half):
    """Distância até a borda de um triângulo de pé; negativa por dentro."""
    slope = math.sqrt(3) / 2
    return np.maximum(np.abs(u) * slope + v * 0.5 - half / math.sqrt(3), -v - half / math.sqrt(3))


def crest(p):
    """Escudo inventado para o jogo: montanha e sol em um triângulo dourado."""
    u, v = (p[:, 0] - CREST_AT[0]) / CREST_HALF, (p[:, 2] - CREST_AT[1]) / CREST_HALF
    away = np.where(p[:, 1] < 0, triangle(u, v, 1.0), 9.0)
    peak = np.minimum(np.abs(u + 0.10) * 1.25 + v - 0.02, np.abs(u - 0.30) * 1.25 + v + 0.18)
    sun = np.hypot(u - 0.02, v - 0.28) - 0.13
    drawing = (np.maximum(peak, away + 0.20) < 0) | (sun < 0)
    return away, drawing


def shirt_folds(p):
    q = mirrored(p)
    pull = noise(p + np.stack([p[:, 2] * 0.6, p[:, 2] * 0, p[:, 0] * 0.5], 1), (0.16, 0.16, 0.055), 3.0)
    ridges = 1 - np.abs(pull * 2 - 1)
    # Mais dobras na cintura e na axila do que no peito.
    where = 0.35 + 0.65 * np.maximum(step(1.20, 1.02, p[:, 2]), spot(q, (0.17, 0, 1.36), 0.09))
    return ridges**2 * where


def shirt_height(p, n):
    u, v = cloth_axes(p, n)
    weave = np.sin(u * math.tau / 0.0056) * np.sin(v * math.tau / 0.0056)
    height = weave * 0.00008 + shirt_folds(p) * 0.0042
    front = p[:, 1] < 0
    placket = front * step(1.330, 1.333, p[:, 2]) * step(0.0185, 0.0165, np.abs(p[:, 0]))
    height += placket * 0.0014 - placket * bump(np.abs(p[:, 0]), 0.0135, 0.0014) * 0.0006
    height += piping(p) * 0.0022 + step(0.02, -0.06, crest(p)[0]) * 0.0014
    # Punho e barra, com pontos de costura.
    cuff = step(0.306, 0.309, np.abs(p[:, 0]))
    height += cuff * (0.0010 + 0.0005 * np.sin(p[:, 0] * 0 + np.arctan2(p[:, 1], p[:, 2] - 1.44) * 90))
    return height - bump(p[:, 2], 0.905, 0.0022) * 0.0007


def shirt_color(p, n):
    q, x, z = mirrored(p), p[:, 0], p[:, 2]
    color = heather(p) * (0.88 + 0.24 * noise(p, 0.05))[:, None]
    # A pala preta desbota um pouco nos ombros, onde bate sol.
    black = mix(np.multiply(YOKE, 0.8), np.multiply(YOKE, 1.5), noise(p, 0.004))
    black = mix(black, np.array((0.050, 0.048, 0.050)), step(1.38, 1.48, z) * 0.5 * noise(p, 0.03))
    color = np.where((yoke(p) > 0)[:, None], black, color)
    color = mix(color, PIPING, step(0.25, 0.55, piping(p)))
    away, drawing = crest(p)
    color = mix(color, THREAD_WHITE, away < 0)
    color = mix(color, GOLD, away < -0.07)
    color = mix(color, CREST, (away < -0.17) & ~drawing)
    # Gasto na barra e no punho.
    worn = bump(z, 0.888, 0.010) * 0.30 + bump(np.abs(x), 0.338, 0.008) * 0.12
    color = mix(color, np.array((0.46, 0.45, 0.43)), np.clip(worn * (0.5 + noise(p, 0.02)), 0, 1))
    placket = (p[:, 1] < 0) * step(1.330, 1.333, z)
    color *= (1 - placket * bump(np.abs(x), 0.0185, 0.0022) * 0.5)[:, None]
    color *= (0.80 + 0.32 * shirt_folds(p))[:, None]
    # Suor seco no pescoço, na axila e no meio das costas.
    sweat = np.maximum(spot(q, (0.17, 0.0, 1.35), (0.06, 0.09, 0.06)), spot(p, (0, 0.11, 1.38), (0.07, 0.08, 0.09)) * 0.8)
    color *= (1 - 0.30 * sweat * step(0.2, 0.7, noise(p, 0.035)))[:, None]
    return color, np.full(len(p), 0.93)


def shirt_dirt(p, n):
    where = 0.30 + 0.5 * step(1.12, 0.92, p[:, 2]) + 0.45 * spot(p, (-0.16, 0, 1.40), 0.13)
    where += 0.55 * spot(p, (0.06, 0.12, 1.12), (0.10, 0.08, 0.10)) + 0.45 * spot(p, (-0.07, -0.12, 1.10), (0.07, 0.08, 0.09))
    return where


# --- Jeans -------------------------------------------------------------------

DENIM, FADED, THREAD = (0.011, 0.020, 0.050), (0.085, 0.130, 0.215), (0.40, 0.21, 0.065)


def denim_folds(p):
    slanted = p + np.stack([p[:, 0] * 0, p[:, 0] * 0, p[:, 1] * 0.5 + np.abs(p[:, 0]) * 0.4], 1)
    ridges = 1 - np.abs(noise(slanted, (0.13, 0.13, 0.032), 9.0) * 2 - 1)
    z = p[:, 2]
    where = 0.15 + 0.6 * bump(z, 0.52, 0.13) + 0.9 * step(0.34, 0.20, z) + 0.6 * bump(z, 0.83, 0.10)
    return ridges**2 * np.clip(where, 0, 1)


def pocket(p):
    """Distância até a borda do bolso de trás; negativa por dentro."""
    q = mirrored(p)
    side, up = np.abs(q[:, 0] - 0.088) - 0.052, np.abs(q[:, 2] - 0.795) - 0.062
    # Base em ponta, como em todo jeans.
    point = (0.733 + np.abs(q[:, 0] - 0.088) * 0.35) - q[:, 2]
    return np.where(p[:, 1] > 0.02, np.maximum(np.maximum(side, up), point), 1.0)


def stitches(distance, along):
    return bump(distance, 0, 0.0016) * (np.sin(along * math.tau / 0.0075) > -0.35)


def leg_seams(p):
    return np.where(np.abs(np.abs(p[:, 0]) - 0.093) > 0.02, np.abs(p[:, 1] - 0.012), 1.0)


def denim_height(p, n):
    u = np.where(np.abs(n[:, 1]) > np.abs(n[:, 0]), p[:, 0], p[:, 1])
    twill = np.sin((u * 0.8 + p[:, 2]) * math.tau / 0.0050)
    height = twill * 0.00008 + denim_folds(p) * 0.0045
    height += step(0.0015, -0.0015, pocket(p)) * 0.0012
    height += bump(leg_seams(p), 0, 0.005) * 0.0012
    return height - bump(p[:, 2], 0.215, 0.0025) * 0.0010


def denim_color(p, n):
    q, y, z = mirrored(p), p[:, 1], p[:, 2]
    u = np.where(np.abs(n[:, 1]) > np.abs(n[:, 0]), p[:, 0], y)
    front, back = step(0.02, -0.05, y), step(0.02, 0.06, y)
    # Desbota onde o tecido roça: coxas, joelhos, assento e crista das dobras.
    fade = 0.10 + 0.58 * front * bump(z, 0.68, 0.24) * bump(q[:, 0], 0.095, 0.085)
    fade += 0.42 * front * spot(q, (0.095, -0.06, 0.50), (0.05, 0.06, 0.07))
    fade += 0.38 * back * spot(q, (0.09, 0.10, 0.78), (0.07, 0.07, 0.09))
    fade += 0.24 * denim_folds(p) + 0.45 * bump(z, 0.196, 0.012)
    streaks = noise(p, (0.004, 0.004, 0.09), 2.0)
    fade = np.clip(fade * (0.70 + 0.6 * streaks) + (noise(p, 0.03) - 0.5) * 0.18, 0, 1)
    color = mix(DENIM, FADED, fade)
    # Trama: fios brancos aparecem na diagonal.
    twill = np.sin((u * 0.8 + z) * math.tau / 0.0050) * 0.5 + 0.5
    color *= (0.80 + 0.30 * twill + 0.22 * (noise(p, 0.0022) - 0.5))[:, None]
    edge, seam = pocket(p), leg_seams(p)
    color *= (1 - 0.45 * np.maximum(bump(edge, 0, 0.003), bump(seam, 0, 0.0025)))[:, None]
    along = np.where(np.abs(np.abs(q[:, 0] - 0.088) - 0.052) < 0.008, z, p[:, 0])
    thread = np.maximum.reduce([stitches(edge + 0.004, along), stitches(edge + 0.009, along), stitches(seam - 0.006, z), stitches(z - 0.215, u)])
    color = mix(color, THREAD, thread * 0.75)
    color *= (0.76 + 0.34 * denim_folds(p))[:, None]
    return color, np.full(len(p), 0.90)


def denim_dirt(p, n):
    q, z = mirrored(p), p[:, 2]
    where = 0.22 + 0.75 * step(0.42, 0.20, z)
    where += 0.75 * spot(q, (0.095, -0.06, 0.50), (0.06, 0.08, 0.08)) + 0.45 * spot(p, (-0.08, 0.10, 0.76), (0.09, 0.09, 0.10))
    return where


# --- Pele --------------------------------------------------------------------

SKIN = (0.44, 0.25, 0.165)


def veins(p):
    """Veias no antebraço e no dorso da mão."""
    q = mirrored(p)
    line = np.abs(noise(q, (0.09, 0.028, 0.05), 6.0) - 0.5)
    return bump(line, 0, 0.035) * step(0.52, 0.60, q[:, 0]) * step(0.80, 0.77, q[:, 0]) * step(1.435, 1.45, p[:, 2])


def wrinkles(p):
    """Rugas da testa, do canto dos olhos e do pescoço."""
    h, x, y, z = HEAD, np.abs(p[:, 0]), p[:, 1], p[:, 2]
    wave = z + 0.0022 * np.sin(x * 95) + (noise(p, 0.02) - 0.5) * 0.004
    brow = np.maximum.reduce([bump(wave, h + c, 0.0022) for c in (0.030, 0.040, 0.050)])
    lines = brow * step(-0.055, -0.075, y) * step(0.045, 0.030, x)
    crow = np.maximum.reduce([bump(z - (x - 0.045) * c, h - 0.006, 0.0014) for c in (-0.5, 0.0, 0.5)])
    lines = np.maximum(lines, crow * step(0.043, 0.047, x) * step(0.062, 0.055, x) * step(-0.03, -0.045, y) * 0.8)
    folds = np.maximum.reduce([bump(wave, c, 0.0022) for c in (1.500, 1.517, 1.532)])
    return np.maximum(lines, folds * step(1.545, 1.538, z) * step(0.09, 0.08, x) * 0.7)


def face_lines(p):
    """Marcas de expressão: entre as sobrancelhas, bolsas dos olhos e do nariz à boca."""
    h, x, y, z = HEAD, np.abs(p[:, 0]), p[:, 1], p[:, 2]
    front = step(-0.045, -0.065, y)
    wobble = (noise(p, 0.012, 9.0) - 0.5) * 0.004
    frown = bump(x + wobble * 0.5, 0.009, 0.0016) * step(h + 0.004, h + 0.010, z) * step(h + 0.032, h + 0.022, z)
    bag = np.maximum(bump(z - (x - 0.030) ** 2 * 9 + wobble, h - 0.021, 0.0018), 0.6 * bump(z - (x - 0.032) ** 2 * 7 + wobble, h - 0.028, 0.0016))
    bag = bag * step(0.012, 0.018, x) * step(0.056, 0.046, x)
    smile = bump(x - (h - 0.040 - z) * 0.55 + wobble, 0.024, 0.0042) * step(h - 0.032, h - 0.042, z) * step(h - 0.092, h - 0.080, z)
    # Rede de linhas finas, que só aparece de perto.
    fine = np.abs(noise(p, (0.007, 0.007, 0.0034), 51.0) - 0.5)
    return np.maximum.reduce([frown * 0.55, bag * 0.42, smile * 0.45, bump(fine, 0, 0.05) * 0.28]) * front


def knuckles(p):
    q = mirrored(p)
    folds = np.abs(np.sin((q[:, 0] - 0.826) * math.tau / 0.0065))
    return (np.maximum(bump(q[:, 0], 0.828, 0.012), bump(q[:, 0], 0.785, 0.010))) * step(1.436, 1.442, p[:, 2]) * folds


def skin_height(p, n):
    pores = noise(p, 0.0021) * 0.6 + noise(p, 0.0045) * 0.4
    return pores * 0.00034 - wrinkles(p) * 0.0014 - face_lines(p) * 0.0013 + (noise(p, 0.0095, 23.0) - 0.5) * 0.0011 * step(1.55, 1.58, p[:, 2]) + veins(p) * 0.0008 - knuckles(p) * 0.0002


def skin_color(p, n):
    h, q = HEAD, mirrored(p)
    x, y, z = q[:, 0], p[:, 1], p[:, 2]
    color = np.tile(np.asarray(SKIN), (len(p), 1))
    # Manchas de tom em várias escalas: é o que separa pele de plástico.
    for scale, amount in ((0.045, 0.13), (0.012, 0.08), (0.003, 0.07)):
        color *= (1 + (noise(p, scale, scale * 90) - 0.5) * 2 * amount)[:, None]
    red = 0.55 * spot(q, (0.048, -0.070, h - 0.030), (0.022, 0.03, 0.020)) + 0.6 * spot(p, (0, -0.110, h - 0.040), (0.018, 0.02, 0.018))
    red += 0.5 * step(0.068, 0.078, x) * (z > 1.55) + 0.12 * knuckles(p) + 0.45 * spot(q, (0.43, 0.03, 1.44), (0.035, 0.04, 0.04))
    red += 0.35 * step(1.545, 1.50, z) * (x < 0.2) + 0.3 * step(0.74, 0.85, x)
    color *= mix((1, 1, 1), (1.12, 0.74, 0.70), np.clip(red, 0, 1))
    # Sol: antebraços mais escuros do que a parte coberta pela manga.
    color *= (1 - 0.14 * step(0.36, 0.50, x))[:, None]
    # Olheiras e sombra da barba por fazer.
    color *= mix((1, 1, 1), (0.72, 0.62, 0.66), 0.75 * spot(q, (0.030, -0.078, h - 0.020), (0.016, 0.02, 0.008)))
    beard = step(h - 0.040, h - 0.062, z) * step(0.030, -0.005, y) * (z > 1.505) * (x < 0.1)
    hairs = step(0.45, 0.75, noise(p, 0.0022))
    color *= mix((1, 1, 1), (0.50, 0.46, 0.47), np.clip(beard * (0.45 + 0.25 * hairs), 0, 1))
    freckles = step(0.74, 0.82, noise(p, 0.0042, 40.0)) * step(0.40, 0.65, noise(p, 0.05, 11.0))
    color *= (1 - 0.12 * freckles)[:, None]
    # Rosto: sol na testa e no nariz, manchas da idade, vasinhos e pintas.
    face = step(1.555, 1.575, z) * step(0.03, -0.01, y)
    sun = np.maximum(step(h + 0.012, h + 0.045, z), spot(p, (0, -0.10, h - 0.020), (0.020, 0.03, 0.035)))
    color *= mix((1, 1, 1), (0.90, 0.77, 0.70), face * sun * 0.75)
    blotch = step(0.52, 0.78, noise(p, 0.0135, 61.0))
    color *= mix((1, 1, 1), (0.86, 0.68, 0.62), face * blotch * 0.55)
    spots = step(0.70, 0.80, noise(p, 0.0062, 77.0)) * step(0.35, 0.60, noise(p, 0.030, 19.0))
    color *= mix((1, 1, 1), (0.68, 0.55, 0.47), face * spots * 0.55)
    vessels = bump(np.abs(noise(p, 0.0065, 33.0) - 0.5), 0, 0.035) * np.clip(red, 0, 1)
    color *= mix((1, 1, 1), (0.95, 0.60, 0.58), face * vessels * 0.55)
    mole = np.maximum(spot(p, (0.052, -0.066, h - 0.036), 0.0022), spot(p, (-0.040, -0.074, h + 0.026), 0.0018))
    color = mix(color, np.array((0.10, 0.055, 0.04)), np.clip(mole * 1.4, 0, 1) * 0.8)
    # Fios curtos subindo pelo rosto, acima da barba cheia.
    stubble = step(0.60, 0.80, noise(p, (0.0016, 0.0016, 0.0034), 87.0)) * step(h - 0.012, h - 0.050, z) * step(0.022, 0.036, x)
    color *= (1 - 0.34 * face * stubble)[:, None]
    color *= (1 - 0.34 * face_lines(p))[:, None]
    # Pálpebras: pele fina, mais escura e avermelhada.
    lid = spot(q, (0.030, -0.079, h + 0.001), (0.017, 0.02, 0.008))
    color *= mix((1, 1, 1), (0.76, 0.60, 0.56), np.clip(lid * 1.3, 0, 1))
    # Pelos do antebraço, ao longo do braço.
    arm = step(0.46, 0.52, x) * step(0.72, 0.68, x) * step(1.425, 1.45, z)
    color *= (1 - 0.22 * arm * step(0.60, 0.80, noise(p, (0.014, 0.0018, 0.0018), 21.0)))[:, None]
    color = mix(color, np.array((0.27, 0.19, 0.17)), veins(p) * 0.30)
    color *= (1 - 0.28 * wrinkles(p) - 0.08 * knuckles(p))[:, None]
    # Unhas, com terra embaixo.
    nail = (step(0.845, 0.848, x) * step(0.4, 0.7, n[:, 2]))
    color = mix(color, np.array((0.50, 0.31, 0.24)), nail * 0.8)
    # Testa e nariz são mais oleosos; as faces, foscas.
    rough = 0.72 - 0.20 * face * sun + 0.10 * noise(p, 0.004)
    return color, rough


def skin_dirt(p, n):
    q = mirrored(p)
    where = 0.10 + 0.55 * step(0.42, 0.62, q[:, 0]) * step(1.45, 1.42, p[:, 2]) + 0.35 * step(0.74, 0.84, q[:, 0])
    return where + 0.40 * spot(p, (-0.05, -0.07, HEAD - 0.02), 0.03) + 0.35 * spot(p, (0.03, -0.08, HEAD + 0.04), 0.028)


# --- Botas -------------------------------------------------------------------

def boot_height(p, n):
    q, z = mirrored(p), p[:, 2]
    creases = (1 - np.abs(noise(p, (0.05, 0.010, 0.03), 4.0) * 2 - 1)) * bump(p[:, 1], -0.085, 0.045)
    lace = bump((z + p[:, 1] * 0.6 + 1) % 0.018, 0.009, 0.0045) * laces(q)
    return noise(p, 0.003) * 0.0004 + creases * 0.0022 + lace * 0.0022 - bump(z, 0.026, 0.002) * 0.0014


def laces(q):
    return step(0.024, 0.020, np.abs(q[:, 0] - 0.097)) * step(-0.030, -0.040, q[:, 1]) * step(-0.115, -0.105, q[:, 1]) * step(0.045, 0.055, q[:, 2])


def boot_color(p, n):
    q, z = mirrored(p), p[:, 2]
    color = mix((0.060, 0.033, 0.019), (0.125, 0.074, 0.043), noise(p, 0.02) * 0.6 + noise(p, 0.004) * 0.4)
    scuffs = step(0.62, 0.80, noise(p, (0.006, 0.02, 0.006), 8.0)) * step(-0.08, -0.16, p[:, 1])
    color = mix(color, np.array((0.22, 0.155, 0.10)), scuffs * 0.7)
    lace = bump((z + p[:, 1] * 0.6 + 1) % 0.018, 0.009, 0.0045) * laces(q)
    color = mix(color, np.array((0.20, 0.16, 0.10)), lace)
    color = mix(color, np.array((0.016, 0.014, 0.013)), step(0.027, 0.025, z))
    return color, 0.62 + 0.25 * noise(p, 0.02)


def boot_dirt(p, n):
    return 0.45 + 0.75 * step(0.12, 0.02, p[:, 2])


# --- Cabelo, barba e peças pequenas ------------------------------------------

def strands(p):
    return noise(p, (0.0036, 0.060, 0.0080), 5.0) * 0.6 + noise(p, (0.0020, 0.040, 0.0045), 2.0) * 0.4


def hair_part(base, light):
    def height(p, n):
        return strands(p) * 0.0016

    def color(p, n):
        tone = mix(np.multiply(base, 0.55), light, strands(p))
        # Alguns fios brancos: é um homem de meia-idade.
        grey = step(0.62, 0.85, noise(p, (0.0024, 0.05, 0.0050), 31.0)) * step(0.045, 0.072, np.abs(p[:, 0]))
        return mix(tone, np.array((0.26, 0.24, 0.22)), grey * 0.35), 0.55 + 0.2 * strands(p)

    return height, color, lambda p, n: np.full(len(p), 0.20)


def plain(color, rough, dirt=0.15):
    return (lambda p, n: np.zeros(len(p)),
            lambda p, n: (np.tile(np.asarray(color, dtype=float), (len(p), 1)), np.full(len(p), rough)),
            lambda p, n: np.full(len(p), dirt))


def trim_color(p, n):
    color = heather(p) * 0.92
    return color, np.full(len(p), 0.93)


PARTS = {
    "Skin": (skin_height, skin_color, skin_dirt),
    "Shirt": (shirt_height, shirt_color, shirt_dirt),
    "ShirtTrim": (lambda p, n: noise(p, 0.004) * 0.0003, trim_color, lambda p, n: np.full(len(p), 0.35)),
    "Trousers": (denim_height, denim_color, denim_dirt),
    "Boots": (boot_height, boot_color, boot_dirt),
    "Hair": hair_part((0.045, 0.028, 0.018), (0.105, 0.066, 0.040)),
    "Beard": hair_part((0.075, 0.052, 0.038), (0.150, 0.108, 0.080)),
    "Lips": plain((0.30, 0.13, 0.10), 0.5, 0.05),
    "EyeWhite": plain((0.62, 0.58, 0.53), 0.35, 0.0),
    "EyeDark": plain((0.03, 0.018, 0.012), 0.25, 0.0),
    "Button": plain((0.020, 0.020, 0.022), 0.35),
    "Dark": plain((0.02, 0.018, 0.016), 0.45),
}


# --- Da malha para a imagem --------------------------------------------------

def unwrap(item, margin, repack):
    bpy.ops.object.select_all(action="DESELECT")
    item.select_set(True)
    bpy.context.view_layer.objects.active = item
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=margin, area_weight=0.6, scale_to_bounds=False)
    if repack:
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.average_islands_scale()
        bpy.ops.object.mode_set(mode="OBJECT")
        enlarge_head(item.data)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.pack_islands(shape_method="CONCAVE", rotate=True, scale=True, margin_method="FRACTION", margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")


def enlarge_head(mesh, factor=2.0):
    """Dá à cabeça mais pixels por centímetro: é o que a câmera vê de perto."""
    uv = mesh.uv_layers.active.data
    group = list(range(len(mesh.polygons)))

    def root(i):
        while group[i] != i:
            group[i] = group[group[i]]
            i = group[i]
        return i

    # Faces que dividem uma aresta com as mesmas coordenadas são da mesma peça.
    seen = {}
    for face in mesh.polygons:
        loops = list(face.loop_indices)
        for a, b in zip(loops, loops[1:] + loops[:1]):
            ends = [(mesh.loops[k].vertex_index, round(uv[k].uv.x, 5), round(uv[k].uv.y, 5)) for k in (a, b)]
            other = seen.setdefault(tuple(sorted(ends)), face.index)
            group[root(face.index)] = root(other)
    pieces = {}
    for face in mesh.polygons:
        pieces.setdefault(root(face.index), []).append(face)
    for faces in pieces.values():
        area = sum(face.area for face in faces)
        if sum(face.center.z * face.area for face in faces) / area > 1.555:
            for face in faces:
                for k in face.loop_indices:
                    uv[k].uv *= factor


def rasterize(uv, size):
    """Para cada pixel, o triângulo que o cobre e os pesos dos três cantos."""
    owner = np.full((size, size), -1, dtype=np.int32)
    weights = np.zeros((size, size, 3), dtype=np.float32)
    points = uv * size - 0.5
    for index, (a, b, c) in enumerate(points):
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9:
            continue
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1, size)
        x, y = np.arange(x0, x1)[None, :], np.arange(y0, y1)[:, None]
        wb = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        wc = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        w = np.stack(np.broadcast_arrays(1 - wb - wc, wb, wc), -1)
        inside = w.min(-1) >= -1e-4
        owner[y0:y1, x0:x1][inside] = index
        weights[y0:y1, x0:x1][inside] = w[inside]
    return owner, weights


def spread(image, filled, rounds):
    """Estende as bordas, para os níveis reduzidos não misturarem o fundo."""
    filled = filled.copy()
    for _ in range(rounds):
        for axis, way in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near = np.roll(filled, way, axis) & ~filled
            image[near] = np.roll(image, way, axis)[near]
            filled |= near
    image[~filled] = image[filled].mean(0)
    return image


def save(name, image):
    size = image.shape[0]
    target = bpy.data.images.new(name, size, size, alpha=False)
    target.colorspace_settings.name = "Non-Color"
    pixels = np.ones((size, size, 4), dtype=np.float32)
    pixels[..., :3] = image
    target.pixels.foreach_set(pixels.ravel())
    target.filepath_raw = os.path.join(OUT, name + ".png")
    target.file_format = "PNG"
    target.save()


def bake(item, name, size, margin=0.002, repack=True):
    """Abre a malha e pinta. repack encaixa melhor peças de contorno irregular. O material de cada face diz de que ela é feita."""
    os.makedirs(OUT, exist_ok=True)
    unwrap(item, margin, repack)
    mesh = item.data
    mesh.calc_loop_triangles()
    count = len(mesh.loop_triangles)
    corners, loops, slots = np.empty(count * 3, np.int32), np.empty(count * 3, np.int32), np.empty(count, np.int32)
    mesh.loop_triangles.foreach_get("vertices", corners)
    mesh.loop_triangles.foreach_get("loops", loops)
    mesh.loop_triangles.foreach_get("material_index", slots)
    positions, normals = np.empty(len(mesh.vertices) * 3), np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", positions)
    mesh.vertices.foreach_get("normal", normals)
    uv = np.empty(len(mesh.loops) * 2)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    corners = corners.reshape(-1, 3)
    points, normals = positions.reshape(-1, 3)[corners], normals.reshape(-1, 3)[corners]
    uv = uv.reshape(-1, 2)[loops].reshape(-1, 3, 2)

    owner, weights = rasterize(uv, size)
    filled = owner >= 0
    tri, w = owner[filled], weights[filled][..., None]
    p = (points[tri] * w).sum(1)
    n = (normals[tri] * w).sum(1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    # Direção em que U cresce, sobre a superfície.
    e1, e2 = points[:, 1] - points[:, 0], points[:, 2] - points[:, 0]
    d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
    sign = np.sign(d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1])
    tangent = ((e1 * d2[:, 1:] - e2 * d1[:, 1:]) * sign[:, None])[tri]
    tangent -= n * (tangent * n).sum(1, keepdims=True)
    tangent /= np.maximum(np.linalg.norm(tangent, axis=1, keepdims=True), 1e-9)
    across = np.cross(n, tangent) * sign[tri][:, None]

    color, normal, mask = np.zeros((len(p), 3)), np.zeros((len(p), 3)), np.zeros((len(p), 3))
    used = slots[tri]
    delta = 0.0007
    for index, slot in enumerate(mesh.materials):
        here = used == index
        if not here.any():
            continue
        height, paint, dirt = PARTS[slot.name.split(".")[0]]
        q, m, t, b = p[here], n[here], tangent[here], across[here]
        color[here], rough = paint(q, m)
        slope_t = (height(q + t * delta, m) - height(q - t * delta, m)) / (2 * delta)
        slope_b = (height(q + b * delta, m) - height(q - b * delta, m)) / (2 * delta)
        relief = np.stack([-slope_t, -slope_b, np.ones(len(q))], 1)
        normal[here] = relief / np.linalg.norm(relief, axis=1, keepdims=True)
        # A sujeira se junta em manchas e respingos, mais onde o corpo roçou.
        patches = noise(q, 0.055, 13.0) * 0.55 + noise(q, 0.017, 7.0) * 0.30 + noise(q, 0.005, 3.0) * 0.15
        level = np.clip(dirt(q, m), 0, 1.2)
        stain = step(0.78 - 0.42 * level, 1.02 - 0.42 * level, patches) * np.minimum(level * 1.6, 1)
        splash = step(0.80, 0.86, noise(q, 0.0075, 17.0)) * step(0.25, 0.7, level)
        mask[here, 0] = np.maximum(np.maximum(stain, splash * 0.8), level * 0.16)
        mask[here, 1] = rough
        mask[here, 2] = slot.name.startswith("Skin")

    srgb = np.clip(color, 0, 1)
    srgb = np.where(srgb <= 0.0031308, srgb * 12.92, 1.055 * srgb ** (1 / 2.4) - 0.055)
    for suffix, values in (("albedo", srgb), ("normal", normal * 0.5 + 0.5), ("mask", mask)):
        image = np.zeros((size, size, 3), dtype=np.float32)
        image[filled] = values
        save(f"{name}_{suffix}", spread(image, filled, 6))
    print(f"TEXTURA {name}: {size} px, {filled.mean() * 100:.0f}% aproveitados")
