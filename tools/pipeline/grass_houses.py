"""The grassland towns' houses (TownHouse), modelled from shapes in real size like med_houses.py's:

    blender -b -P tools/pipeline/grass_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh grass)

tavern     the inn: fieldstone below, a jettied timber-framed floor, tall tiled roofs, a front gable
cottage    whitewashed timber framing under thick thatch, an eyebrow window, roses
fieldhouse a fieldstone cottage, red tiles down low at the back, dormers
townhouse  narrow, two floors standing out one over the other, its gable to the street
(the villages' wooden houses: grass_huts.py)
stonefarm  fieldstone under slate, chimneys on both gables, a boarded barn wing
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from grass_huts import alehouse, logcot, plankhut, wattlehut, turfhut, leanto, polehouse

W = lambda u, z, w=0.95, h=1.1, **o: Hole(u, z, w, h, "window", **{**dict(deep=0.1, lead=True, sill=False), **o})
SW = lambda u, z, w=0.9, h=1.05, **o: Hole(u, z, w, h, "window", **{**dict(arch=0.12, trim="stone", lead=True, deep=0.2), **o})


def dormer(K, x, y, z, w, h, depth, slope, kind, key="wall", over=0.25, **o):
    """A small gabled window house on a roof's front slope: its front at y, its floor at z."""
    hole = Hole(w / 2, z + 0.22, w - 0.5, h - 0.35, "window", deep=0.08, lead=True, sill=False)
    K.wall((x - w / 2, y), (x + w / 2, y), z, z + h, key, [hole])
    for s, a, b in ((-1, (x - w / 2, y + depth), (x - w / 2, y)), (1, (x + w / 2, y), (x + w / 2, y + depth))):
        K.wall(a, b, z, z + h, key)
    F = Frame(K, V((x - w / 2, y, 0)), V((1, 0, 0)), V((0, -1, 0)), w, key)
    K.frame(F, z, z + h, [hole], brace="", w=0.13)
    K.roof(x - w / 2, y, x + w / 2, y + depth, z + h, slope, kind, over, 0.2, key=key, open_=("right",), axis="y", solid=False, rafters=False, **o)


def tavern():
    K = Kit()
    X, Y0, Y1 = 6.2, -3.4, 3.6
    D = Hole(4.2, 0, 1.5, 2.45, "door", None, trim="stone", tw=0.24)
    K.body(-X, Y0, X, Y1, 0, 3.0, "field", front=[SW(1.7, 1.0, 1.2, 1.15, shutters=True), D], back=[SW(u, 1.0, 1.0, 1.1, shutters=True) for u in (2.2, 6.2, 10.2)],
           left=[SW(2.0, 1.0, shutters=True), SW(5.0, 1.0, shutters=True)], right=[SW(2.0, 1.0, shutters=True), SW(5.0, 1.0, shutters=True)], base=(0.12, 0.35, "field"))
    quoins(K, -X, Y0, X, Y1, 0.35, 2.9)
    o = 0.4
    jetty(K, -X, Y0, X, Y1, 3.02, o, ("front", "back"))
    ux, uy0, uy1 = X + 0.12, Y0 - o, Y1 + o
    K.box((-ux, uy0, 2.99), (ux, uy1, 3.26), "timber")
    storey(K, -ux, uy0, ux, uy1, 3.2, 5.9, front=[W(1.35, 4.0, 1.0, 1.2), W(3.0, 4.0, 1.0, 1.2), W(4.9, 4.0, 1.0, 1.2)], back=[W(u, 4.0) for u in (2, 5, 8, 11)],
           left=[W(2.2, 4.0), W(5.6, 4.0)], right=[W(2.2, 4.0), W(5.6, 4.0)], brace="x")
    hg = lambda u: Hole(u, 6.7, 0.9, 1.05, "window", deep=0.08, lead=True, sill=False)
    top, sf = K.roof(-ux, uy0, ux, uy1, 5.9, 1.12, "flat", 0.45, 0.4, flare=0.22, sag=0.12, holes=((hg(3.9),), (hg(3.9),)))
    for x, s in ((-ux, -1), (ux, 1)):
        K.gable_frame(x, uy0, uy1, 5.9, sf, s, [hg(3.9)])
    # The wing toward the plaza, its gable over three floors.
    x0, x1, y = 1.2, 5.7, -5.2
    K.body(x0, y, x1, Y0, 0, 3.0, "field", front=[SW(1.15, 0.95, 1.1, 1.3, shutters=False), SW(3.35, 0.95, 1.1, 1.3)], left=[SW(0.95, 1.0, 0.8, 1.1)], right=[SW(0.95, 1.0, 0.8, 1.1)], base=(0.12, 0.35, "field"))
    quoins(K, x0, y, x1, Y0 + 0.5, 0.35, 2.9)
    jetty(K, x0, y, x1, Y0, 3.02, 0.38, ("front",))
    K.box((x0 - 0.08, y - 0.38, 2.99), (x1 + 0.08, Y0, 3.26), "timber")
    a0, a1, yy = x0 - 0.08, x1 + 0.08, y - 0.38
    fh = [W(1.15, 3.95, 1.0, 1.3), W(2.33, 3.95, 1.0, 1.3), W(3.5, 3.95, 1.0, 1.3)]
    WW = K.body(a0, yy, a1, uy0, 3.2, 6.1, "wall", front=fh)
    K.frame(WW["front"], 3.2, 6.1, fh, brace="k")
    K.frame(WW["left"], 3.2, 6.1, brace="k")
    K.frame(WW["right"], 3.2, 6.1, brace="k")
    g = Hole((a1 - a0) / 2, 7.0, 0.95, 1.15, "window", deep=0.08, lead=True, sill=False)
    top2, sf2 = K.roof(a0, yy, a1, 1.0, 6.1, 1.35, "flat", 0.4, 0.45, flare=0.16, holes=((g,), ()), open_=("right",), axis="y")
    K.gable_frame(yy, -a1, -a0, 6.1, sf2, -1, [g], axis="y", posts=4)
    K.flowerbox(WW["front"], 2.33, 3.95, 3.2, 0.5)
    for x in (-4.6, -1.3):
        dormer(K, x, uy0 + 0.75, 6.95, 1.35, 1.25, 2.2, 1.1, "flat")
    # The porch before the door, benches, barrels, the lantern.
    K.porch(-3.6, 0.7, Y0, Y0 - 1.75, 2.95, 2.35, "flat", 3, plat=None, w=0.19)
    K.block((-3.75, Y0 - 1.9, -DEEP), (0.85, Y0, -0.06), "field")
    K.box((-3.8, Y0 - 1.95, -0.12), (0.9, Y0, 0.0), "stone")
    K.steps(-2.9, -0.9, Y0 - 1.95, 4, "stone")
    K.bench(-3.0 + 0.2, Y0 - 0.35, 1.2)
    K.barrel((0.35, Y0 - 0.45, 0))
    K.barrel((-5.3, Y0 - 0.55, -0.4), 0.32, 0.85)
    K.barrel((-4.65, Y0 - 0.5, -0.4), 0.3, 0.8)
    K.lantern((-0.75, Y0 - 0.45, 2.2))
    K.table(-5.1, Y0 - 2.2, 1.6, 0.85) if False else None
    K.stack(-4.4, 1.3, 7.0, 11.4, "field", 0.46, 3)
    K.stack(5.2, 2.2, 5.5, 10.6, "field", 0.4, 2)
    K.climber([(x1 + 0.0 - 0.3, y - 0.05, -0.6), (x1 - 0.25, y - 0.05, 1.6), (x1 - 0.3, y - 0.05, 2.9)], 0.35, 420, 0.0, (0, -1, 0))
    return K


def cottage():
    K = Kit()
    X, Y0, Y1 = 4.3, -2.7, 2.7
    D = Hole(4.9, 0, 1.15, 2.15, "door", 0.0, deep=0.1)
    storey(K, -X, Y0, X, Y1, 0, 2.75, front=[W(1.3, 0.95, 1.1, 1.05, shutters=False), W(3.1, 0.95, 1.1, 1.05), D, W(7.2, 0.95, 1.2, 1.05)], back=[W(2, 1.0), W(6, 1.0)], left=[W(2.7, 1.0)], right=[W(2.7, 1.0)], brace="k", w=0.2, skew=0.035, base=(0.12, 0.25, "field"))
    g = lambda: Hole(2.7, 3.3, 0.75, 0.85, "window", deep=0.08, lead=True, sill=False)
    top, sf = K.roof(-X, Y0, X, Y1, 2.75, 1.18, "thatch", 0.55, 0.45, flare=0.1, sag=0.18, hips=(0.36, 0.36), holes=((g(),), (g(),)))
    for x, s in ((-X, -1), (X, 1)):
        K.gable_frame(x, Y0, Y1, 2.75, lambda a, b: min(sf(a, b), 4.6), s, [g()], posts=4)
    # The eyebrow: the thatch lifted over a window in the slope.
    ex, w, y = -1.6, 1.5, Y0 + 0.25
    hole = Hole(w / 2, 3.25, 0.95, 0.75, "window", deep=0.08, lead=True, sill=False)
    K.wall((ex - w / 2, y), (ex + w / 2, y), 2.9, 4.15, "wall", [hole])
    K.frame(Frame(K, V((ex - w / 2, y, 0)), V((1, 0, 0)), V((0, -1, 0)), w, "wall"), 2.95, 4.15, [hole], brace="", w=0.14)
    m = 22
    P = lambda u, s: V((ex - 2.0 + u, y - 0.42 + s, 2.95 + 1.3 * math.exp(-abs((u - 2.0) / 1.0) ** 2.6) + s * 0.5))
    K.cover(P, 4.0, 2.2, "thatch", thick=0.26, fringe=30)
    # Chimney of fieldstone up the right gable.
    K.box((X, -0.8, -DEEP), (X + 0.75, 0.8, 2.6), "field")
    vs = [(X, -0.8, 2.6), (X + 0.75, -0.8, 2.6), (X + 0.75, 0.8, 2.6), (X, 0.8, 2.6), (X, -0.45, 3.5), (X + 0.72, -0.45, 3.5), (X + 0.72, 0.45, 3.5), (X, 0.45, 3.5)]
    K.poly(vs, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], "field")
    K.stack(X + 0.32, 0, 3.45, 7.2, "field", 0.42, 2)
    K.solid((X, -0.8, -DEEP), (X + 0.75, 0.8, 6))
    # A little thatched hood over the door, flowers, a rose.
    K.lean(-0.35, 1.55, Y0, Y0 - 0.85, 2.75, 2.35, "thatch", 0.1, thick=0.16, fringe=30)
    for x in (-0.3, 1.5):
        K.beam((x, Y0, 1.65), (x, Y0 - 0.7, 2.25), 0.1, 0.12)
    F = Frame(K, V((-X, Y0, 0)), V((1, 0, 0)), V((0, -1, 0)), 2 * X, "wall")
    K.flowerbox(F, 1.3, 0.95, 1.2, 0.6)
    K.flowerbox(F, 3.1, 0.95, 1.2, 0.4)
    K.flowerbox(F, 7.2, 0.95, 1.3, 0.6)
    K.climber([(1.75, Y0 - 0.06, -0.6), (1.8, Y0 - 0.06, 1.4), (1.7, Y0 - 0.1, 2.5), (0.6, Y0 - 0.55, 2.85), (-0.2, Y0 - 0.6, 2.8)], 0.3, 620, 0.45, (0, -1, 0))
    K.stoop(-0.1, 1.3, Y0 - 0.1, 4, "stone", land=0.5)
    K.bench(-2.1, Y0 - 0.4, 1.4)
    for x in (-3.6, 2.6, 3.5):
        K.bush((x, Y0 - 0.55, 0.0), (0.45, 0.35, 0.45), 160, 0.3, 0.09)
    return K


def fieldhouse():
    K = Kit()
    X, Y0, Y1 = 4.4, -2.7, 2.4
    D = Hole(3.4, 0, 1.2, 2.2, "door", 0.3, trim="stone", tw=0.22)
    K.body(-X, Y0, X, Y1, 0, 3.0, "field", front=[SW(1.4, 0.95, 1.05, 1.15, shutters=True), D, SW(5.4, 0.95, 1.05, 1.15, shutters=True), SW(7.5, 0.95, 0.9, 1.15)],
           left=[SW(2.6, 1.0, shutters=True)], right=[SW(2.6, 1.0, shutters=True)], base=(0.12, 0.3, "field"))
    quoins(K, -X, Y0, X, Y1, 0.3, 2.9)
    g = lambda: Hole(2.55, 3.6, 0.8, 1.05, "window", 0.12, trim="stone", lead=True)
    top, sf = K.roof(-X, Y0, X, Y1, 3.0, 1.05, "flat", 0.4, 0.3, sag=0.1, key="field", holes=((g(),), (g(),)))
    # The slope runs on down over a back room.
    K.body(-X + 0.02, Y1, X - 0.02, Y1 + 2.0, 0, 1.55, "field", back=[SW(2.2, 0.75, 0.7, 0.6), SW(6.4, 0.75, 0.7, 0.6)], base=(0.1, 0.3, "field"))
    K.lean(-X + 0.02, X - 0.02, -Y1 + 0.35, -Y1 - 2.35, 2.95, 1.5, "flat", 0.28, face="back")
    for s in (-1, 1):
        K.poly([(s * (X - 0.02), Y1, 1.5), (s * (X - 0.02), Y1 + 2.0, 1.5), (s * (X - 0.02), Y1, 2.65)], [(0, 1, 2) if s > 0 else (2, 1, 0)], "field")
    for x in (-2.2, 2.2):
        dormer(K, x, Y0 + 0.2, 3.1, 1.5, 1.35, 2.2, 1.0, "flat")
    K.stack(X - 0.45, 0, 4.0, 7.0, "field", 0.42, 2)
    K.stack(-X + 0.45, -0.1, 4.2, 6.7, "field", 0.36, 1)
    # An oak porch, a wood pile, a barrel under the eaves.
    mk = K.mark()
    K.roof(-1.85, Y0 - 1.35, -0.15, Y0 + 0.2, 2.45, 0.95, "flat", 0.22, 0.2, key="wall", open_=("right",), axis="y", solid=False, walls=False, rafters=False)
    for x in (-1.75, -0.25):
        K.beam((x, Y0 - 1.25, -0.6), (x, Y0 - 1.25, 2.45), 0.16, 0.16)
        K.beam((x, Y0 - 1.35, 2.42), (x, Y0, 2.42), 0.14, 0.16)
        K.beam((x, Y0 - 1.25, 1.75), (x, Y0 - 0.6, 2.35), 0.09, 0.1)
        K.solid((x - 0.1, Y0 - 1.35, -1), (x + 0.1, Y0 - 1.15, 2.4))
    K.beam((-1.85, Y0 - 1.25, 2.42), (-0.15, Y0 - 1.25, 2.42), 0.14, 0.16)
    K.beam((-1.0, Y0 - 1.25, 2.45), (-1.0, Y0 - 1.25, 3.15), 0.12, 0.12)
    K.stoop(-1.7, -0.3, Y0 - 0.1, 4, "stone", land=1.35)
    K.barrel((3.95, Y0 - 0.45, -0.42), 0.32, 0.9)
    K.woodpile(0.9, 2.9, Y0 - 0.33, -0.42, 5)
    K.climber([(-4.1, Y0 - 0.05, -0.6), (-4.15, Y0 - 0.05, 1.5), (-4.0, Y0 - 0.05, 2.8)], 0.35, 380, 0.15, (0, -1, 0))
    return K


def townhouse():
    K = Kit()
    X, Y0, Y1 = 2.9, -3.0, 3.3
    D = Hole(4.35, 0, 1.15, 2.25, "door", None, trim="stone", tw=0.2)
    K.body(-X, Y0, X, Y1, 0, 2.85, "field", front=[SW(1.75, 0.85, 1.9, 1.35, arch=0.0), D], left=[SW(2, 1.0), SW(4.6, 1.0)], right=[SW(2, 1.0), SW(4.6, 1.0)], back=[SW(2.9, 1.0)], base=(0.1, 0.35, "field"))
    quoins(K, -X, Y0, X, Y1, 0.35, 2.75)
    x, y0, y1, z = X, Y0, Y1, 2.85
    for i in range(2):
        out = 0.42
        jetty(K, -x, y0, x, y1, z + 0.02, out, ("front",))
        jetty(K, -x, y0, x, y1, z + 0.02, 0.2, ("left", "right"))
        x, y0 = x + 0.2, y0 - out
        K.box((-x, y0, z - 0.01), (x, y1, z + 0.26), "timber")
        for s in (-1, 1):                                             # the corner brackets
            K.beam((s * (x - 0.2), y0 + out - 0.02, z - 0.65), (s * (x - 0.2), y0 + 0.1, z), 0.15, 0.17)
        h = 2.65 if i == 0 else 2.4
        ww = [W(1.25, z + 0.95, 0.85, 1.15), W(2.2, z + 0.95, 0.85, 1.15), W(x * 2 - 2.2, z + 0.95, 0.85, 1.15), W(x * 2 - 1.25, z + 0.95, 0.85, 1.15)]
        F = storey(K, -x, y0, x, y1, z + 0.2, z + 0.2 + h, front=ww, left=[W(2.2, z + 0.95, 0.8, 1.1), W(4.9, z + 0.95, 0.8, 1.1)], right=[W(2.2, z + 0.95, 0.8, 1.1), W(4.9, z + 0.95, 0.8, 1.1)], back=[W(3, z + 0.95)], brace="x" if i == 0 else "k", skew=0.02)
        if i == 0:
            K.flowerbox(F["front"], 1.72, z + 0.95, 1.7, 0.5)
            K.flowerbox(F["front"], x * 2 - 1.72, z + 0.95, 1.7, 0.5)
        z += 0.2 + h
    g = Hole(x, z + 0.8, 0.95, 1.2, "window", deep=0.08, lead=True, sill=False)
    gb = Hole(x, z + 0.8, 0.95, 1.2, "window", deep=0.08, lead=True, sill=False)
    top, sf = K.roof(-x, y0, x, y1, z, 1.4, "flat", 0.4, 0.5, flare=0.22, sag=0.1, hips=(0.14, 0.0), holes=((g,), (gb,)), axis="y")
    K.gable_frame(y0, -x, x, z, sf, -1, [g], axis="y", posts=5)
    K.gable_frame(y1, -x, x, z, sf, 1, [gb], axis="y", posts=5)
    K.stack(1.5, 1.7, z + 0.8, z + 5.2, "field", 0.4, 2)
    K.awning(-2.5, 0.0, Y0, 2.55, 1.0, 0.45, (rgb(0.93, 0.89, 0.8), rgb(0.40, 0.50, 0.30)))
    K.stoop(0.75, 2.15, Y0 - 0.1, 5, "stone", land=0.5)
    K.sign(2.45, Y0 - 0.02, 2.55, 0.9)
    K.crate(-2.2, Y0 - 0.45, -0.42, 0.6, 0.1)
    K.barrel((-1.3, Y0 - 0.45, -0.42), 0.3, 0.8)
    return K


def stonefarm():
    K = Kit()
    x0, x1, Y0, Y1 = -4.9, 1.8, -2.6, 2.8
    D = Hole(3.35, 0, 1.2, 2.2, "door", 0.0, trim="stone", tw=0.22)
    up = lambda u: SW(u, 3.55, 0.85, 1.0, arch=0.0, shutters=False)
    K.body(x0, Y0, x1, Y1, 0, 4.9, "field", front=[SW(1.35, 0.95, 1.0, 1.15, arch=0.0, shutters=True), D, SW(5.35, 0.95, 1.0, 1.15, arch=0.0, shutters=True), up(1.35), up(3.35), up(5.35)],
           back=[SW(1.5, 1.0), SW(5.0, 1.0), up(1.5), up(5.0)], left=[SW(2.7, 1.0), up(2.7)], base=(0.14, 0.4, "field"))
    quoins(K, x0, Y0, x1, Y1, 0.4, 4.8)
    top, sf = K.roof(x0, Y0, x1, Y1, 4.9, 0.85, "slate", 0.35, 0.22, sag=0.06, key="field", holes=((SW(2.7, 5.3, 0.6, 0.7),), (SW(2.7, 5.3, 0.6, 0.7),)), verge="stone")
    K.stack(x0 + 0.5, 0.1, 6.2, 8.6, "field", 0.44, 2)
    K.stack(x1 - 0.5, 0.1, 6.2, 8.6, "field", 0.44, 2)
    # The barn wing: boards over a stone foot, a cart door, a hayloft hatch.
    bx, by0, by1 = 5.9, -1.9, 2.5
    gate = Hole(2.05, 0, 2.2, 2.4, "door", 0.0, deep=0.06)
    F = K.body(x1, by0, bx, by1, 0, 3.0, "timber", front=[gate], right=[Hole(2.2, 1.4, 0.8, 0.8, "window", deep=0.08, sill=False)], base=(0.12, 0.5, "field"))
    K.clad(F["front"], 0.5, 3.0, [gate], up=True, step=0.22, rag=0.02)
    K.clad(F["right"], 0.5, 3.0, [Hole(2.2, 1.4, 0.8, 0.8)], up=True, step=0.22, rag=0.02)
    K.clad(F["back"], 0.5, 3.0, up=True, step=0.22)
    top, sf = K.roof(x1, by0, bx, by1, 3.0, 0.9, "slate", 0.35, 0.3, sag=0.08, key="timber", open_=("left",))
    G = Frame(K, V((bx, by0, 0)), V((0, 1, 0)), V((1, 0, 0)), by1 - by0, "timber")
    K.clad(G, 2.95, lambda u: sf(bx, by0 + u) - 0.08, up=True, step=0.22)
    for x in (x1 + 0.95 - 0.08, x1 + 3.15 + 0.08):
        K.beam((x, by0 - 0.05, -0.1), (x, by0 - 0.05, 2.5), 0.16, 0.12)
    K.beam((x1 + 0.7, by0 - 0.06, 2.48), (x1 + 3.4, by0 - 0.06, 2.48), 0.14, 0.18)
    n = 5                                                              # the ramp to it
    K.poly([(x1 + 0.9, by0, -0.02), (x1 + 3.2, by0, -0.02), (x1 + 3.4, by0 - 2.0, -0.75), (x1 + 0.7, by0 - 2.0, -0.75), (x1 + 0.9, by0, -DEEP), (x1 + 3.2, by0, -DEEP), (x1 + 3.4, by0 - 2.0, -DEEP), (x1 + 0.7, by0 - 2.0, -DEEP)], [(0, 3, 2, 1), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)], "field")
    K.solids.append([(x1 + 0.9, by0, -0.02), (x1 + 3.2, by0, -0.02), (x1 + 3.4, by0 - 2.0, -0.75), (x1 + 0.7, by0 - 2.0, -0.75), (x1 + 0.9, by0, -DEEP), (x1 + 3.2, by0, -DEEP), (x1 + 3.4, by0 - 2.0, -DEEP), (x1 + 0.7, by0 - 2.0, -DEEP)])
    K.stoop(x0 + 2.55, x0 + 4.15, Y0 - 0.12, 4, "stone", land=0.6)
    K.bench(x0 + 1.35, Y0 - 0.4, 1.3)
    K.barrel((x1 + 0.35, by0 - 0.45, -0.42), 0.3, 0.85)
    K.woodpile(-0.9, 0.95, 0.0 + bx + 0.45, -0.42, 5, axis_y=False)
    K.bush((x0 + 5.4, Y0 - 0.5, 0.0), (0.7, 0.32, 0.5), 220, 0.35, 0.09)
    K.shift(-0.5)
    return K


HOUSES = {f.__name__: f for f in (tavern, cottage, fieldhouse, townhouse, stonefarm, alehouse, logcot, plankhut, wattlehut, turfhut, leanto, polehouse)}

build(HOUSES)
