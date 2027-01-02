"""The towns' houses' textures (housekit.py, TownHouse): seamless, made from noise alone.

    python3 tools/pipeline/house_textures.py game/assets/buildings/tex

limewash.png  brushed lime over uneven plaster, near white (tinted by the house)
rubble.png    warm limestone walling: uneven courses of rounded stones in sandy mortar
claytile.png  fired clay, for one roof tile at a time (each has its own shade in the model)
fieldstone.png grey walling: rounded stones of all sizes, wide mortar joints, moss
ashlar.png    dressed blocks in even courses, near white (tinted by the land)
mud.png       mud plaster with chopped straw, hand-smoothed, cracked (tinted)
thatch.png    straw, combed downward (v along the slope)
slate.png     one slate or shake at a time: split stone, near white (tinted)
weave.png     a mat of split reed
"""
import subprocess
import sys

import numpy as np

OUT, N = sys.argv[1], 1024
rng = np.random.default_rng(7)


def noise(fx, fy, octaves=4, gain=0.55):
    """Seamless value noise, -1..1: fx, fy cells across the tile."""
    out, amp, tot = np.zeros((N, N)), 1.0, 0.0
    for _ in range(octaves):
        g = rng.uniform(-1, 1, (fy, fx))
        y, x = np.arange(N) * fy / N, np.arange(N) * fx / N
        yi, xi = y.astype(int), x.astype(int)
        ty, tx = y - yi, x - xi
        ty, tx = (ty * ty * (3 - 2 * ty))[:, None], (tx * tx * (3 - 2 * tx))[None]
        a = g[yi % fy][:, xi % fx] * (1 - tx) + g[yi % fy][:, (xi + 1) % fx] * tx
        b = g[(yi + 1) % fy][:, xi % fx] * (1 - tx) + g[(yi + 1) % fy][:, (xi + 1) % fx] * tx
        out += amp * (a * (1 - ty) + b * ty)
        tot += amp
        amp *= gain
        fx, fy = min(fx * 2, N // 2), min(fy * 2, N // 2)
    return out / tot


def relief(h, k):
    """Light from the upper left on the height field h."""
    return k * ((np.roll(h, 1, 1) - np.roll(h, -1, 1)) + (np.roll(h, 1, 0) - np.roll(h, -1, 0)))


def save(name, rgb):
    raw = (np.clip(rgb, 0, 1) * 255).astype(np.uint8).tobytes()
    subprocess.run(["magick", "-size", f"{N}x{N}", "-depth", "8", "rgb:-", f"PNG24:{OUT}/{name}.png"], input=raw, check=True)


# --- limewash -----------------------------------------------------------------------------
h = 0.9 * noise(7, 7, 6, 0.5) + 0.05 * noise(40, 9, 3)
v = 0.9 + 0.05 * noise(3, 3, 5) + np.clip(relief(h, 0.8), -0.05, 0.035) + 0.012 * noise(300, 300, 1)
worn = np.clip((noise(5, 5, 7) - 0.3) * 5, 0, 1)[..., None]          # (the coat gone thin: the sandy plaster under it)
rgb = v[..., None] * np.array([1.0, 0.985, 0.95])
rgb = rgb * (1 - 0.3 * worn) + 0.3 * worn * v[..., None] * np.array([0.86, 0.76, 0.6])
save("limewash", rgb)

# --- rubble: courses of uneven height, each cut into stones, their outlines warped ----------------
wx, wy = 9 * noise(12, 12, 3), 9 * noise(12, 12, 3)
yy, xx = np.mgrid[0:N, 0:N].astype(float)
X, Y = (xx + wx) % N, (yy + wy) % N
hs = rng.uniform(0.7, 1.35, 11)
ys = np.concatenate([[0], np.cumsum(hs) / hs.sum() * N])
dist, tone, hue = np.zeros((N, N)), np.zeros((N, N)), np.zeros((N, N))
for r in range(len(hs)):
    y0, y1 = ys[r], ys[r + 1]
    ws = rng.uniform(0.7, 2.1, 8)
    xs = np.concatenate([[0], np.cumsum(ws) / ws.sum() * N])
    off = rng.uniform(0, N)
    for c in range(len(ws)):
        lx = (X - off - xs[c]) % N
        w = xs[c + 1] - xs[c]
        parts = [(y0, y1, 0, w)]
        if rng.random() < 0.3 and y1 - y0 > 85:                           # two thin stones, one on the other
            m = y0 + (y1 - y0) * rng.uniform(0.4, 0.6)
            parts = [(y0, m, 0, w), (m, y1, 0, w)]
        for a, b, p, q in parts:
            hx, hy, cr = (q - p) / 2 - 3, (b - a) / 2 - 3, rng.uniform(12, 26)
            dx = np.abs(lx - (p + q) / 2) - (hx - cr)
            dy = np.abs(Y - (a + b) / 2) - (hy - cr)
            d = cr - np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - np.minimum(np.maximum(dx, dy), 0)
            m = (d > 0) & (lx < q) & (Y >= a) & (Y < b)
            dist[m] = d[m]
            tone[m], hue[m] = rng.uniform(-1, 1), rng.uniform(0, 1)
stone = np.clip(dist / 5, 0, 1)
h = 26 * np.sqrt(np.clip(dist / 24, 0, 1)) + 9 * noise(24, 24, 5) + 3 * noise(120, 120, 2)
mort = 6 * noise(90, 90, 3)
h = h * stone + mort * (1 - stone)
lit = np.clip(relief(h, 0.017), -0.3, 0.22)
pale, ochre, grey = np.array([0.80, 0.73, 0.60]), np.array([0.76, 0.64, 0.48]), np.array([0.69, 0.66, 0.58])
hu = hue[..., None]
base = np.where(hu < 0.6, pale, np.where(hu < 0.82, ochre, grey))
base = base * (1 + 0.10 * tone + 0.10 * noise(16, 16, 5))[..., None]
sand = np.array([0.70, 0.62, 0.50]) * (0.92 + 0.08 * noise(80, 80, 3))[..., None]
rgb = sand * (1 - stone[..., None]) + base * stone[..., None] + lit[..., None]
rgb *= (0.8 + 0.2 * np.clip(dist / 9 + (dist <= 0) * 0.55, 0, 1))[..., None]
save("rubble", rgb)

# --- clay ---------------------------------------------------------------------------------
v = 0.9 + 0.16 * noise(6, 6, 6) + 0.05 * noise(200, 200, 2)
lime = np.clip((noise(9, 9, 5) - 0.25) * 3, 0, 1)[..., None]              # lichen and lime bloom
rgb = v[..., None] * np.array([0.80, 0.42, 0.27])
rgb = rgb * (1 - 0.35 * lime) + 0.35 * lime * v[..., None] * np.array([0.84, 0.70, 0.55])
save("claytile", rgb)


# === the other lands ==============================================================================
def walling(rows, per, gap, radius, warp, thin=0.0, wv=(0.7, 2.1), hv=(0.7, 1.35)):
    """Courses cut into stones -> (distance from the joint, tone, hue) per pixel."""
    X, Y = (xx + warp * noise(12, 12, 3)) % N, (yy + warp * noise(12, 12, 3)) % N
    hs = rng.uniform(*hv, rows)
    ys = np.concatenate([[0], np.cumsum(hs) / hs.sum() * N])
    dist, tone, hue = np.zeros((N, N)), np.zeros((N, N)), np.zeros((N, N))
    for r in range(rows):
        ws = rng.uniform(*wv, per)
        xs = np.concatenate([[0], np.cumsum(ws) / ws.sum() * N])
        off = rng.uniform(0, N)
        for c in range(per):
            lx, w = (X - off - xs[c]) % N, xs[c + 1] - xs[c]
            parts = [(ys[r], ys[r + 1])]
            if rng.random() < thin:
                m = ys[r] + (ys[r + 1] - ys[r]) * rng.uniform(0.38, 0.62)
                parts = [(ys[r], m), (m, ys[r + 1])]
            for a, b in parts:
                hx, hy = w / 2 - gap, (b - a) / 2 - gap
                cr = min(rng.uniform(*radius), hx - 1, hy - 1)
                dx, dy = np.abs(lx - w / 2) - (hx - cr), np.abs(Y - (a + b) / 2) - (hy - cr)
                d = cr - np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - np.minimum(np.maximum(dx, dy), 0)
                m = (d > 0) & (lx < w) & (Y >= a) & (Y < b)
                dist[m], tone[m], hue[m] = d[m], rng.uniform(-1, 1), rng.uniform(0, 1)
    return dist, tone, hue


# --- fieldstone -----------------------------------------------------------------------------
dist, tone, hue = walling(9, 7, 6, (30, 55), 26, 0.35)
stone = np.clip(dist / 6, 0, 1)
h = 34 * np.sqrt(np.clip(dist / 34, 0, 1)) + 10 * noise(20, 20, 5)
h = h * stone + (5 * noise(80, 80, 3) + 4) * (1 - stone)
lit = np.clip(relief(h, 0.018), -0.3, 0.24)
hu = hue[..., None]
base = np.where(hu < 0.5, np.array([0.56, 0.55, 0.52]), np.where(hu < 0.8, np.array([0.62, 0.57, 0.48]), np.array([0.46, 0.47, 0.49])))
base = base * (1 + 0.14 * tone + 0.14 * noise(18, 18, 5))[..., None]
mortar = np.array([0.55, 0.51, 0.44]) * (0.85 + 0.12 * noise(70, 70, 3))[..., None]
rgb = mortar * (1 - stone[..., None]) + base * stone[..., None] + lit[..., None]
moss = (np.clip((noise(6, 6, 6) - 0.22) * 3.5, 0, 1) * (0.35 + 0.65 * np.clip(1 - dist / 22, 0, 1)))[..., None]
rgb = rgb * (1 - 0.6 * moss) + 0.6 * moss * (np.array([0.33, 0.38, 0.17]) + lit[..., None])
rgb *= (0.76 + 0.24 * np.clip(dist / 10 + (dist <= 0) * 0.5, 0, 1))[..., None]
save("fieldstone", rgb)

# --- ashlar ---------------------------------------------------------------------------------
dist, tone, hue = walling(8, 4, 2.2, (3, 7), 4, 0.0, (0.75, 1.3), (0.85, 1.15))
stone = np.clip(dist / 3, 0, 1)
h = 12 * np.clip(dist / 8, 0, 1) + 5 * noise(26, 26, 6) + 2 * noise(140, 140, 2)
chip = np.clip((noise(22, 22, 4) - 0.38) * 6, 0, 1)
h = h * stone - 6 * chip
lit = np.clip(relief(h, 0.02), -0.22, 0.14)
v = 0.84 + 0.055 * tone + 0.09 * noise(9, 9, 6) + 0.05 * noise(60, 14, 3)
rgb = (v * (0.62 + 0.38 * stone) + lit)[..., None] * (np.array([1.0, 0.985, 0.955]) + 0.02 * (hue[..., None] - 0.5) * np.array([1, 0, -1.5]))
save("ashlar", rgb)

# --- mud ------------------------------------------------------------------------------------
h = 14 * noise(5, 5, 6, 0.5) + 3 * noise(26, 10, 4)
straw = np.zeros((N, N))
for _ in range(1500):
    a, ln, x0, y0 = rng.uniform(0, np.pi), rng.uniform(10, 34), rng.uniform(0, N), rng.uniform(0, N)
    t = np.arange(0, ln, 0.6)
    straw[(y0 + np.sin(a) * t).astype(int) % N, (x0 + np.cos(a) * t).astype(int) % N] = rng.uniform(-0.6, 1.0)
cr = np.abs(noise(6, 6, 5, 0.6))
crack = np.clip(1 - cr / 0.010, 0, 1) * np.clip((noise(4, 4, 3) - 0.05) * 5, 0, 1)
v = 0.86 + 0.10 * noise(4, 4, 6) + np.clip(relief(h, 0.05), -0.09, 0.07) + 0.05 * straw + 0.02 * noise(300, 300, 1) - 0.22 * crack
save("mud", v[..., None] * np.array([1.0, 0.97, 0.92]))

# --- thatch: straws (short upright strokes laid over each other) ------------------------------
v = 0.62 + 0.30 * noise(420, 9, 2, 0.6) + 0.20 * noise(170, 6, 2) + 0.10 * noise(14, 5, 4)
saw = (yy / N * 5 + 0.05 * noise(24, 3, 3)) % 1.0                         # five courses, each a little over the next
v *= 0.80 + 0.26 * saw
grey = np.clip(0.5 + 1.1 * noise(6, 4, 5), 0, 1)[..., None]
rgb = v[..., None] * (np.array([1.0, 0.80, 0.48]) * (1 - grey) + np.array([0.86, 0.75, 0.55]) * grey) * 1.12
save("thatch", rgb)

# --- slate ----------------------------------------------------------------------------------
h = 8 * noise(4, 14, 5) + 14 * np.floor(3 * (0.5 + 0.5 * noise(3, 5, 5))) / 3
v = 0.84 + 0.12 * noise(5, 5, 6) + np.clip(relief(h, 0.03), -0.16, 0.10)
rgb = v[..., None] * (np.array([1.0, 1.0, 1.0]) + 0.05 * noise(4, 4, 3)[..., None] * np.array([1, 0, -1]))
save("slate", rgb)

# --- weave ----------------------------------------------------------------------------------
c = N // 16
cx, cy = (xx // c).astype(int), (yy // c).astype(int)
over = ((cx + cy) % 2 == 0)
fx, fy = (xx % c) / c, (yy % c) / c
al, ac = np.where(over, fx, fy), np.where(over, fy, fx)                  # along and across the strip on top
strand = (ac * 4) % 1.0
v = 0.62 + 0.24 * np.sin(np.pi * al) + 0.12 * np.sin(np.pi * strand) + 0.10 * np.where(over, noise(20, 300, 2), noise(300, 20, 2)) + 0.10 * noise(7, 7, 4)
v *= np.where((ac < 0.05) | (ac > 0.95), 0.55, 1.0)
save("weave", v[..., None] * np.array([1.0, 0.84, 0.56]))

# --- cobbles: the towns' streets and the castles' baileys ------------------------------------
dist, tone, hue = walling(13, 12, 3, (26, 44), 16, 0.0, (0.8, 1.35), (0.85, 1.2))
stone = np.clip(dist / 5, 0, 1)
h = 22 * np.sqrt(np.clip(dist / 30, 0, 1)) + 5 * noise(30, 30, 5)
h = h * stone + (4 * noise(90, 90, 3)) * (1 - stone)
lit = np.clip(relief(h, 0.012), -0.15, 0.12)
grey, warm, blue = np.array([0.50, 0.49, 0.465]), np.array([0.52, 0.485, 0.44]), np.array([0.465, 0.47, 0.475])
hu = hue[..., None]
base = np.where(hu < 0.5, grey, np.where(hu < 0.8, warm, blue)) * (1 + 0.085 * tone + 0.07 * noise(18, 18, 5))[..., None]
earth = np.array([0.35, 0.315, 0.26]) * (0.9 + 0.15 * noise(70, 70, 4))[..., None]
rgb = earth * (1 - stone[..., None]) + base * stone[..., None] + lit[..., None]
rgb *= (0.82 + 0.18 * np.clip(dist / 10 + (dist <= 0) * 0.5, 0, 1))[..., None]
save("cobble", rgb)
