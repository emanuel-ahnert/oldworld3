#!/usr/bin/env python3
"""The dirt of the roads (grassland, North): game/assets/terrain/road_dirt.png, made from noise, no photo.

Trodden earth 2.6 m across, seamless: packed soil, grit, small stones pressed into it, a few bits of straw.
rgb: the colour, no light or shade painted in; alpha: the height, from which shaders/terrain.gdshader lights it.

    python3 tools/textures/road_dirt.py [out.png]
"""
import struct
import sys
import zlib
import numpy as np

N = 1024
METRES = 2.6
PX = N / METRES                       # pixels a metre
rng = np.random.default_rng(7)
F = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N))      # waves across the picture


def noise(lo, hi, slope=1.0):
    """Seamless noise of features between lo and hi metres across, mean 0, deviation 1."""
    band = np.where((F >= METRES / hi) & (F <= METRES / lo), 1.0 / np.maximum(F, 1.0) ** slope, 0.0)
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * band).real
    return (n - n.mean()) / n.std()


def blur(a, metres):
    s = metres * PX
    return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2.0 * (np.pi * F / N * s) ** 2)).real


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# The ground itself, heights in mm.
broad = noise(0.25, 1.6)
lumps = noise(0.03, 0.2, 1.2)
grit = noise(0.008, 0.03, 0.8)
grain = noise(0.005, 0.012, 0.0)
crumbs = smooth(0.4, 2.2, noise(0.012, 0.04, 0.5)) * smooth(-0.6, 1.0, noise(0.15, 0.7))      # loose earth, in places
height = broad * 3.0 + lumps * 2.0 + grit * 0.7 + grain * 0.25 + crumbs * 3.5

warm = noise(0.2, 1.5)
stain = noise(0.05, 0.5)
soil = np.array([0.47, 0.35, 0.235])
dust = np.array([0.62, 0.50, 0.365])
k = np.clip(0.42 + 0.14 * broad + 0.12 * lumps + 0.10 * stain + 0.07 * grit, 0, 1)[..., None]
col = soil * (1 - k) + dust * k
col *= (1 + 0.014 * warm[..., None] * np.array([1.0, 0.2, -0.9]))
col *= (1 + 0.035 * grain + 0.055 * grit)[..., None]


# Stones: thickest where the noise says, most of them tiny, half sunk in the earth.
def stone(cx, cy, r, tone):
    m = int(r * PX * 1.7) + 3
    ys, xs = np.mgrid[-m:m + 1, -m:m + 1]
    x = (xs - cx % 1) / PX
    y = (ys - cy % 1) / PX
    a = rng.uniform(0, np.pi)
    u, v = x * np.cos(a) + y * np.sin(a), (-x * np.sin(a) + y * np.cos(a)) * rng.uniform(1.0, 1.6)
    ang = np.arctan2(v, u)
    edge = 1 + sum(rng.uniform(-0.13, 0.13) / (j - 1) ** 0.5 * np.cos(j * ang + rng.uniform(0, 6.3)) for j in range(2, 7))
    d = np.hypot(u, v) / (r * edge)
    iy = (int(cy) + ys) % N
    ix = (int(cx) + xs) % N
    soft = 1.3 / (r * PX)
    on = 1 - smooth(1 - soft, 1 + soft, d)
    # (a flat top falling off to the rim, tipped a little)
    top = np.sqrt(np.clip(1 - np.clip(d, 0, 1) ** 3, 0, 1)) * r * 1000 * rng.uniform(0.35, 0.6)
    top += (u * rng.uniform(-0.25, 0.25) + v * rng.uniform(-0.25, 0.25)) * 1000 * on
    base = height[int(cy) % N, int(cx) % N] - 0.5
    height[iy, ix] = height[iy, ix] * (1 - on) + (base + top + 0.35 * grit[iy, ix]) * on
    c = tone * (1 + 0.07 * grit[iy, ix] + 0.05 * grain[iy, ix])[..., None]
    dusty = np.clip(0.25 + 0.2 * stain[iy, ix], 0, 0.7)[..., None]
    c = c * (1 - dusty) + dust * dusty
    col[iy, ix] = col[iy, ix] * (1 - on[..., None]) + c * on[..., None]
    # earth pressed up dark against it
    ring = np.exp(-((d - 1.05) / 0.16) ** 2) * (d > 1) * 0.28
    col[iy, ix] *= (1 - ring)[..., None]


where = noise(0.3, 1.4)
kinds = np.array([[0.50, 0.45, 0.39], [0.57, 0.52, 0.45], [0.43, 0.38, 0.33], [0.55, 0.45, 0.35], [0.62, 0.58, 0.52]])
sizes = np.concatenate([rng.uniform(0.003, 0.006, 5200), rng.uniform(0.006, 0.011, 750), rng.uniform(0.011, 0.021, 80)])
for r in sorted(sizes, reverse=True):
    for _ in range(12):
        cx, cy = rng.uniform(0, N, 2)
        if rng.random() < smooth(-1.0, 1.8, where[int(cy), int(cx)]):
            break
    stone(cx, cy, r, kinds[rng.integers(len(kinds))] * rng.uniform(0.85, 1.12))

# Bits of straw and root.
for _ in range(70):
    x, y = rng.uniform(0, N, 2)
    a, bend = rng.uniform(0, 6.3), rng.uniform(-0.012, 0.012)
    tone = np.array([0.66, 0.56, 0.38]) * rng.uniform(0.55, 1.1)
    for _ in range(int(rng.uniform(0.012, 0.05) * PX)):
        x, y, a = x + np.cos(a), y + np.sin(a), a + bend
        iy, ix = int(y) % N, int(x) % N
        col[iy, ix] = col[iy, ix] * 0.35 + tone * 0.65
        height[iy, ix] += 1.0

# Hollows darker (light doesn't reach them, damp stays), at the scale of stones and of lumps.
col *= (1 + np.clip((height - blur(height, 0.006)) * 0.05, -0.22, 0.10))[..., None]
col *= (1 + np.clip((height - blur(height, 0.04)) * 0.018, -0.18, 0.08))[..., None]
# No broad light or dark blotch that would show the repeat.
lum = col.mean(axis=2)
col *= (lum.mean() / blur(lum, 0.35))[..., None]
# Nearly as bright as the texture it took the place of (the road tints were set for that one), less orange.
col *= np.array([0.665, 0.565, 0.445]) / col.mean(axis=(0, 1))

height -= blur(height, 0.35)
h = np.clip(0.5 + height / 28.0, 0, 1)            # 28 mm from 0 to 1 (terrain.gdshader: ROAD_RELIEF)
out = np.dstack([np.clip(col, 0, 1), h])
path = sys.argv[1] if len(sys.argv) > 1 else "game/assets/terrain/road_dirt.png"
raw = np.zeros((N, N * 4 + 1), np.uint8)
px = (out * 255 + 0.5).astype(np.uint8)
raw[:, 0] = 1                                     # (PNG filter "Sub": each pixel less the one before)
px = px.astype(np.int16)
px[:, 1:] -= px[:, :-1].copy()
raw[:, 1:] = (px & 255).astype(np.uint8).reshape(N, -1)
chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
with open(path, "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw.tobytes(), 9)) + chunk(b"IEND", b""))
print(path, "height range used %.2f-%.2f" % (h.min(), h.max()))
