"""Gera os sons provisórios do tempo: chuva, vento, insetos da noite e trovão.

Uso, na pasta do projeto (requer numpy):
    python3 tools/build_weather_sounds.py

Os três primeiros se repetem sem emenda: o ruído é criado no domínio da
frequência, e o fim de cada som já combina com o começo.
"""
import wave

import numpy as np

RATE = 32000
SECONDS = 10
COUNT = RATE * SECONDS
random = np.random.default_rng(11)
t = np.arange(COUNT) / RATE


def noise(low, high, slope=0.0, count=COUNT):
    freq = np.fft.rfftfreq(count, 1 / RATE)
    spectrum = random.normal(size=freq.size) + 1j * random.normal(size=freq.size)
    gain = np.clip((freq - low) / (low * 0.5 + 1), 0, 1) * np.clip((high - freq) / (high * 0.2), 0, 1)
    sound = np.fft.irfft(spectrum * gain * np.maximum(freq, 20.0) ** slope, count)
    return sound / np.abs(sound).max()


def slow(cycles, seed):
    """Variação lenta que também se repete sem emenda, de 0 a 1."""
    phases = np.random.default_rng(seed).random(len(cycles)) * 2 * np.pi
    wave_ = sum(np.sin(2 * np.pi * c * t / SECONDS + p) for c, p in zip(cycles, phases))
    return (wave_ - wave_.min()) / np.ptp(wave_)


def save(name, sound, gain):
    sound = gain * sound / np.abs(sound).max()
    with wave.open(f"assets/audio/weather/{name}.wav", "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


# Chuva na mata: um fundo contínuo e milhares de gotas em folhas.
drops = np.zeros(COUNT)
for _ in range(5200):
    size = random.integers(60, 420)
    tone = np.sin(2 * np.pi * random.uniform(900, 5200) * np.arange(size) / RATE)
    hit = tone * np.exp(-np.arange(size) / (size * 0.18)) * random.random() ** 3
    np.add.at(drops, (random.integers(COUNT) + np.arange(size)) % COUNT, hit)
save("rain", noise(350, 11000, -0.45) * 0.8 + drops / np.abs(drops).max() * 0.55, 0.6)
# Vento nas copas: sopros graves com um chiado de folhas.
gust = slow([1, 2, 3, 5], 3)
save("wind", noise(60, 700, -0.8) * (0.35 + gust) + noise(1500, 7000, -0.5) * 0.30 * gust ** 2, 0.6)
# Insetos: três coros de tons agudos, cada um com seu ritmo.
night = noise(3000, 9000, -0.3) * 0.05
for pitch, beat, loud in ((4300, 17, 0.5), (5150, 23, 0.35), (3350, 6, 0.3)):
    pulse = np.clip(np.sin(2 * np.pi * beat * t), 0, 1) ** 2 * (0.3 + 0.7 * slow([1, 3, 4], beat))
    night += np.sin(2 * np.pi * pitch * t) * pulse * loud
save("night_insects", night, 0.45)
# Trovão distante: um rugido grave que se desfaz em ecos.
size = int(6.5 * RATE)
s = np.arange(size) / RATE
echo = sum(a * np.exp(-np.maximum(s - d, 0) / 1.1) * np.clip((s - d) / 0.25, 0, 1) for d, a in ((0, 1), (0.9, 0.7), (2.1, 0.45)))
save("thunder", noise(28, 210, -1.0, size) * echo * np.clip((6.5 - s) / 1.5, 0, 1), 0.8)
