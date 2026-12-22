"""The town crafters' signs (world/workshop.gd): a post with an iron arm and a board hung from it, and
on both its sides the trade's picture in relief: an anvil under a hammer (blacksmith), a stretched
hide with a round knife (leatherworker), open scissors and a thread (tailor).

  blender -b -P tools/pipeline/signs.py -- game/assets/props/trade_signs.glb game/assets/wood [PREVIEW.png]

One object "frame" and one for each trade, all in place: the game keeps the frame and its own. The
post's foot is the origin, the arm points to +X, the board faces the front (glTF +Z) and the back.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import woodwork as ww  # noqa: E402
from woodwork import *  # noqa: E402,F403

for k, m in {
    "gold": plain("gold", (0.66, 0.36, 0.05), 0.5, 0.15),
    "steel": plain("steel", (0.30, 0.32, 0.36), 0.45, 0.15),
    "hide": plain("hide", (0.42, 0.19, 0.06), 0.8),
    "red": plain("red", (0.62, 0.05, 0.04), 0.7),
}.items():
    MATS[k] = m
    KEYS.append(k)
random.seed(3)
CX, CZ = 0.70, 2.16                      # the board's middle
FRONT = T((CX, 0, CZ))
SIDES = (FRONT, FRONT @ rot(math.pi, "Z"))
FACE = 0.03                              # half the board's thickness


def slab(me, m, pts, y0, y1, key, tile=0.8):
    """A flat shape [(x, z)] (anticlockwise seen from the front, -Y) between y0 (nearer the front) and y1."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
    if area < 0:
        pts = pts[::-1]
    n = len(pts)
    vs = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
    fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    fs += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    me.add(m, vs, fs, [[(vs[i][0] / tile, vs[i][2] / tile) for i in f] for f in fs], key)


def relief(me, pts, key, up=0.03, lift=0.0):
    for m in SIDES:
        slab(me, m, pts, -FACE - lift - up, -FACE - lift + 0.004, key)


def ring(me, c, r0, r1, key, up=0.03, lift=0.0, n=20):
    for i in range(n):
        a, b = TAU * i / n, TAU * (i + 1) / n
        relief(me, [(c[0] + math.cos(q) * r, c[1] + math.sin(q) * r) for q, r in ((a, r0), (a, r1), (b, r1), (b, r0))], key, up, lift)


def turn(pts, a, at=(0, 0)):
    c, s = math.cos(a), math.sin(a)
    return [(at[0] + x * c - z * s, at[1] + x * s + z * c) for x, z in pts]


def curve(pts, sub=5, closed=True):
    out, n = [], len(pts)
    for i in range(n if closed else n - 1):
        p = [pts[(i + k) % n] if closed else pts[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2)]
        for j in range(sub):
            t = j / sub
            out.append(tuple(0.5 * (2 * p[1][d] + (p[2][d] - p[0][d]) * t + (2 * p[0][d] - 5 * p[1][d] + 4 * p[2][d] - p[3][d]) * t * t
                                    + (3 * p[1][d] - p[0][d] - 3 * p[2][d] + p[3][d]) * t ** 3) for d in (0, 1)))
    return out


def band(pts, w):
    """A strip w wide along the points."""
    left, right = [], []
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        d = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        left.append((p[0] - d.y * w / 2, p[1] + d.x * w / 2))
        right.append((p[0] + d.y * w / 2, p[1] - d.x * w / 2))
    return left + right[::-1]


# --- post, arm, board ---------------------------------------------------------------------------
F = Mesh("frame")
F.board(T((0, 0, 1.3)) @ rot(math.pi / 2, "Y"), (3.4, 0.14, 0.14), "dark")
F.board(T((0, 0, 3.02)) @ rot(math.pi / 2, "Y"), (0.05, 0.2, 0.2), "dark")
F.board(T((0.58, 0, 2.86)), (1.3, 0.045, 0.05), "iron")
for i in range(8):                                 # the scroll under the arm
    a, b = (math.pi / 2 * (k / 8) for k in (i, i + 1))
    F.board(along((0.06 + 0.24 * math.sin(a), 0, 2.61 + 0.24 * (1 - math.cos(a))), (0.06 + 0.24 * math.sin(b), 0, 2.61 + 0.24 * (1 - math.cos(b))), (0, 1, 0)), (0.055, 0.04, 0.03), "iron")
for z in (2.61, 2.86):
    F.board(T((0, 0, z)), (0.17, 0.17, 0.07), "iron")
F.lathe(T((1.23, 0, 2.86)), [(0, 0.02), (0.02, 0.045), (0.06, 0.045), (0.08, 0.02)], "iron", 10)
for x in (-0.3, 0.3):
    for k in range(4):                             # the chains
        for s in (-1, 1):
            F.board(T((CX + x + (0.018 * s if k % 2 else 0), 0 if k % 2 else 0.018 * s, 2.82 - 0.066 * k)) @ rot(math.pi / 2, "Y"), (0.085, 0.012, 0.012), "iron")
half = [(0.46, 0.44), (0.46, 0.05), (0.42, -0.14), (0.32, -0.3), (0.17, -0.41), (0.0, -0.46)]
edge = half + [(-x, z) for x, z in half[-2::-1]]
inner = [(x * 0.92, z * 0.92) for x, z in edge]
# The boards of the shield, upright, a hair apart.
for k in range(5):
    x0, x1 = -0.43 + 0.172 * k + 0.003, -0.43 + 0.172 * (k + 1) - 0.003

    def low(x):
        ps = sorted(p for p in inner if p[1] < 0.1)
        for a, b in zip(ps, ps[1:]):
            if a[0] <= x <= b[0]:
                return a[1] + (b[1] - a[1]) * (x - a[0]) / max(b[0] - a[0], 1e-6)
        return 0.05
    xs = [x0 + (x1 - x0) * i / 4 for i in range(5)]
    slab(F, FRONT, [(x, low(x) - 0.01) for x in xs] + [(x1, 0.42), (x0, 0.42)], -FACE, FACE, "dark" if k % 2 else "board", 1.1 - 0.13 * k)
n = len(edge)
slab(F, FRONT, inner, -FACE * 0.7, FACE * 0.7, "dark")      # (behind the gaps)
for i in range(n):
    j = (i + 1) % n
    slab(F, FRONT, [edge[i], edge[j], inner[j], inner[i]], -FACE - 0.012, FACE + 0.012, "iron")
for m in SIDES:                                    # rivets
    for x, z in ((-0.39, 0.37), (0.39, 0.37), (-0.35, -0.17), (0.35, -0.17)):
        F.lathe(m @ T((x * 1.05, -FACE - 0.012, z * 1.06)) @ rot(-math.pi / 2, "Z"), [(0, 0.022), (0.012, 0.014)], "gold", 8)
F.done()

# --- blacksmith: a hammer coming down on an anvil ---------------------------------------------------
A = Mesh("blacksmith")
relief(A, [(x, z - 0.02) for x, z in curve([(-0.35, 0.03), (-0.26, -0.025), (-0.17, -0.05)], 4, False)] + [(x, z - 0.02) for x, z in
       [(-0.17, -0.05), (-0.08, -0.07), (-0.05, -0.16), (-0.17, -0.22), (-0.17, -0.28), (0.21, -0.28), (0.21, -0.22), (0.09, -0.16), (0.12, -0.07), (0.27, -0.05), (0.27, 0.05), (-0.16, 0.05)]], "steel", 0.04)
hm = lambda p: turn(p, math.radians(24), (-0.03, 0.15))
relief(A, hm([(-0.06, -0.022), (0.36, -0.022), (0.36, 0.022), (-0.06, 0.022)]), "raw", 0.035)
relief(A, hm([(-0.065, -0.115), (0.055, -0.115), (0.055, 0.07), (0.035, 0.115), (-0.045, 0.115), (-0.065, 0.07)]), "gold", 0.06)
for x, z, s in ((-0.24, 0.13, 0.03), (-0.30, 0.22, 0.022), (-0.17, 0.25, 0.026)):
    relief(A, [(x - s * 0.5, z), (x, z - s * 1.5), (x + s * 0.5, z), (x, z + s * 1.5)], "gold", 0.02)
A.done()

# --- leatherworker: a stretched hide, a round knife on it --------------------------------------------
L = Mesh("leatherworker")
side = [(0.07, 0.33), (0.10, 0.24), (0.19, 0.25), (0.33, 0.33), (0.36, 0.25), (0.24, 0.13), (0.20, 0.0), (0.22, -0.10), (0.33, -0.18),
        (0.29, -0.25), (0.17, -0.22), (0.07, -0.29), (0.02, -0.36)]
relief(L, curve(side + [(-x, z) for x, z in side[::-1]], 3), "hide", 0.025)
arc = [(0.17 * math.cos(q), -0.02 + 0.17 * math.sin(q)) for q in (math.pi * k / 12 for k in range(13, 24))]
back = [(0.15 * math.cos(q), 0.035 + 0.07 * math.sin(q)) for q in (math.pi * k / 12 for k in range(23, 12, -1))]
relief(L, [(x, z - 0.02) for x, z in arc + back], "steel", 0.022, 0.025)
relief(L, [(-0.022, -0.06), (0.022, -0.06), (0.022, 0.04), (-0.022, 0.04)], "steel", 0.022, 0.025)
relief(L, [(-0.035, 0.03), (0.035, 0.03), (0.045, 0.16), (0.028, 0.2), (-0.028, 0.2), (-0.045, 0.16)], "gold", 0.035, 0.025)
L.done()

# --- tailor: open scissors, a thread --------------------------------------------------------------
C = Mesh("tailor")
relief(C, band(curve([(-0.33, 0.33), (-0.29, 0.18), (-0.35, 0.03), (-0.27, -0.08), (-0.10, -0.03), (0.05, -0.09), (0.20, -0.02), (0.33, 0.06), (0.29, 0.2), (0.35, 0.33)], 6, False), 0.022), "red", 0.014)
for s in (1, -1):
    mir = lambda ps: [(x * s, z) for x, z in ps]
    lf = 0.012 if s > 0 else 0.03
    blade = turn([(-0.03, -0.06), (0.035, -0.05), (0.04, 0.12), (0.0, 0.40), (-0.03, 0.12)], math.radians(-22), (0, 0.0))
    relief(C, mir(blade), "steel", 0.022, lf)
    shank = turn([(-0.028, 0.0), (0.028, 0.0), (0.02, -0.17), (-0.02, -0.17)], math.radians(-26))
    relief(C, mir(shank), "gold", 0.024, lf)
    ring(C, (-0.115 * s, -0.225), 0.05, 0.088, "gold", 0.03, lf)
ring(C, (0, 0), 0.0, 0.026, "gold", 0.03, 0.045, 10)
C.done()

shots, ww.argv[2:] = ww.argv[2:], []
finish([])
if shots:
    ww.argv.append(shots[0])
    obs = {o.name: o for o in bpy.data.objects}
    for i, k in enumerate(("blacksmith", "leatherworker", "tailor")):
        obs[k].location.x += i * 1.5
        if i:
            f = obs["frame"].copy()
            f.location.x += i * 1.5
            bpy.context.scene.collection.objects.link(f)
    preview([(2.1, -3.6, 2.2), (4.6, -2.6, 2.6)], (2.1, 0, 2.3))
