"""Small tiling detail textures for shaders/cloth.gdshaderinc, sampled with mipmaps (a pattern
computed per pixel either shimmers at a distance or has to be faded out, which looked like
plastic from a couple of metres): written as 8-bit grey PNGs through ImageMagick.

  python3 tools/pipeline/detail_textures.py

- mail_rings.png: mail, 4 rings x 4 rows, each row half a ring over; the height of the ring wire
  (0 between rings). The shader tiles it at UV * (170, 250) / 4.
- metal_grit.png: worn steel for plate: R brushed streaks, G pits and scratches, B wear blotches.
- hair_strands.png: strands for hair, 128 cells around (x) by 8 down (y), periodic both ways,
  most detail across the strands. The shader reads it at (theta, phi * 5 / 8) from UV2.
- skin_detail.png: skin for shaders/mh_skin (it looked like smooth plastic): R pores (small
  round dents, 1 = deepest), G fine creases (ridged noise), B blotches (uneven
  colour, read at a lower scale). Periodic both ways.
"""
import pathlib
import subprocess

import numpy as np

OUT = pathlib.Path(__file__).resolve().parents[2] / "game/assets/characters/mh"


def save_rgb(name, rgb):
    """rgb: float array in 0..1, (h, w, 3)."""
    h, w, _ = rgb.shape
    raw = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8).tobytes()
    subprocess.run(["magick", "-size", f"{w}x{h}", "-depth", "8", "rgb:-", str(OUT / name)], input=raw, check=True)
    print("wrote", OUT / name, w, h)


def save(name, a):
    """a: float array in 0..1, (h, w)."""
    h, w = a.shape
    raw = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8).tobytes()
    subprocess.run(["magick", "-size", f"{w}x{h}", "-depth", "8", "gray:-", str(OUT / name)], input=raw, check=True)
    print("wrote", OUT / name, w, h)


def mail(size=256, cells=4):
    y, x = np.mgrid[0:size, 0:size] + 0.5
    rx, ry = x / size * cells, y / size * cells
    rx = rx + 0.5 * (np.floor(ry) % 2)              # every other row half a ring over
    d = np.hypot(rx % 1.0 - 0.5, ry % 1.0 - 0.5)
    wire = np.clip(1 - ((d - 0.3) / 0.115) ** 2, 0, 1)   # round wire profile
    return np.sqrt(wire)


def periodic_noise(w, h, cx, cy, rng):
    """Value noise on a cx x cy lattice, periodic, smooth (smoothstep), sampled at w x h."""
    lat = rng.random((cy, cx))
    y, x = np.mgrid[0:h, 0:w] + 0.5
    fx, fy = x / w * cx, y / h * cy
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    ux, uy = fx - ix, fy - iy
    ux, uy = ux * ux * (3 - 2 * ux), uy * uy * (3 - 2 * uy)
    x0, x1, y0, y1 = ix % cx, (ix + 1) % cx, iy % cy, (iy + 1) % cy
    a, b, c, d = lat[y0, x0], lat[y0, x1], lat[y1, x0], lat[y1, x1]
    return (a * (1 - ux) + b * ux) * (1 - uy) + (c * (1 - ux) + d * ux) * uy


def strands(w=1024, h=64):
    rng = np.random.default_rng(7)
    s = np.zeros((h, w))
    amp, tot = 0.5, 0.0
    for o in range(4):                               # octaves, as the shader's fbm had
        s += amp * periodic_noise(w, h, 128 * 2 ** o, 8 * 2 ** o, rng)
        tot += amp
        amp *= 0.5
    s /= tot
    return (s - s.min()) / (s.max() - s.min())


def grit(size=512):
    """Worn steel: R brushed streaks (fine, long along x), G pits and scratches (dark, rough), B
    larger blotches of wear. Periodic both ways."""
    rng = np.random.default_rng(11)
    streak = np.zeros((size, size))
    amp = 0.5
    for o in range(4):
        streak += amp * periodic_noise(size, size, 4 * 2 ** o, 96 * 2 ** o, rng)
        amp *= 0.5
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    pits = np.zeros((size, size))
    y, x = np.mgrid[0:size, 0:size]
    for _ in range(900):                                  # pits: small round dents
        cx, cy, r = rng.integers(0, size), rng.integers(0, size), rng.uniform(0.8, 2.6)
        dx = (x - cx + size // 2) % size - size // 2
        dy = (y - cy + size // 2) % size - size // 2
        pits = np.maximum(pits, np.clip(1 - np.hypot(dx, dy) / r, 0, 1) * rng.uniform(0.4, 1.0))
    for _ in range(70):                                   # scratches: thin straight lines
        cx, cy = rng.uniform(0, size, 2)
        a = rng.uniform(-0.5, 0.5) + (0 if rng.random() < 0.7 else np.pi / 2)
        ln = rng.uniform(15, 70)
        for t in np.linspace(0, ln, int(ln * 2)):
            px, py = int(cx + np.cos(a) * t) % size, int(cy + np.sin(a) * t) % size
            pits[py, px] = max(pits[py, px], rng.uniform(0.5, 0.9))
    wear = np.zeros((size, size))
    amp = 0.5
    for o in range(3):
        wear += amp * periodic_noise(size, size, 3 * 2 ** o, 3 * 2 ** o, rng)
        amp *= 0.5
    wear = (wear - wear.min()) / (wear.max() - wear.min())
    return np.stack([streak, pits, wear], axis=-1)


def skin(size=512):
    rng = np.random.default_rng(23)
    y, x = np.mgrid[0:size, 0:size]
    pores = np.zeros((size, size))
    for _ in range(3600):                                 # ~ 60 to a row: one every 8-9 texels
        cx, cy, r = rng.integers(0, size), rng.integers(0, size), rng.uniform(0.9, 2.0)
        x0, y0 = cx - 4, cy - 4
        sx = (np.arange(x0, x0 + 9)) % size
        sy = (np.arange(y0, y0 + 9)) % size
        dx = np.arange(x0, x0 + 9) - cx
        dy = (np.arange(y0, y0 + 9) - cy)[:, None]
        d = np.clip(1 - np.hypot(dx, dy) / r, 0, 1) ** 0.7 * rng.uniform(0.4, 1.0)
        pores[np.ix_(sy, sx)] = np.maximum(pores[np.ix_(sy, sx)], d)
    creases = np.zeros((size, size))
    amp = 0.6
    for o in range(3):                                    # ridged noise: thin soft creases
        n = periodic_noise(size, size, 32 * 2 ** o, 32 * 2 ** o, rng)
        creases += amp * (1 - np.abs(2 * n - 1)) ** 6
        amp *= 0.55
    creases = np.clip(creases / creases.max() * 1.3, 0, 1)
    blot = np.zeros((size, size))
    amp = 0.5
    for o in range(4):
        blot += amp * periodic_noise(size, size, 4 * 2 ** o, 4 * 2 ** o, rng)
        amp *= 0.5
    blot = (blot - blot.min()) / (blot.max() - blot.min())
    return np.stack([pores, creases, blot], axis=-1)


if __name__ == "__main__":
    save_rgb("metal_grit.png", grit())
    save("mail_rings.png", mail())
    save("hair_strands.png", strands())
    save_rgb("skin_detail.png", skin())
