#!/usr/bin/env -S uv run --script
# /// script
# dependencies = ["pillow", "numpy"]
# ///
"""The icon of Suffering: a black skull edged in red on yellow.
Usage: tools/icons/suffering.py   (writes game/assets/ui/icons/suffering.png, 128 px)"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

N = 768
ROOT = Path(__file__).resolve().parents[2]
y, x = np.mgrid[0:N, 0:N] / N - 0.5
r = np.hypot(x, y)
ang = np.arctan2(y, x)
k = np.clip(r / 0.68, 0, 1)[..., None]
bg = np.array([255, 232, 70]) * (1 - k) + np.array([232, 140, 8]) * k
bg *= (1 + 0.05 * np.sign(np.sin(ang * 13 + 5 * r)))[..., None]
img = Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8))


def smooth(pts, n=14):
    """A closed curve through the points (Catmull-Rom), mirrored to the left side; shares of N."""
    p = np.array(pts + [(1 - a, b) for a, b in pts[::-1]]) * N
    out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for t in np.arange(n) / n:
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out


def one(pts, n=14, flip=False):
    p = np.array([(1 - a, b) if flip else (a, b) for a, b in pts]) * N
    out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for t in np.arange(n) / n:
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out


# The outline, down the right side: crown, temple, cheekbone, jaw, chin.
skull = smooth([(0.54, 0.095), (0.68, 0.125), (0.80, 0.225), (0.835, 0.37), (0.80, 0.49), (0.79, 0.565), (0.735, 0.635),
                (0.70, 0.66), (0.695, 0.79), (0.645, 0.875), (0.55, 0.905)])
mask = Image.new("L", (N, N))
ImageDraw.Draw(mask).polygon(skull, fill=255)
edge = mask.filter(ImageFilter.GaussianBlur(15)).point(lambda v: 255 if v > 9 else 0).filter(ImageFilter.GaussianBlur(1.5))
halo = edge.filter(ImageFilter.GaussianBlur(26))
img = Image.composite(Image.new("RGB", (N, N), (240, 60, 10)), img, halo.point(lambda v: int(v * 0.7)))
img.paste((214, 16, 14), mask=edge)
# The bone: black, a little lighter toward the upper left, so the head is round.
lit = np.exp(-(((x + 0.13) / 0.2) ** 2 + ((y + 0.22) / 0.15) ** 2))[..., None]
low = np.exp(-(((x + 0.18) / 0.07) ** 2 + ((y - 0.09) / 0.05) ** 2))[..., None]
bone = np.array([13, 11, 15]) + np.array([62, 58, 74]) * lit + np.array([40, 36, 46]) * low
img.paste(Image.fromarray(np.clip(bone, 0, 255).astype(np.uint8)), mask=mask)
d = ImageDraw.Draw(img)
RED, HOT = (206, 14, 14), (255, 96, 30)
eye = [(0.55, 0.50), (0.56, 0.455), (0.65, 0.405), (0.745, 0.355), (0.768, 0.42), (0.725, 0.52), (0.63, 0.55)]
glow = Image.new("L", (N, N))
g = ImageDraw.Draw(glow)
for f in (False, True):
    d.polygon(one(eye, flip=f), fill=RED)
    mid = np.mean(eye, 0)
    d.polygon(one([tuple(mid + (np.array(p) - mid) * 0.62) for p in eye], flip=f), fill=HOT)
    d.polygon(one([tuple(mid + (np.array(p) - mid) * 0.27) for p in eye], flip=f), fill=(255, 226, 120))
    d.polygon([(px * N, py * N) for px, py in (((0.5 + s * q, w)) for s in ((-1,) if f else (1,)) for q, w in ((0.008, 0.655), (0.05, 0.645), (0.012, 0.55)))], fill=RED)
# The teeth: red gaps between them, and the line of the bite.
for u in np.linspace(-0.135, 0.135, 7):
    h = 0.052 * (1 - (u / 0.24) ** 2)
    c = 0.765 - 0.25 * u * u
    d.line([((0.5 + u) * N, (c - h) * N), ((0.5 + u * 0.97) * N, (c + h) * N)], fill=RED, width=11)
bite = [((0.5 + u) * N, (0.765 - 0.6 * u * u) * N) for u in np.linspace(-0.165, 0.165, 30)]
d.line(bite, fill=RED, width=13, joint="curve")
d.line([(0.60 * N, 0.12 * N), (0.575 * N, 0.19 * N), (0.61 * N, 0.235 * N), (0.59 * N, 0.29 * N)], fill=RED, width=9, joint="curve")
img = ImageChops.screen(img, img.filter(ImageFilter.GaussianBlur(20)).point(lambda v: int(v * 0.13)))
img.resize((128, 128), Image.LANCZOS).save(ROOT / "game/assets/ui/icons/suffering.png")
