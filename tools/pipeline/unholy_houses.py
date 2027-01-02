"""The unholy lands' towns' houses (TownHouse), modelled from shapes in real size like med_houses.py's:

    blender -b -P tools/pipeline/unholy_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh unholy)

gothicinn  dark timber over dark stone, steep hanging roofs of slate, a turret with a spire
crooked    narrow, each floor standing out further, leaning
chapel     dark ashlar, buttresses, lancets, a tower with a spire
manor      two wings and a middle gable, iron cresting, tall chimneys
darkhouse  boards gone black, a sagging porch, a tower room
gables     a low stone floor under three knife-steep gables
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from land_huts import darkinn, blackcot, boghut, wryhut, wedgehut        # (the villages')

W = lambda u, z, w=0.8, h=1.35, **o: Hole(u, z, w, h, "window", **{**dict(arch=0.5, pointed=True, deep=0.12, lead=True, sill=False, trim="timber", tw=0.1), **o})
SW = lambda u, z, w=0.85, h=1.45, **o: Hole(u, z, w, h, "window", **{**dict(arch=0.6, pointed=True, deep=0.25, lead=True, trim="stone", tw=0.14), **o})
SD = lambda u, w=1.3, h=2.5, **o: Hole(u, 0, w, h, "door", **{**dict(arch=0.8, pointed=True, trim="stone", tw=0.24), **o})
SL = {"row": 0.34, "wid": 0.29, "rag": 0.02, "tone": (0.62, 1.15), "round": True}


def turret(K, cx, cy, r, z0, z1, h, key="wall", n=8, corbel=True, flare=0.35):
    """An eight-sided oriel with a spire."""
    a0 = math.pi / n
    R0 = r / math.cos(a0)
    P = [(cx + R0 * math.cos(a0 + math.tau * i / n), cy + R0 * math.sin(a0 + math.tau * i / n)) for i in range(n)]
    for i in range(n):
        a, b = P[i], P[(i + 1) % n]
        ln = math.dist(a, b)
        ho = [Hole(ln / 2, z0 + 0.75, ln - 0.42, z1 - z0 - 1.05, "window", 0.35, pointed=True, deep=0.08, lead=True, sill=False)]
        F = K.wall(a, b, z0, z1, key, ho)
        for u in (0.0, ln):
            K.beam(F.at(u, 0.0, z0), F.at(u, 0.0, z1), 0.16, 0.16, "timber", 6)
        for z in (z0 + 0.08, z0 + 0.66, z1 - 0.1):
            K.beam(F.at(0, 0.02, z), F.at(ln, 0.02, z), 0.12, 0.16)
    if corbel:
        K.lathe((cx, cy, z0), [(0.001, -1.35), (0.16, -1.3), (0.2, -1.05), (r * 0.55, -0.55), (r * 0.98, -0.1), (r * 1.08, 0.0)], "timber", n, a0=a0, a1=a0 + math.tau, smooth=False)
    K.solids.append([(x, y, z) for x, y in P for z in (z0 - 0.4, z1)])
    K.spire(cx, cy, r + 0.32, z1 - 0.05, h, "slate", n, flare=flare, **SL)


def gothicinn():
    K = Kit()
    K.roofing = {"slate": SL}
    X, Y0, Y1 = 6.3, -3.2, 3.8
    K.body(-X, Y0, X, Y1, 0, 3.1, "field", front=[SW(1.9, 0.9), SD(5.0, 1.5, 2.6)], back=[SW(u, 1.0) for u in (2, 6.3, 10.6)], left=[SW(2.2, 1.0), SW(5, 1.0)], right=[SW(2.2, 1.0), SW(5, 1.0)], base=(0.14, 0.35, "field"))
    quoins(K, -X, Y0, X, Y1, 0.35, 3.0)
    o = 0.42
    jetty(K, -X, Y0, X, Y1, 3.12, o, ("front", "back"))
    ux, uy0, uy1 = X + 0.1, Y0 - o, Y1 + o
    K.box((-ux, uy0, 3.09), (ux, uy1, 3.36), "timber")
    storey(K, -ux, uy0, ux, uy1, 3.3, 6.2, front=[W(1.5, 4.1), W(2.6, 4.1), W(5.1, 4.1), W(6.2, 4.1)], back=[W(u, 4.1) for u in (2, 5, 8, 11)], left=[W(2.4, 4.1), W(5.4, 4.1)], right=[W(2.4, 4.1), W(5.4, 4.1)], brace="x", gap=1.0)
    g = lambda u: W(u, 7.0, 0.85, 1.4)
    top, sf = K.roof(-ux, uy0, ux, uy1, 6.2, 1.55, "slate", 0.55, 0.45, flare=0.75, sag=0.45, holes=((g(3.92),), (g(3.92),)))
    for x, s in ((-ux, -1), (ux, 1)):
        K.gable_frame(x, uy0, uy1, 6.2, sf, s, [g(3.92)], posts=6)
    K.cresting((-4.2, 0.3, sf(-4.2, 0.3) + 0.05), (1.5, 0.3, sf(1.5, 0.3) + 0.05), 0.5)
    # The tall gable to the street, three floors on brackets.
    x0, x1, y = 1.7, 5.7, -4.8
    K.body(x0, y, x1, Y0, 0, 3.1, "field", front=[SW(1.2, 0.9, 0.95, 1.6), SW(2.8, 0.9, 0.95, 1.6)], left=[SW(0.8, 0.95, 0.6, 1.35)], right=[SW(0.8, 0.95, 0.6, 1.35)], base=(0.14, 0.35, "field"))
    quoins(K, x0, y, x1, Y0 + 0.5, 0.35, 3.0)
    a0, a1, yy, z = x0, x1, y, 3.1
    for i in range(2):
        jetty(K, a0, yy, a1, Y0, z + 0.02, 0.36, ("front",))
        yy -= 0.36
        a0, a1 = a0 - 0.12, a1 + 0.12
        K.box((a0, yy, z - 0.01), (a1, uy0 if i == 0 else 0.5, z + 0.26), "timber")
        ww = a1 - a0
        fh = [W(ww / 2 + d, z + 0.95, 0.8, 1.35) for d in ((-1.25, 0, 1.25) if i == 0 else (-0.62, 0.62))]
        F = K.body(a0, yy, a1, uy0 if i == 0 else 0.6, z + 0.2, z + 2.8, "wall", front=fh)
        for n in ("front", "left", "right"):
            K.frame(F[n], z + 0.2, z + 2.8, fh if n == "front" else (), brace="x" if i == 0 else "k", gap=1.0)
        for s, xx in ((-1, a0 + 0.2), (1, a1 - 0.2)):
            K.beam((xx, yy + 0.4, z - 0.7), (xx, yy + 0.05, z - 0.02), 0.16, 0.18)
        z += 2.7
    gg = W((a1 - a0) / 2, z + 1.0, 0.85, 1.6)
    top2, sf2 = K.roof(a0, yy, a1, 1.2, z + 0.1, 2.0, "slate", 0.4, 0.55, flare=0.62, sag=0.1, holes=((gg,), ()), open_=("right",), axis="y")
    K.gable_frame(yy, -a1, -a0, z + 0.1, sf2, -1, [gg], axis="y", posts=5)
    fz = sf2(yy - 0.5, -(a0 + a1) / 2)
    K.lathe(((a0 + a1) / 2, yy - 0.5, fz), [(0.07, -0.2), (0.05, 0.2), (0.12, 0.32), (0.04, 0.44), (0.02, 0.8), (0.001, 1.3)], "iron", 8)
    turret(K, -X - 0.05, Y0 - 0.35, 1.15, 3.6, 6.5, 4.6)
    # The porch under a hanging gable, lanterns, a crow's perch of a sign, barrels.
    px0, px1, py = -2.6, 0.2, Y0 - 1.9
    K.roof(px0, py, px1, Y0 + 0.1, 2.9, 1.5, "slate", 0.32, 0.3, flare=0.3, open_=("left", "right"), axis="y", walls=False, rafters=False)
    for x in (px0 + 0.12, px1 - 0.12):
        K.beam((x, py + 0.1, 0), (x, py + 0.1, 2.85), 0.2, 0.2, "timber", 6)
        K.beam((x, py - 0.05, 2.85), (x, Y0, 2.85), 0.16, 0.2)
        K.solid((x - 0.1, py, -0.5), (x + 0.1, py + 0.2, 2.8))
    m = (px0 + px1) / 2
    K.beam((px0, py + 0.1, 2.85), (px1, py + 0.1, 2.85), 0.18, 0.22)
    for s in (-1, 1):                                                 # a pointed arch of curved braces
        q = [V((m + s * (1.28 - 1.25 * math.sin(math.pi / 2 * k / 6) ** 1.6), py + 0.1, 1.7 + 2.0 * (k / 6) ** 0.8 * 0.95)) for k in range(7)]
        K.slab(q, 0.1, 0.17, "timber")
    K.block((px0 - 0.15, py - 0.1, -DEEP), (px1 + 0.15, Y0, -0.04), "field")
    K.box((px0 - 0.2, py - 0.15, -0.1), (px1 + 0.2, Y0, 0.0), "stone")
    K.steps(m - 0.9, m + 0.9, py - 0.15, 4, "stone")
    K.lantern((m, py + 0.7, 2.65))
    K.sign(-3.4, Y0 - 0.02, 2.85, 0.95)
    K.barrel((-3.6, Y0 - 0.6, -0.42), 0.32, 0.9)
    K.barrel((0.95, Y0 - 0.55, -0.42), 0.3, 0.8)
    K.stack(-3.2, 2.0, 7.2, 13.6, "field", 0.42, 2, 0.015)
    K.stack(3.4, 3.0, 6.0, 13.0, "field", 0.4, 3, 0.015)
    K.climber([(-5.6, Y0 - 0.05, -0.7), (-5.5, Y0 - 0.05, 1.4), (-5.2, Y0 - 0.05, 2.9)], 0.5, 500, 0.0, (0, -1, 0))
    return K


def crooked():
    K = Kit()
    K.roofing = {"slate": SL}
    X, Y0, Y1 = 2.7, -2.7, 2.9
    K.body(-X, Y0, X, Y1, 0, 2.7, "field", front=[SD(1.6, 1.15, 2.2), SW(3.9, 0.9, 1.1, 1.2)], left=[SW(2.8, 1.0, 0.7, 1.1)], right=[SW(2.8, 1.0, 0.7, 1.1)], back=[SW(2.7, 1.0, 0.7, 1.1)], base=(0.14, 0.3, "field"))
    mk = K.mark()
    x, y0, y1, z = X, Y0, Y1, 2.68
    for i in (0, 2):
        o = (0.5, 0.42, 0.45)[i]
        jetty(K, -x, y0, x, y1, z + 0.03, o, ("front", "left", "right"))
        for s in (-1, 1):
            K.beam((s * (x - 0.12), y0 + 0.02, z - 0.75), (s * (x - 0.12), y0 - o + 0.1, z), 0.15, 0.18)
        x, y0 = x + o * 0.8, y0 - o
        K.box((-x, y0, z - 0.01), (x, y1, z + 0.24), "timber")
        h = (2.45, 2.3, 2.1)[i]
        n = [(-1.6, 0.0, 1.6), (-1.0, 1.0), (-1.9, 0.0, 1.9)][i]
        ww = [W(x + d + 0.15 * (-1) ** i, z + 0.85, 0.75 if i else 0.85, 1.2) for d in n]
        storey(K, -x, y0, x, y1, z + 0.18, z + 0.2 + h, front=ww, left=[W(2, z + 0.85, 0.7, 1.15), W(4.6, z + 0.85, 0.7, 1.15)], right=[W(2, z + 0.85, 0.7, 1.15), W(4.6, z + 0.85, 0.7, 1.15)], back=[W(x, z + 0.85, 0.7, 1.15)], brace="kxk"[i], gap=1.05, skew=0.05)
        z += 0.2 + h
    g = W(x, z + 0.95, 0.9, 1.5)
    top, sf = K.roof(-x, y0, x, y1, z, 1.75, "slate", 0.45, 0.55, flare=0.95, sag=0.4, holes=((g,), ()), axis="y")
    K.gable_frame(y0, -x, x, z, sf, -1, [g], axis="y", posts=6)
    K.gable_frame(y1, -x, x, z, sf, 1, [], axis="y", posts=6)
    K.lathe((0, y0 - 0.5, sf(y0 - 0.5, 0)), [(0.08, -0.3), (0.05, 0.2), (0.13, 0.34), (0.04, 0.46), (0.02, 0.9), (0.001, 1.4)], "iron", 8)
    K.stack(1.5, 1.6, z + 0.8, z + 6.0, "field", 0.38, 2)
    # Leaning: a bend to the right that comes back a little at the top, a twist.
    def lean(p):
        k = max(0.0, p.z - 2.6)
        dx = 0.07 * k + 0.35 * math.sin(k * 0.42) - 0.004 * k * k
        a = 0.012 * k
        return V((p.x * math.cos(a) - p.y * math.sin(a) + dx, p.x * math.sin(a) + p.y * math.cos(a), p.z + 0.035 * (p.x) * min(1, k) * 0.6))
    K.bend(mk, lean)
    K.lean(-2.3, 0.1, Y0 + 0.02, Y0 - 1.25, 2.62, 2.2, "slate", 0.12)
    for x in (-2.2, 0.0):
        K.beam((x, Y0, 1.45), (x, Y0 - 1.0, 2.2), 0.13, 0.15)
    K.stoop(-1.85, -0.35, Y0 - 0.14, 5, "stone", land=0.6)
    K.beam((3.15, Y0 - 1.2, -DEEP), (2.75, Y0 - 0.35, 2.6), 0.24, 0.24, "timber", 7)          # a shore someone set against it
    K.solids.append([(3.15 + a, Y0 - 1.2 + b, -1) for a in (-.1, .1) for b in (-.1, .1)] + [(2.75 + a, Y0 - 0.35 + b, 2.6) for a in (-.1, .1) for b in (-.1, .1)])
    K.barrel((1.0, Y0 - 0.6, -0.42), 0.32, 0.9)
    K.lantern((-1.1, Y0 - 0.65, 2.1))
    K.climber([(-2.55, Y0 - 0.04, -0.7), (-2.6, Y0 - 0.04, 1.2), (-2.5, Y0 - 0.04, 2.5)], 0.35, 330, 0.0, (0, -1, 0))
    return K


def chapel():
    K = Kit()
    K.roofing = {"slate": SL}
    X, Y0, Y1, H = 3.0, -2.6, 4.6, 4.4
    la = lambda u: SW(u, 1.4, 0.75, 2.4, arch=0.75)
    K.body(-X, Y0, X, Y1, 0, H, "ashlar", left=[la(1.5), la(3.6), la(5.7)], right=[la(1.5), la(3.6), la(5.7)], back=[SW(3.0, 1.4, 1.4, 2.7, arch=1.2)], base=(0.2, 0.45, "ashlar"))
    top, sf = K.roof(-X, Y0, X, Y1, H, 1.75, "slate", 0.4, 0.25, flare=0.3, sag=0.12, key="ashlar", axis="y", verge="stone", rafters=False)
    K.cresting((0, -0.2, sf(-0.2, 0) + 0.05), (0, 4.4, sf(4.4, 0) + 0.05), 0.42)
    for s in (-1, 1):                                                 # buttresses with little gables
        for y in (Y0 + 0.4, -0.1, 2.0, Y1 - 0.4):
            for (d, z0, z1) in ((0.95, -DEEP, 1.6), (0.65, 1.5, 3.3)):
                xs = sorted((s * X, s * (X + d)))
                K.box((xs[0], y - 0.27, z0), (xs[1], y + 0.27, z1), "ashlar")
                vs = [(s * X, y - 0.3, z1), (s * (X + d + 0.05), y - 0.3, z1), (s * (X + d + 0.05), y + 0.3, z1), (s * X, y + 0.3, z1), (s * X, y - 0.3, z1 + d * 0.9), (s * X, y + 0.3, z1 + d * 0.9)]
                f = [(1, 2, 5, 4), (0, 1, 4), (2, 3, 5), (0, 3, 2, 1)]
                K.poly(vs, f if s > 0 else [q[::-1] for q in f], "stone")
            xs = sorted((s * X, s * (X + 0.95)))
            K.solid((xs[0], y - 0.27, -DEEP), (xs[1], y + 0.27, 3.6))
    # The tower before it.
    t, ty0, ty1, TH = 1.75, -5.4, -2.2, 9.0
    dd = SD(t, 1.5, 2.9, arch=1.2)
    bell = lambda: [Hole(u, 6.2, 0.7, 2.0, "open", 0.65, pointed=True, trim="stone", tw=0.1, reveal="stone") for u in (0.0,)]
    K.body(-t, ty0, t, ty1, 0, 5.9, "ashlar", front=[dd, SW(t, 3.75, 0.8, 1.5)], left=[SW(1.6, 3.6, 0.55, 1.4)], right=[SW(1.6, 3.6, 0.55, 1.4)], base=(0.2, 0.45, "ashlar"))
    for a, b in (((-t, ty0), (t, ty0)), ((t, ty0), (t, ty1)), ((t, ty1), (-t, ty1)), ((-t, ty1), (-t, ty0))):
        ln = math.dist(a, b)
        K.wall(a, b, 5.9, TH, "ashlar", [Hole(ln * f, 6.4, 0.7, 2.0, "open", 0.65, pointed=True, trim="stone", tw=0.1, reveal="ashlar") for f in (0.29, 0.71)], 0.3, both=True)
    K.box((-t + 0.1, ty0 + 0.1, 5.9), (t - 0.1, ty1 - 0.1, 6.0), "timber")
    for z in (3.35, 5.85, TH - 0.12):
        K.box((-t - 0.1, ty0 - 0.1, z), (t + 0.1, ty1 + 0.1, z + 0.16), "stone")
    K.solid((-t, ty0, 5.8), (t, ty1, TH))
    cy = (ty0 + ty1) / 2
    K.spire(0, cy, t + 0.12, TH, 6.6, "slate", 4, flare=0.55, **SL)
    for sx in (-1, 1):
        for y in (ty0 + 0.05, ty1 - 0.05):                              # corner piers with pinnacles
            x = sx * (t - 0.02)
            K.box((x - 0.26, y - 0.26, -DEEP), (x + 0.26, y + 0.26, TH + 0.5), "ashlar")
            K.box((x - 0.32, y - 0.32, TH + 0.4), (x + 0.32, y + 0.32, TH + 0.55), "stone")
            K.poly([(x - 0.27, y - 0.27, TH + 0.55), (x + 0.27, y - 0.27, TH + 0.55), (x + 0.27, y + 0.27, TH + 0.55), (x - 0.27, y + 0.27, TH + 0.55), (x, y, TH + 2.1)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], "stone")
    K.lathe((0, cy, 6.6), [(0.42, 0), (0.4, 0.08), (0.3, 0.26), (0.24, 0.56), (0.16, 0.72), (0.05, 0.8), (0.05, 1.0)], "bronze", 16)
    K.lathe((0, cy, 6.6), [(0.001, 0.6), (0.38, 0.03)], "dark", 12)
    K.beam((-t, cy, 7.65), (t, cy, 7.65), 0.16, 0.18)
    # A rose of tracery over the door... a steep gable on two shafts round it.
    q = [V((s * 1.25 * (1 - k), ty0 - 0.3, 2.6 + 1.9 * k)) for s in (1,) for k in (0, 1)]
    for s in (-1, 1):
        K.beam((s * 1.3, ty0 - 0.2, 2.55), (0, ty0 - 0.2, 4.4), 0.4, 0.16, "stone")
        K.lathe((s * 1.12, ty0 - 0.25, 0), [(0.2, 0), (0.2, 0.2), (0.11, 0.3), (0.11, 2.2), (0.2, 2.35), (0.22, 2.6)], "stone", 10)
        K.solid((s * 1.12 - 0.15, ty0 - 0.4, -0.5), (s * 1.12 + 0.15, ty0, 2.6))
        K.lantern((s * 1.42, ty0 - 0.45, 2.4)) if False else None
    K.stoop(-1.4, 1.4, ty0 - 0.2, 5, "stone", land=0.7)
    for s in (-1, 1):                                                 # two old graves
        for i, (x, y, h, a) in enumerate(((s * 3.6, -4.2, 0.95, 0.1), (s * 4.5, -3.3, 0.8, -0.12))):
            mk = K.mark()
            f = [(x - 0.28, 0), (x + 0.28, 0), (x + 0.28, h * 0.7), (x + 0.15, h * 0.93), (x, h), (x - 0.15, h * 0.93), (x - 0.28, h * 0.7)]
            k = len(f)
            K.poly([(u, y - 0.07, z - 0.6) for u, z in f] + [(u, y + 0.07, z - 0.6) for u, z in f], [tuple(range(k)), tuple(range(k, 2 * k))[::-1]] + [(j, k + j, k + (j + 1) % k, (j + 1) % k)[::-1] for j in range(k)], "stone", (0.85, 0.85, 0.85))
            K.bend(mk, lambda p: V((p.x + a * p.z, p.y, p.z + 0.25 * 1)))
            K.solid((x - 0.28, y - 0.08, -1), (x + 0.28, y + 0.08, h - 0.4))
    mk = K.mark()
    return K


def manor():
    K = Kit()
    K.roofing = {"slate": SL}
    X, Y0, Y1, H = 5.2, -1.9, 3.6, 6.2
    K.body(-X, Y0, X, Y1, 0, 3.2, "ashlar", front=[SD(X, 1.5, 2.7)], back=[SW(u, 1.0) for u in (2, 5.2, 8.4)], left=[SW(3.6, 1.0)], right=[SW(1.9, 1.0)], base=(0.16, 0.4, "ashlar"))
    K.body(-X, Y0, X, Y1, 3.2, H, "wall", front=[W(X - 0.55, 4.0, 0.8, 1.5), W(X + 0.55, 4.0, 0.8, 1.5)], back=[W(u, 4.0) for u in (2, 5.2, 8.4)], left=[W(3.6, 4.0)], right=[W(1.9, 4.0)])
    K.box((-X - 0.08, Y0 - 0.08, 3.12), (X + 0.08, Y1 + 0.08, 3.32), "stone")
    top, sf = K.roof(-X, Y0, X, Y1, H, 1.5, "slate", 0.45, 0.3, flare=0.4, sag=0.12)
    for x, s in ((-X, -1), (X, 1)):
        K.gable_frame(x, Y0, Y1, H, sf, s, posts=5)
    ym = (Y0 + Y1) / 2
    K.cresting((-X + 0.4, ym, sf(-X, ym) + 0.05), (X - 0.4, ym, sf(X, ym) + 0.05), 0.5)
    for s in (-1, 1):                                                 # the wings
        x0, x1 = sorted((s * 2.2, s * 5.6))
        y = -3.6
        K.body(x0, y, x1, Y0 + 0.5, 0, 3.2, "ashlar", front=[SW(1.05, 0.9, 0.85, 1.6), SW(2.35, 0.9, 0.85, 1.6)], left=[SW(1.2, 0.95, 0.7, 1.5)] if s < 0 else [], right=[SW(1.0, 0.95, 0.7, 1.5)] if s > 0 else [], base=(0.16, 0.4, "ashlar"))
        fh = [W(1.05, 4.0, 0.8, 1.5), W(2.35, 4.0, 0.8, 1.5)]
        F = K.body(x0, y, x1, Y0 + 0.5, 3.2, H + 0.3, "wall", front=fh)
        K.frame(F["front"], 3.3, H + 0.3, fh, brace="x", gap=1.0)
        for n in ("left", "right"):
            K.frame(F[n], 3.3, H + 0.3, brace="k", gap=1.0)
        K.box((x0 - 0.08, y - 0.08, 3.12), (x1 + 0.08, Y0 + 0.5, 3.32), "stone")
        gg = W(1.7, H + 1.1, 0.7, 1.4)
        t2, s2 = K.roof(x0, y, x1, 1.0, H + 0.3, 2.0, "slate", 0.38, 0.45, flare=0.45, holes=((gg,), ()), open_=("right",), axis="y")
        K.gable_frame(y, -x1, -x0, H + 0.3, s2, -1, [gg], axis="y", posts=4)
        m = (x0 + x1) / 2
        K.lathe((m, y - 0.4, s2(y - 0.4, -m)), [(0.07, -0.3), (0.05, 0.2), (0.12, 0.32), (0.04, 0.44), (0.02, 0.8), (0.001, 1.25)], "iron", 8)
        K.stack(s * 4.3, 2.6, 7.4, 13.0, "field", 0.4, 3, 0.012)
    K.frame(Frame(K, V((-2.2, Y0, 0)), V((1, 0, 0)), V((0, -1, 0)), 4.4, "wall"), 3.3, H, [W(2.2 - 0.55, 4.0, 0.8, 1.5), W(2.2 + 0.55, 4.0, 0.8, 1.5)], brace="k")
    # The middle: a porch of stone with a balcony on it, stairs between two urns.
    A = Hole(1.5, 0, 1.6, 2.75, "open", 1.0, pointed=True, trim="stone", tw=0.16, reveal="ashlar")
    py = -4.2
    K.wall((-1.5, py), (1.5, py), 0, 3.25, "ashlar", [A], 0.4, both=True)
    for s in (-1, 1):
        a, b = ((-1.5, Y0), (-1.5, py + 0.4)) if s < 0 else ((1.5, py + 0.4), (1.5, Y0))
        K.wall(a, b, 0, 3.25, "ashlar", (), 0.3, both=True)
        xs = sorted((s * 1.5, s * 0.85))
        K.solid((xs[0], py, -DEEP), (xs[1], py + 0.4, 3.2))
        xs = sorted((s * 1.5, s * 1.2))
        K.solid((xs[0], py, -DEEP), (xs[1], Y0, 3.2))
        K.lathe((s * 1.5, py + 0.15, 4.35), [(0.16, 0), (0.1, 0.1), (0.24, 0.4), (0.27, 0.6), (0.2, 0.62)], "stone", 10)
        K.box((s * 1.5 - 0.2, py - 0.05, 3.3), (s * 1.5 + 0.2, py + 0.35, 4.35), "stone")
        K.railing((s * 1.48, Y0) if s < 0 else (s * 1.48, py + 0.35), (s * 1.48, py + 0.35) if s < 0 else (s * 1.48, Y0), 3.42)
    K.railing((-1.3, py + 0.1), (1.3, py + 0.1), 3.42)
    K.box((-1.62, py - 0.12, 3.22), (1.62, Y0, 3.42), "stone")
    K.solid((-1.6, py, 3.0), (1.6, Y0, 4.3))
    K.block((-1.6, py - 0.05, -DEEP), (1.6, Y0, -0.02), "ashlar")
    K.box((-1.65, py - 0.1, -0.1), (1.65, Y0, 0.0), "stone")
    K.steps(-1.1, 1.1, py - 0.1, 5, "stone", sides=True, run=0.3)
    K.lantern((0, py + 1.1, 2.9))
    K.climber([(-5.3, -3.66, -0.7), (-5.25, -3.66, 2.2), (-5.0, -3.66, 4.4), (-4.4, -3.66, 6.0)], 0.6, 1100, 0.0, (0, -1, 0))
    return K


def darkhouse():
    K = Kit()
    K.roofing = {"shingle": {"row": 0.3, "wid": 0.22, "rag": 0.05, "tone": (0.5, 1.15), "miss": 0.03}, "slate": SL}
    X, Y0, Y1 = 3.7, -2.4, 3.0
    BW = lambda u, z, w=0.8, h=1.5, **o: Hole(u, z, w, h, "window", **{**dict(deep=0.1, trim="timber", proud=0.09, tw=0.12, sill=False), **o})
    D = Hole(2.4, 0, 1.15, 2.3, "door", 0.0, deep=0.08, trim="timber", proud=0.09, tw=0.14)
    hs = {"front": [D, BW(5.2, 0.8), BW(1.3, 3.75), BW(3.7, 3.75), BW(6.0, 3.75)], "left": [BW(1.6, 0.8), BW(3.9, 0.8), BW(1.6, 3.75), BW(3.9, 3.75)], "right": [BW(1.6, 0.8), BW(3.9, 3.75)], "back": [BW(2, 0.8), BW(5.4, 0.8), BW(2, 3.75), BW(5.4, 3.75)]}
    F = K.body(-X, Y0, X, Y1, 0, 5.9, "timber", base=(0.14, 0.3, "field"), **hs)
    for n, w in F.items():
        K.clad(w, 0.28, 5.9, hs[n], step=0.2, rag=0.008, miss=0.015)
        for u in (0.05, w.len - 0.05):
            K.beam(w.at(u, 0.045, 0.2), w.at(u, 0.045, 5.9), 0.17, 0.17)
    g = BW(2.7, 6.5, 0.75, 1.1)
    top, sf = K.roof(-X, Y0, X, Y1, 5.9, 1.5, "shingle", 0.45, 0.45, flare=0.5, sag=0.38, key="timber", holes=((g,), (g,)))
    for x, s in ((-X, -1), (X, 1)):
        G = Frame(K, V((x, Y1 if s < 0 else Y0, 0)), V((0, s, 0)), V((s, 0, 0)), Y1 - Y0, "timber")
        K.clad(G, 5.9, lambda u: sf(x, (Y1 - u) if s < 0 else (Y0 + u)) - 0.08, [g], step=0.2, rag=0.008)
    # The tower room on its corner.
    tx, ty, t = 2.55, -1.6, 1.3
    ho = [BW(1.3, 7.0, 0.7, 1.2)]
    for a, b in (((tx - t, ty - t), (tx + t, ty - t)), ((tx + t, ty - t), (tx + t, ty + t)), ((tx + t, ty + t), (tx - t, ty + t)), ((tx - t, ty + t), (tx - t, ty - t))):
        w = K.wall(a, b, 2.9, 8.8, "timber", ho)
        K.clad(w, 2.9, 8.8, ho, step=0.2, rag=0.008)
        K.beam(w.at(0, 0.0, 2.9), w.at(0, 0.0, 8.8), 0.2, 0.2)
    K.solid((tx - t, ty - t, 2.9), (tx + t, ty + t, 8.8))
    K.box((tx - t - 0.12, ty - t - 0.12, 8.7), (tx + t + 0.12, ty + t + 0.12, 8.85), "timber")
    K.spire(tx, ty, t + 0.35, 8.8, 4.2, "shingle", 4, flare=0.7)
    # The porch along the front, its roof hanging through.
    K.porch(-3.9, 4.3, Y0 - (0.5), Y0 - 2.3, 3.0, 2.45, "shingle", 5, 0.0, w=0.15, sag=0.16)
    K.box((-3.9, Y0 - 0.5, 2.6), (4.3, Y0, 3.0), "timber")
    K.box((-3.85, Y0 - 0.55, -DEEP), (4.25, Y0, -0.0), "timber")
    K.solid((-3.9, Y0 - 0.5, -DEEP), (4.3, Y0, 0))
    K.steps(-2.1, -0.6, Y0 - 2.2, 4, "timber")
    for a, b in ((-3.7, -2.2), (-0.5, 4.1)):
        n = round((b - a) / 0.22)
        K.beam((a, Y0 - 2.0, 0.92), (b, Y0 - 2.0, 0.92 - 0.04), 0.09, 0.07)
        for i in range(n + 1):
            if random.random() < 0.88:
                x = a + (b - a) * i / n
                K.beam((x, Y0 - 2.0, 0), (x + R(-0.03, 0.03), Y0 - 2.0, 0.9), 0.05, 0.05)
        K.solid((a, Y0 - 2.06, 0), (b, Y0 - 1.94, 0.95))
    for x in (1.6, 2.4):                                               # a rocking chair
        pass
    K.bench(1.9, Y0 - 0.85, 1.5)
    K.lantern((-0.2, Y0 - 1.0, 2.3))
    K.stack(-2.2, 1.3, 7.0, 12.2, "field", 0.42, 2)
    return K


def gables():
    K = Kit()
    K.roofing = {"slate": SL}
    X, Y0, Y1, H = 4.8, -2.3, 3.1, 2.9
    K.body(-X, Y0, X, Y1, 0, H, "field", front=[SW(1.6, 0.9, 1.0, 1.4), SD(4.8, 1.3, 2.45), SW(8.0, 0.9, 1.0, 1.4)], left=[SW(2.7, 1.0)], right=[SW(2.7, 1.0)], back=[SW(u, 1.0) for u in (2, 4.8, 7.6)], base=(0.14, 0.35, "field"))
    quoins(K, -X, Y0, X, Y1, 0.35, H - 0.1)
    top, sf = K.roof(-X, Y0, X, Y1, H, 1.6, "slate", 0.45, 0.35, flare=0.45, sag=0.15, holes=((W(2.7, 4.2, 0.7, 1.3),), (W(2.7, 4.2, 0.7, 1.3),)))
    for x, s in ((-X, -1), (X, 1)):
        K.gable_frame(x, Y0, Y1, H, sf, s, [W(2.7, 4.2, 0.7, 1.3)], posts=5)
    for cx, w, h, out in ((-3.2, 2.7, 1.3, 0.3), (0, 3.1, 2.3, 0.65), (3.2, 2.7, 1.3, 0.3)):
        x0, x1, y = cx - w / 2, cx + w / 2, Y0 - out
        jetty(K, x0, Y0, x1, Y1, H + 0.02, out, ("front",), step=0.5)
        K.box((x0, y, H - 0.02), (x1, Y0 + 0.5, H + 0.22), "timber")
        ho = [W(w / 2 - 0.42, H + 0.75, 0.7, 1.25), W(w / 2 + 0.42, H + 0.75, 0.7, 1.25)] if h > 2 else []
        F = K.body(x0, y, x1, 0.4, H + 0.15, H + h, "wall", front=ho, solid=False)
        for n in ("front", "left", "right"):
            K.frame(F[n], H + 0.15, H + h, ho if n == "front" else (), brace="x" if h > 2 else "", gap=1.0, mid=h > 2)
        K.solid((x0, y, H), (x1, 0.4, H + h))
        g = W(w / 2, H + h + 0.55, 0.7, 1.4)
        t2, s2 = K.roof(x0, y, x1, 0.9, H + h, 2.15, "slate", 0.32, 0.42, flare=0.42, holes=((g,), ()), open_=("right",), axis="y", rafters=False)
        K.gable_frame(y, -x1, -x0, H + h, s2, -1, [g], axis="y", posts=3, w=0.13)
        zt = s2(y - 0.35, -cx)
        K.lathe((cx, y - 0.35, zt), [(0.07, -0.4), (0.05, 0.2), (0.12, 0.32), (0.04, 0.44), (0.02, 0.8), (0.001, 1.25)], "iron", 8)
        for s in (-1, 1):
            K.beam((cx + s * (w / 2 - 0.1), Y0 + 0.02, H - 0.6), (cx + s * (w / 2 - 0.1), y + 0.05, H), 0.14, 0.16)
    K.stack(-1.7, 1.6, 6.0, 11.4, "field", 0.4, 2, 0.01)
    K.stack(2.2, 1.6, 6.0, 10.6, "field", 0.36, 1, 0.01)
    K.stoop(-0.95, 0.95, Y0 - 0.14, 5, "stone", land=0.6)
    K.lantern((0, Y0 - 0.4, 2.78))
    K.sign(1.55, Y0 - 0.02, 2.55, 0.85)
    K.climber([(-4.6, Y0 - 0.04, -0.7), (-4.6, Y0 - 0.04, 1.3), (-4.4, Y0 - 0.04, 2.8)], 0.45, 420, 0.0, (0, -1, 0))
    K.barrel((3.5, Y0 - 0.55, -0.42), 0.32, 0.9)
    K.crate(4.35, Y0 - 0.6, -0.42, 0.6, 0.2)
    return K


HOUSES = {f.__name__: f for f in (gothicinn, crooked, chapel, manor, darkhouse, gables, darkinn, blackcot, boghut, wryhut, wedgehut)}

build(HOUSES)
