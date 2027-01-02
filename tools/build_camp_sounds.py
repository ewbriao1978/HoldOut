"""Gera os sons provisórios do acampamento: fogo, isqueiro e palha.

Uso, na pasta do projeto (requer numpy):
    python3 tools/build_camp_sounds.py
"""
import os
import wave

import numpy as np

RATE = 32000
random = np.random.default_rng(5)


def noise(low, high, slope, count):
    freq = np.fft.rfftfreq(count, 1 / RATE)
    spectrum = random.normal(size=freq.size) + 1j * random.normal(size=freq.size)
    gain = np.clip((freq - low) / (low * 0.5 + 1), 0, 1) * np.clip((high - freq) / (high * 0.2), 0, 1)
    sound = np.fft.irfft(spectrum * gain * np.maximum(freq, 20.0) ** slope, count)
    return sound / np.abs(sound).max()


def save(name, sound, gain):
    os.makedirs("assets/audio/camp", exist_ok=True)
    sound = gain * sound / np.abs(sound).max()
    with wave.open(f"assets/audio/camp/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


# Fogo: um sopro grave e estalos soltos. Repete sem emenda.
count = RATE * 8
fire = noise(40, 900, -0.8, count) * 0.35
for _ in range(150):
    size = random.integers(80, 700)
    snap = random.normal(size=size) * np.exp(-np.arange(size) / (size * 0.12)) * random.random() ** 4
    np.add.at(fire, (random.integers(count) + np.arange(size)) % count, snap * 0.7)
save("fire", fire, 0.6)

# Isqueiro: a roda raspa duas vezes e a chama pega.
s = np.arange(int(RATE * 0.9)) / RATE
light = np.zeros(s.size)
for at, strength in ((0.05, 0.6), (0.38, 1.0)):
    light += noise(2500, 12000, 0, s.size) * strength * np.where(s > at, np.exp(-(s - at) / 0.03), 0)
light += noise(80, 900, -0.5, s.size) * 0.5 * np.clip((s - 0.42) / 0.08, 0, 1) * np.exp(-np.clip(s - 0.5, 0, None) / 0.15)
save("lighter", light, 0.5)

# Mãos trabalhando: palha e galhos mexidos.
s = np.arange(int(RATE * 1.6)) / RATE
work = np.zeros(s.size)
for at in (0.05, 0.38, 0.62, 1.05):
    work += noise(900, 9000, -0.3, s.size) * random.uniform(0.5, 1.0) * np.where(s > at, (s - at) * 14 * np.exp(-(s - at) / 0.07), 0)
save("work", work, 0.4)

# Fogo que se apaga na chuva.
s = np.arange(int(RATE * 1.4)) / RATE
save("hiss_out", noise(1800, 11000, -0.2, s.size) * np.clip(s / 0.03, 0, 1) * np.exp(-s / 0.35), 0.45)

# Motor do avião de busca: a hélice e seus harmônicos, com um vaivém lento.
# Frequências inteiras em 4 s: repete sem emenda.
count = RATE * 4
at = np.arange(count) / RATE
motor = sum(np.sin(2 * np.pi * 42.5 * k * at + 1.7 * k) / k ** 0.9 for k in range(1, 12))
motor = motor * (1 + 0.18 * np.sin(2 * np.pi * 1.25 * at)) + noise(60, 500, -0.5, count) * 0.8
save("plane", motor, 0.6)
