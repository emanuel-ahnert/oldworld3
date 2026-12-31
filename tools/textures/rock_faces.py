#!/usr/bin/env python3
"""The mountains' rock (shaders/terrain: rock_arr): two kinds for each colour of stone, ledges and massive
broken rock, made from the game's own cliff.png, rock.png and desertrock.png.

Those repeat at their edges but have hard straight seams through their middle, and single bright or
orange blocks that gave every repeat away. Here the seams are covered with rock from elsewhere in the
picture, broad blotches are evened out (the shader adds its own, which never repeat), and both kinds of
one stone get the same mean colour.

Usage: tools/textures/rock_faces.py [OUT_DIR]   (default game/assets/terrain; needs numpy and ffmpeg)"""
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "game/assets/terrain"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else SRC
N = 1024
LUM = np.array([0.3, 0.59, 0.11])


def read(name):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", SRC / name, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         check=True, capture_output=True).stdout
    return (np.frombuffer(raw, np.uint8).reshape(N, N, 3) / 255.0) ** 2.2


def write(name, a):
    data = (np.clip(a, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8).tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{N}x{N}", "-i", "-",
                    "-frames:v", "1", "-update", "1", "-map_metadata", "-1", "-fflags", "+bitexact", OUT / name], input=data, check=True)
    print("wrote", name)


def blur(a, px):
    f = np.fft.fftfreq(N)
    g = np.exp(-2 * (np.pi * px) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    if a.ndim == 3:
        return np.stack([np.fft.ifft2(np.fft.fft2(a[..., c]) * g).real for c in range(a.shape[2])], -1)
    return np.fft.ifft2(np.fft.fft2(a) * g).real


def cut(err, lo, hi):
    """The way down err (N rows) between columns lo and hi that shows least, ending where it began."""
    e = err[:, lo:hi]
    w = hi - lo
    start = w // 2 - 14 + int(np.argmin((err[0, lo:hi] + err[-1, lo:hi])[w // 2 - 14:w // 2 + 14]))
    cost = np.full((N, w), 1e9)
    cost[0, start] = 0
    for y in range(1, N):
        up = np.pad(cost[y - 1], 1, constant_values=1e9)
        cost[y] = e[y] + np.minimum(np.minimum(up[:-2], up[2:]) + 0.002, up[1:-1])
    x = start
    way = np.empty(N, int)
    for y in range(N - 1, -1, -1):
        way[y] = x + lo
        if y > 0:
            near = [k for k in (x, x - 1, x + 1) if 0 <= k < w]
            x = min(near, key=lambda k: cost[y - 1, k])
    return way


def cover(a, pieces):
    """Lays the piece (a moved on by so many rows and columns) that fits best over the upright middle."""
    best = None
    rows = np.arange(N)
    for by in pieces:
        other = np.roll(a, by, axis=(0, 1))
        err = blur((((a ** 0.45) - (other ** 0.45)) ** 2).sum(-1), 1.5)
        left, right = cut(err, 330, 500), cut(err, 524, 694)
        c = err[rows, left].sum() + err[rows, right].sum()
        if best is None or c < best[0]:
            best = (c, by, other, left, right)
    _, by, other, left, right = best
    x = np.arange(N)[None, :]
    k = np.clip((x - left[:, None]) / 5 + 0.5, 0, 1) * np.clip((right[:, None] - x) / 5 + 0.5, 0, 1)
    return a * (1 - k[..., None]) + other * k[..., None], by


def heal(a):
    """Covers the seams through the middle with rock from elsewhere in the picture, cut along the cracks
    and edges where the change shows least. The upright one first, with rock from another height (no
    block beside its twin): that brings a short piece of the level seam along, covered last."""
    turn = lambda b: b.transpose(1, 0, 2)
    a, by = cover(a, [(dy, dx) for dy in (250, 300, -250, -300) for dx in (230, 280, -230, -280)])
    pieces = [(dx, dy) for dx in (170, 330, 490, 650, 810) for dy in (300, 360, -300, -360)]
    a = turn(cover(turn(a), pieces)[0])
    a = np.roll(a, -by[0], axis=0)
    a = turn(cover(turn(a), pieces)[0])
    return np.roll(a, by[0], axis=0)


def even(a, px, keep, sat):
    """Broad light and dark (over px) down to `keep`, the colour's own blotches to `sat`."""
    lum = a @ LUM
    broad = blur(lum, px)
    a = a * (((broad / broad.mean()) ** (keep - 1))[..., None])
    lum = (a @ LUM)[..., None]
    hue = a / np.maximum(lum, 1e-4)
    mean = a.mean((0, 1)) / lum.mean()
    return lum * (mean + (hue - mean) * sat)


def to_mean(a, mean):
    return a * (mean / a.mean((0, 1)))


def contrast(a, k):
    lum = np.maximum(a @ LUM, 1e-4)
    return a * ((lum / lum.mean()) ** (k - 1))[..., None]


ledges = even(heal(read("cliff.png")), 60, 0.35, 0.45)
massive = even(heal(read("rock.png")), 70, 0.4, 0.6)
desert = even(heal(read("desertrock.png")), 60, 0.4, 0.8)
grey = np.array([0.137, 0.115, 0.094])                     # (linear: cliff.png's hue)
red = desert.mean((0, 1))
write("rock_ledges.png", to_mean(ledges, grey))
write("rock_massive.png", to_mean(contrast(massive, 0.7), grey))
write("desert_ledges.png", to_mean(contrast(ledges, 0.75), red))
write("desert_massive.png", to_mean(contrast(desert, 0.85), red))
print("means (linear)", grey, red)
