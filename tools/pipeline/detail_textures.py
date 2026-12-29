"""Small tiling detail textures for shaders/cloth.gdshaderinc, sampled with mipmaps (a pattern
computed per pixel either shimmers at a distance or has to be faded out, which looked like
plastic from a couple of metres): written as 8-bit grey PNGs through ImageMagick.

  python3 tools/pipeline/detail_textures.py

- mail_rings.png: mail, 4 rings x 4 rows, each row half a ring over; the height of the ring wire
  (0 between rings). The shader tiles it at UV * (170, 250) / 4.
- beadwork.png: the shaman's beadwork, 28 x 14 beads: how much of each bead colour is there (R white,
  G the second colour, B yellow, A dark; the rest the ground's), so its mipmaps blend the colours.
- metal_grit.png: worn steel for plate: R brushed streaks, G pits and scratches, B wear blotches.
- skin_detail.png: skin for shaders/mh_skin (it looked like smooth plastic): R pores (small
  round dents, 1 = deepest), G fine creases (ridged noise), B blotches (uneven
  colour, read at a lower scale). Periodic both ways.
- hair_layers.png: the hairs of hair and beards (mh_hair.py's layers), 48 mm a side, lying along y: R how
  far out each reaches (evenly spread 0..1: the shader keeps what is above the layer's height),
  G each hair's own shade, B tufts. Periodic both ways.
- embroidery.png: the Embroidered Robe's gold thread (mh_robe.py), 1 = thread: R a border, scrolling vine
  between two cords (x along it, y across), G the panels' medallions (the same way round), B the
  single stitches' shade.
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


def save_rgba(name, a):
    h, w, _ = a.shape
    raw = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8).tobytes()
    subprocess.run(["magick", "-size", f"{w}x{h}", "-depth", "8", "rgba:-", "PNG32:" + str(OUT / name)], input=raw, check=True)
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


def beadwork(px=8):
    """Stepped triangles, every other one turned over, a white and dark row at both edges."""
    a = np.zeros((14 * px, 28 * px, 4))
    for row in range(14):
        for x in range(28):
            d = abs(x % 14 - 6.5) - 0.5                       # 0..6 from a triangle's middle
            up = 12 - row if x >= 14 else row - 1              # 0 at the triangle's foot
            ch = None
            if up * 0.55 + d < 6.4:
                ch = 0
            if up * 0.60 + d < 5.0:
                ch = 1
            if up * 0.75 + d < 2.6:
                ch = 2
            if row < 1 or row > 12:
                ch = 0 if x % 4 < 2 else 3
            if ch is not None:
                a[row * px:(row + 1) * px, x * px:(x + 1) * px, ch] = 1
    return a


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


def ranked(a):
    """a's values spread evenly over 0..1 (their rank)."""
    r = np.empty(a.size)
    r[np.argsort(a, axis=None, kind="stable")] = np.linspace(0, 1, a.size)
    return r.reshape(a.shape)


def hair_layers(size=512, hairs=5200):
    rng = np.random.default_rng(31)
    tuft = 0.6 * periodic_noise(size, size, 11, 5, rng) + 0.4 * periodic_noise(size, size, 23, 9, rng)
    high = np.zeros((size, size))
    shade = np.full((size, size), 0.5)
    for _ in range(hairs):
        x0, y0 = rng.uniform(0, size, 2)
        ln = rng.uniform(60, 150)                          # 6-14 mm long, about 0.35 mm thick
        w = rng.uniform(1.3, 2.4)
        lean, curl, ph = rng.normal(0, 0.16), rng.uniform(0, 5.0), rng.uniform(0, 6.28)
        top, tone = rng.uniform(0.25, 1.0), rng.random()
        t = np.linspace(0, 1, int(ln))
        xc = x0 + lean * ln * t + curl * np.sin(t * 4.5 + ph)
        yc = np.floor(y0 + ln * t).astype(int)
        r = w * (1 - 0.6 * t)                              # (thinner to its tip)
        for k in range(-3, 4):
            xi = np.floor(xc).astype(int) + k
            prof = np.clip(1 - ((xi + 0.5 - xc) / r) ** 2, 0, 1)
            hgt = top * (0.55 + 0.45 * np.sin(np.pi * np.clip(t * 0.9 + 0.1, 0, 1))) * np.sqrt(prof)
            yi, xm = yc % size, xi % size
            better = hgt > high[yi, xm]
            high[yi[better], xm[better]] = hgt[better]
            shade[yi[better], xm[better]] = tone
    return np.stack([ranked(high * 0.72 + ranked(tuft) * 0.28), shade, ranked(tuft)], axis=-1)


def embroidery(size=512):
    """x along the band (periodic), y across it."""
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size

    def lines(pts, r, asp):
        """Coverage of round-ended strokes through pts [(along, across)...], `asp` across-widths to
        the repeat; r their half width (one, or one per point), in widths of the band."""
        pts = np.asarray(pts, float)
        r = np.broadcast_to(np.asarray(r, float), (len(pts),))
        d = np.full((size, size), 9.0)
        for (px, py), pr in zip(pts, r):
            dx = ((x - px + 0.5) % 1.0 - 0.5) * asp
            d = np.minimum(d, np.hypot(dx, y - py) - pr)
        return np.clip(0.5 - d * size / 3.0, 0, 1)

    def leaf(cx, cy, ang, ln, asp, wide=0.32):
        t = np.linspace(0, 1, 26)
        return lines(np.stack([cx + np.cos(ang) * t * ln / asp, cy + np.sin(ang) * t * ln], 1), ln * wide * np.sin(np.pi * t) ** 0.8 * (1 - 0.45 * t), asp)

    # The border: a waving stem, a curl with a berry in each of its bows, leaves along it.
    A = 3.0
    t = np.linspace(0, 1, 260)
    vine = lines(np.stack([t, 0.5 + 0.17 * np.sin(2 * np.pi * t)], 1), 0.026, A)
    for k, sg in ((0.25, 1), (0.75, -1)):
        a = np.linspace(0, 1, 120)
        rad = 0.205 * (1 - 0.72 * a)
        th = np.pi / 2 * sg + sg * a * 3.4 * np.pi
        cy = 0.5 - sg * 0.055
        vine = np.maximum(vine, lines(np.stack([k + rad * np.cos(th) / A, cy + rad * np.sin(th)], 1), 0.024 * (1 - 0.3 * a), A))
        vine = np.maximum(vine, lines([(k, cy)], 0.05, A))
        for dx, an in ((-0.17, 0.75), (0.17, np.pi - 0.75)):
            vine = np.maximum(vine, leaf(k + dx, 0.5 + sg * 0.02, -sg * an, 0.24, A))
    cords = np.maximum((np.abs(y - 0.075) < 0.036), (np.abs(y - 0.925) < 0.036)).astype(float)
    border = np.maximum(vine * (np.abs(y - 0.5) < 0.37), cords)

    # The panels: a medallion (a diamond round an eight-pointed star), sprays of leaves between.
    A = 1.7
    dx, dy = ((x + 0.5) % 1.0 - 0.5) * A, y - 0.5              # (medallion at x 0)
    ex = (x - 0.5) * A                                          # (sprays at x 0.5)
    dia = np.abs(dx) / 0.52 + np.abs(dy) / 0.36
    panel = ((np.abs(dia - 1.0) < 0.055) | (np.abs(dia - 0.82) < 0.022)).astype(float)
    r, th = np.hypot(dx, dy), np.arctan2(dy, dx)
    star = 0.075 + 0.105 * np.abs(np.cos(2 * th)) ** 3 + 0.05 * np.abs(np.sin(2 * th)) ** 5
    panel = np.maximum(panel, ((r < star) & (r > 0.05)).astype(float))
    panel = np.maximum(panel, (r < 0.03).astype(float))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for an, ln in ((0.55, 0.30), (1.15, 0.25)):
                ang = np.arctan2(sy * np.sin(an), sx * np.cos(an))
                panel = np.maximum(panel, leaf(0.5 + sx * 0.03 / A, 0.5 + sy * 0.03, ang, ln, A, 0.2))
        panel = np.maximum(panel, leaf(0.5, 0.5, 0.0 if sx > 0 else np.pi, 0.30, A, 0.16))
    panel = np.maximum(panel, (np.hypot(ex, dy) < 0.045).astype(float))
    panel = np.maximum(panel, (np.abs(np.abs(dy) - 0.45) < 0.024).astype(float))
    # Satin stitch: fine threads side by side, slanting.
    st = 0.5 + 0.5 * np.sin(2 * np.pi * (x * 64 + y * 40))
    st = 0.75 * st + 0.25 * periodic_noise(size, size, 40, 40, np.random.default_rng(5))
    out = np.stack([border, panel, st], -1)
    soft = out.copy()                                           # (its steps eased)
    for ax in (0, 1):
        soft = (np.roll(soft, 1, ax) + 2 * soft + np.roll(soft, -1, ax)) / 4
    soft[..., 2] = out[..., 2]
    return soft


if __name__ == "__main__":
    save_rgb("embroidery.png", embroidery())
    save_rgb("metal_grit.png", grit())
    save("mail_rings.png", mail())
    save_rgba("beadwork.png", beadwork())
    save_rgb("skin_detail.png", skin())
    save_rgb("hair_layers.png", hair_layers())
