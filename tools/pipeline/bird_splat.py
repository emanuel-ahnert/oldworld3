#!/usr/bin/env python3
"""The bird's dropping: its splat (colour with alpha, and a normal map that gives it body) and its
sound. Needs numpy and ImageMagick.   python3 tools/pipeline/bird_splat.py   (from the repo root)"""
import subprocess, wave
import numpy as np

N = 256
rng = np.random.default_rng(7)
y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1
h = np.zeros((N, N))


def blob(cx, cy, r, a=1.0):
    global h
    d = np.hypot(x - cx, y - cy) / r
    h += a * np.exp(-d ** 2 * 2.0)


for _ in range(9):                                   # the middle
    blob(*rng.normal(0, 0.13, 2), rng.uniform(0.2, 0.32), 0.45)
for i in range(13):                                  # thrown outward: fingers ending in drops
    a = i / 13 * 2 * np.pi + rng.normal(0, 0.16)
    l = rng.uniform(0.38, 0.78)
    for t in np.linspace(0.2, 1, 14):
        blob(np.cos(a) * l * t, np.sin(a) * l * t, 0.1 - 0.045 * t, 0.5)
    blob(np.cos(a) * l, np.sin(a) * l, rng.uniform(0.06, 0.1), 0.9)
for _ in range(9):
    a, l = rng.uniform(0, 2 * np.pi), rng.uniform(0.6, 0.86)
    blob(np.cos(a) * l, np.sin(a) * l, rng.uniform(0.025, 0.05), 1.0)
alpha = np.clip((h - 0.32) / 0.12, 0, 1)
body = np.clip((h - 0.32) / 1.2, 0, 1) ** 0.5
lump = sum(np.sin(x * f * np.cos(p) + y * f * np.sin(p) + p * 3) for f, p in zip(rng.uniform(9, 26, 8), rng.uniform(0, 6.3, 8))) / 8
dark = np.clip(np.exp(-(np.hypot(x - 0.06, y + 0.05) / 0.2) ** 2) * 1.1 + lump * 0.7 - 0.25, 0, 1) * alpha
white, olive = np.array([0.95, 0.94, 0.88]), np.array([0.27, 0.26, 0.15])
rgb = white * (1 - dark[..., None]) + olive * dark[..., None]
rgb *= (0.8 + 0.2 * body)[..., None]
gy, gx = np.gradient(body + 0.06 * lump * alpha)
n = np.dstack([-gx * 14, gy * 14, np.ones_like(gx)])
n /= np.linalg.norm(n, axis=2, keepdims=True)


def png(path, a):
    a = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    subprocess.run(["magick", "-size", f"{N}x{N}", "-depth", "8", ("rgba" if a.shape[2] == 4 else "rgb") + ":-", path], input=a.tobytes(), check=True)


png("game/assets/nature/birds/splat.png", np.dstack([rgb, alpha]))
png("game/assets/nature/birds/splat_normal.png", n * 0.5 + 0.5)

# A wet splat: a slap, a burst of wet noise sinking in pitch, squelching, and two drips after it.
# Its weight between 500 Hz and 4 kHz: as a low thud it was lost on small speakers.
R = 44100
t = np.arange(int(R * 0.55)) / R
hz = np.fft.rfftfreq(t.size, 1 / R)


def band(mid, wide):
    n = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, t.size)) * np.exp(-((np.log2(hz + 1) - np.log2(mid)) / wide) ** 2), t.size)
    return n / np.abs(n).max()


on = 1 - np.exp(-t * 1500)
squelch = 0.6 + 0.4 * np.sin(2 * np.pi * (46 * t - 30 * t ** 2))
s = band(2600, 0.8) * np.exp(-t * 38) * on * 1.1
s += band(1100, 0.7) * np.exp(-t * 15) * on * squelch
s += np.sin(2 * np.pi * (520 * t - 700 * t ** 2)) * np.exp(-t * 30) * on * 0.45
s += np.sin(2 * np.pi * (170 * t - 160 * t ** 2)) * np.exp(-t * 45) * 0.3
for at, hz0 in ((0.17, 700), (0.27, 950)):
    u = np.clip(t - at, 0, None)
    s += np.sin(2 * np.pi * (hz0 * u + 3200 * u ** 2)) * np.exp(-u * 45) * (u > 0) * 0.35
s *= np.clip((t[-1] - t) / 0.06, 0, 1)
s = np.tanh(s / np.abs(s).max() * 2.6)
s *= 0.89 / np.abs(s).max()
with wave.open("game/assets/audio/sounds/bird_splat.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
    w.writeframes((s * 32767).astype("<i2").tobytes())
