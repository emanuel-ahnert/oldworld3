"""The Embroidered Robe for the MakeHuman body (Items.CHEST_STYLES "embroidered"): over the plain
robe of mh_body.py (gear/cloth_robe) an overskirt open in front, bell sleeves and a cape pointed at
the chest, the shoulders and the back, all edged with embroidered borders; a panel of medallions
down the front between the overskirt's edges, a narrower one down its back.

  blender -b --python tools/pipeline/mh_robe.py -- <male dir (body.glb, gear/)> <out_dir>

Every layer lies on the plain robe and takes its bone weights, so they swing together. Drawn by
shaders/cloth.gdshaderinc kind 10; which part a spot is stands in its v (Blender's: 2 x zone + v):
0 the cloth, 1 the dark cloth (under the overskirt, the cape), 2 a border and 3 a panel (u in
repeats of embroidery.png along it, v across), 4 the brooch (v 0 its middle, 1 its rim).
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

from mh_piece import ANKLE, BACK, DIR, FRONT, J, UP, WAIST, Piece, Surface, smooth, ss  # noqa: E402

BORDER, PANEL = 3.0, 1.7                     # (a repeat's length in widths: detail_textures.embroidery)
robe = Surface(DIR / "gear" / "cloth_robe.glb")
out = Piece("ornate_robe")


def zone(z, u, v):
    return (u, 2 * z + min(max(v, 0.004), 0.996))


def col(p):
    """(As mh_body.py's: distance to an edge, openness, height / 2, angle round the torso.)"""
    return (1.0, 1.0, p.z / 2, math.atan2(p.x, -(p.y - J["Chest"].y)) / (2 * math.pi) + 0.5)


def sheet(rows, mid=lambda p: Vector((0, 0.045, p.z))):
    """A grid of the piece, its faces turned away from mid(p), the middle of what it goes round."""
    n = len(out.f)
    out.grid(rows)
    turn = 0.0
    for f in out.f[n:]:
        a, b, c, d = (out.v[i] for i in f)
        m = (a + b + c + d) / 4
        turn += (c - a).cross(d - b).dot(m - mid(m))
    if turn < 0:
        out.f[n:] = [tuple(reversed(f)) for f in out.f[n:]]


def cast(c, d, reach):
    """The robe's outermost surface from c along d within reach: (distance, weights)."""
    best, at, w = None, 0.0, {}
    while True:
        p, _, i, r = robe.tree.ray_cast(c + d * at, d, reach - at)
        if p is None:
            return best, w
        at += r + 1e-4
        best, w = at, robe.weights(i, p)


def blend(a, b, t):
    return {n: a.get(n, 0) * (1 - t) + b.get(n, 0) * t for n in set(a) | set(b)}


# --- the plain robe itself, without its skirt (the part that reaches the ground: made anew below).
link = list(range(len(robe.co)))


def root(i):
    while link[i] != i:
        link[i] = link[link[i]]
        i = link[i]
    return i


for f in robe.faces:
    for v in f[1:]:
        link[root(v)] = root(f[0])
# (split at its UV seams: joined again by place)
place = {}
for i, p in enumerate(robe.co):
    k = tuple(round(x, 5) for x in p)
    if k in place:
        link[root(i)] = root(place[k])
    place[k] = i
low = {root(i) for i, p in enumerate(robe.co) if p.z < 0.3}
new = {}
for i, (p, uv) in enumerate(zip(robe.co, robe.uv)):
    if root(i) not in low:
        new[i] = out.add(p, zone(0, uv[0], uv[1] % 1.0), robe.w[i], robe.col[i])
out.f += [tuple(new[v] for v in f) for f in robe.faces if f[0] in new]

# --- the skirt as a table: radius and weights by height and angle (0 the front, round by the left).
C = Vector((0, 0.045, 0))
ZT, ZB = WAIST - 0.012, ANKLE + 0.035
NZ, NA = 40, 120
ZS = np.linspace(ZT, ZB, NZ)
R, W = np.zeros((NZ, NA)), [[None] * NA for _ in range(NZ)]
for i, z in enumerate(ZS):
    for j in range(NA):
        a = 2 * math.pi * j / NA
        r, w = cast(C + UP * z, Vector((math.sin(a), -math.cos(a), 0)), 0.235 if z > 0.95 else 0.45)
        R[i, j], W[i][j] = r or 0.0, w
    for _ in range(4):                              # (no hollows: it hangs)
        R[i] = np.maximum(R[i], (np.roll(R[i], 1) + np.roll(R[i], -1)) / 2)
    if i:
        R[i] = np.maximum(R[i], R[i - 1])


def skirt(a, z, lift):
    """A point on the skirt at angle a and height z, lift m off it: (point, weights)."""
    fi = min(max((ZT - z) / (ZT - ZB), 0), 1) * (NZ - 1)
    fj = (a / (2 * math.pi) * NA) % NA
    i, j = min(int(fi), NZ - 2), int(fj) % NA
    ti, tj, j2 = fi - i, fj - int(fj), (j + 1) % NA
    r = (R[i, j] * (1 - tj) + R[i, j2] * tj) * (1 - ti) + (R[i + 1, j] * (1 - tj) + R[i + 1, j2] * tj) * ti
    w = blend(blend(W[i][j], W[i][j2], tj), blend(W[i + 1][j], W[i + 1][j2], tj), ti)
    return C + UP * z + Vector((math.sin(a), -math.cos(a), 0)) * (r + lift), w


# --- the overskirt: from edge to edge round the back, the gap in front widening to the hem.
def gap(z):
    t = (ZT - z) / (ZT - ZB)
    x = 0.030 + 0.125 * t ** 1.15
    return math.asin(min(x / (R[min(int(t * (NZ - 1) + 0.5), NZ - 1), 0] + 0.01), 0.95))


def off(z):
    return 0.006 + 0.016 * ss(ZT, ZB, z)


def foot(a):
    """Its hem: higher at the front corners."""
    f = abs(((a + math.pi) % (2 * math.pi)) - math.pi)         # 0 front .. pi back
    return 0.135 + 0.075 * (1 - ss(0.35, 1.5, f))


def radius(z, back=False):
    return R[min(max(int((ZT - z) / (ZT - ZB) * (NZ - 1) + 0.5), 0), NZ - 1), NA // 2 if back else 0]


# The borders and panels of both skirts are columns and rows of the sheets themselves, not bands laid
# on them: those, with other corners, sank into the folds when the legs swung.
BW, FW, KW = 0.040, 0.105, 0.085             # border, front panel, back panel


def steps(n):
    return [k / n for k in range(n + 1)]


# The skirt under it: the front panel, and the dark cloth from one edge of that round to the other.
ZU = ANKLE + 0.03
for front in (True, False):
    rows = []
    for t in steps(40):
        z = ZT + (ZU - ZT) * t
        e = FW / 2 / radius(z)
        row = []
        for x in steps(10 if front else 100):
            a = (x - 0.5) * 2 * e if front else e + (2 * math.pi - 2 * e) * x
            p, w = skirt(a, z, 0.0)
            row.append((p, zone(3, (ZT - z) / (FW * PANEL), x) if front else zone(1, a * 0.2, (ZT - z) / 1.5), w, col(p)))
        rows.append(row)
    sheet(rows)

# The overskirt, in columns [zone, columns, from, to (angles at height z)], each a border at its hem.
COLS = [(2, 5, lambda z: gap(z), lambda z: gap(z) + BW / radius(z)),
        (0, 48, lambda z: gap(z) + BW / radius(z), lambda z: math.pi - KW / 2 / radius(z, True)),
        (3, 8, lambda z: math.pi - KW / 2 / radius(z, True), lambda z: math.pi + KW / 2 / radius(z, True)),
        (0, 48, lambda z: math.pi + KW / 2 / radius(z, True), lambda z: 2 * math.pi - gap(z) - BW / radius(z)),
        (2, 5, lambda z: 2 * math.pi - gap(z) - BW / radius(z), lambda z: 2 * math.pi - gap(z))]
for n, (zn, cols, a0, a1) in enumerate(COLS):
    for hem in ((False,) if zn == 2 else (False, True)):
        rows = []
        for t in (steps(36) + [1.0] if zn == 2 else (steps(4) + [1.0] if hem else steps(34))):
            under = len(rows) == (37 if zn == 2 else 5) and (zn == 2 or hem)     # (its last row turned in)
            row = []
            xs = steps(cols)
            xs = ([0.0] if n == 0 else []) + xs + ([1.0] if n == 4 else [])      # (and its front edges)
            for k, x in enumerate(xs):
                z = 0.3
                for _ in range(8):
                    a = a0(z) + (a1(z) - a0(z)) * x
                    f = foot(a)
                    z = f + BW * (1 - t) if hem else ZT + (f + (0 if zn == 2 else BW) - ZT) * t
                turned = under or (n == 0 and k == 0) or (n == 4 and k == len(xs) - 1)
                p, w = skirt(a, z, off(z) - (0.006 if turned else 0.0))
                if hem:
                    uv = zone(2, a * 0.30 / (BW * BORDER), t)
                elif zn == 0:
                    uv = zone(0, a * 0.2, (ZT - z) / 1.5)
                else:
                    uv = zone(zn, (ZT - z) / (BW * BORDER if zn == 2 else KW * PANEL), x)
                row.append((p, uv, w, col(p)))
            rows.append(row)
        sheet(rows)


def ribbon(pts, z, wide, rep, **mid):
    """A band: pts [(across function x 0..1 -> (point, weights)), ...] along it; z its zone. Its
    edges turned in, so it has a thickness."""
    s, rows, last = 0.0, [], None
    for f in pts:
        m = f(0.5)[0]
        s += (m - last).length if last else 0.0
        last = m
        row = []
        for x in (0.0, 0.03, 0.27, 0.5, 0.73, 0.97, 1.0):
            p, w = f(x)
            row.append((p, zone(z, s / (wide * rep), x), w, col(p)))
        rows.append(row)
    sheet(rows, **mid)


def rise(x, h=0.0035):
    return -0.002 if x in (0.0, 1.0) else h


# --- the bell sleeves: from the elbow over the plain sleeve, widening, longer at the back.
for name, sg in (("Left", 1), ("Right", -1)):
    el, wr = J[name + "LowerArm"], J[name + "Hand"]
    ax = (wr - el).normalized()
    b = (BACK - ax * BACK.dot(ax)).normalized()               # toward the little finger
    o = ax.cross(b) * (1 if ax.cross(b).x * sg > 0 else -1)
    L, N = (wr - el).length, 40

    def arm(p, el=el, ax=ax):
        return el + ax * (p - el).dot(ax)

    base = []
    for j in range(N):
        a = 2 * math.pi * j / N
        d = b * math.cos(a) + o * math.sin(a)
        r, w = cast(el - ax * 0.015, d, 0.085)
        base.append((r or 0.055, w))
    rr = [x[0] for x in base]
    for _ in range(4):
        rr = [max(rr[j], (rr[j - 1] + rr[(j + 1) % N]) / 2) for j in range(N)]

    def bell(a, t, lift=0.0):
        fj = (a / (2 * math.pi) * N) % N
        j, k = int(fj) % N, fj - int(fj)
        back = 0.5 + 0.5 * math.cos(a)                        # 1 at the back
        d = b * math.cos(a) + o * math.sin(a)
        r0 = rr[j] * (1 - k) + rr[(j + 1) % N] * k
        r = r0 + 0.003 + (0.020 + 0.050 * back ** 1.5) * t ** 1.4
        r *= 1 + 0.045 * math.sin(a * 6) * t * t              # (folds)
        p = el + ax * (-0.015 + (L * 0.80 + 0.075 * back ** 2) * t) + d * (r + lift)
        w = blend(blend(base[j][1], base[(j + 1) % N][1], k), {name + "LowerArm": 1.0}, ss(0.0, 0.3, t))
        return p, w

    rows = []
    for t in np.linspace(0, 1, 14):
        row = []
        for j in range(N + 1):
            p, w = bell(2 * math.pi * j / N, t)
            row.append((p, zone(0, j / N * 0.25, 0.3 + t * 0.2), w, col(p)))
        rows.append(row)
    sheet(rows, arm)
    SW = 0.034
    n = 56
    ribbon([(lambda x, j=j: bell(2 * math.pi * j / n, 1.0 - x * SW / (L * 0.85), rise(x, 0.003))) for j in range(n + 1)], 2, SW, BORDER, mid=arm)

# --- the cape: rays from inside the chest, from the collar's foot down to its points.
CC = Vector((0, 0.045, 1.42))
NA2, NE = 96, 16


def reach_of(a):
    """How far down (elevation, radians) it reaches at angle a: points at the chest, both shoulders
    and the back, high between them (over the armpits)."""
    f = abs(((a + math.pi) % (2 * math.pi)) - math.pi)
    # (angle, elevation in degrees: at the points and between them)
    keys = [(0.0, -58), (0.35, -30), (0.80, 4), (1.10, 8), (math.pi / 2, -16), (2.05, 8), (2.40, 2), (2.8, -30), (math.pi, -52)]
    return math.radians(np.interp(f, [k[0] for k in keys], [k[1] for k in keys]))


tab, wt = np.zeros((NE, NA2)), [[None] * NA2 for _ in range(NE)]
START = math.radians(57)


def ray(a, e):
    return Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))


for i in range(NE):
    for j in range(NA2):
        a = 2 * math.pi * j / NA2
        e = START + (reach_of(a) - START) * i / (NE - 1)
        r, w = cast(CC, ray(a, e), 0.32)
        tab[i, j], wt[i][j] = r or 0.12, w
for _ in range(6):                                            # (over the hollows, never under the robe)
    s = (np.roll(tab, 1, 1) + np.roll(tab, -1, 1)) / 2
    s[1:-1] = (s[1:-1] + (tab[:-2] + tab[2:]) / 2) / 2
    tab = np.maximum(tab, s)


def cape(a, t, lift=0.0):
    fi, fj = min(max(t, 0), 1) * (NE - 1), (a / (2 * math.pi) * NA2) % NA2
    i, j = min(int(fi), NE - 2), int(fj) % NA2
    ti, tj, j2 = fi - i, fj - int(fj), (j + 1) % NA2
    r = (tab[i, j] * (1 - tj) + tab[i, j2] * tj) * (1 - ti) + (tab[i + 1, j] * (1 - tj) + tab[i + 1, j2] * tj) * ti
    w = blend(blend(wt[i][j], wt[i][j2], tj), blend(wt[i + 1][j], wt[i + 1][j2], tj), ti)
    return CC + ray(a, START + (reach_of(a) - START) * t) * (r + 0.007 + 0.007 * t + lift), w


rows = []
for t in np.linspace(0, 1, 22):
    row = []
    for j in range(NA2 + 1):
        p, w = cape(2 * math.pi * j / NA2, t)
        row.append((p, zone(1, j / NA2 * 0.8, 0.3 + 0.2 * t), w, col(p)))
    rows.append(row)
sheet(rows, lambda p: CC)
CW = 0.030


def cape_edge(a, x):
    """Its border: CW wide square to the edge, also where that slants steeply to a point."""
    p0, p1 = cape(a, 1.0)[0], cape(a, 0.75)[0]
    q0, q1 = cape(a - 0.02, 1.0)[0], cape(a + 0.02, 1.0)[0]
    along, down = (q1 - q0).normalized(), p1 - p0
    square = (down - along * down.dot(along)).length / 0.25   # m to a whole t
    return cape(a, 1.0 - x * min(CW / max(square, 1e-3), 0.55), rise(x, 0.003))


ribbon([(lambda x, j=j: cape_edge(2 * math.pi * j / 160, x)) for j in range(161)], 2, CW, BORDER, mid=lambda p: CC)

# The placket from the cape's point to the belt, and the brooch at the throat.
PW = 0.034
tip = cape(0.0, 1.0)[0].z


def placket(x, z):
    r, w = cast(Vector(((x - 0.5) * PW, 0.045, z)), FRONT, 0.25)
    return Vector(((x - 0.5) * PW, 0.045 - (r or 0.13) - 0.004 - rise(x, 0.002), z)), w


ribbon([(lambda x, z=z: placket(x, z)) for z in np.linspace(tip + 0.03, WAIST - 0.01, 9)], 2, PW, BORDER)
c, w = cape(0.0, 0.22)
n = ((cape(0.1, 0.22)[0] - cape(-0.1, 0.22)[0]).cross(cape(0.0, 0.3)[0] - cape(0.0, 0.1)[0])).normalized()
n = n if n.dot(FRONT) > 0 else -n
e1 = n.cross(UP).normalized()
e2 = n.cross(e1)
rows = []
for v, r, h in ((0.0, 0.0, 0.0125), (0.3, 0.0062, 0.0115), (0.55, 0.0110, 0.0085), (0.7, 0.0128, 0.0088), (0.85, 0.0158, 0.0085), (0.99, 0.0180, 0.001)):
    rows.append([(c + n * (h + 0.002) + (e1 * math.cos(q) + e2 * math.sin(q)) * r, zone(4, q / 7, v), w, (1, 1, c.z / 2, 0.5))
                 for q in np.linspace(0, 2 * math.pi, 21)])
sheet(rows, lambda p: c - n)
out.write()
