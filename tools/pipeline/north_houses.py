"""The northern towns' houses (TownHouse), modelled from shapes in real size like med_houses.py's:

    blender -b -P tools/pipeline/north_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh north)

meadhall   the inn: a long hall of upright planks, its ridge bowed, dragons' heads, shields, snow
logcabin   logs under turf and snow, a porch, a chimney of fieldstone
loft       a storehouse on stones: a log room, a wider gallery floor over it, stairs outside
stonehut   low walls of boulders under turf, its door in the gable
roundhut   a round wall of fieldstone, a cone of thatch with snow on it
vikinghouse a steep dark plank house, crossed gable boards, its gable to the street
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from land_huts import snowhall, snowcot, snowhut        # (the villages')

W = lambda u, z, w=0.75, h=0.8, **o: Hole(u, z, w, h, "window", **{**dict(deep=0.1, sill=False, trim="timber", proud=0.16, tw=0.12), **o})
RED, CREAM, BLUE, OCHRE, BLACK = rgb(0.58, 0.16, 0.13), rgb(0.86, 0.80, 0.66), rgb(0.2, 0.34, 0.46), rgb(0.76, 0.54, 0.2), rgb(0.16, 0.15, 0.15)


def plankwalls(K, F, z0, z1, holes, step=0.26, post=1.9):
    """Upright planks with stout posts before them."""
    for n, w in F.items():
        K.clad(w, z0, z1, holes.get(n, ()), up=True, step=step, rag=0.0)
        m = max(2, round(w.len / post))
        for i in range(m + 1):
            u = w.len * i / m
            if any(abs(u - h.u) < h.w / 2 + 0.22 for h in holes.get(n, ())):
                continue
            K.beam(w.at(u, 0.05, z0 - 0.1), w.at(u, 0.05, z1), 0.26, 0.26, "log", 8, (0.72, 0.7, 0.68))
        for z in (z0 + 0.05, z1 - 0.12):
            for a, b in K._free(0, w.len, z, holes.get(n, ()), 0.1):
                K.beam(w.at(a, 0.07, z), w.at(b, 0.07, z), 0.16, 0.2)


def crossed(K, sf, x, ym, yo, sx=1, axis="x", ext=1.0, key="timber", dragon=0.0):
    """The gable's boards run on over the ridge and cross; or end in dragons' heads."""
    mk = K.mark()
    za, zb = sf(x, ym - yo), sf(x, ym)
    d = V((0, yo, zb - za)).normalized()
    for s in (-1, 1):
        a = V((x + 0.05 * s, ym, zb)) + V((0, d.y * s, d.z)) * -0.3
        b = V((x + 0.05 * s, ym, zb)) + V((0, d.y * s, d.z)) * ext
        K.beam(a, b, 0.08, 0.24, key, 0, (1, 1, 1), 0.05)
        if dragon:
            pass
    if axis == "y":
        K.turn(mk, 1)


def carved(K, x, y0, y1, z0, z1, key="timber", n=9):
    """Interlaced bands round a door: a plait of slats between two posts (front toward -y)."""
    for i in range(n):
        a, b = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
        for s in (-1, 1):
            c = R(0.9, 1.15)
            K.beam((x - 0.09 * s, y0, a), (x + 0.09 * s, y0, b), 0.04, 0.05, key, 0, (c * 1.25, c * 1.05, c * 0.8))


def meadhall():
    K = Kit()
    X, Y0, Y1 = 7.4, -3.3, 3.5
    D = Hole(X, 0, 1.7, 2.5, "door", 0.0, trim="timber", proud=0.2, tw=0.2, deep=0.05)
    ho = {"front": [W(2.2, 1.25), W(4.4, 1.25), D, W(10.4, 1.25), W(12.6, 1.25)], "back": [W(u, 1.3) for u in (2.5, 7.4, 12.3)], "left": [W(3.4, 1.35)], "right": [W(3.4, 1.35)]}
    F = K.body(-X, Y0, X, Y1, 0, 2.9, "timber", base=(0.35, 0.28, "field"), **ho)
    plankwalls(K, F, 0.25, 2.9, ho)
    top, sf = K.roof(-X, Y0, X, Y1, 2.9, 1.12, "shingle", 0.75, 0.9, flare=0.18, sag=-0.75, key="timber", snow=1.5, opts=({"row": 0.36, "wid": 0.3, "rag": 0.03}, {"row": 0.36, "wid": 0.3}))
    for x, s in ((-X, -1), (X, 1)):
        a, b = ((x, Y1), (x, Y0)) if s < 0 else ((x, Y0), (x, Y1))
        G = Frame(K, V((*a, 0)), (V((*b, 0)) - V((*a, 0))).normalized(), V((s, 0, 0)), Y1 - Y0, "timber")
        yy = (lambda u: Y1 - u) if s < 0 else (lambda u: Y0 + u)
        K.clad(G, 2.85, lambda u: sf(x, yy(u)) - 0.07, up=True, step=0.26)
        K.beam((x + s * 0.06, Y0, 2.95), (x + s * 0.06, Y1, 2.95), 0.2, 0.26)
        K.beam((x + s * 0.06, 0.1, 2.9), (x + s * 0.06, 0.1, sf(x, 0.1)), 0.2, 0.24)
        ex = x + s * 0.85
        K.dragon((ex - s * 0.1, 0.1, sf(ex, 0.1) + 0.12), (s, 0, 0), 1.25)
    # The porch: a steep gable on carved posts, dragons over it, a fire basket either side.
    py = Y0 - 2.3
    top2, sf2 = K.roof(-1.75, py, 1.75, Y0 + 1.6, 3.0, 1.35, "shingle", 0.45, 0.35, flare=0.12, axis="y", open_=("left", "right"), snow=1.0, walls=False, solid=True, rafters=False)
    K.wall((-1.75, py + 0.2), (1.75, py + 0.2), 3.0, 0, "timber", top=[(3.5 * (1 - i / 10), max(3.01, sf2(py, 1.75 - 3.5 * i / 10) - 0.06)) for i in range(11)])
    G = Frame(K, V((-1.75, py + 0.2, 0)), V((1, 0, 0)), V((0, -1, 0)), 3.5, "timber")
    K.clad(G, 3.0, lambda u: sf2(py, 1.75 - u) - 0.1, up=True, step=0.22, tone=(0.8, 1.1), col=(0.75, 0.7, 0.68))
    for i in range(7):                                                # a carved coil on it
        a = [(0.62 - 0.07 * i) * math.cos(1.1 * i), (0.62 - 0.07 * i) * math.sin(1.1 * i)]
        b = [(0.62 - 0.07 * (i + 1)) * math.cos(1.1 * (i + 1)), (0.62 - 0.07 * (i + 1)) * math.sin(1.1 * (i + 1))]
        K.beam((a[0], py + 0.13, 3.95 + a[1]), (b[0], py + 0.13, 3.95 + b[1]), 0.07, 0.1, "bone", 0, (0.75, 0.5, 0.25))
    K.dragon((0, py - 0.1, sf2(py - 0.3, 0) + 0.15), (0, -1, 0), 1.1)
    for s in (-1, 1):
        for y in (py + 0.2, Y0 - 0.15):
            K.beam((s * 1.6, y, 0), (s * 1.6, y, 3.05), 0.3, 0.3, "log", 8, (0.75, 0.7, 0.66))
            K.lathe((s * 1.6, y, 0), [(0.24, 0), (0.24, 0.12), (0.17, 0.2)], "field", 8)
            K.lathe((s * 1.6, y, 2.45), [(0.15, 0), (0.24, 0.1), (0.24, 0.16), (0.15, 0.26)], "timber", 8)
            K.solid((s * 1.6 - 0.16, y - 0.16, -0.5), (s * 1.6 + 0.16, y + 0.16, 3))
        carved(K, s * 1.6, py + 0.03, 0, 0.25, 2.4)
        K.beam((s * 1.6, py + 0.1, 3.02), (s * 1.6, Y0, 3.02), 0.18, 0.2)
        K.beam((s * 1.6, py + 0.2, 2.3), (s * 0.7, py + 0.2, 3.0), 0.12, 0.16)
    K.beam((-1.75, py + 0.2, 3.02), (1.75, py + 0.2, 3.02), 0.2, 0.24)
    K.block((-1.95, py - 0.05, -DEEP), (1.95, Y0, -0.05), "field")
    for i in range(12):
        c = R(0.8, 1.1)
        K.beam((-1.9 + 3.8 * (i + 0.5) / 12, py - 0.08, -0.03), (-1.9 + 3.8 * (i + 0.5) / 12, Y0, -0.03), 0.3, 0.07, "board", 0, (c, c, c))
    K.steps(-1.3, 1.3, py - 0.05, 4, "field")
    K.lantern((0, py + 1.0, 2.75))
    # Shields between the windows, a wood pile, barrels, benches.
    for x, c in ((-6.3, (RED, CREAM)), (-4.1, (BLUE, CREAM)), (-2.35, (OCHRE, BLACK)), (2.35, (RED, BLACK)), (4.1, (CREAM, BLUE)), (6.3, (OCHRE, RED))):
        K.shield((x, Y0 - 0.16, 1.65), 0.42, c)
    K.bench(-4.1, Y0 - 0.75, 1.8)
    K.barrel((5.4, Y0 - 0.75, -0.42), 0.34, 0.9)
    K.barrel((6.15, Y0 - 0.7, -0.42), 0.3, 0.8)
    K.woodpile(2.6, 4.7, Y0 - 0.65, -0.42, 5)
    # The smoke's little roof on the ridge.
    zt = sf(-2.6, 0.1)
    for x in (-3.1, -2.1):
        for y in (-0.25, 0.45):
            K.beam((x, y, zt - 0.6), (x, y, zt + 0.65), 0.1, 0.1)
    K.roof(-3.15, -0.35, -2.05, 0.55, zt + 0.6, 0.9, "shingle", 0.22, 0.2, key="timber", snow=0.2, rafters=False, solid=False)
    K.drip((-7.5, Y0 - 0.85, sf(-7, Y0 - 0.7) - 0.02), (-2.3, Y0 - 0.85, sf(-3, Y0 - 0.7) - 0.02), 20)
    K.drip((2.3, Y0 - 0.85, sf(3, Y0 - 0.7) - 0.02), (7.5, Y0 - 0.85, sf(7, Y0 - 0.7) - 0.02), 20)
    return K


def logcabin():
    K = Kit()
    X, Y0, Y1 = 4.2, -2.7, 2.9
    D = Hole(4.9, 0, 1.15, 2.1, "door", 0.0, trim="timber", proud=0.17, tw=0.14, deep=0.05)
    K.logs(-X, Y0, X, Y1, 0.05, 2.75, front=[W(1.9, 1.05, 0.95, 0.9, shutters=False), D, W(7.0, 1.05, 0.85, 0.9)], back=[W(2.3, 1.1), W(6.0, 1.1)], left=[W(2.8, 1.1)], right=[], base=(0.1, 0.05, "field"))
    top, sf = K.roof(-X, Y0, X, Y1, 2.85, 0.72, "turf", 0.65, 0.6, sag=0.08, key="timber", opts=({"tall": 1.1}, {}))
    # Logs up the gables, snow lying on part of the turf.
    for x in (-X, X):
        s = 1 if x > 0 else -1
        for k in range(9):
            z = 2.9 + 0.29 * k
            e = Y0
            while sf(x, e) - 0.2 < z + 0.1 and e < 0.1:
                e += 0.05
            if 0.1 - e > 0.25:
                c = R(0.8, 1.1)
                K.beam((x - s * 0.05, e, z), (x - s * 0.05, Y0 + Y1 - e, z), 0.31, 0.31, "log", 8, (c, c, c * 0.95))
    P = lambda u, s: V((-4.8 + u, Y1 + 0.65 - s, sf(-4.8 + u, Y1 + 0.65 - s) + 0.2)) if False else V((4.75 - u, 3.5 - s * 0.81, sf(4.75 - u, 3.5 - s * 0.81) + 0.2))
    K.cover(P, 9.5, 4.2, "snow", wavy=1.4)
    P2 = lambda u, s: V((-4.75 + u, -1.7 + s * 0.81, sf(-4.75 + u, -1.7 + s * 0.81) + 0.2))
    K.cover(P2, 9.5, 2.3, "snow", wavy=0.9)
    K.snowcap(sf, -4.75, 4.75, 0.1, 0.2)
    for y_, s in ((Y0 - 0.62, -1), (Y1 + 0.62, 1)):                  # the log that holds the turf
        K.beam((-X - 0.7, y_, sf(0, y_) + 0.12), (X + 0.7, y_, sf(0, y_) + 0.12), 0.2, 0.2, "log", 8, (0.8, 0.8, 0.78))
    for x in (-X - 0.55, X + 0.55):
        crossed(K, sf, x, 0.1, 1.0, ext=0.7)
    # The porch along the front.
    K.porch(-0.6, 3.9, Y0 - 0.2, Y0 - 1.9, 2.6, 2.15, "shingle", 3, 0.0, w=0.2, snow=0.35)
    K.steps(0.25, 1.35, Y0 - 1.78, 3, "field")
    K.bench(2.9, Y0 - 0.65, 1.3)
    K.lantern((1.55, Y0 - 0.55, 1.95))
    K.box((X + 0.2, 0.3, -DEEP), (X + 1.0, 1.9, 2.2), "field")
    K.poly([(X + 0.2, 0.3, 2.2), (X + 1.0, 0.3, 2.2), (X + 1.0, 1.9, 2.2), (X + 0.2, 1.9, 2.2), (X + 0.2, 0.7, 3.0), (X + 0.95, 0.7, 3.0), (X + 0.95, 1.5, 3.0), (X + 0.2, 1.5, 3.0)], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], "field")
    K.stack(X + 0.56, 1.1, 2.95, 6.0, "field", 0.4, 0, cap="field")
    K.solid((X, 0.3, -DEEP), (X + 1.0, 1.9, 5))
    K.woodpile(-4.0, -1.0, Y0 - 0.5, -0.42, 6)
    for s in (-1, 1):                                                 # antlers over the door
        p = [V((0.7 + s * 0.03, Y0 - 0.35, 2.32)), V((0.7 + s * 0.2, Y0 - 0.45, 2.42)), V((0.7 + s * 0.35, Y0 - 0.5, 2.62))]
        for a, b in zip(p, p[1:]):
            K.beam(a, b, 0.04, 0.04, "bone", 5)
    return K


def loft():
    K = Kit()
    X, Y = 2.6, 2.3
    z = 0.75
    for sx in (-1, 1):                                                # it stands on stones and posts
        for sy in (-1, 1):
            K.lathe((sx * (X - 0.2), sy * (Y - 0.2), 0), [(0.42, -DEEP), (0.38, 0.05), (0.3, 0.18), (0.001, 0.18)], "field", 9)
            K.beam((sx * (X - 0.2), sy * (Y - 0.2), 0.1), (sx * (X - 0.2), sy * (Y - 0.2), z), 0.24, 0.24, "log", 8, w2=0.34)
            K.solid((sx * (X - 0.2) - 0.35, sy * (Y - 0.2) - 0.35, -DEEP), (sx * (X - 0.2) + 0.35, sy * (Y - 0.2) + 0.35, z))
    K.box((-X + 0.3, -Y + 0.3, -DEEP), (X - 0.3, Y - 0.3, 0.3), "field", (0.5, 0.5, 0.5))
    D = Hole(3.4, z + 0.05, 1.05, 1.95, "door", 0.0, trim="timber", proud=0.17, tw=0.14, deep=0.05)
    K.logs(-X, -Y, X, Y, z, z + 2.5, front=[D], left=[W(2.3, z + 1.1, 0.5, 0.5)], right=[W(2.3, z + 1.1, 0.5, 0.5)], ext=0.3)
    # The gallery floor.
    z2 = z + 2.62
    o = 0.85
    gx, gy = X + o, Y + o
    for i in range(7):
        x = -gx + 0.15 + (2 * gx - 0.3) * i / 6
        K.beam((x, -gy, z2 - 0.06), (x, gy, z2 - 0.06), 0.2, 0.22)
    for i in range(24):
        c = R(0.75, 1.1)
        K.beam((-gx - 0.05, -gy + 2 * gy * (i + 0.5) / 24, z2 + 0.08), (gx + 0.05, -gy + 2 * gy * (i + 0.5) / 24, z2 + 0.08), 2 * gy / 24 - 0.01, 0.08, "board", 0, (c, c, c))
    K.solid((-gx, -gy, z2 - 0.15), (gx, gy, z2 + 0.12))
    h = 2.35
    D2 = Hole(1.5, z2 + 0.12, 0.95, 1.85, "door", 0.0, trim="timber", proud=0.1, tw=0.12, deep=0.05)
    hs = {"front": [D2, W(3.7, z2 + 0.95, 0.7, 0.8, proud=0.1)], "right": [W(2.3, z2 + 0.95, 0.7, 0.8, proud=0.1)], "left": [W(2.3, z2 + 0.95, 0.7, 0.8, proud=0.1)], "back": []}
    F = K.body(-X, -Y, X, Y, z2 + 0.1, z2 + h, "timber", **hs)
    for n, w in F.items():
        K.clad(w, z2 + 0.12, z2 + h, hs[n], up=True, step=0.24)
    # The gallery's posts, its parapet of boards with cut hearts (just round holes), round arches.
    for n, a, b, d in (("front", V((-gx, -gy, 0)), V((gx, -gy, 0)), V((0, -1, 0))), ("left", V((-gx, gy, 0)), V((-gx, -gy, 0)), V((-1, 0, 0))), ("right", V((gx, -gy, 0)), V((gx, gy, 0)), V((1, 0, 0))), ("back", V((gx, gy, 0)), V((-gx, gy, 0)), V((0, 1, 0)))):
        t = (b - a).normalized()
        G = Frame(K, a, t, d, (b - a).length, "timber")
        gap = [Hole(G.len - 0.75, z2, 1.1, 2.4, "open")] if n == "right" else []
        K.clad(G, z2 + 0.12, z2 + 1.0, gap, up=True, step=0.2, col=(1.15, 1.0, 0.9))
        W2 = Frame(K, b, -t, -d, G.len, "timber")
        K.clad(W2, z2 + 0.12, z2 + 1.0, [Hole(0.75, z2, 1.1, 2.4, "open")] if n == "right" else [], up=True, step=0.2)
        for q in K._free(0, G.len, z2 + 1.0, gap):
            K.beam(G.at(q[0], 0, z2 + 1.02), G.at(q[1], 0, z2 + 1.02), 0.16, 0.1)
            p0, p1 = G.at(q[0], -0.06, z2), G.at(q[1], 0.06, z2 + 1.05)
            K.solid([min(i, j) for i, j in zip(p0, p1)], [max(i, j) for i, j in zip(p0, p1)])
        m = 4
        for i in range(m):
            u0, u1 = G.len * i / m, G.len * (i + 1) / m
            K.beam(G.at(u0, 0, z2), G.at(u0, 0, z2 + h), 0.2, 0.2, "log", 8, (0.85, 0.8, 0.75))
            if gap and i == m - 1:
                continue
            q = [G.at(u0 + (u1 - u0) * k / 8, 0, z2 + h - 0.1 - 0.42 * abs(k / 4 - 1) ** 2.2) for k in range(9)]
            K.slab(q, 0.09, 0.16, "timber")
        K.beam(G.at(0, 0, z2 + h), G.at(G.len, 0, z2 + h), 0.2, 0.2)
    top, sf = K.roof(-gx, -gy, gx, gy, z2 + h + 0.05, 1.05, "shingle", 0.5, 0.55, flare=0.15, sag=0.08, key="timber", snow=1.5)
    for x, s in ((-gx, -1), (gx, 1)):
        G = Frame(K, V((x, -gy * s, 0)), V((0, s, 0)), V((s, 0, 0)), 2 * gy, "timber")
        K.clad(G, z2 + h, lambda u: sf(x, u - gy) - 0.07, up=True, step=0.24)
        crossed(K, sf, x + s * 0.5, 0, 1.0, ext=0.8)
    # Stairs up the right side to the gallery (its opening is at the back right corner).
    m, rise, run = 15, (z2 + 0.12 + 0.5) / 15, 0.29
    y1 = gy - 1.35
    for k in range(m):
        zt = z2 + 0.12 - rise * (k + 1)
        y = y1 - run * k
        K.beam((gx + 0.12, y - run / 2, zt), (gx + 1.1, y - run / 2, zt), run + 0.05, 0.08, "board")
    K.box((gx + 0.05, y1, z2 + 0.03), (gx + 1.15, gy - 0.2, z2 + 0.12), "board")
    K.solid((gx, y1, z2 - 0.1), (gx + 1.15, gy - 0.2, z2 + 0.12))
    ye, ze = y1 - run * m, z2 + 0.12 - rise * m
    for x in (gx + 0.1, gx + 1.12):
        K.beam((x, ye - 0.05, ze - 0.05), (x, y1, z2 + 0.02), 0.08, 0.28)
    K.solids.append([(x, *q) for x in (gx + 0.05, gx + 1.15) for q in ((ye, ze), (y1, z2 + 0.12), (y1, z2 - 0.1), (ye, ze - 0.4))])
    K.beam((gx + 1.12, ye, ze + 0.95), (gx + 1.12, y1, z2 + 1.05), 0.08, 0.1)
    K.beam((gx + 1.12, y1, z2 + 1.05), (gx + 1.12, gy - 0.2, z2 + 1.05), 0.08, 0.1)
    K.beam((gx + 0.05, gy - 0.22, z2 + 1.05), (gx + 1.12, gy - 0.22, z2 + 1.05), 0.08, 0.1)
    for y, z_, l in ((ye, ze - 0.3, 1.25), (y1, -DEEP, z2 + 1.05 + DEEP), (gy - 0.22, -DEEP, z2 + 1.05 + DEEP)):
        K.beam((gx + 1.12, y, z_), (gx + 1.12, y, z_ + l), 0.14, 0.14, "log", 8)
    # Steps to the lower door, sacks and barrels under the gallery.
    for k in range(3):
        K.beam((0.15, -Y - 0.45 - 0.3 * k, 0.55 - 0.27 * k), (1.45, -Y - 0.45 - 0.3 * k, 0.55 - 0.27 * k), 0.34, 0.2, "log", 0)
    K.solids.append([(x, *q) for x in (0.15, 1.45) for q in ((-Y, z), (-Y - 0.3, 0.68), (-Y - 1.3, -0.2), (-Y - 1.3, -DEEP), (-Y, -DEEP))])
    K.barrel((-1.7, -Y - 0.5, -0.42), 0.32, 0.9)
    K.barrel((-0.95, -Y - 0.45, -0.42), 0.28, 0.75)
    K.shield((-1.5, -Y - 0.05, z + 1.5), 0.36, (RED, CREAM))
    K.shift(-0.5)
    return K


def stonehut():
    K = Kit()
    X, Y0, Y1 = 3.1, -3.4, 3.6
    D = Hole(X, 0, 1.2, 1.74, "door", 0.0, trim="timber", proud=0.12, tw=0.16, deep=0.3)      # (lower than the wall: a taller one isn't cut out)
    mk = K.mark()
    K.body(-X, Y0, X, Y1, 0, 1.9, "field", front=[D], left=[Hole(4.0, 0.9, 0.55, 0.5, deep=0.35, trim="timber", tw=0.1)], right=[Hole(3.0, 0.9, 0.55, 0.5, deep=0.35, trim="timber", tw=0.1)], base=(0.25, 0.1, "field"))
    K.batter(mk, 0, 0.1, 0.03)
    top, sf = K.roof(-X, Y0, X, Y1, 1.85, 0.85, "turf", 0.6, 0.35, flare=-0.22, sag=0.14, key="field", holes=((Hole(X, 2.75, 0.5, 0.5, deep=0.25, trim="timber", tw=0.1, sill=False),), ()), axis="y", verge="timber", opts=({"tall": 1.2}, {"tall": 1.2}))
    P = lambda u, s: V((3.55 - s * 0.76, -3.6 + u, sf(-3.6 + u, -(3.55 - s * 0.76)) + 0.34))
    K.cover(P, 7.4, 4.55, "snow", wavy=2.0)
    P2 = lambda u, s: V((-3.0 + s * 0.76, 3.8 - u, sf(3.8 - u, 3.0 - s * 0.76) + 0.34))
    K.cover(P2, 7.4, 3.9, "snow", wavy=1.6)
    K.snowcap(sf, -3.6, 3.8, 0.0, 0.34, axis="y")
    crossed(K, sf, Y0 - 0.3, 0, 1.0, axis="y", ext=0.75)
    # Boulders against the walls, a stone path, the smoke hole's collar.
    for i in range(26):
        a = R(0, math.tau)
        x, y = max(-X - 0.35, min(X + 0.35, 5 * math.cos(a))), 0.1 + max(-3.75, min(3.75, 5.5 * math.sin(a)))
        if abs(x) < 1.2 and y < 0:
            continue
        r = R(0.22, 0.46)
        K.ball((x, y, -0.35 + r * 0.4), r, "field", (R(0.8, 1.05),) * 3, 9, 6, (R(0.9, 1.3), R(0.8, 1.2), R(0.6, 0.9)))
    K.stack(0.9, 1.4, 3.0, 5.2, "field", 0.36, 0, cap="field")
    K.stoop(-0.8, 0.8, Y0 - 0.1, 4, "field", land=0.5)
    for s in (-1, 1):
        K.beam((s * 0.95, Y0 - 0.75, -0.7), (s * 0.95, Y0 - 0.75, 2.05), 0.2, 0.2, "log", 8)
        K.beam((s * 0.95, Y0 - 0.95, 2.1), (s * 0.95, Y0 + 0.1, 2.1), 0.16, 0.16)
        K.solid((s * 0.95 - 0.1, Y0 - 0.85, -0.7), (s * 0.95 + 0.1, Y0 - 0.65, 2.1))
    K.lean(-1.05, 1.05, Y0 + 0.1, Y0 - 1.05, 2.45, 2.1, "plank", 0.15, snow=0.2)
    K.woodpile(-3.0, -1.5, Y0 - 0.45, -0.42, 5)
    for i in range(3):                                                # dried fish on a rack
        x = 1.75 + 0.42 * i
        K.lathe((x, Y0 - 0.6, 0.75), [(0.1, 0), (0.02, 0.08), (0.075, 0.25), (0.08, 0.38), (0.03, 0.55)], "bone", 6, (0.8, 0.75, 0.7))
    K.beam((1.4, Y0 - 0.6, 1.32), (2.95, Y0 - 0.6, 1.32), 0.07, 0.07, "log", 6)
    for x in (1.45, 2.9):
        K.beam((x, Y0 - 0.6, -0.8), (x, Y0 - 0.6, 1.4), 0.1, 0.1, "log", 6)
    return K


def roundhut():
    K = Kit()
    r = 3.5
    K.lathe((0, 0, 0), [(r + 0.25, -DEEP), (r + 0.2, 0.0), (r + 0.14, 0.12), (r + 0.06, 0.8), (r, 1.4), (r - 0.05, 2.35)], "field", 40)
    K.lathe((0, 0, 0), [(0.001, 2.3), (r, 2.3)][::-1], "timber", 24)
    K.solids.append([(r * math.cos(math.tau * i / 12), r * math.sin(math.tau * i / 12), z) for i in range(12) for z in (-DEEP, 2.3)])
    K.cone(0, 0, r + 0.75, 1.95, 3.9, "thatch", 0.34, 40)
    m = K.mark()
    K.cone(0, 0, 2.6, 3.42, 2.5, "snow", 0.42, 40)
    K.bend(m, lambda p: p + V((0, 0, -0.32 * (0.5 + 0.5 * math.sin(math.atan2(p.y, p.x) * 3 + 1) + 0.4 * math.sin(math.atan2(p.y, p.x) * 7)) * max(0, (3.9 - p.z)))) if p.z < 3.9 else p)
    K.solids.pop()
    for i in range(12):                                               # poles out of the crown, tied
        a = math.tau * i / 12
        K.beam((0.25 * math.cos(a), 0.25 * math.sin(a), 5.7), (-0.35 * math.cos(a + 0.3), -0.35 * math.sin(a + 0.3), 6.95 + R(-0.2, 0.2)), 0.08, 0.08, "log", 6)
    K.lathe((0, 0, 6.05), [(0.24, 0), (0.28, 0.06), (0.26, 0.14)], "reed", 10)
    # The doorway stands out of the round wall under its own little gable.
    D = Hole(1.15, 0, 1.15, 2.05, "door", 0.0, trim="timber", proud=0.1, tw=0.16, deep=0.15)
    K.body(-1.15, -r - 0.9, 1.15, -r + 0.8, 0, 2.25, "field", front=[D], base=(0.1, 0.05, "field"))
    top, sf = K.roof(-1.15, -r - 0.9, 1.15, -1.2, 2.25, 1.05, "thatch", 0.35, 0.3, key="timber", axis="y", open_=("right",), rafters=False, opts=({"thick": 0.22}, {"thick": 0.22}))
    crossed(K, sf, -r - 1.15, 0, 0.8, axis="y", ext=0.65)
    for a in (-0.75, 0.75, 2.3, 4.0):                                # small windows round it, framed in wood
        a = -math.pi / 2 + a
        d = V((math.cos(a), math.sin(a), 0))
        t = V((-d.y, d.x, 0))
        F = Frame(K, d * (r + 0.0) - t * 0.4, t, d, 0.8, "timber")
        K.poly([F.at(0.08, 0.1, 1.0), F.at(0.72, 0.1, 1.0), F.at(0.72, 0.1, 1.6), F.at(0.08, 0.1, 1.6)], [(0, 1, 2, 3)], "glass")
        for u0, z0, u1, z1 in ((0, 0.97, 0.8, 0.97), (0, 1.63, 0.8, 1.63), (0.05, 0.95, 0.05, 1.65), (0.75, 0.95, 0.75, 1.65), (0.4, 1.0, 0.4, 1.6), (0.08, 1.3, 0.72, 1.3)):
            w = 0.05 if (u0, z0) in ((0.4, 1.0), (0.08, 1.3)) else 0.12
            K.beam(F.at(u0, 0.1, z0), F.at(u1, 0.1, z1), w, w)
    K.stoop(-0.75, 0.75, -r - 1.0, 4, "field", land=0.45)
    K.woodpile(1.5, 3.2, -r - 0.1, -0.42, 5)
    K.barrel((-1.85, -r - 0.2, -0.42), 0.32, 0.9)
    K.shield((-0.95, -r - 0.95, 1.35), 0.3, (BLUE, CREAM)) if False else None
    K.shield((0, -r - 0.98, 2.78), 0.32, (RED, CREAM))
    return K


def vikinghouse():
    K = Kit()
    X, Y0, Y1 = 3.1, -3.9, 4.0
    D = Hole(X, 0, 1.3, 2.2, "door", 0.0, trim="timber", proud=0.18, tw=0.18, deep=0.05)
    ho = {"front": [D], "back": [W(X, 1.2)], "left": [W(2.6, 1.2), W(5.4, 1.2)], "right": [W(2.6, 1.2), W(5.4, 1.2)]}
    F = K.body(-X, Y0, X, Y1, 0, 2.5, "timber", base=(0.3, 0.25, "field"), **ho)
    plankwalls(K, F, 0.22, 2.5, ho, post=2.0)
    g = W(X, 3.5, 0.75, 0.9, proud=0.1)
    top, sf = K.roof(-X, Y0, X, Y1, 2.5, 1.5, "shingle", 0.75, 0.95, flare=0.3, sag=0.35, key="timber", axis="y", holes=((g,), ()), snow=2.6, opts=({"row": 0.34, "wid": 0.28, "rag": 0.03}, {"row": 0.34, "wid": 0.28, "rag": 0.03}))
    for y, s in ((Y0, -1), (Y1, 1)):
        G = Frame(K, V((X * s, y, 0)), V((-s, 0, 0)), V((0, s, 0)), 2 * X, "timber")
        K.clad(G, 2.45, lambda u: sf(y, u - X) - 0.08, [g] if s < 0 else (), up=True, step=0.25)
        K.beam((-X, y + s * 0.07, 2.5), (X, y + s * 0.07, 2.5), 0.2, 0.26)
        crossed(K, sf, y + s * 0.9, 0, 1.0, axis="y", ext=1.15)
    for s in (-1, 1):                                                 # raking posts outside the walls, as at Trelleborg
        for i in range(5):
            y = Y0 + 0.4 + (Y1 - Y0 - 0.8) * i / 4
            K.beam((s * (X + 1.05), y, -DEEP), (s * (X + 0.2), y, 2.3), 0.2, 0.2, "log", 8, (0.75, 0.72, 0.7))
    # The gable's front room: a porch of carved posts.
    for s in (-1, 1):
        K.beam((s * 1.15, Y0 - 0.75, -0.3), (s * 1.15, Y0 - 0.75, 3.1), 0.26, 0.26, "log", 8, (0.8, 0.75, 0.7))
        K.solid((s * 1.15 - 0.13, Y0 - 0.88, -0.5), (s * 1.15 + 0.13, Y0 - 0.62, 3))
        carved(K, s * 1.15, Y0 - 0.9, 0, 0.1, 2.5)
        K.shield((s * 2.05, Y0 - 0.12, 1.55), 0.4, (BLACK, RED) if s < 0 else (OCHRE, BLACK))
    K.beam((-1.5, Y0 - 0.75, 3.05), (1.5, Y0 - 0.75, 3.05), 0.2, 0.26)
    K.block((-1.45, Y0 - 1.0, -DEEP), (1.45, Y0, -0.02), "field")
    K.steps(-1.0, 1.0, Y0 - 1.0, 4, "field")
    K.barrel((2.6, Y0 - 0.55, -0.42), 0.3, 0.85)
    K.crate(-2.55, Y0 - 0.55, -0.42, 0.6, 0.2)
    K.stack(1.0, 1.6, 4.0, 7.6, "field", 0.38, 0, cap="field")
    K.skull((0, Y0 - 0.2, 5.0), 0.55, horns=1.0)
    return K


HOUSES = {f.__name__: f for f in (meadhall, logcabin, loft, stonehut, roundhut, vikinghouse, snowhall, snowcot, snowhut)}

build(HOUSES)
