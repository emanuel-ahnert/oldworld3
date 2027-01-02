"""The ancient desert towns' houses (TownHouse), modelled from shapes in real size like med_houses.py's:

    blender -b -P tools/pipeline/ancient_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh ancient)

pylon      the inn: two leaning gate towers with flag masts, a painted gate, a hall behind
mudhouse   mud brick, stairs outside to a roof terrace under palm thatch
villa      limewashed, a porch of papyrus columns, painted cornices, an upper room
stonehouse dressed sandstone, leaning walls, a winged sun over the door, two stone cats
granaries  three beehive stores on a platform, the keeper's room
reedhut    bundles of reed bent into arches, mats over them
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from land_huts import diginn, brickcot, matroof, digtent        # (the villages')

RED, BLUE, GREEN, GOLD, LIME, BLACK = rgb(0.70, 0.27, 0.17), rgb(0.18, 0.42, 0.60), rgb(0.28, 0.50, 0.34), rgb(0.90, 0.66, 0.28), rgb(0.98, 0.93, 0.80), rgb(0.16, 0.13, 0.12)
LEAVES = (RED, LIME, BLUE, LIME, GREEN, LIME)
W = lambda u, z, w=0.7, h=0.75, **o: Hole(u, z, w, h, "window", **{**dict(sill=False, deep=0.28, trim="stone", tw=0.1), **o})


def grille(K, F, u, z, w, h):
    """A stone or wooden window grille of upright bars."""
    n = max(3, round(w / 0.13))
    for i in range(n):
        F.box(u - w / 2 + w * (i + 0.25) / n, u - w / 2 + w * (i + 0.75) / n, -0.12, -0.04, z, z + h, "stone")
    F.box(u - w / 2, u + w / 2, -0.12, -0.03, z + h * 0.46, z + h * 0.54, "stone")


def wingsun(K, F, u, z, s=1.0, o=0.02):
    """The winged sun in paint and relief."""
    c = F.at(u, o, z)
    n = 18
    for r, col, e in ((0.2, GOLD, 0.03), (0.15, RED, 0.045)):
        K.poly([F.at(u + r * s * math.cos(math.tau * i / n), o + e, z + r * s * math.sin(math.tau * i / n)) for i in range(n)], [tuple(range(n))], "white", col)
    for sd in (-1, 1):
        for row, (l, h, cols) in enumerate(((1.55, 0.13, (BLUE, GREEN)), (1.35, 0.12, (RED, GOLD)), (1.0, 0.1, (GOLD, LIME)))):
            m = 10
            zt = z + 0.2 * s - row * 0.12 * s
            for i in range(m):
                a, b = 0.18 + (l - 0.18) * i / m, 0.18 + (l - 0.18) * (i + 1) / m
                dr = lambda x: -0.16 * (x / 1.55) ** 2
                p = [F.at(u + sd * a * s, o + 0.01, zt - h * s + dr(a) * s - 0.02 * s), F.at(u + sd * b * s, o + 0.01, zt - h * s + dr(b) * s - 0.02 * s), F.at(u + sd * b * s, o + 0.02, zt + dr(b) * s), F.at(u + sd * a * s, o + 0.02, zt + dr(a) * s)]
                K.poly(p, [(0, 1, 2, 3) if sd > 0 else (3, 2, 1, 0)], "white", cols[i % 2])


def cat(K, x, y, z, s=1.0, key="stone"):
    """A sitting cat of stone on its block, looking toward -y."""
    c = (0.45, 0.43, 0.42)
    K.block((x - 0.3 * s, y - 0.45 * s, z - DEEP), (x + 0.3 * s, y + 0.45 * s, z + 0.55 * s), "ashlar")
    K.box((x - 0.35 * s, y - 0.5 * s, z + 0.55 * s), (x + 0.35 * s, y + 0.5 * s, z + 0.65 * s), "ashlar")
    z += 0.65 * s
    B = lambda p, r, sq=(1, 1, 1): K.ball((x + p[0] * s, y + p[1] * s, z + p[2] * s), r * s, key, c, 12, 8, sq)
    B((0, 0.16, 0.24), 0.25, (0.85, 1.05, 0.95))
    K.beam((x, y + 0.12 * s, z + 0.2 * s), (x, y - 0.1 * s, z + 0.85 * s), 0.38 * s, 0.42 * s, key, 10, c, 0.24 * s)
    for d in (-1, 1):
        K.beam((x + d * 0.08 * s, y - 0.2 * s, z), (x + d * 0.07 * s, y - 0.12 * s, z + 0.62 * s), 0.1 * s, 0.11 * s, key, 7, c)
        B((d * 0.085, -0.26, 0.04), 0.07, (0.9, 1.5, 0.7))
        K.lathe((x + d * 0.09 * s, y - 0.1 * s, z + 1.02 * s), [(0.065 * s, 0), (0.045 * s, 0.1 * s), (0.001, 0.22 * s)], key, 6, c)
    B((0, -0.13, 0.95), 0.155, (0.95, 1.05, 0.95))
    B((0, -0.27, 0.9), 0.07, (1, 1, 0.8))
    K.lathe((x, y - 0.1 * s, z + 0.68 * s), [(0.14 * s, 0), (0.17 * s, 0.03 * s), (0.145 * s, 0.1 * s)], "bronze", 12)


def fringe(K, x0, x1, y0, y1, z, posts, h=0.0):
    """A shade of palm thatch on poles."""
    for x, y in posts:
        K.beam((x, y, h - 0.02), (x, y, z), 0.13, 0.13, "log", 7, (0.8, 0.75, 0.6))
        K.solid((x - 0.07, y - 0.07, h), (x + 0.07, y + 0.07, z))
    for y in (y0 + 0.2, y1 - 0.2):
        K.beam((x0, y, z), (x1, y, z), 0.12, 0.12, "log", 7, (0.8, 0.75, 0.6))
    n = round((x1 - x0) / 0.6)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        K.beam((x, y0 - 0.1, z + 0.1), (x, y1 + 0.1, z + 0.1), 0.08, 0.08, "log", 6, (0.8, 0.75, 0.6))
    P = lambda u, s: V((x0 - 0.15 + u, y0 - 0.15 + s, z + 0.15 + 0.05 * math.sin(u * 2) + 0.06 * s))
    K.cover(P, x1 - x0 + 0.3, y1 - y0 + 0.3, "thatch", thick=0.13, fringe=40)


def palm(K, x, y, z, h=1.6):
    K.pot((x, y, z), 0.34, 0.6, None, (1.05, 1.0, 0.9))
    for i in range(16):                                               # papyrus in a jar
        a, r = R(0, 6.28), R(0.1, 0.45)
        q = V((x + r * math.cos(a), y + r * math.sin(a), z + 0.55 + h * R(0.55, 1.0) * (1 - r * 0.6)))
        K.beam((x + 0.1 * math.cos(a), y + 0.1 * math.sin(a), z + 0.5), q, 0.022, 0.022, "leaf", 5, (0.8, 0.8, 0.8))
        for k in range(12):
            b = math.tau * k / 12
            d = V((math.cos(b), math.sin(b), R(0.1, 0.7)))
            s = V((-d.y, d.x, 0))
            K.poly([q - s * 0.012, q + s * 0.012, q + d * 0.24], [(0, 1, 2)], "leaf", (1.1, 1.1, 0.8), normal=V((0, 0, 1)))


def pylon():
    K = Kit()
    # Two towers, leaning in on all sides.
    YF, YB = -4.6, -2.4
    for s in (-1, 1):
        x0, x1 = sorted((s * 1.9, s * 6.9))
        cx = (x0 + x1) / 2
        mk = K.mark()
        F = K.body(x0, YF, x1, YB, 0, 7.6, "ashlar", base=(0.12, 0.5, "ashlar"))
        w = F["front"]
        w.box(0.0, w.len, 0, 0.03, 0.5, 0.62, "stone")
        K.band(w, 0.75, 0.42, (RED, LIME, BLUE, LIME))
        K.band(w, 1.2, 0.08, (GOLD,), step=1)
        K.band(w, 5.95, 0.08, (GOLD,), step=1)
        # The sign of life, tall, between two lotus stalks.
        c = cx - x0
        def ring(r0, r1, z, col, o, sq=1.35, n=20):
            for i in range(n):
                a, b = math.tau * i / n, math.tau * (i + 1) / n
                q = lambda r, t: w.at(c + r * math.cos(t), o, z + r * sq * math.sin(t))
                K.poly([q(r0, a), q(r1, a), q(r1, b), q(r0, b)], [(0, 1, 2, 3)], "white", col)
        def shape(pts, col, o):
            K.poly([w.at(c + u, o, z) for u, z in pts], [tuple(range(len(pts)))], "white", col)
        for g, col, o in ((0.07, BLACK, 0.02), (0.0, GOLD, 0.035)):
            ring(0.36 - g, 0.62 + g, 4.55, col, o)
            shape([(-0.14 - g, 1.8 - g), (0.14 + g, 1.8 - g), (0.1 + g, 3.75), (-0.1 - g, 3.75)], col, o)
            shape([(-0.95 - g, 3.42 - g), (0, 3.52 - g), (0.95 + g, 3.42 - g), (0.95 + g, 3.88 + g), (0, 3.78 + g), (-0.95 - g, 3.88 + g)], col, o)
        for e in (-1, 1):
            shape([(e * 1.62 - 0.035, 1.8), (e * 1.62 + 0.035, 1.8), (e * 1.62 + 0.035, 4.2), (e * 1.62 - 0.035, 4.2)], GREEN, 0.03) if abs(e) < 0 else None
        K.band(w, 1.55, 0.08, (GOLD,), step=1)
        for e in ("left", "right", "back"):
            K.band(F[e], 0.75, 0.42, (RED, LIME, BLUE, LIME))
        K.batter(mk, cx, (YF + YB) / 2, 0.022)
        k = 1 - 0.022 * 7.6
        hx, hy = (x1 - x0) / 2 * k, (YB - YF) / 2 * k
        cy = (YF + YB) / 2
        K.cavetto(cx - hx, cy - hy, cx + hx, cy + hy, 7.6, 0.62, 0.34, "ashlar", LEAVES)
        for u in (-1.3, 1.3):                                         # flag masts in their niches
            x = cx + u
            K.beam((x, YF - 0.18, -0.4), (x, YF - 0.12, 10.6), 0.16, 0.16, "timber", 8, (1.5, 1.2, 0.9), 0.1)
            K.lathe((x, YF - 0.12, 10.55), [(0.09, 0), (0.06, 0.1), (0.001, 0.4)], "bronze", 8)
            K.box((x - 0.2, YF - 0.3, 6.6), (x + 0.2, YF + 0.3, 6.75), "timber")
            K.solid((x - 0.1, YF - 0.28, -0.5), (x + 0.1, YF, 3))
            n = 7                                                      # a pennant in the wind
            col = RED if u * s > 0 else BLUE
            P = lambda a, b, x=x: V((x + 0.05 + a * 1.5, YF - 0.12 + 0.14 * math.sin(a * 6.0) * a, 10.45 - b * 0.62 * (1 - 0.65 * a) - 0.32 * a * a))
            vs = [P(i / n, j) for i in range(n + 1) for j in (0, 1)]
            K.poly(vs, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n)], "cloth", col, smooth=True)
    # The gate between them.
    D = Hole(1.95, 0, 1.7, 3.1, "open", 0.0, trim=None, reveal="ashlar")
    G = K.wall((-1.95, YF + 0.35), (1.95, YF + 0.35), 0, 4.7, "ashlar", [D], 1.5, both=True)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.85, s * 2.0))
        K.solid((x0, YF + 0.35, -DEEP), (x1, YF + 1.85, 4.7))
        for k in range(8):
            G.box(1.95 + s * 1.02 - 0.1, 1.95 + s * 1.02 + 0.1, 0, 0.03, 0.15 + k * 0.38, 0.45 + k * 0.38, "white", (RED, LIME, BLUE, GOLD)[k % 4])
    K.solid((-2, YF + 0.35, 3.15), (2, YF + 1.85, 4.9))
    G.box(0.82, 3.08, 0, 0.05, 3.1, 3.2, "stone")
    wingsun(K, G, 1.95, 3.85, 0.98)
    K.cavetto(-1.95, YF + 0.35, 1.95, YF + 1.85, 4.7, 0.42, 0.2, "ashlar", LEAVES)
    # The hall behind: a clerestory over its middle, a door in the court's shade.
    X, Y0, Y1, H = 5.9, -0.9, 4.4, 4.3
    dd = Hole(X, 0, 1.4, 2.4, "door", 0.0, trim="stone", tw=0.22)
    mk = K.mark()
    F = K.body(-X, Y0, X, Y1, 0, H, "wall", front=[W(2.2, 2.4), dd, W(9.6, 2.4)], left=[W(1.6, 2.6), W(3.8, 2.6)], right=[W(1.6, 2.6), W(3.8, 2.6)], back=[W(u, 2.6) for u in (2.4, 5.9, 9.4)], base=(0.1, 0.4, "ashlar"))
    for n in F:
        K.band(F[n], 0.45, 0.34, (RED, LIME, GREEN, LIME))
        K.band(F[n], 0.82, 0.06, (BLACK,), step=1)
    K.batter(mk, 0, (Y0 + Y1) / 2, 0.008)
    K.cavetto(-X + 0.18, Y0 + 0.08, X - 0.18, Y1 - 0.08, H - 0.02, 0.5, 0.3, "wall", LEAVES)
    K.body(-2.2, 0.8, 2.2, Y1 - 0.5, H + 0.4, H + 1.9, "wall", front=[W(u, H + 0.95, 0.6, 0.6) for u in (0.9, 2.2, 3.5)], left=[W(1.5, H + 0.95, 0.6, 0.6)], right=[W(1.5, H + 0.95, 0.6, 0.6)])
    K.cavetto(-2.2, 0.8, 2.2, Y1 - 0.5, H + 1.88, 0.34, 0.2, "wall", LEAVES)
    fringe(K, 2.5, 5.4, 0.2, 3.6, H + 2.35, [(2.7, 0.4), (5.2, 0.4), (2.7, 3.4), (5.2, 3.4)], H + 0.5)
    # The court between: columns, a roof of beams, benches, jars.
    for x in (-5.6, -3.0, 3.0, 5.6):
        K.column(x, -1.65, 0, 3.75, 0.24, "bud", cols=True, n=14)
    for s in (-1, 1):
        a, b = sorted((s * 2.6, s * 6.1))
        K.box((a, -1.9, 3.75), (b, -1.4, 4.05), "ashlar")
        K.box((a, -1.9, 4.05), (b, Y0 + 0.1, 4.15), "timber")
        K.bench(s * 3.9, -1.25, 1.5)
        K.amphora((s * 4.9, -1.3, 0), 0.9)
        palm(K, s * 1.45, YF - 0.6, -0.42, 1.5)
    K.block((-6.95, YB - 0.1, -DEEP), (6.95, Y0, -0.02), "ashlar")
    K.block((-1.95, YF + 0.1, -DEEP), (1.95, YB, -0.02), "ashlar")
    K.steps(-1.5, 1.5, YF + 0.1, 5, "ashlar", run=0.34)
    return K


def mudhouse():
    K = Kit()
    mk = K.mark()
    D = Hole(3.1, 0, 1.1, 2.1, "door", 0.0, trim="stone", tw=0.16)
    F = K.body(-4.2, -2.6, 2.0, 3.2, 0, 3.0, "mud", round_=0.18, front=[W(1.1, 1.5, 0.75, 0.65), D, W(4.8, 1.5, 0.75, 0.65)], left=[W(1.7, 1.6, 0.6, 0.55), W(3.9, 1.6, 0.6, 0.55)], back=[W(1.8, 1.7, 0.6, 0.5), W(4.2, 1.7, 0.6, 0.5)], base=(0.08, 0.12, "mud"), solid=False)
    for u in (1.1, 4.8):
        grille(K, F["front"], u, 1.5, 0.75, 0.65)
    K.band(F["front"], 2.52, 0.1, (RED, LIME), step=0.3)
    K.band(F["front"], 2.36, 0.07, (BLUE,), step=1)
    K.solid((-4.2, -2.6, -DEEP), (2.0, 3.2, 3.02))
    K.box((-4.1, -2.5, 2.95), (1.9, 3.1, 3.02), "clay")
    K.parapet(-4.18, -2.58, 1.98, 3.18, 3.0, 0.5, 0.26, "mud", gaps=("right",))
    K.wall((1.98, -0.9), (1.98, 3.18), 3.0, 3.5, "mud", (), 0.26, both=True)
    K.solid((1.72, -0.9, 2.9), (1.98, 3.18, 3.5))
    K.coping(-4.05, -2.45, 1.85, 3.05, 3.5, 0.3, 0.2, "mud", ("right",))
    K.beam((1.85, -0.9, 3.5), (1.85, 3.05, 3.5), 0.3, 0.2, "mud", 10)
    K.vigas(-3.9, 1.8, -2.55, 2.75, 9, 0.35, 0.14, "log")
    # The upper room, its roof a lighter shade.
    K.body(-4.15, 0.4, -1.0, 3.15, 3.0, 5.6, "mud", round_=0.16, front=[Hole(1.95, 3.02, 0.95, 1.95, "door", 0.0, trim="stone", tw=0.12), W(0.75, 4.2, 0.55, 0.55)], left=[W(1.2, 4.3, 0.55, 0.5)], right=[W(1.2, 4.3, 0.55, 0.5)])
    K.box((-4.05, 0.5, 5.3), (-1.1, 3.05, 5.36), "mud")
    K.coping(-4.03, 0.52, -1.12, 3.03, 5.6, 0.28, 0.2, "mud")
    K.vigas(-3.9, -1.2, 0.45, 5.15, 5, 0.3, 0.13, "log")
    vs = [(-2.9, 1.2, 5.4), (-1.6, 1.2, 5.4), (-1.6, 2.6, 5.4), (-2.9, 2.6, 5.4), (-2.9, 2.6, 6.35), (-1.6, 2.6, 6.35)]     # a wind catcher
    K.poly(vs, [(0, 1, 5, 4)[::-1], (1, 2, 5), (0, 4, 3), (2, 3, 4, 5)], "mud")
    fringe(K, -0.6, 1.7, -0.6, 2.9, 5.15, [(-0.45, -0.4), (1.5, -0.4), (-0.45, 2.7), (1.5, 2.7)], 3.0)
    # The stairs.
    m, rise, run, low = 12, 3.02 / 12, 0.31, 3
    x0 = 2.0 + m * run
    for k in range(-low, m):
        K.box((x0 - run * (k + 1), -2.55, -DEEP if k < 2 else 0), (x0 - run * k, -1.0, rise * (k + 1)), "mud", (0.97, 0.97, 0.97))
    xf, zf = x0 + low * run, -low * rise
    K.solids.append([(xf, y, z) for y in (-2.55, -1.0) for z in (-DEEP, zf)] + [(2.0, y, z) for y in (-2.55, -1.0) for z in (-DEEP, 3.02)])
    for k, col in ((1, LIME), (5, RED), (9, LIME)):
        pass
    # An oven, jars in a stand, dates drying, a bench of mud.
    K.block((-3.9, -3.1, -DEEP), (-1.95, -2.6, 0.38), "mud")
    K.lathe((-0.4 + 1.25, -3.05, -0.42), [(0.42, 0), (0.44, 0.3), (0.34, 0.6), (0.2, 0.75), (0.19, 0.85), (0.14, 0.85), (0.13, 0.6), (0.001, 0.6)], "mud", 12)
    for x, y, h in ((1.6, -3.0, 0.9), (1.55 + 0.5, -2.95, 0.75)):
        K.amphora((x, y, -0.42), h)
    K.stoop(-1.8, -0.4, -2.65, 4, "ashlar", land=0.4)
    for i in range(7):                                                # onions and dates on a cord by the door
        K.ball((-2.15, -2.72, 2.0 - 0.11 * i), 0.07, "white", RED if i % 2 else GOLD, 7, 5)
    K.shift(-0.8)
    return K


def villa():
    K = Kit()
    X, Y0, Y1, H = 4.8, -1.5, 3.6, 3.6
    D = Hole(X, 0, 1.3, 2.45, "door", 0.0, trim="stone", tw=0.2)
    F = K.body(-X, Y0, X, Y1, 0, H, "wall", front=[W(1.6, 1.8, 0.9, 0.8), D, W(8.0, 1.8, 0.9, 0.8)], left=[W(1.6, 1.9), W(3.6, 1.9)], right=[W(1.6, 1.9), W(3.6, 1.9)], back=[W(2, 1.9), W(4.8, 1.9), W(7.6, 1.9)], base=(0.1, 0.35, "ashlar"))
    for n in F:
        K.band(F[n], 0.42, 0.36, (RED, LIME, BLUE, LIME, GREEN, LIME))
        K.band(F[n], 0.8, 0.07, (GOLD,), step=1)
        K.band(F[n], H - 0.35, 0.1, (BLUE, GOLD), step=0.2)
    for u in (1.6, 8.0):
        grille(K, F["front"], u, 1.8, 0.9, 0.8)
    K.cavetto(-X, Y0, X, Y1, H, 0.5, 0.32, "wall", LEAVES)
    # The upper room and its loggia.
    K.body(-2.6, 0.4, 2.6, Y1 - 0.3, H + 0.5, H + 2.9, "wall", front=[W(1.2, H + 1.4, 0.75, 0.8), Hole(2.6, H + 0.55, 0.95, 1.9, "door", 0.0, trim="stone", tw=0.12), W(4.0, H + 1.4, 0.75, 0.8)], left=[W(1.4, H + 1.5)], right=[W(1.4, H + 1.5)])
    K.cavetto(-2.6, 0.4, 2.6, Y1 - 0.3, H + 2.88, 0.4, 0.24, "wall", LEAVES)
    # The porch: four papyrus columns under a painted beam.
    y = Y0 - 1.9
    for x in (-4.1, -1.55, 1.55, 4.1):
        K.column(x, y, 0, 3.15, 0.27, "papyrus", cols=True)
    K.box((-X + 0.2, y - 0.28, 3.15), (X - 0.2, y + 0.28, 3.5), "wall")
    B = Frame(K, V((-X + 0.2, y - 0.28, 0)), V((1, 0, 0)), V((0, -1, 0)), 2 * X - 0.4, "wall")
    K.band(B, 3.2, 0.24, (BLUE, LIME, RED, LIME), step=0.2)
    wingsun(K, B, B.len / 2, 3.3, 0.6, 0.03)
    K.box((-X + 0.15, y - 0.3, 3.5), (X - 0.15, Y0, 3.62), "timber")
    K.solid((-X + 0.15, y - 0.3, 3.15), (X - 0.15, Y0, 3.9))
    K.cavetto(-X + 0.2, y - 0.28, X - 0.2, Y0 - 0.02, 3.6, 0.34, 0.2, "wall", LEAVES)
    for x in (-3.5, -2.1, 2.1, 3.5):
        K.beam((x, y, 3.42), (x, Y0, 3.42), 0.16, 0.18)
    K.block((-X + 0.1, y - 0.6, -DEEP), (X - 0.1, Y0, -0.04), "ashlar")
    K.box((-X + 0.05, y - 0.65, -0.1), (X - 0.05, Y0, 0.0), "stone")
    K.steps(-1.2, 1.2, y - 0.65, 4, "stone")
    K.bench(-2.85, Y0 - 0.4, 1.7)
    K.table(2.85, -2.2, 1.1, 0.7)
    K.lathe((2.7, -2.2, 0.78), [(0.06, 0), (0.14, 0.12), (0.06, 0.3), (0.09, 0.34)], "white", 10, BLUE)
    K.lathe((3.1, -2.15, 0.78), [(0.05, 0), (0.22, 0.07), (0.24, 0.09)], "clay", 12)
    for i in range(5):
        K.ball((3.1 + R(-0.1, 0.1), -2.15 + R(-0.1, 0.1), 0.92), 0.06, "white", (RED, GREEN, GOLD)[i % 3], 7, 5)
    for x in (-4.3, 4.3):
        palm(K, x, y - 1.05, -0.42, 1.7)
    return K


def stonehouse():
    K = Kit()
    X, Y0, Y1, H = 3.6, -2.9, 3.1, 4.4
    mk = K.mark()
    D = Hole(X, 0, 1.35, 2.6, "door", 0.0, trim=None, deep=0.45)
    F = K.body(-X, Y0, X, Y1, 0, H, "ashlar", front=[D], left=[W(2.0, 3.0, 0.8, 0.45, deep=0.35), W(4.2, 3.0, 0.8, 0.45, deep=0.35)], right=[W(2.0, 3.0, 0.8, 0.45, deep=0.35), W(4.2, 3.0, 0.8, 0.45, deep=0.35)], back=[W(3.6, 3.0, 0.8, 0.45, deep=0.35)], base=(0.16, 0.4, "ashlar"))
    f = F["front"]
    for s in (-1, 1):                                                 # the door's painted jambs and lintel
        x = X + s * 0.9
        f.box(x - 0.2, x + 0.2, 0, 0.07, 0, 2.75, "stone")
        for k in range(7):
            f.box(x - 0.14, x + 0.14, 0.07, 0.085, 0.2 + k * 0.36, 0.48 + k * 0.36, "white", (BLUE, GOLD, RED)[k % 3])
    f.box(X - 1.12, X + 1.12, 0, 0.09, 2.6, 3.0, "stone")
    wingsun(K, f, X, 3.4, 0.95)
    K.band(f, 3.82, 0.3, (RED, LIME, BLUE, LIME))
    for n in ("left", "right", "back"):
        K.band(F[n], 3.82, 0.3, (RED, LIME, BLUE, LIME))
    for u in (1.15, 2 * X - 1.15):                                     # an eye either side of the door
        q = lambda a, b, o=0.03: f.at(u + a, o, 1.95 + b)
        n = 12
        K.poly([q(0.52 * math.cos(math.pi + math.pi * i / n), 0.2 * math.sin(math.pi + math.pi * i / n)) for i in range(n + 1)] + [q(0.52 * math.cos(math.pi * i / n), 0.24 * math.sin(math.pi * i / n)) for i in range(1, n)], [tuple(range(2 * n))], "white", LIME)
        K.poly([q(0.19 * math.cos(math.tau * i / 14), 0.19 * math.sin(math.tau * i / 14), 0.04) for i in range(14)], [tuple(range(14))], "white", BLACK)
        K.poly([q(-0.7 + 1.4 * i / 8, 0.42 + 0.1 * math.sin(math.pi * i / 8)) for i in range(9)] + [q(0.7 - 1.4 * i / 8, 0.32 + 0.1 * math.sin(math.pi * i / 8)) for i in range(9)], [tuple(range(18))[::-1]], "white", BLUE)
        K.poly([q(0.1, -0.2), q(0.22, -0.2), q(0.12, -0.62), q(0.02, -0.62)], [(3, 2, 1, 0)], "white", BLUE)
        K.poly([q(-0.15, -0.18), q(-0.05, -0.19), q(-0.45, -0.55), q(-0.5, -0.47)], [(3, 2, 1, 0)], "white", BLUE)
    K.batter(mk, 0, 0.1, 0.02)
    k = 1 - 0.02 * H
    K.cavetto(-X * k, 0.1 - 3.0 * k, X * k, 0.1 + 3.0 * k, H, 0.62, 0.36, "ashlar", LEAVES)
    for s in (-1, 1):
        cat(K, s * 1.75, Y0 - 0.75, -0.0, 1.05)
        K.beam((s * 3.0, Y0 - 0.35, -DEEP), (s * 3.0, Y0 - 0.28, 6.4), 0.13, 0.13, "timber", 8, (1.4, 1.1, 0.8), 0.08)
        n = 6
        P = lambda a, b: V((s * 3.0 + 0.04 + a * 1.1, Y0 - 0.28 + 0.1 * math.sin(a * 6) * a, 6.3 - b * 0.5 * (1 - 0.6 * a) - 0.25 * a * a))
        K.poly([P(i / n, j) for i in range(n + 1) for j in (0, 1)], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n)], "cloth", RED if s < 0 else BLUE, smooth=True)
    K.steps(-1.15, 1.15, Y0 - 0.1, 5, "ashlar", land=0.7, run=0.34)
    fringe(K, -2.4, 2.4, -0.6, 2.6, H + 2.75, [(-2.2, -0.4), (2.2, -0.4), (-2.2, 2.4), (2.2, 2.4)], H + 0.6)
    return K


def granaries():
    K = Kit()
    K.block((-4.7, -2.6, -DEEP), (4.7, 2.8, 0.3), "mud")
    K.box((-4.76, -2.66, 0.3), (4.76, 2.86, 0.38), "ashlar")
    for i, (x, y, r, h) in enumerate(((-3.0, 0.1, 1.55, 4.3), (0.1, 0.9, 1.7, 5.0), (3.05, 0.1, 1.5, 4.1))):
        pr = [(r * (1.02 if k == 0 else math.cos(math.pi / 2 * (k / 13) ** 1.55)), h * k / 13) for k in range(13)] + [(0.22, h * 0.985), (0.22, h * 1.02), (0.001, h * 1.02)]
        m = K.mark()
        K.lathe((x, y, 0.36), pr, "mud", 28)
        K.solids.append([(x + a * math.cos(math.tau * j / 10), y + a * math.sin(math.tau * j / 10), 0.36 + z) for j in range(10) for a, z in pr[::4]])
        for k in range(5):                                            # rings of brick showing, painted bands
            z = h * (0.16 + 0.15 * k)
            t = (z / h * 1.0)
            rr = r * math.cos(math.pi / 2 * t ** 1.55)
            K.lathe((x, y, 0.36 + z), [(rr - 0.02, -0.05), (rr + 0.035, -0.03), (rr + 0.03, 0.03), (rr - 0.04, 0.05)], "white" if k in (1, 3) else "mud", 28, (RED if i % 2 else BLUE) if k in (1, 3) else (0.92, 0.9, 0.88))
        # The hatch low in front, the filling hole high up, pegs to climb.
        q = lambda a, z, o=0.02, ang=-math.pi / 2: V((x + (r * math.cos(math.pi / 2 * ((z) / h) ** 1.55) + o) * math.cos(ang + a / r), y + (r * math.cos(math.pi / 2 * ((z) / h) ** 1.55) + o) * math.sin(ang + a / r), 0.36 + z))
        for (z0, z1, w) in ((0.15, 0.95, 0.35), (h * 0.62, h * 0.76, 0.24)):
            K.poly([q(-w, z0, 0.05), q(w, z0, 0.05), q(w, z1, 0.05), q(-w, z1, 0.05)], [(0, 1, 2, 3)], "board")
            for a, b, c, d in ((-w, z0, w, z0), (-w, z1, w, z1), (-w, z0, -w, z1), (w, z0, w, z1)):
                K.beam(q(a, b, 0.05), q(c, d, 0.05), 0.11, 0.11, "timber")
        for k in range(7):
            z = 1.25 + (h * 0.62 - 1.35) * k / 6
            for a in (0.0,):
                p = q(-0.18 if k % 2 else 0.18, z, -0.05)
                d = V((0, -1, 0.05))
                K.beam(p, p + d * 0.35, 0.07, 0.07, "log", 6)
    # The keeper's room at the side front, sacks, scales, jars.
    mk = K.mark()
    F = K.body(-1.35, -2.4, 1.5, -0.7, 0.36, 2.75, "wall", front=[Hole(1.42, 0.36, 1.0, 1.95, "door", 0.0, trim="stone", tw=0.14)], left=[W(0.85, 1.5, 0.45, 0.45)], right=[W(0.85, 1.5, 0.45, 0.45)])
    K.band(F["front"], 2.45, 0.16, (RED, LIME, BLUE, LIME))
    K.cavetto(-1.35, -2.4, 1.5, -0.7, 2.75, 0.32, 0.2, "wall", LEAVES)
    for x, y, r in ((2.1, -2.1, 0.3), (2.65, -2.2, 0.27), (2.35, -1.7, 0.3), (-2.0, -2.15, 0.3), (3.9, -1.9, 0.3)):
        K.lathe((x, y, 0.38), [(r * 0.8, 0), (r * 1.08, 0.14), (r, 0.4), (r * 0.5, 0.56), (r * 0.35, 0.62), (r * 0.5, 0.72)], "cloth", 10, rgb(0.78, 0.66, 0.46))
    K.amphora((-2.6, -2.1, 0.38), 0.95)
    K.amphora((-3.15, -2.2, 0.38), 0.8)
    K.steps(-0.75, 0.9, -2.66, 5, "ashlar", run=0.33) if False else None
    for k in range(4):
        K.box((-0.8, -2.66 - 0.33 * (k + 1), -DEEP), (0.95, -2.6, 0.2 - 0.18 * k), "ashlar")
    K.solids.append([(x, *q) for x in (-0.8, 0.95) for q in ((-2.6, 0.38), (-2.66, 0.38), (-4.0, -0.36), (-4.0, -DEEP), (-2.6, -DEEP))])
    return K


def reedhut():
    K = Kit()
    X, Y0, Y1, H = 2.7, -3.6, 3.4, 4.3
    arc = lambda a, o=0.0: V((-(X + o) * math.cos(a) * (1.0 if True else 1), 0, (H + o) * math.sin(a) ** 0.8))
    m = 6
    for i in range(m):                                                # the arches: bundles bound with cord
        y = Y0 + 0.25 + (Y1 - Y0 - 0.5) * i / (m - 1)
        pts = [arc(math.pi * k / 20) + V((0, y, 0)) for k in range(21)]
        pts[0].z = pts[-1].z = -DEEP * 0.5
        for a, b in zip(pts, pts[1:]):
            K.beam(a, b, 0.42, 0.42, "thatch", 9, (0.95, 0.95, 0.95))
        for k in range(1, 20, 2):
            a = arc(math.pi * k / 20) + V((0, y, 0))
            d = (arc(math.pi * (k + 1) / 20) - arc(math.pi * (k - 1) / 20)).normalized()
            K.beam(a - d * 0.05, a + d * 0.05, 0.47, 0.47, "reed", 9, (0.55, 0.5, 0.45))
    # The mats over them (seen from both sides), long poles along.
    n = 24
    vs, us = [], []
    ys = [Y0 + 0.1 + (Y1 - Y0 - 0.2) * j / 8 for j in range(9)]
    for y in ys:
        for k in range(n + 1):
            p = arc(math.pi * k / n, 0.1) + V((0, y, 0))
            vs.append(p + V((0, 0, 0.03 * math.sin(y * 4 + k))))
    fs, uv = [], []
    for j in range(8):
        for k in range(n):
            o = j * (n + 1) + k
            fs.append((o, o + 1, o + n + 2, o + n + 1))
            uv.append([(k * 0.35, j * 0.65), (k * 0.35 + 0.35, j * 0.65), (k * 0.35 + 0.35, j * 0.65 + 0.65), (k * 0.35, j * 0.65 + 0.65)])
    K.poly(vs, fs, "weave", uvs=uv, smooth=True)
    K.solids.append([tuple(arc(math.pi * k / 10) + V((0, y, -0.4 if k in (0, 10) else 0))) for k in range(11) for y in (Y0 + 0.1, Y1 - 0.1)])
    for k in (3, 6, 9, 12, 15, 18, 21):
        a = arc(math.pi * k / n, 0.17)
        K.beam(a + V((0, Y0 - 0.1, 0)), a + V((0, Y1 + 0.1, 0)), 0.1, 0.1, "log", 6, (0.9, 0.85, 0.7))
    # The front and the back: a wall of mats, four tall bundles, a lattice over the door.
    for y, s in ((Y0 + 0.12, -1), (Y1 - 0.12, 1)):
        pts = [arc(math.pi * k / 16, -0.02) + V((0, y, 0)) for k in range(17)]
        pts[0].z = pts[-1].z = -DEEP * 0.5
        K.poly(pts, [tuple(range(17))[::-1] if s < 0 else tuple(range(17))], "weave", (0.92, 0.92, 0.92))
        for x in (-1.75, -0.75, 0.75, 1.75):
            top = H * (1 - (abs(x) / X) ** 2.6) ** 0.45 + (0.9 if s < 0 else 0.0)
            K.beam((x, y + s * 0.12, -DEEP * 0.5), (x, y + s * 0.12, top), 0.36, 0.36, "thatch", 9)
            for z in (0.3, 0.9, 1.5, 2.1, 2.7, 3.3, 3.9, 4.5):
                if z < top:
                    K.beam((x, y + s * 0.12, z - 0.05), (x, y + s * 0.12, z + 0.05), 0.41, 0.41, "reed", 9, (0.55, 0.5, 0.45))
            if s < 0:                                                  # the plume on it
                for i in range(26):
                    a = R(0, 6.28)
                    q = V((x, y - 0.12, top - 0.05))
                    d = V((math.cos(a) * 0.35, math.sin(a) * 0.35, 1)).normalized()
                    t = V((-math.sin(a), math.cos(a), 0)) * 0.03
                    K.poly([q - t, q + t, q + d * R(0.4, 0.7)], [(0, 1, 2)], "straw", (R(0.9, 1.3),) * 3, normal=(d + V((0, 0, 1))).normalized())
        if s < 0:
            for i in range(12):
                z = 2.35 + i * 0.12
                K.beam((-1.5, y - 0.08, z), (1.5, y - 0.08, z), 0.035, 0.035, "reed", 5)
            for i in range(-6, 7):
                for e in (-1, 1):
                    K.beam((i * 0.24, y - 0.1, 2.35), (i * 0.24 + e * 0.55, y - 0.1, 3.7), 0.03, 0.03, "reed", 5) if abs(i * 0.24 + e * 0.55) < 1.6 else None
    F = Frame(K, V((-1.0, Y0 + 0.02, 0)), V((1, 0, 0)), V((0, -1, 0)), 2.0, "weave")
    K.poly([F.at(0.42, 0.1, 0), F.at(1.58, 0.1, 0), F.at(1.58, 0.1, 2.15), F.at(0.42, 0.1, 2.15)], [(0, 1, 2, 3)], "dark")
    for i in range(6):                                                # a curtain half drawn
        a, b = 0.42 + 0.1 * i, 0.42 + 0.1 * (i + 1)
        K.poly([F.at(a, 0.15 + 0.04 * (i % 2), 0.08), F.at(b, 0.15 + 0.04 * ((i + 1) % 2), 0.08), F.at(b, 0.15, 2.15), F.at(a, 0.15, 2.15)], [(0, 1, 2, 3)], "cloth", (RED, GOLD)[i // 2 % 2])
    K.beam((-1.0, Y0 - 0.08, 2.2), (1.0, Y0 - 0.08, 2.2), 0.14, 0.14, "log", 7)
    # A platform, jars, a fire place, a boat of reed leaning on the wall.
    K.block((-2.2, Y0 - 1.3, -DEEP), (2.2, Y0 + 0.2, -0.04), "mud")
    K.box((-2.0, Y0 - 1.2, -0.04), (2.0, Y0, 0.0), "weave", (0.85, 0.85, 0.85))
    K.steps(-0.8, 0.8, Y0 - 1.3, 4, "mud")
    K.amphora((1.35, Y0 - 0.55, 0), 0.9)
    K.amphora((1.8, Y0 - 0.45, 0), 0.75)
    for s_ in (0,):
        pts = [V((-3.35 + 0.2 * abs(t) ** 2 * 0, -1.9 + 3.6 * (t + 1) / 2, 0.15 + 1.1 * abs(t) ** 2.6)) for t in [k / 6 - 1 for k in range(13)]]
        for off, r in ((-0.17, 0.3), (0.17, 0.3)):
            for a, b, i in zip(pts, pts[1:], range(12)):
                w = lambda j: r * (0.35 + 0.65 * math.sin(math.pi * (j + 0.6) / 13.2))
                K.beam(a + V((off, 0, -0.35)), b + V((off, 0, -0.35)), w(i), w(i), "thatch", 8, (0.9, 0.9, 0.85), w(i + 1))
        for k in (2, 5, 7, 10):
            a = pts[k] + V((0, 0, -0.35))
            K.beam(a - V((0, 0.05, 0)), a + V((0, 0.05, 0)), 0.72, 0.36, "reed", 10, (0.55, 0.5, 0.45))
    K.solid((-3.7, -1.9, -0.6), (-3.0, 1.7, 0.5))
    return K


HOUSES = {f.__name__: f for f in (pylon, mudhouse, villa, stonehouse, granaries, reedhut, diginn, brickcot, matroof, digtent)}

build(HOUSES)
