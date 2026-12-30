"""Gera os sons provisórios de respiração, sem gravações de terceiros.

Uso, na pasta do projeto:
    python3 tools/build_provisional_sounds.py
"""
import wave

import numpy as np

RATE = 44100
random = np.random.default_rng(7)


def breath(seconds, low, high, attack, gain):
    """Ruído filtrado em uma faixa de frequência, com entrada e saída suaves."""
    count = int(seconds * RATE)
    spectrum = np.fft.rfft(random.normal(size=count))
    freq = np.fft.rfftfreq(count, 1 / RATE)
    center, width = (low + high) / 2, (high - low) / 2
    shape = np.exp(-(((freq - center) / width) ** 2)) + 0.35 * np.exp(-(((freq - center * 2.3) / width) ** 2))
    sound = np.fft.irfft(spectrum * shape, count)
    t = np.linspace(0, 1, count)
    envelope = np.minimum(t / attack, 1) ** 1.5 * np.clip((1 - t) / (1 - attack), 0, 1) ** 1.6
    return gain * envelope * sound / np.abs(sound).max()


def save(name, sound):
    data = (np.clip(sound, -1, 1) * 32767).astype("<i2")
    with wave.open(f"assets/audio/player/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(data.tobytes())


silence = np.zeros(int(0.12 * RATE))
# Um ciclo de respiração ofegante: inspira e expira.
save("tired_breath", np.concatenate([breath(0.45, 900, 1900, 0.6, 0.35), silence,
                                     breath(0.60, 400, 1100, 0.25, 0.6), silence]))
# Esforço curto e expiração longa, para o pulo negado.
save("jump_denied", np.concatenate([breath(0.16, 250, 700, 0.3, 0.8), breath(0.75, 350, 1000, 0.15, 0.7)]))
