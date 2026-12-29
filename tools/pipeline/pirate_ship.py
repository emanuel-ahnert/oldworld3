"""The pirates' ship run aground on a beach (world/pirate_ship.gd): a planked hull with a hole torn
in it, its ribs showing, gun ports, a stern cabin with lit windows, a snapped main mast hanging over
the side, a foremast with a ragged black sail and a skull on it. Real size in metres, upright, its
keel's underside at z 0, its bow toward +X; the game lays it on its side in the sand.

    blender -b -P tools/pipeline/pirate_ship.py -- OUT.glb TEX_DIR [PREVIEW.png [VIEWS, e.g. 02]]

Objects: "ship"; "sails"; "flag" (at its pole's top, the game lets it fly); "solid" (a plain hull to
collide with, never drawn); and, each at the origin on the ground, "anchor", "barrels", "wreckage".
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from woodwork import *  # noqa: E402,F403

random.seed(21)


# ---- Its own materials: tarred and painted planks, rope, lit glass, and the skull on black cloth.
def skull_cloth(name, n=512):
    y, x = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    y = y - 0.08
    ell = lambda cx, cy, rx, ry: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 1
    head = ell(0, 0.16, 0.34, 0.31) | ((np.abs(x) < 0.2 - (0.0 - y) * 0.12) & (y < 0.05) & (y > -0.25))
    head &= ~ell(-0.14, 0.1, 0.095, 0.085) & ~ell(0.14, 0.1, 0.095, 0.085)
    head &= ~((np.abs(x) < 0.05 * (0.06 - y) / 0.14) & (y < 0.03) & (y > -0.07))
    for t in (-0.12, -0.06, 0.0, 0.06, 0.12):
        head &= ~((np.abs(x - t) < 0.008) & (y < -0.12))
    head &= ~((np.abs(y + 0.155) < 0.008) & (np.abs(x) < 0.19))
    bones = np.zeros_like(head)
    for s in (-1, 1):
        a, b = x * 0.86 + s * (y + 0.38) * 0.5, -s * x * 0.5 + (y + 0.38) * 0.86
        bones |= (np.abs(b) < 0.042) & (np.abs(a) < 0.5)
        for e in (-1, 1):
            for q in (-1, 1):
                bones |= (a - e * 0.52) ** 2 + (b - q * 0.045) ** 2 < 0.062 ** 2
    grow = ell(0, 0.16, 0.38, 0.35) | ((np.abs(x) < 0.25) & (y < 0.05) & (y > -0.3))
    mark = (head | (bones & ~grow)).astype(np.float64)
    rng = np.random.default_rng(8)
    dirt = np.zeros((n, n))
    for _ in range(26):
        i, j = rng.integers(-7, 8, 2)
        dirt += np.sin((i * x + j * y) * np.pi + rng.uniform(0, 6.3)) / (1 + abs(i) + abs(j)) ** 0.8
    dirt = (dirt - dirt.min()) / (dirt.max() - dirt.min())
    weave = 1 + 0.05 * rng.normal(0, 1, (n, n))
    black = np.array((0.052, 0.05, 0.054)) * (0.7 + dirt[..., None] * 0.9)
    bone = np.array((0.62, 0.58, 0.48)) * (0.55 + dirt[..., None] * 0.55)
    m = mark[..., None] * np.clip(1.25 - dirt[..., None] * 0.5, 0, 1)
    return image_mat(name, (black * (1 - m) + bone * m) * weave[..., None], 0.95, True)


def glowing(name, rgb, strength):
    m = plain(name, rgb, 0.4)
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Emission Color"].default_value = (*rgb, 1)
    b.inputs["Emission Strength"].default_value = strength
    return m


for k, m in {
    "raw": wood("raw", "hewn.png", (0.74, 0.62, 0.46)),          # (broken a while ago: weathered)
    "tar": wood("tar", "hewn.png", (0.2, 0.165, 0.14)),
    "hull": wood("hull", "hewn.png", (0.46, 0.33, 0.22)),
    "red": wood("red", "hewn.png", (0.46, 0.1, 0.075)),
    "deck": wood("deck", "hewn.png", (0.66, 0.57, 0.45)),
    "gilt": plain("gilt", (0.5, 0.34, 0.1), 0.5, 0.6),
    "rope": cloth("rope", (0.4, 0.31, 0.19), 0.2, (0.25, 0.19, 0.12)),
    "pane": glowing("pane", (1.0, 0.55, 0.17), 1.6),
    "black": plain("black", (0.012, 0.011, 0.01), 1.0),
    "sail": cloth("sail", (0.085, 0.08, 0.085), 0.08, (0.17, 0.155, 0.13)),
    "skull": skull_cloth("skull"),
}.items():
    MATS[k] = m
    if k not in KEYS:
        KEYS.append(k)

# ---- The hull's lines: u 0 (stern) .. 1 (stem), v 0 (keel) .. 1 (the main rail).
L, B = 18.0, 5.8
CUT = 0.29                          # the stern cabin's front (u)
BUL = 0.95                          # the bulwarks' height over the deck
QH = 1.95 + 0.85                    # the cabin's side over the main rail, with its own bulwark


def rail(u):
    return 3.35 + 0.95 * max(0.0, (u - 0.45) / 0.55) ** 2 + 0.35 * max(0.0, (0.45 - u) / 0.45) ** 2


def keel(u):
    return 1.9 * max(0.0, (u - 0.8) / 0.2) ** 2.4 + 0.5 * max(0.0, (0.12 - u) / 0.12) ** 2


def half(u):
    if u < 0.45:
        return B / 2 * (0.7 + 0.3 * math.sin(u / 0.45 * math.pi / 2))
    return B / 2 * max(0.0, 1 - ((u - 0.45) / 0.55) ** 2.7) + 0.09


def hull(u, v, s, off=0.0):
    q = 1.25 + 2.6 * math.sin(math.pi * min(1.0, max(0.0, u * 0.92 + 0.06))) ** 1.1       # fuller amidships
    y = half(u) * (1 - (1 - max(v, 0.0)) ** q)
    y *= 1 - 0.07 * max(0.0, (v - 0.72) / 0.28) ** 2
    x = -L / 2 + L * u + 1.7 * max(0.0, (u - 0.55) / 0.45) ** 2 * v - 0.9 * v * max(0.0, 1 - u / 0.2)
    p = Vector((x, s * (y + 0.05), keel(u) + v * (rail(u) - keel(u))))
    if off:
        p += normal(u, v, s) * off
    return p


def normal(u, v, s):
    e = 0.004
    a = hull(min(u + e, 1), v, s) - hull(max(u - e, 0), v, s)
    b = hull(u, min(v + e, 1), s) - hull(u, max(v - e, 0), s)
    n = a.cross(b)
    if n.length < 1e-9:
        return Vector((1, 0, 0))
    n.normalize()
    return n if n.y * s > 0 or (abs(n.y) < 1e-4 and n.x > 0) else -n


def upper(u, h, s, off=0.0):
    """The cabin's side, h m over the main rail."""
    p = hull(u, 1.0, s)
    return p + Vector((-0.22 * h * max(0.0, 1 - u / 0.2), s * (off - 0.045 * h), h))


HOLE = (0.55, 0.45, 0.085, 0.24)        # u, v and its half sizes, on the -y side


def torn(u, v, s):
    if s > 0:
        return False
    d = math.hypot((u - HOLE[0]) / HOLE[2], (v - HOLE[1]) / HOLE[3])
    return d + 0.45 * noise.noise(Vector((u * 24, v * 9, 2.0))) < 1.0


S = Mesh("ship")


def quad(me, ps, uv, key, out=None, smooth=False):
    ps = [Vector(p) for p in ps]
    if out is not None and (ps[1] - ps[0]).cross(ps[-1] - ps[0]).dot(Vector(out)) < 0:
        ps, uv = ps[::-1], uv[::-1]
    me.add(Matrix(), ps, [tuple(range(len(ps)))], [uv], key, smooth)


NU, NV = 54, 15
TILE = 1.6


def strake_key(v):
    return "tar" if v < 0.5 else ("red" if 0.83 < v < 0.9 else "hull")


# The planks, each run lapping over the one below; the shell's inside a hand further in.
for s in (-1, 1):
    for j in range(NV):
        v0, v1 = j / NV, (j + 1) / NV
        left, o = 0, 0.0
        for i in range(NU):
            u0, u1 = i / NU, (i + 1) / NU
            if left == 0:
                left, o = random.randint(6, 12), random.random()
                lift = R(0.0, 0.018)
            left -= 1
            um = (u0 + u1) / 2
            if torn(um, (v0 + v1) / 2, s):
                continue
            lap = 0.045 + lift
            ps = [hull(u0, v0, s, lap), hull(u1, v0, s, lap), hull(u1, v1, s, lift), hull(u0, v1, s, lift)]
            w = max((ps[3] - ps[0]).length, 0.05)
            uv = [(o, ps[0].x / TILE), (o, ps[1].x / TILE), (o + w / TILE, ps[2].x / TILE), (o + w / TILE, ps[3].x / TILE)]
            n = normal(um, (v0 + v1) / 2, s)
            quad(S, ps, uv, strake_key((v0 + v1) / 2), n)
            # the lap's underside
            if j:
                a, b = hull(u0, v0, s, lap), hull(u1, v0, s, lap)
                quad(S, [a, b, hull(u1, v0, s, -0.01), hull(u0, v0, s, -0.01)], [(o, 0), (o, 0.3), (o + 0.03, 0.3), (o + 0.03, 0)], "black", (0, 0, -1))
            ps = [hull(u0, v0, s, -0.1), hull(u1, v0, s, -0.1), hull(u1, v1, s, -0.1), hull(u0, v1, s, -0.1)]
            quad(S, ps, uv, "dark" if v1 < 0.74 else "hull", -n)
            # Broken ends where the hole begins.
            for e, uu in ((-1, u0), (1, u1)):
                if torn(uu + e * 0.5 / NU, (v0 + v1) / 2, s):
                    a = hull(uu - e * 0.012, (v0 + v1) / 2, s, 0.02)
                    b = hull(uu + e * R(0.004, 0.022), (v0 + v1) / 2, s, R(-0.12, 0.05))
                    S.board(along(a, b, n), ((b - a).length + 0.1, w * 0.92, 0.055), "raw", (1,))
# The ribs behind the hole, one of them snapped.
for i, u in enumerate([0.46, 0.492, 0.524, 0.556, 0.588, 0.62, 0.652]):
    for s in (-1,):
        pts = [hull(u, 0.05 + 0.68 * k / 9, s, -0.2) for k in range(10)]
        for k in range(9):
            if i == 3 and k in (3, 4, 5):
                continue
            d = (pts[k + 1] - pts[k]).normalized() * 0.03
            S.board(along(pts[k] - d, pts[k + 1] + d, normal(u, 0.4, s)), ((pts[k + 1] - pts[k]).length + 0.06, 0.17, 0.15), "dark",
                    (1,) if i == 3 and k == 2 else ((-1,) if i == 3 and k == 6 else ()))

# The keel, the stem, the rudder on the stern.
for i in range(26):
    a, b = hull(i / 26, 0, 1), hull((i + 1) / 26, 0, 1)
    a.y = b.y = 0
    beam(S, Matrix(), a - Vector((0, 0, 0.08)), b - Vector((0, 0, 0.08)), 0.24, 0.3, "tar")
stem = [hull(1, k / 9, 1) for k in range(10)] + [hull(1, 1, 1) + Vector((0.28, 0, 0.5))]
for a, b in zip(stem, stem[1:]):
    a, b = Vector((a.x + 0.02, 0, a.z)), Vector((b.x + 0.02, 0, b.z))
    d = (b - a).normalized() * 0.04
    beam(S, Matrix(), a - d, b + d, 0.26, 0.34, "dark")
r0, r1 = hull(0, 0.0, 1), hull(0, 0.86, 1)
for k in range(3):
    dx = -0.2 - 0.27 * k
    beam(S, Matrix(), (r0.x + dx, 0.0, r0.z - 0.1 + 0.05 * k), (r1.x + dx * 0.7, 0.0, r1.z - 0.25 * k), 0.13, 0.27, "tar")

# The transom, the cabin's sides over the rail, and its back with the lit windows.
rows = 9
for j in range(rows):
    v0, v1 = j / rows, (j + 1) / rows
    a, b, c, d = hull(0, v0, -1), hull(0, v0, 1), hull(0, v1, 1), hull(0, v1, -1)
    o = random.random()
    quad(S, [a, b, c, d], [(o, a.y / TILE), (o, b.y / TILE), (o + 0.25, c.y / TILE), (o + 0.25, d.y / TILE)], strake_key((v0 + v1) / 2), (-1, 0, 0))
qr, qn = 8, 16
for s in (-1, 1):
    for j in range(qr):
        h0, h1 = QH * j / qr, QH * (j + 1) / qr
        o = random.random()
        for i in range(qn):
            u0, u1 = CUT * i / qn, CUT * (i + 1) / qn
            uv = [(o, u0 * L / TILE), (o, u1 * L / TILE), (o + 0.22, u1 * L / TILE), (o + 0.22, u0 * L / TILE)]
            key = "red" if j in (0, qr - 1) else "hull"
            quad(S, [upper(u0, h0, s, 0.05), upper(u1, h0, s, 0.05), upper(u1, h1, s, 0.02), upper(u0, h1, s, 0.02)], uv, key, (0, s, 0))
            quad(S, [upper(u0, h0, s, -0.1), upper(u1, h0, s, -0.1), upper(u1, h1, s, -0.1), upper(u0, h1, s, -0.1)], uv, "hull", (0, -s, 0))
for j in range(qr):
    h0, h1 = QH * j / qr, QH * (j + 1) / qr
    a, b, c, d = upper(0, h0, -1, 0.05), upper(0, h0, 1, 0.05), upper(0, h1, 1, 0.05), upper(0, h1, -1, 0.05)
    o = random.random()
    uv = [(o, a.y / TILE), (o, b.y / TILE), (o + 0.22, c.y / TILE), (o + 0.22, d.y / TILE)]
    quad(S, [a, b, c, d], uv, "red" if j in (0, qr - 1) else "hull", (-1, 0, 0))
    quad(S, [p + Vector((0.12, 0, 0)) for p in (a, b, c, d)], uv, "hull", (1, 0, 0))
sw = upper(0, 0, 1).y


def window(c, r, up, out, w, h):
    """Lit panes in a frame at c: r and up its axes, out its normal."""
    c, r, up, out = Vector(c), Vector(r).normalized(), Vector(up).normalized(), Vector(out).normalized()
    q = [c + r * (x * w / 2) + up * (z * h / 2) + out * 0.03 for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    quad(S, q, [(0, 0)] * 4, "pane", out)
    for x in (-1, 0, 1):
        a = c + r * (x * w / 2) + out * 0.05
        beam(S, Matrix(), a - up * (h / 2 + 0.05), a + up * (h / 2 + 0.05), 0.08 if x else 0.035, 0.07 if x else 0.04, "gilt" if x else "dark")
    for z in (-1, 0, 1):
        a = c + up * (z * h / 2) + out * 0.05
        S.board(along(a - r * (w / 2 + 0.05), a + r * (w / 2 + 0.05), out), (w + 0.1, 0.09 if z else 0.035, 0.08 if z else 0.04), "gilt" if z else "dark")


back = upper(0, 1, 1) - upper(0, 0, 1)
back = Vector((back.x, 0, back.z)).normalized()
nb = Vector((-back.z, 0, back.x))
for k in range(4):
    y = (k - 1.5) * (sw * 2 / 4.5)
    c = upper(0, 1.05, 1, 0.05)
    window((c.x, y, c.z), (0, 1, 0), back, nb, 0.62, 0.85)
for s in (-1, 1):
    for u in (0.09, 0.19):
        window(upper(u, 1.05, s, 0.06), (1, 0, 0), (0, 0, 1), (0, s, 0.05), 0.55, 0.65)
# A lantern on the stern.
c = upper(0, QH, 1, 0)
c = Vector((c.x - 0.1, 0, c.z))
beam(S, Matrix(), c, c + Vector((-0.1, 0, 0.55)), 0.07, 0.07, "iron")
S.lathe(T(c + Vector((-0.1, 0, 0.75))) @ rot(-math.pi / 2, "Y"), [(-0.2, 0.09), (-0.17, 0.13), (0.15, 0.17)], "pane", 8, smooth=False)
S.lathe(T(c + Vector((-0.1, 0, 0.75))) @ rot(-math.pi / 2, "Y"), [(0.15, 0.2), (0.2, 0.18), (0.36, 0.02)], "iron", 8, smooth=False)


# ---- The decks: planks a finger apart over a dark floor.
def deck(z_of, u0, u1, v_of, wide=0.2, n=26):
    for i in range(n):
        a, b = u0 + (u1 - u0) * i / n, u0 + (u1 - u0) * (i + 1) / n
        wa, wb = v_of(a), v_of(b)
        xa, xb = -L / 2 + L * a, -L / 2 + L * b
        quad(S, [(xa, -wa, z_of(a) - 0.03), (xb, -wb, z_of(b) - 0.03), (xb, wb, z_of(b) - 0.03), (xa, wa, z_of(a) - 0.03)], [(0, 0)] * 4, "black", (0, 0, 1))
    m = int(B / 2 / wide) + 1
    for k in range(-m, m):
        o, y0, y1 = random.random(), k * wide + 0.009, (k + 1) * wide - 0.009
        for i in range(n):
            a, b = u0 + (u1 - u0) * i / n, u0 + (u1 - u0) * (i + 1) / n
            wa, wb = v_of(a), v_of(b)
            p = [(-L / 2 + L * a, max(-wa, min(wa, y0)), z_of(a)), (-L / 2 + L * b, max(-wb, min(wb, y0)), z_of(b)),
                 (-L / 2 + L * b, max(-wb, min(wb, y1)), z_of(b)), (-L / 2 + L * a, max(-wa, min(wa, y1)), z_of(a))]
            if p[3][1] - p[0][1] < 0.002 and p[2][1] - p[1][1] < 0.002:
                continue
            quad(S, p, [(o + (q[1] - y0) / TILE, q[0] / TILE) for q in p], "deck", (0, 0, 1))


def deck_z(u):
    return rail(u) - BUL


def deck_w(u):
    return abs(hull(u, 1 - BUL / (rail(u) - keel(u)), 1).y) - 0.08


def quarter_z(u):
    return rail(CUT) + 1.95 - BUL + 0.25 * (1 - u / CUT) + 0.0


deck(deck_z, CUT - 0.01, 0.985, deck_w)
deck(quarter_z, -0.03, CUT, lambda u: abs(upper(max(u, 0), 1.2, 1).y) - 0.08, n=8)

# The cabin's front: upright planks, a door, two windows; the quarterdeck's rail and its steps.
xf = -L / 2 + L * CUT
wf, zf0, zf1 = abs(upper(CUT, 0.5, 1).y) - 0.02, deck_z(CUT), quarter_z(CUT)
n = 20
for k in range(n):
    y = -wf + 2 * wf * (k + 0.5) / n
    S.board(T((xf, y, (zf0 + zf1) / 2)) @ rot(math.pi / 2, "Y") @ rot(R(-0.004, 0.004), "Z"), (zf1 - zf0 + 0.06, 2 * wf / n - 0.012, 0.07), "hull")
S.board(T((xf + 0.05, 0.0, zf0 + 0.85)) @ rot(math.pi / 2, "Y"), (1.7, 0.86, 0.06), "red")
for y in (-0.5, 0.5):
    beam(S, Matrix(), (xf + 0.07, y, zf0), (xf + 0.07, y, zf0 + 1.75), 0.12, 0.1, "dark")
beam(S, Matrix(), (xf + 0.07, -0.6, zf0 + 1.78), (xf + 0.07, 0.6, zf0 + 1.78), 0.1, 0.12, "dark")
for z in (0.4, 1.3):
    beam(S, Matrix(), (xf + 0.09, -0.4, zf0 + z), (xf + 0.09, 0.3, zf0 + z), 0.02, 0.06, "iron")
window((xf + 0.04, -1.25, zf0 + 1.1), (0, 1, 0), (0, 0, 1), (1, 0, 0), 0.6, 0.6)
beam(S, Matrix(), (xf + 0.02, -wf, zf1 - 0.02), (xf + 0.02, wf, zf1 - 0.02), 0.2, 0.16, "dark")
beam(S, Matrix(), (xf + 0.02, -wf, zf1 + 0.86), (xf + 0.02, wf - 1.0, zf1 + 0.86), 0.14, 0.09, "dark")
k = -wf + 0.15
while k < wf - 0.95:
    S.lathe(T((xf + 0.02, k, zf1 + 0.42)) @ rot(-math.pi / 2, "Y"), [(-0.4, 0.045), (-0.3, 0.03), (-0.1, 0.055), (0.15, 0.03), (0.4, 0.045)], "hull", 8)
    k += 0.3
for i in range(6):
    f = (i + 0.5) / 6
    S.board(T((xf + 0.15 + 0.95 * (1 - f), wf - 0.5, zf0 + (zf1 - zf0) * f)) @ rot(math.pi / 2, "Z"), (0.8, 0.22, 0.045), "deck")
for y in (wf - 0.92, wf - 0.08):
    beam(S, Matrix(), (xf + 1.15, y, zf0 + 0.02), (xf + 0.05, y, zf1), 0.06, 0.2, "dark")

# The cap rails, and the wales along the sides.
for s in (-1, 1):
    pts = [hull(CUT + (1 - CUT) * i / 24, 1, s, -0.05) for i in range(25)]
    for a, b in zip(pts, pts[1:]):
        d = (b - a).normalized() * 0.02
        beam(S, Matrix(), a - d + Vector((0, 0, 0.04)), b + d + Vector((0, 0, 0.04)), 0.3, 0.1, "dark")
    pts = [upper(CUT * i / 8, QH, s, -0.03) for i in range(9)]
    for a, b in zip(pts, pts[1:]):
        beam(S, Matrix(), a, b, 0.28, 0.1, "dark")
    beam(S, Matrix(), upper(CUT, 0.0, s, -0.03), upper(CUT, QH + 0.05, s, -0.03), 0.22, 0.26, "dark")
    for v, w in ((0.6, 0.17), (0.81, 0.14)):
        pts = [hull(i / 34, v, s, 0.07) for i in range(35)]
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            if torn((i + 0.5) / 34, v, s):
                continue
            d = (b - a).normalized() * 0.02
            br = tuple(e for e in (-1, 1) if torn((i + 0.5 + e) / 34, v, s))
            S.board(along(a - d, b + d, normal((i + 0.5) / 34, v, s)), ((b - a).length + 0.04, w, 0.1), "dark", br)
a, b = upper(0, QH, -1, 0.03), upper(0, QH, 1, 0.03)
beam(S, Matrix(), a, b, 0.24, 0.12, "dark")
for h in (0.12, 1.95):
    a, b = upper(0, h, -1, 0.05), upper(0, h, 1, 0.05)
    beam(S, Matrix(), a + Vector((-0.05, 0, 0)), b + Vector((-0.05, 0, 0)), 0.12, 0.14, "gilt")


# ---- The guns.
def gun(me, m, l=1.5):
    me.lathe(m, [(-0.18, 0.02), (-0.14, 0.07), (-0.08, 0.05), (0, 0.17), (0.1, 0.19), (0.12, 0.17), (l * 0.5, 0.145), (l * 0.52, 0.16), (l * 0.56, 0.14),
                 (l - 0.12, 0.115), (l - 0.05, 0.15), (l, 0.135), (l, 0.07), (l - 0.2, 0.06)], "iron", 14, caps=False)


for s in (-1, 1):
    for i, u in enumerate((0.36, 0.48, 0.62, 0.74)):
        v = 0.705
        c, n = hull(u, v, s, 0.05), normal(u, v, s)
        r = (hull(u + 0.01, v, s) - hull(u - 0.01, v, s)).normalized()
        up = r.cross(n) if r.cross(n).z > 0 else n.cross(r)
        q = [c + r * (x * 0.31) + up * (z * 0.27) + n * 0.02 for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        quad(S, q, [(0, 0)] * 4, "black", n)
        for a, b in zip(q, q[1:] + q[:1]):
            beam(S, Matrix(), a, b, 0.09, 0.09, "dark")
        # The lid up on its hinge (one hanging loose, one gone), the gun run out.
        if not (s < 0 and i == 1):
            t = -0.5 if s > 0 and i == 2 else R(0.85, 1.05)
            hinge = c + up * 0.3 + n * 0.06
            out = (n * math.sin(t + 0.45) + up * math.cos(t + 0.45)) if t > 0 else -up * 0.98 + n * 0.2
            m = along(hinge, hinge + out * 0.56, out.cross(r))
            S.board(m, (0.56, 0.62, 0.06), "red")
            beam(S, Matrix(), hinge + out * 0.02 + out.cross(r) * 0.04, hinge + out * 0.5 + out.cross(r) * 0.04, 0.05, 0.015, "iron")
        if not (s > 0 and i == 2):
            d = Vector((R(-0.05, 0.05), s, R(-0.12, 0.02))).normalized()
            g = c - d * 0.3
            f = along(g, g + d)
            gun(S, T(g) @ f.to_3x3().to_4x4(), 0.85)


# ---- Masts and rigging.
def round_log(me, a, b, ra, rb, key="dark", seg=12, caps=True):
    a, b = Vector(a), Vector(b)
    l = (b - a).length
    me.lathe(T(a) @ along(a, b).to_3x3().to_4x4(), [(l * k / 6, ra + (rb - ra) * k / 6) for k in range(7)], key, seg, caps=caps, tile=1.3)


def rope(me, a, b, r=0.022, sag=0.0, n=1):
    a, b = Vector(a), Vector(b)
    ps = [a.lerp(b, k / n) - Vector((0, 0, sag * 4 * (k / n) * (1 - k / n))) for k in range(n + 1)]
    for p, q in zip(ps, ps[1:]):
        me.lathe(T(p) @ along(p, q).to_3x3().to_4x4(), [(0, r), ((q - p).length, r)], "rope", 5, caps=False)


def splinters(me, c, d, r, sign=1):
    d = Vector(d).normalized()
    m = along(c, Vector(c) + d).to_3x3().to_4x4()
    for k in range(9):
        a = TAU * k / 9
        q = R(0.3, 0.95) * r
        p = Vector(c) + m @ Vector((-0.1, math.cos(a) * q, math.sin(a) * q))
        me.board(along(p, p + d * 0.5) @ rot(R(-0.1, 0.1), "Y"), (R(0.3, 0.75), 0.07, 0.05), "raw", (1,))


def shrouds(mx, mz, us, s, my=0.0):
    top = Vector((mx, my + s * 0.12, mz))
    feet = [hull(u, 1, s, 0.1) + Vector((0, 0, 0.05)) for u in us]
    for f in feet:
        rope(S, f, top, 0.024)
        S.board(T(f + Vector((0, 0, -0.1))), (0.16, 0.16, 0.24), "dark")
    k = 1
    while k * 0.42 < (top.z - feet[0].z) * 0.86:
        t = k * 0.42 / (top.z - feet[0].z)
        a, b = feet[0].lerp(top, t), feet[-1].lerp(top, t)
        rope(S, a, b, 0.013, 0.03, 2)
        k += 1


fx = -L / 2 + L * 0.755
fz = deck_z(0.755)
FT = fz + 15.2
round_log(S, (fx, 0, fz - 0.1), (fx + 0.15, 0, FT), 0.25, 0.1)
for z in (fz + 0.9, fz + 3.6, fz + 7.4, fz + 11.0):
    S.lathe(T((fx + 0.01 * (z - fz), 0, z)) @ rot(-math.pi / 2, "Y"), [(-0.07, 0.27 - 0.009 * (z - fz)), (0.07, 0.27 - 0.009 * (z - fz))], "iron", 12)
# The crow's nest.
nz = fz + 12.4
S.lathe(T((fx + 0.07, 0, nz)) @ rot(-math.pi / 2, "Y"), [(-0.05, 0.56), (0.04, 0.62)], "deck", 14, smooth=False)
for k in range(14):
    a = TAU * k / 14
    p = Vector((fx + 0.07 + math.cos(a) * 0.62, math.sin(a) * 0.62, nz + 0.4))
    S.board(T(p) @ rot(a, "Z") @ rot(-math.pi / 2, "Y") @ rot(-0.12, "Y"), (0.8, 0.25, 0.035), "hull")
S.lathe(T((fx + 0.07, 0, nz + 0.72)) @ rot(-math.pi / 2, "Y"), [(-0.03, 0.7), (0.03, 0.7)], "iron", 14, caps=False)
YZ = fz + 11.5                      # the fore yard, a little askew
FY = Matrix.Translation((fx + 0.27, -0.12, YZ)) @ rot(-0.62, "Z") @ rot(0.1, "X")       # (braced round: the skull toward the land)
round_log(S, FY @ Vector((0, -5.7, 0)), FY @ Vector((0, 0, 0)), 0.07, 0.13)
round_log(S, FY @ Vector((0, 0, 0)), FY @ Vector((0, 5.7, 0)), 0.13, 0.07)
for s in (-1, 1):
    shrouds(fx + 0.07, nz - 0.2, (0.7, 0.735, 0.77), s)
    rope(S, FY @ Vector((0, s * 5.5, 0.05)), (fx + 0.12, 0, FT - 0.7), 0.018)
# The bowsprit, stays to it.
bs, bt = Vector((hull(1, 1, 1).x - 1.9, 0, rail(1) - 0.35)), Vector((hull(1, 1, 1).x + 4.0, 0, rail(1) + 1.85))
round_log(S, bs, bt, 0.17, 0.08)
rope(S, bs.lerp(bt, 0.95), (fx + 0.09, 0, FT - 0.5), 0.022)
rope(S, bs.lerp(bt, 0.68), (fx + 0.07, 0, nz - 0.1), 0.022)
rope(S, bs.lerp(bt, 0.8), stem[4], 0.022)
# The main mast: a stump, the rest of it over the side with its head in the sand.
mx, mu = -L / 2 + L * 0.5, 0.5
mz = deck_z(mu)
MT = mz + 4.6
round_log(S, (mx, 0, mz - 0.1), (mx, 0, MT), 0.24, 0.21, caps=False)
splinters(S, (mx, 0, MT), (0, 0.1, 1), 0.2)
for z in (mz + 0.8, mz + 3.0):
    S.lathe(T((mx, 0, z)) @ rot(-math.pi / 2, "Y"), [(-0.07, 0.25), (0.07, 0.25)], "iron", 12)
A, Z = Vector((mx - 0.05, 0.35, MT - 0.15)), Vector((mx - 2.1, 8.6, 1.35))
round_log(S, A, Z, 0.2, 0.1, caps=True)
splinters(S, A, A - Z, 0.19)
rope(S, (mx, -0.2, MT - 0.3), hull(0.47, 1, -1, 0.0), 0.024)
rope(S, (mx, -0.2, MT - 0.3), hull(0.54, 1, -1, 0.0), 0.024)
rope(S, A.lerp(Z, 0.55), hull(0.6, 1, 1, 0.0), 0.024, 0.5, 6)
rope(S, A.lerp(Z, 0.75), hull(0.4, 1, 1, 0.0), 0.024, 0.7, 6)
rope(S, (mx, 0, MT - 0.5), (fx, 0, fz + 5.2), 0.022, 0.5, 8)
yc = A.lerp(Z, 0.5)
ya, yb = yc + Vector((-2.8, -0.9, 0.75)), yc + Vector((2.6, 0.7, -0.45))
round_log(S, ya, yc, 0.06, 0.09)
round_log(S, yc, yb, 0.09, 0.06, caps=False)
splinters(S, yb, yb - yc, 0.07)
# A pole at the stern for the flag.
pf = upper(0, QH, -1, -0.2)
pf = Vector((pf.x + 0.1, pf.y + 0.35, pf.z))
round_log(S, pf - Vector((0, 0, 0.7)), pf + Vector((-0.45, 0, 3.0)), 0.05, 0.03, seg=8)
# On deck: a grating, coiled rope, a barrel by the mast, a rope net down the side by the hole.
for k in range(6):
    S.board(T((-L / 2 + L * 0.625, -0.55 + 0.22 * k, deck_z(0.625) + 0.05)) @ rot(-0.02, "Y"), (1.3, 0.07, 0.07), "dark")
    S.board(T((-L / 2 + L * 0.625 - 0.55 + 0.22 * k, 0, deck_z(0.625) + 0.09)) @ rot(math.pi / 2, "Z"), (1.3, 0.07, 0.05), "dark")
barrel(S, T((-L / 2 + L * 0.42, 1.5, deck_z(0.42) + 0.42)) @ rot(math.pi / 2, "Y"), 0.28, 0.8)
barrel(S, T((-L / 2 + L * 0.46, 1.75, deck_z(0.46) + 0.3)) @ rot(0.4, "Z"), 0.28, 0.8)
for k in range(4):
    S.lathe(T((-L / 2 + L * 0.84, -0.4, deck_z(0.84) + 0.04 + k * 0.05)) @ rot(-math.pi / 2, "Y"), [(-0.028, 0.27 - k * 0.012), (0, 0.31 - k * 0.012), (0.028, 0.27 - k * 0.012)], "rope", 14, caps=False)
net = [0.375, 0.392, 0.409, 0.426, 0.443]
for u in net:
    ps = [hull(u, 1 - 0.78 * k / 9, -1, 0.1 + 0.02 * (k % 2)) for k in range(10)]
    for a, b in zip(ps, ps[1:]):
        rope(S, a, b, 0.017)
for k in range(1, 10):
    v = 1 - 0.78 * k / 9.3
    rope(S, hull(net[0], v, -1, 0.11), hull(net[-1], v, -1, 0.11), 0.014, 0.04, 3)
S.done()


# ---- The sails, in rags.
C = Mesh("sails")


def rag(m, w, h, nx, ny, key, bag, seed, bottom=0.25, holes=0.42, uv_map=True, skew=0.0):
    """Hung from local z 0 down, along y, bellying toward +x; torn at its foot and through."""
    vs, fs, us = [], [], []
    for i in range(nx + 1):
        for j in range(ny + 1):
            a, b = i / nx, j / ny
            foot = 1 - bottom * (0.5 + noise.noise(Vector((a * 6, seed, 0))) + 0.6 * noise.noise(Vector((a * 19, seed, 4))))
            y = (a - 0.5) * w * (1 + 0.1 * b)
            x = bag * math.sin(math.pi * min(1.0, b * 0.95)) * (0.55 + 0.45 * math.sin(math.pi * a)) + 0.13 * noise.noise(Vector((a * 4, b * 3, seed))) * (b + 0.1) * 2
            z = -h * b * foot - 0.12 * math.sin(math.pi * ((a * 8) % 1)) * (1 - b) ** 3
            vs.append((x, y + skew * b, z))
    for i in range(nx):
        for j in range(ny):
            a, b = (i + 0.5) / nx, (j + 0.5) / ny
            n1 = noise.noise(Vector((a * 5 + seed, b * 5, 1.5))) + 0.5 * noise.noise(Vector((a * 15, b * 7, seed)))
            if n1 > holes + 0.35 * (1 - b) + (1.0 if key == "skull" and abs(a - 0.5) < 0.27 and 0.1 < b < 0.8 else 0):
                continue
            k = i * (ny + 1) + j
            q = (k, k + ny + 1, k + ny + 2, k + 1)
            fs.append(q)
            # (the skull by where the cloth is, not by its rows: those follow the torn foot)
            us.append([(0.5 + vs[c][1] / 8.2, 0.5 + (vs[c][2] + 3.4) / 8.2) if uv_map else (vs[c][1] * 0.5, vs[c][2] * 0.5) for c in q])
    C.add(m, vs, fs, us, key, True)


rag(FY @ T((0.13, 0, -0.08)), 10.4, 8.6, 60, 48, "skull", 1.15, 3.0)
# (the one on the fallen yard: hanging down to the ground, by the sea's side of the wreck)
d = (yb - ya).normalized()
side = Vector((-d.y, d.x, 0)).normalized()
m = Matrix((side, d, Vector((0, 0, 1)))).transposed().to_4x4()
rag(T(yc - Vector((0, 0, 0.08))) @ m, 4.8, 2.5, 30, 18, "sail", 0.3, 7.0, 0.45, 0.36, False, 0.4)
C.done()
F = Mesh("flag")
nx, ny = 16, 10
vs = [(-1.7 * i / nx, 0, -1.15 * j / ny) for i in range(nx + 1) for j in range(ny + 1)]
fs, us = [], []
for i in range(nx):
    for j in range(ny):
        if i >= nx - 3 and noise.noise(Vector((i * 0.9, j * 0.9, 2.2))) > 0.12 * (nx - i):
            continue
        k = i * (ny + 1) + j
        fs.append((k, k + ny + 1, k + ny + 2, k + 1))
        us.append([((c // (ny + 1)) / nx, 1 - (c % (ny + 1)) / ny) for c in fs[-1]])
F.add(Matrix(), vs, fs, us, "skull", True)
F.done().location = pf + Vector((-0.44, 0, 2.95))

# ---- What the game collides with: the hull and the cabin, coarse; the masts.
K = Mesh("solid")
cu, cv = 14, 6
for s in (-1, 1):
    for i in range(cu):
        for j in range(cv):
            p = [hull(a / cu, b / cv, s) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            quad(K, p, [(0, 0)] * 4, "black", normal((i + 0.5) / cu, (j + 0.5) / cv, s))
    p = [upper(0, 0, s), upper(CUT, 0, s), upper(CUT, QH, s), upper(0, QH, s)]
    quad(K, p, [(0, 0)] * 4, "black", (0, s, 0))
quad(K, [hull(0, 0, 1), hull(0, 1, 1), hull(0, 1, -1)], [(0, 0)] * 3, "black", (-1, 0, 0))
quad(K, [upper(0, 0, -1), upper(0, 0, 1), upper(0, QH, 1), upper(0, QH, -1)], [(0, 0)] * 4, "black", (-1, 0, 0))
quad(K, [upper(CUT, 0, -1), upper(CUT, 0, 1), upper(CUT, QH, 1), upper(CUT, QH, -1)], [(0, 0)] * 4, "black", (1, 0, 0))
quad(K, [upper(0, 1.2, -1), upper(0, 1.2, 1), upper(CUT, 1.2, 1), upper(CUT, 1.2, -1)], [(0, 0)] * 4, "black", (0, 0, 1))
for i in range(cu):
    a, b = i / cu, (i + 1) / cu
    if b > CUT:
        quad(K, [(-L / 2 + L * a, -deck_w(a), deck_z(a)), (-L / 2 + L * b, -deck_w(b), deck_z(b)), (-L / 2 + L * b, deck_w(b), deck_z(b)), (-L / 2 + L * a, deck_w(a), deck_z(a))], [(0, 0)] * 4, "black", (0, 0, 1))
round_log(K, (fx, 0, fz), (fx, 0, fz + 4), 0.2, 0.2, "black", 6)
round_log(K, (mx, 0, mz), (mx, 0, MT), 0.24, 0.24, "black", 6)
round_log(K, A, Z, 0.2, 0.1, "black", 6)
K.done()

# ---- Loose things for the beach, each on the ground at the origin.
G = Mesh("anchor")
m = T((0, 0, 1.0)) @ rot(0.5, "Y") @ rot(0.25, "X")
round_log(G, m @ Vector((0, 0, -1.25)), m @ Vector((0, 0, 0.95)), 0.085, 0.065, "iron", 10)
beam(G, m, (0, -0.75, 0.72), (0, 0.75, 0.72), 0.13, 0.13, "dark")
for k in range(12):
    a, b = TAU * k / 12, TAU * (k + 1.1) / 12
    round_log(G, m @ Vector((math.cos(a) * 0.17, 0, 1.12 + math.sin(a) * 0.17)), m @ Vector((math.cos(b) * 0.17, 0, 1.12 + math.sin(b) * 0.17)), 0.03, 0.03, "iron", 6, False)
for s in (-1, 1):
    arc = [(s * 0.95 * math.sin(t), -1.25 + 0.95 * (1 - math.cos(t)) * 0.95) for t in [0.24 * k for k in range(6)]]
    for (x0, z0), (x1, z1) in zip(arc, arc[1:]):
        round_log(G, m @ Vector((x0, 0, z0)), m @ Vector((x1, 0, z1)), 0.085, 0.075, "iron", 8)
    x, z = arc[-1]
    G.board(m @ T((x * 0.95, 0, z + 0.02)) @ rot(s * 0.75, "Y"), (0.12, 0.34, 0.42), "iron")
o = m @ Vector((0, 0, 1.3))
ps = [o, o + Vector((0.5, 0.2, -1.0)), Vector((o.x + 0.9, 0.5, 0.05)), Vector((o.x + 1.7, 0.3, 0.03)), Vector((o.x + 2.3, 0.9, 0.03)), Vector((o.x + 3.1, 0.8, 0.03))]
for a, b in zip(ps, ps[1:]):
    rope(G, a, b, 0.035)
G.done()
G = Mesh("barrels")
barrel(G, T((0, 0, 0.45)) @ rot(math.pi / 2, "Y"), 0.32, 0.9)
barrel(G, T((0.72, 0.18, 0.45)) @ rot(math.pi / 2, "Y"), 0.32, 0.9)
barrel(G, T((0.3, -0.75, 0.31)) @ rot(0.6, "Z"), 0.32, 0.9)
sack(G, T((-0.75, -0.3, 0)) @ rot(1.9, "Z"), 0.42, 0.27, 0.42, 2)
sack(G, T((-0.6, 0.5, 0)) @ rot(-0.6, "Z"), 0.4, 0.26, 0.4, 5)
G.done()
G = Mesh("wreckage")
for x, y, a, l, w, k in ((0, 0, 0.3, 2.6, 0.28, "hull"), (0.5, 0.75, -0.5, 1.7, 0.26, "tar"), (-0.9, -0.5, 1.1, 1.3, 0.24, "hull"), (1.3, -0.4, 1.9, 1.5, 0.22, "red"), (-1.3, 0.8, 0.1, 1.1, 0.24, "tar")):
    G.board(T((x, y, 0.03 + R(0, 0.05))) @ rot(a, "Z") @ rot(R(-0.05, 0.05), "Y") @ rot(R(-0.12, 0.12), "X"), (l, w, 0.06), k, (1,) if R(0, 1) < 0.5 else (-1, 1))
round_log(G, (-1.6, -1.2, 0.08), (1.5, -1.5, 0.11), 0.1, 0.07)
G.done()

lo = min(v.co.z for v in bpy.data.objects["ship"].data.vertices)
print("PARTS", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects}, "keel", round(lo, 2))
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_yup=True, export_image_format="AUTO")
if len(argv) >= 3:
    bpy.data.objects.remove(bpy.data.objects["solid"])
    for i, k in enumerate(("anchor", "barrels", "wreckage")):
        bpy.data.objects[k].location = (6.0 + 2.5 * i, -6.5, 0)
    tilt = T((0, 0, -0.45)) @ rot(-0.16, "X")
    for k in ("ship", "sails", "flag"):
        bpy.data.objects[k].matrix_world = tilt @ bpy.data.objects[k].matrix_world
    views = [(15, -17, 6), (-17, -13, 5.5), (6, 20, 7), (1.5, -9, 2.2)]
    preview([views[int(k)] for k in argv[3]] if len(argv) > 3 else views, (0, 0, 3.6))
