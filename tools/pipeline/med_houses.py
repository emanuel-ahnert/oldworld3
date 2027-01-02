"""The Mediterranean towns' houses (world/med_house.gd), modelled from shapes in real size:

    blender -b -P tools/pipeline/med_houses.py -- OUTDIR [KIND ...]        (KIND: a key of HOUSES)

taverna    the inn: an arcade under a terrace, plastered upper floor, a tower
cyclades   whitewashed cubes with a roof terrace, stairs outside, blue shutters
townhouse  two plastered floors (tinted by the game), a balcony, an awning
stonehouse limestone, two gables, a pergola with vines
chapel     whitewashed, a blue dome, a bell over the door
towerhouse a stone tower with a plastered wing

The origin is the floor's level in the middle of the footprint; the front toward glTF +Z (Blender
-y); foundation and steps reach down DEEP m for a slope. The materials are names only (TownHouse.MATS
gives them their textures). The vertex colours: each roof tile's own shade, times a baked ambient
shadow (under eaves, in window reveals), so they have depth on Low too.
Meshes: "house", and "solid*-convcolonly": what the hero bumps into.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from land_huts import fishinn, drystone, boathouse, shepherd, limecot        # (the villages')


def taverna():
    K = Kit()
    X, YF, YM, YB = 6.5, -4.6, -1.7, 4.2
    # The main house: two floors; the ground floor's front stands inside the arcade.
    low = [Hole(1.7, 0.95, 0.95, 1.25, shutters=True), Hole(4.0, 0.95, 0.95, 1.25, shutters=True), Hole(6.5, 0, 1.5, 2.6, "door", None, trim="stone"),
           Hole(9.0, 0.95, 0.95, 1.25, shutters=True), Hole(11.3, 0.95, 0.95, 1.25, shutters=True)]
    K.body(-X, YM, X, YB, 0, 3.4, "wall", front=low,
           back=[Hole(u, 1.0, 0.9, 1.2, shutters=True) for u in (2.5, 6.5, 10.5)], left=[Hole(2.9, 1.0, 0.9, 1.2, shutters=True)], right=[Hole(2.0, 1.0, 0.9, 1.2, shutters=True)],
           base=(0.06, 0.0, "rubble"))
    up = [Hole(u, 3.75, 1.05, 2.15, "window", 0.25, trim="stone", sill=False, shutters=True) for u in (1.7, 4.1, 6.5, 8.9, 11.3)]
    K.body(-X, YM, X, YB, 3.4, 6.7, "wall", front=up,
           back=[Hole(u, 4.4, 0.95, 1.3, trim="stone", shutters=True) for u in (2.5, 6.5, 10.5)], left=[Hole(1.7, 4.4, 0.95, 1.3, trim="stone", shutters=True), Hole(4.2, 4.4, 0.95, 1.3, trim="stone", shutters=True)],
           right=[Hole(1.7, 4.4, 0.95, 1.3, trim="stone", shutters=True)])
    K.box((-X - 0.04, YM - 0.04, 3.34), (X + 0.04, YB + 0.04, 3.5), "stone")
    quoins(K, -X, YM, X, YB, 3.5, 6.5)
    K.hip(-X, YM, X, YB, 6.7, 0.42)
    # The arcade: piers of limestone, round arches, a terrace over it.
    pier, n = 0.62, 5
    w = (2 * X - pier * (n + 1)) / n
    arches = [Hole(pier + w / 2 + i * (w + pier), 0, w, 2.85, "open", None, trim="stone", tw=0.2, reveal="stone") for i in range(n)]
    dep = YM - YF
    K.wall((-X, YF), (X, YF), 0, 3.4, "rubble", arches, 0.5, both=True)
    K.wall((-X, YM), (-X, YF + 0.5), 0, 3.4, "rubble", [Hole((dep - 0.5) / 2, 0, 1.7, 2.7, "open", None, trim="stone", tw=0.18, reveal="stone")], 0.45, both=True)
    K.wall((X, YF + 0.5), (X, YM), 0, 3.4, "rubble", [Hole((dep - 0.5) / 2, 0, 1.7, 2.7, "open", None, trim="stone", tw=0.18, reveal="stone")], 0.45, both=True)
    for i in range(n + 1):
        x = -X + i * (w + pier)
        K.solid((x, YF, -DEEP), (x + pier, YF + 0.5, 3.4))
        K.box((x - 0.05, YF - 0.05, 1.52), (x + pier + 0.05, YF + 0.55, 1.66), "stone")          # the imposts
        K.box((x - 0.05, YF - 0.05, -0.02), (x + pier + 0.05, YF + 0.55, 0.22), "stone")
    K.solid((-X, YF, 2.9), (X, YM, 3.5))
    K.block((-X - 0.06, YF - 0.06, -DEEP), (X + 0.06, YM, 0), "rubble")
    K.box((-X - 0.12, YF - 0.12, -0.12), (X + 0.12, YM, 0.012), "stone")
    K.steps(-X + 0.4, X - 0.4, YF - 0.12, 5, "stone")
    for i in range(9):
        x = -X + 0.7 + i * (2 * X - 1.4) / 8
        K.beam((x, YF + 0.4, 3.24), (x, YM, 3.24), 0.16, 0.2)
    K.box((-X + 0.1, YF + 0.1, 3.34), (X - 0.1, YM, 3.4), "timber")
    K.box((-X - 0.1, YF - 0.1, 3.4), (X + 0.1, YM, 3.56), "stone")
    K.box((-X + 0.1, YF + 0.1, 3.56), (X - 0.1, YM, 3.58), "clay")
    posts = [-X + 0.12 + (2 * X - 0.24) * i / 4 for i in range(5)]
    for x in posts:
        K.box((x - 0.2, YF - 0.08, 3.56), (x + 0.2, YF + 0.32, 4.62), "stone")
        K.box((x - 0.25, YF - 0.13, 4.62), (x + 0.25, YF + 0.37, 4.72), "stone")
    for a, b in zip(posts, posts[1:]):
        K.balustrade((a + 0.2, YF + 0.12), (b - 0.2, YF + 0.12), 3.56)
    for s in (-1, 1):
        K.balustrade((s * (X - 0.12), YF + 0.32), (s * (X - 0.12), YM), 3.56)
    K.solid((-X, YF, 3.5), (X, YF + 0.25, 4.65))
    for x in (posts[1], posts[3]):
        K.pot((x, YF + 0.12, 4.72), 0.24, 0.36, 0.45)
    # The tower at the back on the right.
    tx0, ty0, tx1, ty1 = 4.5, 1.2, 8.3, 5.0
    K.body(tx0, ty0, tx1, ty1, 0, 7.2, "rubble", front=[Hole(3.05, 1.2, 0.7, 1.1, "window", None, trim="stone", bars=True), Hole(3.05, 4.3, 0.7, 1.2, "window", None, trim="stone")],
           right=[Hole(1.9, 1.2, 0.8, 1.2, "window", None, trim="stone", bars=True), Hole(1.9, 4.3, 0.8, 1.3, "window", None, trim="stone", shutters=True)],
           back=[Hole(1.9, 4.3, 0.8, 1.3, "window", None, trim="stone", shutters=True)], base=(0.08, 0.3, "rubble"))
    K.box((tx0 - 0.1, ty0 - 0.1, 7.1), (tx1 + 0.1, ty1 + 0.1, 7.3), "stone")
    lof = lambda: [Hole(1.1, 7.75, 0.95, 1.6, "open", None, trim="stone", reveal="stone"), Hole(2.7, 7.75, 0.95, 1.6, "open", None, trim="stone", reveal="stone")]
    for a, b in (((tx0, ty0), (tx1, ty0)), ((tx1, ty0), (tx1, ty1)), ((tx1, ty1), (tx0, ty1)), ((tx0, ty1), (tx0, ty0))):
        K.wall(a, b, 7.3, 9.9, "wall", lof(), 0.3, both=True)
    K.box((tx0 + 0.1, ty0 + 0.1, 7.3), (tx1 - 0.1, ty1 - 0.1, 7.34), "timber")
    K.solid((tx0, ty0, 7.2), (tx1, ty1, 9.9))
    K.hip(tx0, ty0, tx1, ty1, 9.9, 0.5, 0.4)
    # Life under the arches: tables, wine jars, a lantern in each second one, a climbing rose.
    for x in (-4.7, 4.2):
        K.table(x, -3.15, 1.5, 0.8)
        for s in (-1, 1):
            K.bench(x, -3.15 + s * 0.7, 1.4)
        K.lathe((x + 0.3, -3.1, 0.78), [(0.06, 0), (0.1, 0.1), (0.05, 0.2), (0.07, 0.26)], "clay", 8)
        K.lathe((x - 0.25, -3.25, 0.78), [(0.035, 0), (0.05, 0.1)], "clay", 8)
    for x, y, h in ((-1.5, -2.15, 1.05), (-1.95, -2.05, 0.9), (1.55, -2.1, 1.0)):
        K.amphora((x, y, 0), h)
    for i in (0, 2, 4):
        K.lantern((-X + pier + w / 2 + i * (w + pier), YF + 0.9, 2.75))
    K.climber([(-X + 0.25, YF - 0.05, -0.8), (-X + 0.35, YF - 0.05, 1.6), (-X + 0.5, YF - 0.05, 3.2), (-X + 1.9, YF - 0.1, 3.9), (-X + 3.6, YF - 0.1, 4.2)], 0.7, 1500, 0.55, (0, -1, 0))
    K.pot((-1.6, YF - 0.45 + 0.05, -0.02), 0.27, 0.45, 0.3)
    K.pot((1.6, YF - 0.45 + 0.05, -0.02), 0.27, 0.45, 0.3)
    K.chimney(-4.2, 2.6, 7.2, 9.0, "wall")
    return K


def cyclades():
    K = Kit()
    r = 0.16
    # The lower cube with a terrace on its roof; the upper one on its back left.
    K.body(-4.2, -3.0, 2.0, 3.4, 0, 3.75, "white", round_=r,
           front=[Hole(1.35 - r, 1.0, 0.85, 1.1, shutters=True, sill=True), Hole(3.6 - r, 0, 1.15, 2.35, "door", None, trim="dome", tw=0.12)],
           left=[Hole(2.0, 1.1, 0.8, 1.0, shutters=True), Hole(4.4, 1.1, 0.8, 1.0, shutters=True)], back=[Hole(1.6, 1.2, 0.7, 0.8), Hole(4.4, 1.2, 0.7, 0.8)], base=(0.05, 0.12, "stone"), solid=False)
    K.solid((-4.2, -3.0, -DEEP), (2.0, 3.4, 3.25))                       # (up to the terrace; its parapets)
    for lo, hi in (((-4.2, -3.0), (2.0, -2.74)), ((-4.2, -3.0), (-3.94, 0.3)), ((1.74, -0.9), (2.0, 3.4))):
        K.solid((*lo, 3.2), (*hi, 3.86))
    K.box((-4.1, -2.9, 3.2), (1.9, 3.3, 3.25), "clay")
    for a, b in (((-4.2 + 0.24, -2.76), (1.76, -2.76)), ((-3.96, 3.16), (-3.96, -2.76))):
        d = V((b[0] - a[0], b[1] - a[1], 0))
        K.wall(b, a, 3.24, 3.75, "white")
    K.coping(-4.08, -2.88, 1.88, 3.28, 3.75, 0.26, 0.2, "white", ("right", "back"))
    K.beam((1.88, -1.2, 3.75), (1.88, 3.28, 3.75), 0.26, 0.2, "white", 10)
    K.wall((1.76, 3.16), (1.76, -1.2), 3.24, 3.75, "white")
    K.box((1.7, -2.76, 3.2), (2.0, -1.2, 3.255), "stone")
    K.body(-4.2, 0.2, 0.2, 3.4, 3.24, 6.2, "white", round_=r,
           front=[Hole(1.2 - r, 3.25, 1.0, 2.1, "door", 0.0, trim=None), Hole(3.1 - r, 4.2, 0.8, 1.0, shutters=True)],
           left=[Hole(1.6 - r, 4.3, 0.75, 0.95, shutters=True)], right=[Hole(1.6 - r, 4.3, 0.75, 0.95, shutters=True)], back=[Hole(2.2, 4.4, 0.7, 0.8)])
    K.box((-4.1, 0.3, 5.85), (0.1, 3.3, 5.9), "white")
    for a, b in (((-3.96, 0.44), (-0.04, 0.44)), ((-0.04, 0.44), (-0.04, 3.16)), ((-0.04, 3.16), (-3.96, 3.16)), ((-3.96, 3.16), (-3.96, 0.44))):
        K.wall(b, a, 5.88, 6.2, "white")
    K.coping(-4.08, 0.32, 0.08, 3.28, 6.2, 0.26, 0.2, "white")
    # A low side room behind the stairs, a little vault on it.
    K.body(2.0, -0.7, 4.7, 3.2, 0, 2.5, "white", round_=r, right=[Hole(1.9 - r, 1.0, 0.75, 0.9, shutters=True)], base=(0.05, 0.12, "stone"))
    n = 14
    vs = [(x, -0.7 + 1.95 - 1.95 * math.cos(math.pi * i / n), 2.45 + 0.95 * math.sin(math.pi * i / n)) for x in (2.0, 4.7) for i in range(n + 1)]
    K.poly(vs, [(i, n + 1 + i, n + 2 + i, i + 1) for i in range(n)], "white", smooth=True)
    K.poly(vs[n + 1:], [tuple(range(n + 1))[::-1]], "white")
    K.solids.append(vs)
    # The stairs up the side to the terrace.
    m, rise, run = 13, 3.24 / 13, 0.31
    low = 3                                                            # (steps on down into the ground)
    x0 = 2.0 + m * run
    for k in range(-low, m):
        K.box((x0 - run * (k + 1), -2.55, -DEEP if k < 2 else 0), (x0 - run * k, -1.25 + 0.55, rise * (k + 1)), "white", (0.98, 0.98, 0.98))
        K.box((x0 - run * (k + 1) - 0.0, -2.52, rise * (k + 1)), (x0 - run * k + 0.02, -0.72, rise * (k + 1) + 0.035), "stone")
    xf, zf = x0 + low * run, -low * rise
    K.solids.append([(xf, y, z) for y in (-2.55, -0.7) for z in (-DEEP, zf)] + [(2.0, y, z) for y in (-2.55, -0.7) for z in (-DEEP, 3.24)])
    K.box((2.0, -2.55, -DEEP), (x0, -0.7, 0), "white")
    pr = [(xf + 0.05, -DEEP), (xf + 0.05, zf + 0.6), (2.0, 3.24 + 0.55), (2.0, -DEEP)]
    vs = [(x, y, z) for y in (-2.75, -2.55) for x, z in pr]
    K.poly(vs, [(3, 2, 1, 0)[::-1], (4, 5, 6, 7)[::-1], (0, 4, 5, 1)[::-1], (1, 5, 6, 2)[::-1]], "white")
    K.beam((xf + 0.05, -2.65, zf + 0.6), (1.95, -2.65, 3.79), 0.24, 0.16, "white", 10)
    K.solids.append([(xf + 0.05, y, z) for y in (-2.75, -2.55) for z in (-DEEP, zf + 0.6)] + [(2.0, y, z) for y in (-2.75, -2.55) for z in (-DEEP, 3.8)])
    # A reed roof on the terrace, pots, a bench by the door, the bougainvillea.
    K.pergola(-3.9, -2.5, -0.9, 0.2, 5.35, [(-3.7, -2.3), (-1.1, -2.3)], vine=0, post_w=0.12)
    for i in range(46):
        x = -3.95 + 3.1 * i / 45
        K.beam((x, -2.75 + R(-0.06, 0.06), 5.63), (x, 0.2, 5.63 + R(-0.01, 0.01)), 0.06, 0.05, "reed", 5, (R(0.8, 1.1),) * 3)
    K.steps(-1.55, 0.35, -3.05, 5, "stone", land=0.45)
    K.block((-4.1, -3.5, -DEEP), (-1.75, -3.0, 0.42), "white")
    K.box((-4.12, -3.53, 0.42), (-1.73, -3.0, 0.47), "stone")
    K.pot((-3.75, -3.25, 0.47), 0.2, 0.34, 0.6)
    K.pot((-2.1, -3.25, 0.47), 0.16, 0.26, 0.1)
    for k, p in ((2, 0.7), (5, 0.1), (8, 0.8)):
        K.pot((x0 - run * (k + 0.5), -2.35, rise * (k + 1) + 0.035), 0.14, 0.24, p)
    K.climber([(0.95, -3.05, -0.9), (1.05, -3.05, 1.4), (0.9, -3.05, 2.6), (-0.2, -3.05, 3.1), (-1.8, -3.05, 3.5)], 0.66, 1700, 0.74, (0, -1, 0))
    K.box((-3.6, 2.3, 6.0), (-3.05, 2.85, 7.0), "white")
    K.lathe((-3.32, 2.57, 7.0), [(0.3, 0), (0.33, 0.06), (0.2, 0.1), (0.2, 0.3), (0.26, 0.34), (0.001, 0.46)], "white", 12)
    K.shift(-1.2)                                                      # (the stairs count too: its middle)
    return K


def townhouse():
    K = Kit()
    X, Y0, Y1 = 3.9, -3.1, 3.3
    T = dict(trim="stone")
    K.body(-X, Y0, X, Y1, 0, 3.3, "wall", front=[Hole(1.35, 0.95, 1.0, 1.35, shutters=True, **T), Hole(3.9, 0, 1.35, 2.65, "door", None, tw=0.2, **T), Hole(6.4, 0.95, 1.0, 1.35, shutters=True, **T)],
           left=[Hole(1.8, 1.0, 0.9, 1.25, shutters=True, **T), Hole(4.6, 1.0, 0.9, 1.25, shutters=True, **T)], right=[Hole(1.8, 1.0, 0.9, 1.25, shutters=True, **T), Hole(4.6, 1.0, 0.9, 1.25, shutters=True, **T)],
           back=[Hole(2.2, 1.0, 0.9, 1.25, shutters=True, **T), Hole(5.6, 1.0, 0.9, 1.25, shutters=True, **T)], base=(0.07, 0.42, "rubble"))
    K.box((-X - 0.05, Y0 - 0.05, 3.25), (X + 0.05, Y1 + 0.05, 3.42), "stone")
    K.body(-X, Y0, X, Y1, 3.3, 6.5, "wall", front=[Hole(1.35, 4.15, 1.0, 1.45, shutters=True, **T), Hole(3.9, 3.62, 1.15, 2.2, "window", 0.28, sill=False, shutters=True, **T), Hole(6.45, 4.15, 1.0, 1.45, shutters=True, **T)],
           left=[Hole(1.8, 4.2, 0.9, 1.35, shutters=True, **T), Hole(4.6, 4.2, 0.9, 1.35, shutters=True, **T)], right=[Hole(1.8, 4.2, 0.9, 1.35, shutters=True, **T), Hole(4.6, 4.2, 0.9, 1.35, shutters=True, **T)],
           back=[Hole(2.2, 4.2, 0.9, 1.35, shutters=True, **T), Hole(5.6, 4.2, 0.9, 1.35, shutters=True, **T)])
    quoins(K, -X, Y0, X, Y1, 0.45, 3.25)
    quoins(K, -X, Y0, X, Y1, 3.42, 6.3)
    K.hip(-X, Y0, X, Y1, 6.5, 0.45, 0.5)
    K.chimney(1.9, 1.6, 7.2, 8.7, "wall")
    # The balcony on two scrolls.
    bx, by = 1.35, Y0 - 0.95
    K.box((-bx, by, 3.44), (bx, Y0, 3.58), "stone")
    K.box((-bx - 0.05, by - 0.05, 3.53), (bx + 0.05, Y0, 3.6), "stone")
    K.solid((-bx, by, 3.44), (bx, Y0, 4.5))
    for x in (-1.0, 1.0):
        for a, b, h in ((0, 0.75, 0.14), (0, 0.55, 0.28), (0, 0.3, 0.42)):
            K.box((x - 0.09, Y0 - b, 3.44 - h), (x + 0.09, Y0, 3.44 - h + 0.15), "stone")
    K.railing((-bx, by + 0.03), (bx, by + 0.03), 3.6)
    K.railing((-bx, Y0), (-bx, by + 0.03), 3.6)
    K.railing((bx, by + 0.03), (bx, Y0), 3.6)
    for x in (-1.0, 1.0):
        K.pot((x, by + 0.25, 3.6), 0.16, 0.26, 0.75)
    K.bush((-0.0, by - 0.02, 3.75), (0.7, 0.12, 0.2), 170, 0.6)
    K.awning(1.75, 3.6, Y0, 2.95)
    K.steps(-1.0, 1.0, Y0, 6, "stone", land=0.55, sides=True)
    K.pot((-2.95, Y0 - 0.4, -0.35), 0.3, 0.85, 0.25)
    K.climber([(-3.55, Y0 - 0.03, -0.8), (-3.6, Y0 - 0.03, 2.0), (-3.55, Y0 - 0.03, 3.6), (-3.3, Y0 - 0.03, 5.6)], 0.4, 620, 0.0, (0, -1, 0))
    K.lantern((-0.98, Y0 - 0.3, 2.75))
    K.beam((-0.98, Y0, 3.1), (-0.98, Y0 - 0.33, 3.1), 0.03, 0.03, "iron")
    return K


def stonehouse():
    K = Kit()
    T = dict(trim="stone")
    ax0, ax1, y0, y1 = -4.6, 0.4, -2.7, 3.1
    K.body(ax0, y0, ax1, y1, 0, 5.3, "rubble", front=[Hole(1.25, 1.0, 0.85, 1.15, shutters=True, **T), Hole(3.4, 0, 1.2, 2.45, "door", None, tw=0.22, **T), Hole(1.25, 3.7, 0.85, 1.1, shutters=True, **T), Hole(3.55, 3.7, 0.85, 1.1, shutters=True, **T)],
           left=[Hole(2.9, 1.1, 0.8, 1.05, shutters=True, **T), Hole(2.9, 3.7, 0.8, 1.05, shutters=True, **T)], back=[Hole(1.4, 3.7, 0.8, 1.05, shutters=True, **T), Hole(3.6, 1.1, 0.8, 1.05, shutters=True, **T)],
           right=[Hole(2.9, 4.0, 0.6, 0.8, **T)], base=(0.1, 0.35, "rubble"))
    K.gable(ax0, y0, ax1, y1, 5.3, 0.46, "rubble", holes=((Hole(2.9, 5.65, 0.5, 0.6, "window", None, trim="stone", sill=False),), (Hole(2.9, 5.65, 0.5, 0.6, "window", None, trim="stone", sill=False),)))
    bx1, by0, by1 = 4.6, -1.7, 2.7
    K.body(ax1, by0, bx1, by1, 0, 3.0, "rubble", front=[Hole(1.2, 0, 1.0, 2.15, "door", 0.18, **T), Hole(3.1, 0.95, 0.9, 1.1, shutters=True, **T)], right=[Hole(2.2, 1.0, 0.85, 1.05, shutters=True, **T)],
           back=[Hole(2.1, 1.2, 0.8, 0.8, bars=True, **T)], base=(0.1, 0.3, "rubble"))
    K.gable(ax1, by0, bx1, by1, 3.0, 0.42, "rubble", open_=("left",))
    # A paved yard before the wing, the vine over it.
    K.block((ax1 + 0.1, y0 - 1.5, -DEEP), (bx1 + 0.35, by0, -0.05), "rubble")
    K.box((ax1 + 0.06, y0 - 1.55, -0.12), (bx1 + 0.4, by0, 0.0), "stone")
    K.pergola(ax1 + 0.15, y0 - 1.4, bx1 + 0.3, by0 + 0.1, 2.55, [(ax1 + 0.35, y0 - 1.2), (2.6, y0 - 1.2), (bx1 + 0.1, y0 - 1.2)], vine=900)
    for i in range(16):                                               # grapes
        q = V((R(ax1 + 0.5, bx1), R(y0 - 1.3, by0 - 0.3), 2.5))
        for k in range(9):
            f = k / 9
            c = q + V((R(-0.07, 0.07) * (1 - f), R(-0.07, 0.07) * (1 - f), -0.3 * f))
            K.lathe(c, [(0.001, -0.035), (0.036, 0), (0.001, 0.035)], "grape", 5)
    K.beam((bx1 + 0.12, y0 - 1.28, -0.3), (bx1 + 0.08, y0 - 1.15, 2.6), 0.13, 0.13, "timber", 7, (0.6, 0.52, 0.45), 0.07)
    K.table(3.0, y0 - 0.45, 1.3, 0.75)
    for s in (-1, 1):
        K.bench(3.0, y0 - 0.45 + s * 0.62, 1.2)
    K.amphora((0.85, by0 - 0.35, 0), 0.95)
    K.steps(-1.9, -0.5 + 0.1, y0 - 0.1, 5, "stone", land=0.45)
    K.steps(1.0, 2.2, y0 - 1.5, 4, "stone")
    K.pot((-3.0, y0 - 0.4, -0.3), 0.26, 0.6, 0.35)
    K.pot((-2.3, y0 - 0.38, -0.3), 0.2, 0.42, 0.7)
    K.chimney(-3.3, 1.9, 5.6, 7.8, "rubble")
    # Firewood along the left wall.
    for k in range(4):
        for i in range(9 - k):
            y = 0.9 + 0.2 * i + 0.1 * k
            K.beam((ax0 - 0.55, y, 0.0 + 0.17 * k), (ax0 - 0.08, y, 0.0 + 0.17 * k), 0.19, 0.19, "timber", 7, (R(0.7, 1.15),) * 3)
    K.block((ax0 - 0.6, 0.7, -DEEP), (ax0, 2.8, -0.09), "rubble")
    return K


def chapel():
    K = Kit()
    r = 0.14
    X, Y0, Y1 = 2.7, -3.9, 2.9
    K.body(-X, Y0, X, Y1, 0, 3.9, "white", round_=r, front=[Hole(X - r, 0, 1.35, 2.6, "door", None, trim="dome", tw=0.16)],
           left=[Hole(1.7, 1.7, 0.5, 1.2, "window", None, trim="stone", bars=True), Hole(4.7, 1.7, 0.5, 1.2, "window", None, trim="stone", bars=True)],
           right=[Hole(1.7, 1.7, 0.5, 1.2, "window", None, trim="stone", bars=True), Hole(4.7, 1.7, 0.5, 1.2, "window", None, trim="stone", bars=True)], base=(0.08, 0.14, "stone"))
    K.box((-X + 0.1, Y0 + 0.1, 3.55), (X - 0.1, Y1 - 0.1, 3.6), "white")
    for a, b in (((-X + 0.24, Y0 + 0.24), (X - 0.24, Y0 + 0.24)), ((X - 0.24, Y0 + 0.24), (X - 0.24, Y1 - 0.24)), ((X - 0.24, Y1 - 0.24), (-X + 0.24, Y1 - 0.24)), ((-X + 0.24, Y1 - 0.24), (-X + 0.24, Y0 + 0.24))):
        K.wall(b, a, 3.58, 3.9, "white")
    K.coping(-X + 0.12, Y0 + 0.12, X - 0.12, Y1 - 0.12, 3.9, 0.27, 0.2, "white")
    # The apse.
    K.lathe((0, Y1, 0), [(1.5, -DEEP), (1.5, 0), (1.5, 0.8), (1.5, 1.6), (1.5, 2.5), (1.58, 2.55), (1.58, 2.68), (1.46, 2.7)], "white", 14, a0=0, a1=math.pi)
    K.lathe((0, Y1, 2.7), [(1.46 * math.cos(math.pi / 2 * i / 7), 1.2 * math.sin(math.pi / 2 * i / 7)) for i in range(8)], "white", 14, a0=0, a1=math.pi)
    K.solid((-1.3, Y1, -DEEP), (1.3, Y1 + 1.2, 3.2))
    # The drum with its windows, the blue dome, a cross of iron on a ball.
    c = (0, 0.55, 0)
    rd = 1.85
    K.lathe(c, [(rd + 0.12, 3.6), (rd + 0.12, 3.75), (rd, 3.8), (rd, 4.4), (rd, 5.0), (rd + 0.08, 5.04), (rd + 0.13, 5.12), (rd + 0.13, 5.2), (rd, 5.24)], "white", 28)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        d = V((math.cos(a), math.sin(a), 0))
        t = V((0, 0, 1)).cross(d)
        o = V(c) + d * (rd + 0.012)
        pts = [(-0.17, 4.05), (0.17, 4.05)] + [(0.17 * math.cos(math.pi * k / 8), 4.65 + 0.17 * math.sin(math.pi * k / 8)) for k in range(9)]
        K.poly([o + t * u + V((0, 0, z)) for u, z in pts], [tuple(range(len(pts)))], "glass")
        for s in (-1, 1):
            K.beam(o + t * 0.2 * s + V((0, 0, 4.0)), o + t * 0.2 * s + V((0, 0, 4.7)), 0.07, 0.07, "dome")
        K.beam(o - t * 0.26 + V((0, 0, 4.02)), o + t * 0.26 + V((0, 0, 4.02)), 0.1, 0.07, "dome")
        for k in range(6):
            p, q = (o + t * 0.2 * math.cos(math.pi * j / 6) + V((0, 0, 4.67 + 0.2 * math.sin(math.pi * j / 6))) for j in (k, k + 1))
            K.beam(p, q, 0.07, 0.07, "dome")
    K.lathe((0, 0.55, 5.24), [(rd * math.cos(math.pi / 2 * i / 12), 1.72 * math.sin(math.pi / 2 * i / 12)) for i in range(12)] + [(0.12, 1.72)], "dome", 32)
    K.lathe((0, 0.55, 6.94), [(0.2, 0), (0.22, 0.08), (0.1, 0.14), (0.08, 0.24), (0.15, 0.32), (0.17, 0.42), (0.1, 0.52), (0.001, 0.55)], "white", 12)
    K.beam((0, 0.55, 7.45), (0, 0.55, 8.15), 0.05, 0.05, "iron")
    K.beam((-0.2, 0.55, 7.92), (0.2, 0.55, 7.92), 0.05, 0.05, "iron")
    K.solids.append([(rd * math.cos(math.tau * i / 10) * f, 0.55 + rd * math.sin(math.tau * i / 10) * f, z) for i in range(10) for f, z in ((1, 3.7), (1, 5.3), (0.6, 6.6))])
    # The bell wall over the door.
    top = [(3.0, 5.9), (2.7, 6.1), (2.35, 6.65), (1.8, 7.0), (1.5, 7.08), (1.2, 7.0), (0.65, 6.65), (0.3, 6.1), (0, 5.9)]
    bells = lambda: [Hole(0.85, 4.75, 0.72, 1.35, "open", None, trim="dome", tw=0.09), Hole(2.15, 4.75, 0.72, 1.35, "open", None, trim="dome", tw=0.09)]
    K.wall((-1.5, Y0), (1.5, Y0), 3.85, 5.9, "white", bells(), 0.42, both=True, top=top)
    K.wall((1.5, Y0 + 0.42), (-1.5, Y0 + 0.42), 3.6, 3.9, "white")
    pr = [(u - 1.5, z) for u, z in top]
    for (u, z), (w, q) in zip(pr, pr[1:]):
        K.beam((u, Y0 + 0.21, z), (w, Y0 + 0.21, q), 0.52, 0.09, "white")
    K.beam((0, Y0 + 0.21, 7.1), (0, Y0 + 0.21, 7.7), 0.05, 0.05, "iron")
    K.beam((-0.17, Y0 + 0.21, 7.5), (0.17, Y0 + 0.21, 7.5), 0.05, 0.05, "iron")
    for x in (-0.65, 0.65):
        K.beam((x - 0.4, Y0 + 0.21, 5.86), (x + 0.4, Y0 + 0.21, 5.86), 0.09, 0.09)
        K.lathe((x, Y0 + 0.21, 5.27), [(0.25, 0), (0.24, 0.05), (0.18, 0.16), (0.14, 0.36), (0.1, 0.45), (0.03, 0.5), (0.03, 0.58)], "bronze", 14)
        K.lathe((x, Y0 + 0.21, 5.27), [(0.001, 0.42), (0.23, 0.02)], "iron", 10)
        K.lathe((x, Y0 + 0.21, 5.18), [(0.001, 0), (0.045, 0.05), (0.001, 0.1)], "iron", 6)
    K.solid((-1.5, Y0, 3.8), (1.5, Y0 + 0.42, 7.0))
    # Buttresses, the steps, two cypress pots.
    for s in (-1, 1):
        for y in (-1.4, 1.5):
            x0, x1 = sorted((s * X, s * (X + 0.5)))
            pts = [(s * X, 0 - DEEP), (s * (X + 0.55), -DEEP), (s * (X + 0.5), 1.4), (s * X, 2.7)]
            vs = [(x, yy, z) for yy in (y - 0.28, y + 0.28) for x, z in pts]
            f = [(0, 1, 2, 3), (7, 6, 5, 4), (1, 5, 6, 2), (2, 6, 7, 3)]
            K.poly(vs, f if s > 0 else [q[::-1] for q in f], "white")
            K.solids.append(vs)
        K.pot((s * 1.55, Y0 - 0.42, -0.02), 0.24, 0.42)
        K.bush((s * 1.55, Y0 - 0.42, 1.05), (0.25, 0.25, 0.72), 420, 0.0, 0.08)
    K.steps(-1.95, 1.95, Y0 - 0.05, 5, "stone", land=0.8)
    return K


def towerhouse():
    K = Kit()
    T = dict(trim="stone")
    x0, y0, x1, y1 = -4.4, -2.6, 0.0, 1.9
    nar = lambda u, z: Hole(u, z, 0.5, 0.95, "window", None, trim="stone", tw=0.12)
    K.body(x0, y0, x1, y1, 0, 8.6, "rubble", front=[Hole(2.2, 0, 1.15, 2.35, "door", None, tw=0.22, **T), nar(2.2, 3.6), Hole(2.2, 6.2, 0.95, 1.4, "window", None, shutters=True, **T)],
           left=[nar(2.25, 1.8), Hole(2.25, 6.2, 0.95, 1.4, "window", None, shutters=True, **T)], back=[nar(2.2, 3.6), Hole(2.2, 6.2, 0.95, 1.4, "window", None, shutters=True, **T)],
           right=[Hole(2.25, 6.2, 0.95, 1.4, "window", None, shutters=True, **T), nar(1.0, 4.4)], base=(0.14, 0.6, "rubble"))
    quoins(K, x0, y0, x1, y1, 0.6, 8.3)
    for z in (3.15, 5.7):
        K.box((x0 - 0.06, y0 - 0.06, z), (x1 + 0.06, y1 + 0.06, z + 0.14), "stone")
    K.hip(x0, y0, x1, y1, 8.6, 0.5, 0.5)
    # Dove holes under the eaves.
    for i in range(5):
        for k in range(2):
            x = x0 + 1.0 + i * 0.6
            K.box((x - 0.08, y0 - 0.012, 7.95 + 0.26 * k - 0.0), (x + 0.08, y0 + 0.02, 8.12 + 0.26 * k), "iron")
        K.box((x0 + 0.7 + i * 0.6, y0 - 0.14, 7.86), (x0 + 1.3 + i * 0.6, y0, 7.92), "stone")
    # The wing.
    wx, wy0, wy1 = 4.8, -1.7, 2.6
    K.body(x1, wy0, wx, wy1, 0, 3.2, "wall", front=[Hole(1.4, 0.95, 0.95, 1.25, shutters=True, **T), Hole(3.5, 0.95, 0.95, 1.25, shutters=True, **T)], right=[Hole(2.15, 1.0, 0.9, 1.2, shutters=True, **T)],
           back=[Hole(1.4, 1.1, 0.8, 1.0, shutters=True, **T), Hole(3.4, 1.1, 0.8, 1.0, shutters=True, **T)], base=(0.08, 0.4, "rubble"))
    K.gable(x1, wy0, wx, wy1, 3.2, 0.44, "wall", open_=("left",), holes=((), (Hole(2.15, 3.45, 0.42, 0.42, "window", None, trim="stone", sill=False),)))
    K.chimney(3.4, 1.5, 3.6, 5.5, "wall")
    K.awning(0.55, 4.35, wy0, 2.95, 1.3, 0.5, ((0.93, 0.9, 0.82), (0.2, 0.42, 0.6)))
    K.bench(2.45, wy0 - 0.4, 1.3)
    K.block((0.14, wy0 - 1.2, -DEEP), (wx + 0.1, wy0, -0.04), "rubble")
    K.box((0.14, wy0 - 1.24, -0.12), (wx + 0.14, wy0, 0.0), "stone")
    K.amphora((0.65, wy0 - 0.4, 0), 0.95)
    K.amphora((1.15, wy0 - 0.32, 0), 0.8)
    K.pot((4.3, wy0 - 0.45, 0), 0.26, 0.5, 0.6)
    K.steps(-3.1, -1.3, y0 - 0.14, 6, "stone", land=0.45, sides=True)
    K.climber([(-0.35, y0 - 0.06, -0.8), (-0.4, y0 - 0.06, 2.4), (-0.6, y0 - 0.06, 4.8), (-1.0, y0 - 0.06, 6.4)], 0.48, 900, 0.0, (0, -1, 0))
    K.pot((-3.75, y0 - 0.5, -0.3), 0.3, 0.7, 0.3)
    return K


HOUSES = {f.__name__: f for f in (taverna, cyclades, townhouse, stonehouse, chapel, towerhouse, fishinn, drystone, boathouse, shepherd, limecot)}

build(HOUSES)
