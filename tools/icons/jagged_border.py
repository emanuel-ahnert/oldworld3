#!/usr/bin/env python3
"""Draws a black, jagged border round an icon (Bloodlust's), which the image model leaves out.
Usage: tools/icons/jagged_border.py <id>   (reads tools/icons/out/<id>.png, installs the 128 px icon)"""
import random
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
name = sys.argv[1]
src = root / f"tools/icons/out/{name}.png"
n = int(subprocess.check_output(["magick", "identify", "-format", "%w", src]))
rng = random.Random(name)
shapes = []
for side in range(4):
    # Teeth of uneven width and depth along each edge, on a solid black strip.
    pts, x, deep = [(0, 0)], 0.0, False
    while x < n:
        pts.append((x, n * (rng.uniform(0.085, 0.135) if deep else rng.uniform(0.035, 0.05))))
        x += n * rng.uniform(0.03, 0.065)
        deep = not deep
    pts += [(n, n * 0.05), (n, 0)]
    turn = [lambda p: p, lambda p: (n - p[1], p[0]), lambda p: (n - p[0], n - p[1]), lambda p: (p[1], n - p[0])][side]
    shapes += ["-draw", "polygon " + " ".join("%.1f,%.1f" % turn(p) for p in pts)]
big = root / f"tools/icons/out/{name}_border.png"
subprocess.check_call(["magick", src, "-fill", "#080506", *shapes, big])
subprocess.check_call(["magick", big, "-resize", "128x128", root / f"game/assets/ui/icons/{name}.png"])
