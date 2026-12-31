"""Gera as vozes e os ruídos provisórios dos bichos, sem gravações de terceiros.

Uso, na pasta do projeto (requer numpy):
    python3 tools/build_fauna_sounds.py
"""
import wave

import numpy as np

RATE = 44100
random = np.random.default_rng(5)


def band(seconds, low, high):
    """Ruído limitado a uma faixa de frequências."""
    count = int(seconds * RATE)
    spectrum = np.fft.rfft(random.normal(size=count))
    freq = np.fft.rfftfreq(count, 1 / RATE)
    edge = (high - low) * 0.15
    shape = np.clip((freq - low) / edge, 0, 1) * np.clip((high - freq) / edge, 0, 1)
    sound = np.fft.irfft(spectrum * shape, count)
    return sound / np.abs(sound).max()


def voice(seconds, pitch, harmonics, rough=0.0):
    """Voz com harmônicos; pitch recebe t de 0 a 1 e devolve a frequência."""
    count = int(seconds * RATE)
    t = np.linspace(0, 1, count)
    wobble = 1 + rough * band(seconds, 20, 160)
    phase = np.cumsum(pitch(t) * wobble) * 2 * np.pi / RATE
    return sum(a * np.sin(phase * (k + 1)) for k, a in enumerate(harmonics)) / sum(harmonics)


def shape(sound, attack=0.05, release=0.3):
    t = np.linspace(0, 1, len(sound))
    return sound * np.clip(t / attack, 0, 1) * np.clip((1 - t) / release, 0, 1)


def save(name, sound, gain=0.8):
    sound = gain * sound / np.abs(sound).max()
    with wave.open(f"assets/audio/fauna/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((np.clip(sound, -1, 1) * 32767).astype("<i2").tobytes())


# Cauda da jararaca batendo nas folhas secas: estalos a 38 por segundo.
t = np.arange(int(2.0 * RATE)) / RATE
save("tail_rattle", band(2.0, 1800, 9000) * (0.12 + np.clip(np.sin(2 * np.pi * 38 * t), 0, 1) ** 5), 0.6)
# Chiado da aranha: cerdas esfregadas, em ondas.
t = np.arange(int(1.6 * RATE)) / RATE
save("spider_hiss", shape(band(1.6, 3000, 11000) * (0.35 + 0.65 * np.abs(np.sin(2 * np.pi * 5.5 * t))), 0.08, 0.3), 0.6)
# Grito áspero da araracanga, em duas partes.
rich = [1, 0.9, 0.8, 0.75, 0.6, 0.5, 0.4, 0.3, 0.25, 0.2]
first = shape(voice(0.42, lambda t: 620 + 260 * np.sin(np.pi * t), rich, 0.5) + 0.5 * band(0.42, 1200, 5000), 0.06, 0.4)
second = shape(voice(0.60, lambda t: 720 - 230 * t, rich, 0.6) + 0.5 * band(0.60, 1200, 5000), 0.05, 0.5)
save("macaw_call", np.concatenate([first, np.zeros(int(0.10 * RATE)), second]))
# Alarme do macaco-prego: assobios curtos que caem, seguidos de estalos.
chirps = []
for k in range(4):
    chirps += [shape(voice(0.11, lambda t: 2900 - 1300 * t, [1, 0.5, 0.25, 0.1], 0.15), 0.08, 0.5), np.zeros(int((0.07 + 0.03 * k) * RATE))]
save("capuchin_alarm", np.concatenate(chirps))
