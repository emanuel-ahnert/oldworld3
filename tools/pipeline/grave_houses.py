"""The graveyards' buildings (Graveyard) and the necromancers' camp (NecroCamp), modelled from shapes
in real size like med_houses.py's:

    blender -b -P tools/pipeline/grave_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh grave)

crypt      a family's vault: ashlar, buttresses, a steep slate roof, an iron gate standing on the dark
mausoleum  the vampires': a black gothic hall, side chapels, corner turrets, a crossing tower
tomb       the Necropolis's: courses of black stone stepping up to a small shrine, a skull over the door
palace     the Undead King's: a great portal between two towers, wings behind buttresses, spires
           (its origin: the middle of its facade, on the podium Graveyard._palace builds)
cauldron   a tripod of bones, a pot of something green (over a camp fire)
altar      a slab with a skull, candles and an open book
pole       a stake with a skull on it
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from unholy_houses import SL

L = lambda u, z, w=0.8, h=2.2, **o: Hole(u, z, w, h, "window", **{**dict(arch=w * 0.95, pointed=True, deep=0.3, lead=True, trim="stone", tw=0.14), **o})
G = lambda u, w=1.5, h=2.7, **o: Hole(u, 0, w, h, "open", **{**dict(arch=w * 0.8, pointed=True, deep=0.5, trim="stone", tw=0.26, proud=0.09), **o})


def gate(K, F, h, back=0.5, leaf=True):
    """The dark behind an open hole, an iron gate in it."""
    a, b, t = h.u - h.w / 2, h.u + h.w / 2, h.z + h.h
    F.box(a - 0.05, b + 0.05, -back - 0.05, -back, h.z - 0.05, t, "dark")
    F.box(a - 0.05, b + 0.05, -back, 0.12, h.z - 0.3, h.z + 0.01, "stone")
    if not leaf:
        return
    out = [(u, z) for u, z in h.outline()]
    def top(u):
        q = [z0 + (z1 - z0) * (u - u0) / (u1 - u0) for (u0, z0), (u1, z1) in zip(out[1:], out[2:]) if min(u0, u1) <= u <= max(u0, u1) and abs(u1 - u0) > 1e-6]
        return max(q) if q else t - h.arch
    n = round(h.w / 0.15)
    for i in range(1, n):
        u = a + h.w * i / n
        F.bar(u, h.z + 0.04, u, top(u), -0.2, 0.06 if abs(i - n / 2) < 0.6 else 0.03, 0.03, "iron")
        if i % 2:
            c = F.at(u, -0.2, h.z + (h.h - h.arch) * 0.55)
            K.ball(c, 0.045, "iron", n=6, m=4)
    for z in (h.z + 0.12, h.z + (h.h - h.arch) * 0.55, t - h.arch):
        F.bar(a, z, b, z, -0.2, 0.06, 0.04, "iron")


def buttress(K, x, y, s, axis, steps, w=0.5, cap="stone"):
    """Standing out of a wall at (x, y) toward s along the axis; steps: [(depth, from, to)]."""
    for d, z0, z1 in steps:
        P = (lambda a, b, z: (x + s * a, y + b, z)) if axis == "x" else (lambda a, b, z: (x + b, y + s * a, z))
        lo, hi = P(0, -w / 2, z0), P(d, w / 2, z1)
        K.box([min(p, q) for p, q in zip(lo, hi)], [max(p, q) for p, q in zip(lo, hi)], "ashlar")
        e, f = w / 2 + 0.04, d + 0.06
        vs = [P(0, -e, z1), P(f, -e, z1), P(f, e, z1), P(0, e, z1), P(0, -e, z1 + d * 0.95), P(0, e, z1 + d * 0.95)]
        q = [(1, 2, 5, 4), (0, 1, 4), (2, 3, 5), (0, 3, 2, 1)]
        K.poly(vs, q if (s > 0) == (axis == "x") else [g[::-1] for g in q], cap)
    d = steps[0][0]
    lo, hi = P(0, -w / 2, steps[0][1]), P(d, w / 2, steps[-1][2])
    K.solid([min(p, q) for p, q in zip(lo, hi)], [max(p, q) for p, q in zip(lo, hi)])


def pinnacle(K, x, y, z, r, h, foot=0.5):
    """A square shaft with a crocketed point."""
    K.box((x - r, y - r, z - foot), (x + r, y + r, z + h * 0.3), "ashlar")
    K.box((x - r - 0.06, y - r - 0.06, z + h * 0.3), (x + r + 0.06, y + r + 0.06, z + h * 0.3 + 0.12), "stone")
    b, t = z + h * 0.3 + 0.12, z + h
    K.poly([(x - r, y - r, b), (x + r, y - r, b), (x + r, y + r, b), (x - r, y + r, b), (x, y, t)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], "stone")
    for i in range(1, 4):                                              # its crockets
        k = i / 4
        for sx in (-1, 1):
            for sy in (-1, 1):
                q = V((x + sx * r * (1 - k), y + sy * r * (1 - k), b + (t - b) * k))
                K.ball(q, r * 0.22, "stone", n=5, m=4)
    K.ball((x, y, t + r * 0.1), r * 0.3, "stone", n=6, m=5)


def tower(K, cx, cy, r, z1, h, holes=(), z0=0.0, n=8, bands=(), key="ashlar", merlon=True, **o):
    """A tower of n sides with a spire; holes: made for each side from its breadth."""
    a0 = -math.pi / 2 - math.pi / n
    R0 = r / math.cos(math.pi / n)
    P = [(cx + R0 * math.cos(a0 + math.tau * i / n), cy + R0 * math.sin(a0 + math.tau * i / n)) for i in range(n)]
    for i in range(n):
        a, b = P[i], P[(i + 1) % n]
        ln = math.dist(a, b)
        K.wall(a, b, z0 - (DEEP if z0 == 0 else 0), z1, key, [q(ln) for q in holes])
        K.beam((*a, z0 - (DEEP if z0 == 0 else 0)), (*a, z1), 0.2, 0.2, "stone", 6)
    for z in (*bands, z1 - 0.1):
        K.lathe((cx, cy, z), [(R0 - 0.02, -0.12), (R0 + 0.12, -0.02), (R0 + 0.12, 0.1), (R0 - 0.02, 0.18)], "stone", n, a0=a0, a1=a0 + math.tau, smooth=False)
    if merlon:
        for i in range(n):                                              # a little gable on every side
            a, b = V((*P[i], z1)), V((*P[(i + 1) % n], z1))
            m, u = (a + b) / 2, ((a + b) / 2 - V((cx, cy, z1))).normalized()
            q = [a + u * 0.05, b + u * 0.05, m + u * 0.05 + V((0, 0, (b - a).length * 0.95))]
            K.poly(q + [p - u * 0.25 for p in q], [(0, 1, 2), (5, 4, 3), (1, 4, 5, 2), (0, 2, 5, 3)], "stone")
    K.spire(cx, cy, r + 0.02, z1, h, "slate", n, turn=None, flare=0.35, solid=False, **{**(K.roofing["slate"] if K.roofing["slate"]["row"] > 0.5 else {**SL, "row": 0.42, "wid": 0.36}), **o})
    K.solids.append([(x, y, z) for x, y in P for z in (z0 - (DEEP if z0 == 0 else 0), z1)])
    K.solids.append([(x, y, z1) for x, y in P] + [(cx, cy, z1 + h)])


def urn(K, x, y, z, s=1.0):
    K.box((x - 0.24 * s, y - 0.24 * s, z), (x + 0.24 * s, y + 0.24 * s, z + 0.5 * s), "ashlar")
    K.box((x - 0.29 * s, y - 0.29 * s, z + 0.5 * s), (x + 0.29 * s, y + 0.29 * s, z + 0.58 * s), "stone")
    K.lathe((x, y, z + 0.58 * s), [(0.12 * s, 0), (0.07 * s, 0.08 * s), (0.2 * s, 0.3 * s), (0.22 * s, 0.42 * s), (0.13 * s, 0.52 * s), (0.17 * s, 0.57 * s), (0.1 * s, 0.63 * s), (0.001, 0.75 * s)], "stone", 12)


def cross(K, x, y, z, h=1.0, key="stone"):
    w = h * 0.13
    K.box((x - w, y - w, z), (x + w, y + w, z + h), key)
    K.box((x - h * 0.32, y - w * 0.8, z + h * 0.58), (x + h * 0.32, y + w * 0.8, z + h * 0.58 + w * 2), key)


def crypt():
    K = Kit()
    K.roofing = {"slate": SL}
    X, Y0, Y1, H = 2.1, -2.3, 3.3, 3.1
    lw = lambda u: L(u, 1.1, 0.5, 1.5)
    g = G(X, 1.35, 2.5)
    F = K.body(-X, Y0, X, Y1, 0, H, "ashlar", front=[g], left=[lw(1.7), lw(3.9)], right=[lw(1.7), lw(3.9)], base=(0.16, 0.4, "ashlar"))
    gate(K, F["front"], g)
    top, sf = K.roof(-X, Y0, X, Y1, H, 1.5, "slate", 0.32, 0.0, flare=0.18, sag=0.08, key="ashlar", axis="y", verge="", rafters=False,
                     holes=((Hole(X, 3.75, 0.8, 0.8, "window", None, deep=0.18, trim="stone", lead=True, sill=False),), ()))
    for y, s in ((Y0, -1), (Y1, 1)):                                    # gables standing over the roof, a coping, a cross
        for sx in (-1, 1):
            K.beam((sx * (X + 0.42), y - s * 0.12, H - 0.35), (0, y - s * 0.12, top + 0.27), 0.42, 0.42, "stone")
        cross(K, 0, y - s * 0.12, top + 0.3, 1.05)
    K.cresting((0, Y0 + 0.4, top + 0.02), (0, Y1 - 0.4, top + 0.02), 0.3)
    for sx in (-1, 1):
        for y in (Y0 + 0.3, 0.5, Y1 - 0.3):
            buttress(K, sx * X, y, sx, "x", [(0.62, -DEEP, 1.3), (0.38, 1.2, 2.4)], 0.42)
        pinnacle(K, sx * (X + 0.12), Y0 + 0.1, H + 0.05, 0.2, 1.7, H + DEEP)
        urn(K, sx * 1.75, Y0 - 1.15, -0.5)
        K.solid((sx * 1.75 - 0.25, Y0 - 1.4, -1), (sx * 1.75 + 0.25, Y0 - 0.9, 0.5))
    K.stoop(-0.95, 0.95, Y0 - 0.05, 6, "stone", land=0.35)
    K.climber([(-X - 0.03, 2.4, -0.7), (-X - 0.03, 2.2, 1.2), (-X - 0.03, 1.6, 2.8)], 0.5, 330, 0.0, (-1, 0, 0))
    swap(K, "glass", "dark")                                          # (nobody home)
    return K


def mausoleum():
    K = Kit()
    K.roofing = {"slate": SL}
    X, Y0, Y1, H = 3.1, -4.6, 5.6, 6.2
    g = G(X, 2.1, 3.7, deep=0.8, tw=0.36, proud=0.14)
    tall = lambda u: L(u, 3.6, 0.8, 2.1)
    F = K.body(-X, Y0, X, Y1, 0, H, "ashlar", front=[g], left=[tall(u) for u in (1.6, 4.0, 6.4, 8.6)], right=[tall(u) for u in (1.6, 4.0, 6.4, 8.6)],
               back=[L(3.1, 1.6, 1.6, 4.0, arch=1.4)], base=(0.2, 0.5, "ashlar"))
    gate(K, F["front"], g, 0.8, leaf=False)
    rose = Hole(X, 6.4, 2.0, 2.0, "window", None, deep=0.3, trim="stone", tw=0.25, proud=0.1, sill=False)
    rose.arch = 0.999
    top, sf = K.roof(-X, Y0, X, Y1, H, 1.75, "slate", 0.4, 0.0, flare=0.3, sag=0.1, key="ashlar", axis="y", verge="", rafters=False, holes=((rose,), ()))
    for y, s in ((Y0, -1), (Y1, 1)):
        for sx in (-1, 1):
            K.beam((sx * (X + 0.5), y - s * 0.12, H - 0.45), (0, y - s * 0.12, top + 0.3), 0.5, 0.5, "stone")
    c = V((0, Y0 - 0.24, 7.4))                                          # the rose's tracery
    for i in range(8):
        a = math.tau * i / 8
        d = V((math.cos(a), 0, math.sin(a)))
        K.beam(c + V((0, 0.12, 0)) + d * 0.22, c + V((0, 0.12, 0)) + d * 0.98, 0.09, 0.09, "stone")
        K.ball(c + V((0, 0.12, 0)) + d * 0.6 + V((-d.z, 0, d.x)) * 0.0, 0.1, "stone", n=6, m=4)
    K.lathe((0, 0, 0), [(0.26, -0.05), (0.26, 0.05), (0.16, 0.06), (0.001, 0.02)], "stone", 14)
    n = 14 * 4
    K.vs[-n:] = [V((p.x, Y0 - 0.15 - p.z, 7.4 + p.y)) for p in K.vs[-n:]]
    K.cresting((0, Y0 + 0.5, top + 0.05), (0, -0.9, top + 0.05), 0.55)
    K.cresting((0, 2.2, top + 0.05), (0, Y1 - 0.4, top + 0.05), 0.55)
    # Lower chapels along both sides, their buttresses.
    for sx in (-1, 1):
        a, b = sorted((sx * X, sx * (X + 1.75)))
        lo = [L(u, 0.9, 0.7, 1.6) for u in (1.35, 3.6, 5.85)]
        K.body(a, -3.0, b, 4.2, 0, 2.9, "ashlar", **{("right" if sx > 0 else "left"): lo}, base=(0.14, 0.4, "ashlar"))
        K.lean(-4.2 if sx > 0 else -3.0, 3.0 if sx > 0 else 4.2, -X, -(X + 2.05), 3.75, 2.85, "slate", 0.12, face="right" if sx > 0 else "left", verge="stone", **SL) if False else None
        mk = K.mark()
        ya, yb = -3.15, 4.35
        P = (lambda u, s: V((X + 2.0 - 1.95 * s / 2.2, ya + u, 2.85 + 1.0 * s / 2.2)))
        K.cover(P, yb - ya, 2.2, "slate")
        if sx < 0:
            K.bend(mk, lambda p: V((-p.x, ya + yb - p.y, p.z)))
        K.solids.append([(sx * x, y, z) for y in (ya, yb) for x, z in ((X, 2.8), (X + 2.0, 2.8), (X, 3.85))])
        for y in (-3.0, -0.6, 1.8, 4.2):
            buttress(K, sx * (X + 1.75), y, sx, "x", [(0.5, -DEEP, 1.6), (0.32, 1.5, 2.5)], 0.42)
            pinnacle(K, sx * (X + 1.7), y, 2.9, 0.17, 1.5, 0.4)
            # A flying buttress up to the hall.
            q = [V((sx * (X + 1.62 - 1.6 * k / 6), y, 3.7 + 1.9 * math.sin(math.pi / 2 * k / 6))) for k in range(7)]
            K.slab(q, 0.24, 0.26, "stone")
    # The corners: turrets beside the front, pinnacles behind.
    for sx in (-1, 1):
        tower(K, sx * (X + 0.55), Y0 + 0.25, 0.95, 8.2, 4.8, [lambda ln: L(ln / 2, 2.6, 0.34, 1.5, tw=0.08, lead=False), lambda ln: L(ln / 2, 5.6, 0.4, 1.8, tw=0.08, lead=False)], bands=(0.5, 2.2, 5.1))
        pinnacle(K, sx * X, Y1 - 0.1, H, 0.32, 3.2, H + DEEP)
    # Over the crossing a tower.
    cy = 0.6
    tower(K, 0, cy, 1.55, 11.6, 5.2, [lambda ln: L(ln / 2, 9.0, 0.6, 2.0, tw=0.1, lead=False)], z0=7.0, bands=(8.7,))
    # The portal: shafts, a steep gable with pinnacles, a horned skull over the way in.
    for sx in (-1, 1):
        for i in range(2):
            x = sx * (1.38 + 0.3 * i)
            K.lathe((x, Y0 - 0.2 - 0.14 * i, 0), [(0.2, -DEEP), (0.2, 0.3), (0.12, 0.42), (0.12, 2.5), (0.2, 2.65), (0.22, 2.85)], "stone", 10)
        K.beam((sx * 1.95, Y0 - 0.3, 2.95), (0, Y0 - 0.3, 5.55), 0.5, 0.24, "stone")
        pinnacle(K, sx * 2.0, Y0 - 0.32, 2.9, 0.2, 2.0, 2.9 + DEEP)
        K.solid((sx * 1.7 - 0.45, Y0 - 0.55, -DEEP), (sx * 1.7 + 0.45, Y0, 5))
    K.skull((0, Y0 - 0.42, 4.05), 0.62, horns=0.9, col=(0.75, 0.72, 0.68))
    cross(K, 0, Y0 - 0.3, 5.5, 0.8, "iron")
    K.stoop(-1.5, 1.5, Y0 - 0.15, 6, "stone", land=0.6)
    for sx in (-1, 1):                                                  # vines, dead by now
        K.climber([(sx * 4.2, -3.05, -0.6), (sx * 4.3, -3.05, 1.2), (sx * 4.0, -3.05, 2.6)], 0.4, 160, 0.0, (0, -1, 0))
    return K


BLACK = (0.8, 0.8, 0.8)


def courses(K, x0, y0, x1, y1, z0, z1, lean, key="ashlar", h=0.46, cap=True):
    """A block of great courses, each a little further in."""
    n = max(1, round((z1 - z0) / h))
    for i in range(n):
        o = lean * i / n
        c = R(0.82, 1.08)
        K.box((x0 + o, y0 + o, z0 + (z1 - z0) * i / n), (x1 - o, y1 - o, z0 + (z1 - z0) * (i + 1) / n - 0.025), key, (c, c, c))
    K.box((x0 + lean * 0.95, y0 + lean * 0.95, z0), (x1 - lean * 0.95, y1 - lean * 0.95, z1 - 0.03), key, (0.45, 0.45, 0.45))
    if cap:
        K.box((x0 + lean - 0.14, y0 + lean - 0.14, z1 - 0.03), (x1 - lean + 0.14, y1 - lean + 0.14, z1 + 0.13), "stone", BLACK)
    K.solids.append([(x, y, z0) for x in (x0, x1) for y in (y0, y1)] + [(x, y, z1 + 0.1) for x in (x0 + lean, x1 - lean) for y in (y0 + lean, y1 - lean)])


def rune(K, x, y, z, s, seed):
    """A sign cut in the stone, glowing."""
    r = random.Random(seed)
    p = [(r.choice((-0.5, 0, 0.5)), r.choice((0, 0.35, 0.7, 1.0))) for _ in range(4)]
    for a, b in zip(p, p[1:]):
        if a != b:
            K.beam((x + a[0] * s * 0.6, y, z + a[1] * s), (x + b[0] * s * 0.6, y, z + b[1] * s), 0.045 * s, 0.045 * s, "witch")
    K.beam((x, y, z), (x, y, z + s), 0.045 * s, 0.045 * s, "witch")


def tomb():
    K = Kit()
    r = 3.2
    K.box((-r - 0.25, -r - 0.25, -DEEP), (r + 0.25, r + 0.25, 0.12), "stone", BLACK)
    courses(K, -r, -r, r, r, 0.1, 2.5, 0.35)
    courses(K, -r + 1.0, -r + 1.0, r - 1.0, r - 1.0, 2.6, 4.0, 0.25)
    courses(K, -1.15, -1.15, 1.15, 1.15, 4.1, 5.0, 0.15)
    K.poly([(-0.95, -0.95, 5.12), (0.95, -0.95, 5.12), (0.95, 0.95, 5.12), (-0.95, 0.95, 5.12), (0, 0, 6.6)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], "ashlar", BLACK)
    K.ball((0, 0, 6.6), 0.16, "bronze", (0.3, 0.4, 0.35))
    # The way in: a porch of slabs leaning together, a sealed door.
    y = -r - 0.55
    for s in (-1, 1):
        K.beam((s * 1.2, y + 0.3, -DEEP), (s * 0.92, y + 0.3, 2.35), 0.55, 1.0, "ashlar", 0, BLACK)
        K.solid((s * 1.1 - 0.35, y - 0.2, -1), (s * 1.1 + 0.35, -r + 0.3, 2.3))
        for i in range(3):
            rune(K, s * (1.13 - 0.06 * i), y - 0.215, 0.45 + 0.62 * i, 0.4, i * 7 + s)
    K.box((-1.55, y - 0.35, 2.3), (1.55, -r + 0.5, 2.72), "stone", BLACK)
    K.box((-1.2, y - 0.15, 2.7), (1.2, -r + 0.7, 2.98), "ashlar", BLACK)
    K.box((-0.8, -r - 0.12, 0), (0.8, -r + 0.2, 2.35), "stone", (0.5, 0.5, 0.5))
    for x in (-0.4, 0.4):
        K.box((x - 0.34, -r - 0.17, 0.12), (x + 0.34, -r - 0.1, 2.2), "bronze", (0.13, 0.19, 0.16))
    K.skull((0, y - 0.42, 2.02), 0.72)
    K.stoop(-1.0, 1.0, y - 0.15, 5, "stone", land=0.2)
    for sx in (-1, 1):
        for sy in (-1, 1):                                               # small obelisks on the first step's corners
            x, q = sx * (r - 0.72), sy * (r - 0.72)
            K.beam((x, q, 2.6), (x, q, 3.9), 0.34, 0.34, "ashlar", 4, BLACK, 0.2)
            K.poly([(x - 0.07, q - 0.07, 3.9), (x + 0.07, q - 0.07, 3.9), (x + 0.07, q + 0.07, 3.9), (x - 0.07, q + 0.07, 3.9), (x, q, 4.12)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], "bronze", (0.3, 0.4, 0.35))
    for i in range(6):
        K.skull((-1.0 + 0.4 * i, -2.75, 2.58), 0.3, R(-0.3, 0.3))
    return K


def palace():
    K = Kit()
    K.roofing = {"slate": {**SL, "row": 0.85, "wid": 0.75}}
    W, D = 15.6, 30.0
    slit = lambda u, z, w=0.7, h=3.0: L(u, z, w, h, tw=0.16, lead=False, sill=False, deep=0.4)
    # The great hall behind it all, its long sides behind buttresses.
    side = [slit(u, 5.2, 1.0, 5.0) for u in (2.0, 6.4, 10.8, 15.2, 19.6, 24.0)]
    K.body(-9.0, 3.0, 9.0, D - 1.0, 0, 13.0, "ashlar", left=side, right=side, back=[slit(4.5, 4, 1.4, 7), slit(9, 4, 2.2, 8.0), slit(13.5, 4, 1.4, 7)], base=(0.35, 1.0, "ashlar"))
    top, sf = K.roof(-9.0, 3.0, 9.0, D - 1.0, 13.0, 1.05, "slate", 0.5, 0.0, flare=0.6, key="ashlar", axis="y", verge="", rafters=False)
    K.cresting((0, 9.5, top + 0.05), (0, D - 2.0, top + 0.05), 1.0)
    for sx in (-1, 1):
        K.beam((sx * 9.6, D - 1.2, 12.3), (0, D - 1.2, top + 0.6), 0.7, 0.5, "stone")
    # Its aisles, lower, a buttress and a pinnacle to every bay, arches flying up to the hall.
    for sx in (-1, 1):
        a, b = sorted((sx * 9.0, sx * (W - 0.6)))
        lo = [slit(u, 1.8, 1.0, 3.4) for u in (2.2, 6.6, 11.0, 15.4, 19.6)]
        K.body(a, 5.0, b, D - 3.0, 0, 6.6, "ashlar", **{("right" if sx > 0 else "left"): lo}, back=[slit(3.0, 1.8, 1.0, 3.4)], base=(0.3, 0.9, "ashlar"))
        K.block((a - 0.2, 4.8, 6.6), (b + 0.2, D - 2.8, 6.85), "stone")
        K.merlons(a - 0.1, 4.9, b + 0.1, D - 2.9, 6.85, 0.7, 0.9, 0.3, "ashlar", "point")
        for y in (5.0, 9.4, 13.8, 18.2, 22.6, D - 3.0):
            x = sx * (W - 0.6)
            buttress(K, x, y, sx, "x", [(1.0, -0.2, 3.2), (0.65, 3.0, 5.6)], 0.9)
            pinnacle(K, sx * (W - 0.5), y, 6.6, 0.42, 5.2, 1.4)
            q = [V((sx * (W - 0.8 - (W - 9.9) * k / 8), y, 8.2 + 3.6 * math.sin(math.pi / 2 * k / 8))) for k in range(9)]
            K.slab(q, 0.5, 0.55, "stone")
    # The front: two towers, between them the portal deep under its arch.
    for sx in (-1, 1):
        t0, t1 = sorted((sx * 4.6, sx * 10.0))
        hs = [slit(2.7, 2.2, 1.0, 4.0), slit(1.6, 8.6, 0.8, 4.4), slit(3.8, 8.6, 0.8, 4.4)]
        K.body(t0, 0.0, t1, 5.6, 0, 15.5, "ashlar", front=hs, left=hs if sx < 0 else (), right=hs if sx > 0 else (), base=(0.3, 1.0, "ashlar"))
        for z in (7.4, 14.0, 15.4):
            K.box((t0 - 0.2, -0.2, z), (t1 + 0.2, 5.8, z + 0.3), "stone")
        for x in (t0, t1):
            for y in (0.0, 5.6):
                K.box((x - 0.55, y - 0.55, -0.2), (x + 0.55, y + 0.55, 15.7), "ashlar")
                pinnacle(K, x, y, 15.7, 0.45, 5.0, 0.2)
                K.solid((x - 0.55, y - 0.55, -0.2), (x + 0.55, y + 0.55, 16))
        cx = (t0 + t1) / 2
        tower(K, cx, 2.8, 2.15, 21.5, 9.5, [lambda ln: slit(ln / 2, 16.8, 0.75, 3.6)], z0=15.5, bands=(16.4,))
        # The wings out to the podium's edge, a turret at each end.
        w0, w1 = sorted((sx * 10.0, sx * W))
        K.body(w0, 1.2, w1, 5.2, 0, 8.0, "ashlar", front=[slit(1.8, 2.0, 0.9, 4.2), slit(3.8, 2.0, 0.9, 4.2)], base=(0.25, 0.9, "ashlar"))
        K.box((w0 - 0.2, 1.0, 8.0), (w1 + 0.2, 5.4, 8.3), "stone")
        K.merlons(w0, 1.1, w1, 5.3, 8.3, 0.7, 0.9, 0.3, "ashlar", "point")
        tower(K, sx * (W - 0.4), 2.0, 1.25, 10.5, 6.0, [lambda ln: slit(ln / 2, 3.0, 0.45, 2.6), lambda ln: slit(ln / 2, 7.2, 0.5, 2.4)], bands=(1.0, 6.4))
    # The middle: a wall set back with the portal, receding orders of arches, a gable over it.
    pw, ph = 6.0, 10.0
    p = Hole(4.6, 1.2, pw, ph, "open", pw * 0.8, deep=0.6, pointed=True, trim="stone", tw=0.4, proud=0.15)
    F = K.wall((-4.6, 1.6), (4.6, 1.6), 0, 15.0, "ashlar", [p])
    F.box(4.6 - pw / 2 - 0.1, 4.6 + pw / 2 + 0.1, -0.7, -0.6, 0, 1.2 + ph, "dark")
    K.solid((-4.6, 1.7, 0), (4.6, 3.0, 15))
    for i in range(3):                                                   # the orders, each further out and wider
        q = Hole(0, 1.2, pw + 0.5 + 0.62 * i, ph + 0.3 + 0.45 * i, "open", (pw + 0.5 + 0.62 * i) * 0.8, pointed=True).outline()
        pts = [V((u, 1.35 - 0.42 * i, z)) for u, z in q]
        for a, b in zip(pts, pts[1:]):
            K.beam(a, b, 0.42, 0.42, "stone" if i % 2 == 0 else "ashlar", 8)
        for s in (0, -1):
            K.box((pts[s].x - 0.3, pts[s].y - 0.3, 0), (pts[s].x + 0.3, pts[s].y + 0.3, 1.6), "stone")
        if i == 1:                                                       # skulls round the middle one
            for j in range(2, len(pts) - 2):
                K.skull(pts[j] + V((0, -0.3, -0.25)), 0.5)
    K.beam((-4.5, 0.6, 9.4), (0, 0.6, 16.6), 0.7, 0.45, "stone")
    K.beam((4.5, 0.6, 9.4), (0, 0.6, 16.6), 0.7, 0.45, "stone")
    K.poly([(-4.5, 0.8, 9.2), (4.5, 0.8, 9.2), (0, 0.8, 16.4)], [(0, 1, 2)], "ashlar") if False else None
    K.box((-4.6, 1.4, 14.8), (4.6, 2.2, 15.1), "stone")
    K.merlons(-4.6, 1.4, 4.6, 6.0, 15.1, 0.7, 1.0, 0.3, "ashlar", "point", gaps=("left", "right", "back"))
    K.box((-4.6, 1.6, 12.9), (4.6, 6.0, 15.1), "ashlar")
    K.skull((0, 0.35, 12.0), 2.6, horns=1.0, col=(0.8, 0.78, 0.7))
    for s in (-1, 1):
        K.ball((s * 0.39, -0.62, 13.45), 0.17, "witch", n=8, m=6)
    # The threshold: a slab in the portal, five steps up to it.
    K.block((-7.0, -0.0, -0.2), (7.0, 2.3, 1.2), "stone")
    n, run = 5, 0.42
    for k in range(1, n):
        K.box((-4.55, -run * k, -0.2), (4.55, 0.1, 1.2 - 0.24 * k), "stone")
    K.solids.append([(x, *q) for x in (-4.55, 4.55) for q in ((0.05, 1.2), (-run * n, 0.0), (-run * n, -0.2), (0.05, -0.2))])
    for sx in (-1, 1):
        for i in range(4):
            rune(K, sx * 7.3, -0.62, 1.4 + 1.25 * i, 0.85, i * 5 + sx) if False else None
            rune(K, sx * 4.6, -0.6, 2.2 + 1.3 * i, 0.8, i * 5 + sx)
    swap(K, "glass", "witchpane")
    return K


def cauldron():
    K = Kit()
    K.ground = 0.0
    top = V((0, 0, 1.95))
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        d = V((math.cos(a), math.sin(a), 0))
        K.bone(d * 0.95 - V((0, 0, 0.12)), top + d * -0.13 + V((0, 0, 0.14)), 0.055)
    for z in (1.86, 1.93, 2.0):
        K.lathe((0, 0, z), [(0.11, -0.03), (0.15, 0), (0.11, 0.03)], "straw", 10, (0.6, 0.55, 0.45))
    for i in range(5):
        K.beam((0, 0, 1.87 - 0.1 * i), (0, 0, 1.8 - 0.1 * i), 0.05 if i % 2 else 0.025, 0.025 if i % 2 else 0.05, "iron")
    for s in (-1, 1):
        K.beam((0, 0, 1.4), (s * 0.36, 0, 1.06), 0.03, 0.03, "iron")
    K.lathe((0, 0, 0.52), [(0.001, 0.0), (0.2, 0.03), (0.36, 0.17), (0.42, 0.34), (0.39, 0.5), (0.35, 0.55), (0.42, 0.6), (0.4, 0.63), (0.33, 0.6), (0.34, 0.5)], "iron", 18)
    K.lathe((0, 0, 1.04), [(0.36, 0.0), (0.001, 0.02)], "witch", 16)
    for i in range(6):
        a, r = R(0, 6.28), R(0.05, 0.26)
        K.ball((r * math.cos(a), r * math.sin(a), 1.05), R(0.03, 0.06), "witch", n=7, m=5)
    K.bone((0.1, 0.05, 1.0), (0.42, 0.22, 1.42), 0.03)
    K.solid((-0.4, -0.4, 0), (0.4, 0.4, 1.3))
    return K


def candle(K, x, y, z, h, flame="glow", r=0.035, col=(1, 0.95, 0.82)):
    K.lathe((x, y, z), [(r * 1.5, 0), (r * 1.1, h * 0.12), (r, h * 0.9), (r * 0.8, h), (0.001, h * 0.97)], "bone", 7, col)
    K.lathe((x, y, z + h), [(0.004, 0), (0.022, 0.03), (0.013, 0.07), (0.001, 0.12)], flame, 6)


def altar():
    K = Kit()
    K.ground = 0.0
    for x in (-0.62, 0.62):
        K.block((x - 0.17, -0.3, -0.8), (x + 0.17, 0.3, 0.78), "ashlar")
    K.block((-1.05, -0.45, 0.78), (1.05, 0.45, 0.98), "stone")
    K.sheet((-0.4, -0.47, 0.995), (0.4, -0.47, 0.995), (0.4, 0.47, 0.995), (-0.4, 0.47, 0.995), 0.0, "cloth", (rgb(0.35, 0.12, 0.12),), 4)
    for y in (-0.47,):
        K.poly([(-0.4, y, 1.0), (0.4, y, 1.0), (0.42, y - 0.03, 0.55), (0.14, y - 0.03, 0.42), (-0.1, y - 0.03, 0.52), (-0.42, y - 0.03, 0.45)], [(0, 5, 4, 3, 2, 1), (0, 1, 2, 3, 4, 5)], "cloth", rgb(0.35, 0.12, 0.12))
    K.skull((0.0, 0.2, 1.0), 0.34)
    for s in (-1, 1):                                                   # an open book
        K.poly([(0, -0.32, 1.02), (s * 0.24, -0.32, 1.07), (s * 0.24, 0.0, 1.07), (0, 0.0, 1.02)], [(0, 1, 2, 3)[::s]], "bone", (1.0, 0.95, 0.82))
        K.box((min(0, s * 0.26), -0.34, 0.99), (max(0, s * 0.26), 0.02, 1.02), "timber", (0.4, 0.3, 0.3))
    for x, y, h in ((-0.85, -0.25, 0.22), (-0.72, 0.1, 0.3), (-0.9, 0.25, 0.14), (0.8, -0.2, 0.28), (0.9, 0.18, 0.18), (0.66, 0.26, 0.34)):
        candle(K, x, y, 0.98, h, "witch")
    for i in range(16):                                                 # the bones before it
        a = R(0, 6.28)
        p = V((R(-1.3, 1.3), R(-1.1, -0.65), R(0.02, 0.09)))
        K.bone(p, p + V((math.cos(a), math.sin(a), R(0, 0.15))) * R(0.25, 0.45), 0.026)
    K.skull((-1.25, -0.6, -0.02), 0.28, 0.5)
    K.skull((1.2, -0.75, -0.02), 0.26, -0.7)
    return K


def pole():
    K = Kit()
    K.ground = 0.0
    K.beam((0, 0, -0.7), (0.05, 0.03, 2.0), 0.1, 0.1, "timber", 7, (0.8, 0.75, 0.7), 0.06)
    K.beam((-0.42, 0.0, 1.45), (0.5, 0.02, 1.52), 0.055, 0.055, "timber", 6)
    K.skull((0.05, 0.0, 1.85), 0.4, horns=0.8)
    for x, l in ((-0.36, 0.55), (-0.1, 0.35), (0.42, 0.6)):
        K.beam((x, 0, 1.47), (x, 0, 1.47 - l * 0.4), 0.015, 0.015, "straw")
        K.bone((x, 0, 1.47 - l * 0.4), (x + 0.02, 0, 1.47 - l), 0.025)
    K.sheet((-0.02, -0.06, 1.5), (0.33, -0.06, 1.52), (0.3, -0.08, 0.75), (0.02, -0.08, 0.85), 0.03, "cloth", (rgb(0.4, 0.16, 0.14),), 3)
    K.solid((-0.07, -0.07, 0), (0.12, 0.1, 1.9))
    return K


HOUSES = {f.__name__: f for f in (crypt, mausoleum, tomb, palace, cauldron, altar, pole)}

build(HOUSES)
