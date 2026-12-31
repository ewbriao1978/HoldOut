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


def gulp():
    """Um gole: a água escorre na mão e desce pela garganta, em tom que cai."""
    count = int(0.42 * RATE)
    t = np.arange(count) / RATE
    pitch = np.where(t < 0.2, 0, 210 - 330 * (t - 0.2))
    throat = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-(((t - 0.27) / 0.045) ** 2))
    water = breath(0.42, 1500, 3200, 0.3, 0.22)
    return 0.55 * throat + water


def bite():
    """Mordida em fruta macia: estalos curtos e abafados, e depois a mastigação."""
    sound = np.zeros(int(1.0 * RATE))
    for start, gain in [(0.0, 0.6), (0.34, 0.3), (0.64, 0.24)]:
        part = breath(0.16, 300, 1300, 0.12, gain)
        at = int(start * RATE)
        sound[at:at + len(part)] += part
    return sound


save("gulp", gulp())
save("bite", bite())


def voice(seconds, pitch, gain, air):
    """Voz sem palavras: harmônicos graves com um pouco de ar. pitch é uma curva em Hz."""
    count = int(seconds * RATE)
    t = np.linspace(0, 1, count)
    phase = 2 * np.pi * np.cumsum(np.interp(t, np.linspace(0, 1, len(pitch)), pitch)) / RATE
    tone = sum(np.sin(phase * k) * np.exp(-(((k * pitch[0] - 480) / 420) ** 2)) for k in range(1, 9))
    envelope = np.minimum(t / 0.18, 1) ** 1.5 * np.clip((1 - t) / 0.55, 0, 1) ** 1.4
    return gain * envelope * tone / np.abs(tone).max() + breath(seconds, 350, 1100, 0.25, air)


def shiver():
    """Ar entre os dentes, cortado pelo tremor do queixo."""
    air = breath(1.5, 1800, 4200, 0.3, 0.6)
    t = np.arange(len(air)) / RATE
    return air * (0.25 + 0.75 * np.clip(np.sin(2 * np.pi * (9.5 * t + 0.3 * np.sin(5 * t))), 0, 1))


save("groan", voice(0.7, [128, 140, 112, 96], 0.4, 0.3))
save("shiver", shiver())
# Bocejo: o ar entra devagar e sai com voz.
save("yawn", np.concatenate([breath(1.1, 500, 1500, 0.7, 0.3), voice(1.3, [150, 172, 130, 100], 0.2, 0.35)]))
