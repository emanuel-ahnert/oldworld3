#!/usr/bin/env -S uv run --script
# /// script
# dependencies = ["pillow", "numpy"]
# ///
"""The icon of Holy Wrath: two wings made of rays of light (the shape of light_wings.gdshader)
round a white star, on deep crimson, with the painted icons' dark outlines.
Usage: tools/icons/holy_wrath.py   (writes game/assets/ui/icons/holy_wrath.png, 128 px)"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

N = 768
ROOT = Path(__file__).resolve().parents[2]
y, x = np.mgrid[0:N, 0:N] / N - 0.5
r = np.hypot(x, y + 0.04)
glow = np.exp(-(r / 0.3) ** 2)[..., None]
bg = np.array([46, 4, 12]) * (1 - glow) + np.array([205, 38, 20]) * glow
ang = np.arctan2(y + 0.04, x)
bg *= (1 + 0.1 * np.sign(np.sin(ang * 14)))[..., None] * (1.05 - 0.75 * np.clip(r - 0.3, 0, 1))[..., None]
img = Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8))


def blade(root, a, length, width, side, k=1.0):
    """A ray as a polygon: narrow at the root, widest a third along, a point at the tip."""
    d = np.array([np.cos(a) * side, -np.sin(a)])
    n = np.array([-d[1], d[0]])
    ts = np.linspace(0, 1, 24)
    w = width * k * np.clip((ts + 0.25) / 0.55, 0, 1) * (1 - ts) ** 0.6
    mid = np.array(root)[None] + d[None] * (length * ts)[:, None]
    return [tuple(p) for p in np.concatenate([mid + n * w[:, None], (mid - n * w[:, None])[::-1]])]


rays = []
for side in (-1, 1):
    for i in range(8):
        u = (i + 0.5) / 8
        root = (N * (0.5 + side * (0.05 + 0.2 * u)), N * (0.56 - 0.2 * np.sin(u * 1.75)))
        rays.append((root, -1.3 + 2.4 * u ** 1.15, N * (0.2 + 0.2 * min(1, u * 1.3)), 27, side))

dark = Image.new("L", (N, N))
for ray in rays:
    ImageDraw.Draw(dark).polygon(blade(*ray), fill=255)
star = [(N / 2 + rad * np.sin(k * np.pi / 8), N * 0.5 - rad * np.cos(k * np.pi / 8))
        for k, rad in enumerate([250, 38, 95, 38, 150, 38, 95, 38, 270, 38, 95, 38, 150, 38, 95, 38])]
ImageDraw.Draw(dark).polygon(star, fill=255)
halo = dark.filter(ImageFilter.GaussianBlur(34))
img = Image.composite(Image.new("RGB", (N, N), (255, 170, 40)), img, halo.point(lambda v: int(v * 0.75)))
img.paste((38, 8, 6), mask=dark.filter(ImageFilter.MaxFilter(17)))
d = ImageDraw.Draw(img)
for ray in rays:
    d.polygon(blade(*ray, k=1.12), fill=(120, 40, 8))
    d.polygon(blade(*ray), fill=(255, 168, 32))
    d.polygon(blade(*ray, k=0.62), fill=(255, 226, 110))
    d.polygon(blade(*ray, k=0.3), fill=(255, 253, 232))
d.polygon(star, fill=(255, 214, 90))
d.polygon([(N / 2 + (px - N / 2) * 0.72, N / 2 + (py - N / 2) * 0.72) for px, py in star], fill=(255, 255, 244))
img = ImageChops.screen(img, img.filter(ImageFilter.GaussianBlur(22)).point(lambda v: int(v * 0.4)))
img.resize((128, 128), Image.LANCZOS).save(ROOT / "game/assets/ui/icons/holy_wrath.png")
