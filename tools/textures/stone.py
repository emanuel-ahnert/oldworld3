"""Stone for the ruined gates and the stone bridges (BorderWorks, Masonry, Waterfront), all numpy:
hewn (the face of one hewn stone, no joints: tinted per stone) and masonry (a wall of coursed,
roughly squared stones), each with its normal map.   python3 tools/textures/stone.py game/assets/stone"""
import subprocess, sys
import numpy as np

OUT, N = sys.argv[1], 1024
rng = np.random.default_rng(21)
yy, xx = np.mgrid[0:N, 0:N].astype(float)


def noise(fx, fy, octaves=4, gain=0.55):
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


def save(name, rgb, size=N):
    raw = (np.clip(rgb, 0, 1) * 255).astype(np.uint8).tobytes()
    subprocess.run(["magick", "-size", f"{N}x{N}", "-depth", "8", "rgb:-", "-resize", f"{size}x{size}", f"PNG24:{OUT}/{name}.png"], input=raw, check=True)


def normal(name, h, k):
    """The height field (in pixels) as a normal map (OpenGL: +Y up)."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    save(name, n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5)


def relief(h, k):
    return k * ((np.roll(h, 1, 1) - np.roll(h, -1, 1)) + (np.roll(h, 1, 0) - np.roll(h, -1, 0)))


def surface():
    """Weathered hewn stone -> (height, tone): flaked hollows, chisel strokes, pits, a few cracks."""
    flake = np.abs(noise(6, 6, 5, 0.5))
    chisel = noise(34, 90, 2) * np.clip(noise(5, 5, 3) * 2 + 0.5, 0, 1)
    pits = np.clip((noise(70, 70, 3) - 0.42) * 5, 0, 1)
    cr = np.abs(noise(4, 4, 6, 0.6))
    crack = np.clip(1 - cr / 0.012, 0, 1) * np.clip((noise(3, 3, 3) - 0.1) * 5, 0, 1)
    h = 26 * flake + 9 * noise(14, 14, 6, 0.6) + 2.5 * chisel - 5 * pits - 7 * crack
    tone = 0.10 * noise(5, 5, 6) + 0.07 * noise(40, 40, 4) - 0.16 * pits - 0.30 * crack - 0.12 * np.clip(0.12 - flake, 0, 1) / 0.12
    return h, tone


# --- hewn: pale, to be tinted ---------------------------------------------------------------------
h, tone = surface()
lichen = np.clip((noise(9, 9, 6, 0.62) - 0.27) * 6, 0, 1)
v = 0.80 + tone + np.clip(relief(h, 0.018), -0.14, 0.12)
rgb = v[..., None] * np.array([1.0, 0.985, 0.955])
rgb = rgb * (1 - 0.35 * lichen[..., None]) + 0.35 * lichen[..., None] * (v[..., None] * np.array([0.90, 0.92, 0.74]) + 0.05)
save("hewn", rgb)
normal("hewn_n", h, 0.55)

# --- masonry: courses of roughly squared stones, tight joints, small ones between ------------------
warp = 5
X, Y = (xx + warp * noise(16, 16, 3)) % N, (yy + warp * noise(16, 16, 3)) % N
ROWS = 9
hs = rng.uniform(0.72, 1.35, ROWS)
ys = np.concatenate([[0], np.cumsum(hs) / hs.sum() * N])
dist, st, warm, lean = (np.zeros((N, N)) for _ in range(4))
for r in range(ROWS):
    per = 6
    ws = rng.uniform(0.55, 1.6, per)
    xs = np.concatenate([[0], np.cumsum(ws) / ws.sum() * N])
    off = rng.uniform(0, N)
    for c in range(per):
        lx, w = (X - off - xs[c]) % N, xs[c + 1] - xs[c]
        a, b = ys[r], ys[r + 1]
        parts = [(a, b, 0, w)]
        if w > 190 and rng.random() < 0.45:                    # (a stone and two small ones beside it)
            q, m = w * rng.uniform(0.62, 0.72), a + (b - a) * rng.uniform(0.42, 0.58)
            parts = [(a, b, 0, q), (a, m, q, w), (m, b, q, w)]
        for y0, y1, x0, x1 in parts:
            hx, hy = (x1 - x0) / 2 - 2.2, (y1 - y0) / 2 - 2.2
            cr = min(rng.uniform(5, 15), hx - 1, hy - 1)
            cx, cy = lx - (x0 + x1) / 2, Y - (y0 + y1) / 2
            dx, dy = np.abs(cx) - (hx - cr), np.abs(cy) - (hy - cr)
            d = cr - np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - np.minimum(np.maximum(dx, dy), 0)
            m = (d > 0) & (lx >= x0) & (lx < x1) & (Y >= y0) & (Y < y1)
            dist[m], st[m], warm[m] = d[m], rng.uniform(-1, 1), rng.uniform(-1, 1)
            lean[m] = (cx * rng.uniform(-0.05, 0.05) + cy * rng.uniform(-0.05, 0.05) + rng.uniform(-5, 5))[m]
s = np.clip(dist / 3, 0, 1)
h0, tone = surface()
h = (20 * np.clip(dist / 13, 0, 1) ** 0.5 + 0.5 * h0 + lean) * s + 3 * noise(110, 110, 2) * (1 - s)
v = 0.76 + tone + 0.075 * st + np.clip(relief(h, 0.014), -0.16, 0.12)
rgb = v[..., None] * (np.array([1.0, 0.98, 0.945]) + 0.035 * warm[..., None] * np.array([1, 0.2, -1.2]))
joint = (0.50 + 0.10 * noise(90, 90, 3))[..., None] * np.array([1.0, 0.95, 0.86])
rgb = joint * (1 - s[..., None]) + rgb * s[..., None]
rgb *= (0.80 + 0.20 * np.clip(dist / 9, 0, 1))[..., None]
save("masonry", rgb)
normal("masonry_n", h, 0.5)
