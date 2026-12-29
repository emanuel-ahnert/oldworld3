"""The undead lands' towns' houses (TownHouse), modelled from shapes in real size like med_houses.py's:

    blender -b -P tools/pipeline/undead_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh undead)

necrotower the inn: a necromancer's tower of dark ashlar, spires, lancet windows, a skull over the gate
plaguehouse rotting timber framing, holes in its sagging roof, boarded windows, the red cross on its door
apothecary a boarded shop, its bow window full of glowing jars
plaguechapel a boarded chapel, its belfry sliding off
homestead  a family's house of fieldstone, its slate roof patched with boards, a lit porch, a wood shed
rothouse   thatch gone to moss and mushrooms, the walls slumped
ruinhouse  (in the wild) roofless walls of fieldstone, charred rafters
bonehut    (in the wild) a hut of bones, hides and stakes
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *

SW = lambda u, z, w=0.85, h=1.8, **o: Hole(u, z, w, h, "window", **{**dict(arch=0.7, pointed=True, deep=0.28, lead=True, trim="stone", tw=0.15), **o})
BW = lambda u, z, w=0.8, h=1.05, **o: Hole(u, z, w, h, "window", **{**dict(deep=0.1, sill=False, trim="timber", proud=0.08, tw=0.1), **o})
ROT = {"row": 0.32, "wid": 0.25, "rag": 0.06, "tone": (0.5, 1.15), "miss": 0.05}
CROSS = rgb(0.55, 0.08, 0.06)
MOSS = rgb(0.75, 0.9, 0.45)


def boarded(K, W, u, z, w, h, n=3):
    """Boards nailed across a window."""
    for i in range(n):
        zz = z + h * (i + 0.5) / n
        c, t = R(0.6, 1.0), R(-0.13, 0.13)
        a, b = W.at(u - w / 2 - R(0.08, 0.25), 0.13, zz - t), W.at(u + w / 2 + R(0.08, 0.25), 0.13, zz + t)
        K.beam(a, b, 0.045, 0.19, "board", 0, (c, c, c))


def shelf(K, W, u, z, r):
    """Fungus growing out of a wall."""
    for i in range(3):
        c, k = W.at(u + R(-0.2, 0.2), 0.02, z + 0.22 * i), R(0.7, 1.1) * r
        K.ball(c, k, "fungus", (R(0.8, 1.1), R(0.8, 1.0), R(0.6, 0.9)), 9, 5, (1, 1, 0.32))


def slump(K, m, seed=0.0, lean=0.03, sink=0.25, z0=0.3):
    """The whole house gives way: leans, sinks toward one corner, bulges."""
    def fn(p):
        if p.z < z0:
            return p
        k = p.z - z0
        return V((p.x + lean * k + 0.05 * math.sin(p.z * 1.3 + seed) * min(1, k), p.y + 0.35 * lean * k, p.z - sink * 0.05 * k * (0.5 + 0.12 * p.x) + 0.03 * math.sin(p.x * 1.1 + seed) * min(1, k)))
    K.bend(m, fn)


def brazier(K, x, y, z):
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        K.beam((x + 0.28 * math.cos(a), y + 0.28 * math.sin(a), z), (x - 0.1 * math.cos(a), y - 0.1 * math.sin(a), z + 1.0), 0.045, 0.045, "iron")
    K.lathe((x, y, z + 0.85), [(0.08, 0), (0.28, 0.12), (0.34, 0.32), (0.3, 0.32), (0.25, 0.16), (0.001, 0.12)], "iron", 10)
    for i in range(9):
        a, r = R(0, 6.28), R(0, 0.2)
        q = (x + r * math.cos(a), y + r * math.sin(a), z + 1.05)
        K.lathe(q, [(0.05, 0), (0.07, 0.1), (0.035, 0.28), (0.001, R(0.35, 0.6))], "glow", 6)
    K.solid((x - 0.2, y - 0.2, z - 0.4), (x + 0.2, y + 0.2, z + 1.2))


def pinnacle(K, x, y, z, s, h, key="ashlar"):
    K.box((x - s, y - s, z), (x + s, y + s, z + s * 1.2), key)
    K.box((x - s * 1.2, y - s * 1.2, z + s * 1.2), (x + s * 1.2, y + s * 1.2, z + s * 1.5), "stone")
    b = z + s * 1.5
    K.poly([(x - s, y - s, b), (x + s, y - s, b), (x + s, y + s, b), (x - s, y + s, b), (x, y, b + h)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], key, (0.85, 0.85, 0.85))
    for k in range(1, 5):                                             # crockets up its edges
        f = k / 5
        for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            q = V((x + a * s * (1 - f), y + c * s * (1 - f), b + h * f))
            K.beam(q, q + V((a, c, 0.7)) * s * 0.4, 0.05, 0.05, key, 4, (0.8, 0.8, 0.8), 0.01)


def necrotower():
    K = Kit()
    K.roofing = {"slate": {"row": 0.34, "wid": 0.29, "rag": 0.03, "tone": (0.55, 1.15), "round": True}}
    # A broad foot, the tower on it, three tiers.
    X, Y0, Y1 = 4.6, -3.3, 4.2
    D = Hole(X, 0, 1.7, 3.0, "door", 1.2, pointed=True, trim="stone", tw=0.28, deep=0.5)
    F = K.body(-X, Y0, X, Y1, 0, 4.4, "ashlar", front=[SW(1.9, 1.2), D, SW(7.3, 1.2)], left=[SW(2.2, 1.2), SW(5.3, 1.2)], right=[SW(2.2, 1.2), SW(5.3, 1.2)], back=[SW(3, 1.2), SW(6.2, 1.2)], base=(0.25, 0.5, "ashlar"))
    for z in (0.5, 4.25):
        K.box((-X - 0.14, Y0 - 0.14, z), (X + 0.14, Y1 + 0.14, z + 0.2), "stone")
    K.merlons(-X - 0.1, Y0 - 0.1, X + 0.1, Y1 + 0.1, 4.45, 0.5, 0.75, 0.25, "ashlar", "point")
    t, cy = 2.9, 0.6
    m = K.mark()
    G = K.body(-t, cy - t, t, cy + t, 4.3, 10.6, "ashlar", front=[SW(1.75, 5.6, 0.9, 3.2, arch=0.9), SW(4.05, 5.6, 0.9, 3.2, arch=0.9)], left=[SW(2.9, 5.6, 1.0, 3.2, arch=0.9)], right=[SW(2.9, 5.6, 1.0, 3.2, arch=0.9)], back=[SW(2.9, 5.6, 1.0, 3.2, arch=0.9)])
    K.batter(m, 0, cy, 0.012, 4.3)
    K.lathe((0, cy, 0), [(0.001, 9.7), (1.0, 9.75), (1.04, 9.9)], "stone", 10) if False else None
    q = t * (1 - 0.012 * 6.3)
    for o, z in ((0.12, 10.4), (0.26, 10.55), (0.38, 10.7)):
        K.box((-q - o, cy - q - o, z), (q + o, cy + q + o, z + 0.17), "stone")
    K.merlons(-q - 0.36, cy - q - 0.36, q + 0.36, cy + q + 0.36, 10.85, 0.45, 0.85, 0.25, "ashlar", "point")
    # The lantern room: eight lit sides under the great spire.
    r = 1.75
    a0 = math.pi / 8
    P = [(r / math.cos(a0) * math.cos(a0 + math.tau * i / 8), cy + r / math.cos(a0) * math.sin(a0 + math.tau * i / 8)) for i in range(8)]
    for i in range(8):
        a, b = P[i], P[(i + 1) % 8]
        ln = math.dist(a, b)
        K.wall(a, b, 10.8, 13.4, "ashlar", [Hole(ln / 2, 11.3, 0.75, 1.75, "window", 0.65, pointed=True, trim="stone", tw=0.1, lead=True, sill=False, deep=0.2)])
        K.box((a[0] - 0.13, a[1] - 0.13, 10.8), (a[0] + 0.13, a[1] + 0.13, 13.5), "stone")
        pinnacle(K, a[0], a[1], 13.4, 0.15, 1.3)
    K.solids.append([(x, y, z) for x, y in P for z in (10.6, 13.4)])
    K.spire(0, cy, r + 0.2, 13.4, 6.4, "slate", 8, flare=0.7)
    # Buttresses at the corners of both tiers, flying across to the tower.
    for sx in (-1, 1):
        for y, sy in ((Y0, -1), (Y1, 1)):
            x = sx * X
            K.box((x - 0.5, y - 0.5, -DEEP), (x + 0.5, y + 0.5, 3.0), "ashlar")
            K.box((x - 0.4, y - 0.4, 3.0), (x + 0.4, y + 0.4, 5.4), "ashlar")
            K.box((x - 0.56, y - 0.56, 2.9), (x + 0.56, y + 0.56, 3.08), "stone")
            K.solid((x - 0.5, y - 0.5, -DEEP), (x + 0.5, y + 0.5, 5.4))
            pinnacle(K, x, y, 5.4, 0.36, 2.9)
            e = V((sx * (t - 0.1), cy + sy * (t - 0.1), 8.8))
            pts = [V((x, y, 5.7)).lerp(e, k / 6) + V((0, 0, 0.75 * math.sin(math.pi * k / 6) * 0.9)) for k in range(7)]
            K.slab(pts, 0.34, 0.5, "ashlar")
            pinnacle(K, sx * (q + 0.1), cy + sy * (q + 0.1), 11.2, 0.25, 2.2)
    # The gate: a pointed gable over it, a horned skull, chains, stairs between two braziers.
    for s in (-1, 1):
        K.beam((s * 1.7, Y0 - 0.25, 2.9), (0, Y0 - 0.25, 5.6), 0.5, 0.22, "stone")
        K.lathe((s * 1.42, Y0 - 0.32, 0), [(0.26, 0), (0.26, 0.25), (0.15, 0.36), (0.15, 2.5), (0.24, 2.66), (0.28, 2.95)], "stone", 10)
        K.solid((s * 1.42 - 0.2, Y0 - 0.5, -0.5), (s * 1.42 + 0.2, Y0, 2.9))
        brazier(K, s * 2.2, Y0 - 1.35, 0.0)
        K.block((s * 2.2 - 0.55, Y0 - 1.9, -DEEP), (s * 2.2 + 0.55, Y0 - 0.2, 0.0), "ashlar")
        for i in range(9):                                            # chains hanging from the corners
            K.ball((s * (X - 0.9), Y0 - 0.3, 4.1 - 0.17 * i), 0.055, "iron", (1, 1, 1), 6, 4, (0.6, 1, 1.4) if i % 2 else (1, 0.6, 1.4))
        c = V((s * (X - 0.9), Y0 - 0.3, 1.55))                          # a cage at the end, someone in it
        for k in range(8):
            a = math.tau * k / 8
            K.beam(c + V((0.28 * math.cos(a), 0.28 * math.sin(a), 0)), c + V((0.28 * math.cos(a), 0.28 * math.sin(a), 0.85)), 0.025, 0.025, "iron")
            K.beam(c + V((0.28 * math.cos(a), 0.28 * math.sin(a), 0.85)), c + V((0, 0, 1.08)), 0.025, 0.025, "iron")
        K.lathe(c, [(0.001, -0.03), (0.31, -0.02), (0.31, 0.03), (0.001, 0.03)], "iron", 10)
        K.skull(c + V((0, 0, 0.02)), 0.34, s * 0.4)
        K.bone(c + V((-0.18, 0.05, 0.06)), c + V((0.2, -0.08, 0.1)), 0.025)
    K.skull((0, Y0 - 0.45, 3.35), 1.25, horns=1.1)
    K.stoop(-1.55, 1.55, Y0 - 0.2, 6, "ashlar", land=1.0, run=0.33)
    for i in range(4):
        K.drip((-X + 0.6 + 2.2 * i, Y0 - 0.16, 4.28), (-X + 1.6 + 2.2 * i, Y0 - 0.16, 4.28), 5, "leaf", (0.2, 0.9), 0.025) if False else None
    return K


def plaguehouse():
    K = Kit()
    K.roofing = {"shingle": ROT}
    X, Y0, Y1 = 3.9, -2.6, 2.9
    m = K.mark()
    D = Hole(2.6, 0, 1.15, 2.15, "door", 0.0, deep=0.08)
    lo = [BW(1.0, 0.95), D, BW(5.4, 0.95, 1.1)]
    K.body(-X - 0.1, Y0 - 0.1, X + 0.1, Y1 + 0.1, -DEEP, 0.28, "field")
    F = storey(K, -X, Y0, X, Y1, 0.2, 2.75, front=lo, left=[BW(2.7, 1.0)], right=[BW(2.7, 1.0)], back=[BW(2, 1.0), BW(5.6, 1.0)], brace="k", skew=0.06, w=0.19)
    jetty(K, -X, Y0, X, Y1, 2.78, 0.45, ("front",))
    y = Y0 - 0.45
    K.box((-X - 0.1, y, 2.73), (X + 0.1, Y1, 3.0), "timber")
    up = [BW(1.5, 3.7), BW(4.0, 3.7, 1.0), BW(6.6, 3.7)]
    G = storey(K, -X - 0.1, y, X + 0.1, Y1, 2.95, 5.2, front=up, left=[BW(3.0, 3.7)], right=[BW(3.0, 3.7)], back=[BW(4, 3.7)], brace="x", skew=0.07, w=0.18)
    g = BW(2.95, 5.9, 0.7, 0.95)
    top, sf = K.roof(-X - 0.1, y, X + 0.1, Y1, 5.2, 1.3, "shingle", 0.45, 0.45, flare=0.35, sag=0.62, holes=((g,), (g,)), opts=({"holes": [(2.7, 2.9, 0.85), (6.9, 1.2, 0.5)]}, {"holes": [(5.5, 2.4, 0.9)]}), cap="board")
    for x, s in ((-X - 0.1, -1), (X + 0.1, 1)):
        K.gable_frame(x, y, Y1, 5.2, sf, s, [g], posts=4)
    boarded(K, F["front"], 1.0, 0.95, 0.8, 1.05)
    boarded(K, G["front"], 1.5, 3.7, 0.8, 1.05)
    boarded(K, G["front"], 6.6, 3.7, 0.8, 1.05, 2)
    boarded(K, F["left"], 2.7, 1.0, 0.8, 1.05)
    f = F["front"]                                                    # the plague's cross on the door
    for a, b in (((2.2, 0.55), (3.0, 1.75)), ((3.0, 0.5), (2.2, 1.8))):
        K.beam(f.at(a[0], 0.02, a[1]), f.at(b[0], 0.02, b[1]), 0.03, 0.17, "white", 0, CROSS)
    for u, z, r in ((0.3, 0.5, 0.2), (7.3, 1.2, 0.24), (4.5, 0.4, 0.16)):
        shelf(K, f, u, z, r)
    shelf(K, F["right"], 0.9, 0.7, 0.22)
    slump(K, m, 0.7, 0.045, 0.5)
    K.stoop(-2.0, -0.6, Y0 - 0.1, 4, "field", land=0.45)
    K.stack(2.3, 1.2, 5.5, 9.4, "field", 0.4, 1)
    # A cart of the dead's things, a shroud on the ground, mushrooms.
    for x, y_, h in ((3.3, Y0 - 0.65, 0.5), (3.65, Y0 - 0.45, 0.35), (2.95, Y0 - 0.5, 0.28), (-3.6, Y0 - 0.5, 0.42), (-3.3, Y0 - 0.75, 0.25)):
        K.shroom((x, y_, -0.45), h, h * 0.62)
    K.barrel((0.9, Y0 - 0.55, -0.42), 0.3, 0.85)
    K.lathe((1.75, Y0 - 0.75, -0.45), [(0.12, 0), (0.42, 0.06), (0.36, 0.25), (0.15, 0.33), (0.001, 0.34)], "cloth", 9)
    K.lantern((-0.45, Y0 - 0.3, 2.2))
    return K


def apothecary():
    K = Kit()
    K.roofing = {"shingle": ROT}
    X, Y0, Y1 = 3.7, -2.3, 3.0
    m = K.mark()
    D = Hole(5.7, 0, 1.15, 2.25, "door", 0.4, deep=0.08, trim="timber", proud=0.09, tw=0.13, pointed=True)
    hs = {"front": [D, BW(1.6, 3.6, 0.85, 1.2), BW(3.7, 3.6, 0.85, 1.2), BW(5.8, 3.6, 0.85, 1.2)], "left": [BW(1.7, 1.0), BW(1.7, 3.6), BW(3.9, 3.6)], "right": [BW(3.6, 1.0), BW(1.7, 3.6)], "back": [BW(2, 1.0), BW(5.2, 3.6)]}
    F = K.body(-X, Y0, X, Y1, 0, 5.3, "timber", base=(0.14, 0.32, "field"), **hs)
    for n, w in F.items():
        K.clad(w, 0.3, 5.3, hs[n], up=True, step=0.23, rag=0.02, miss=0.02, tone=(0.55, 1.1))
        for z in (2.95, 5.2):
            K.beam(w.at(0, 0.05, z), w.at(w.len, 0.05, z), 0.13, 0.2)
        for u in (0.0, w.len):
            K.beam(w.at(u, 0.0, 0.2), w.at(u, 0.0, 5.3), 0.24, 0.24)
    g = BW(2.65, 6.0, 0.7, 1.0)
    top, sf = K.roof(-X, Y0, X, Y1, 5.3, 1.35, "shingle", 0.45, 0.4, flare=0.42, sag=0.3, key="timber", holes=((g,), (g,)), opts=({"holes": [(6.4, 3.0, 0.5)]}, {}))
    for x, s in ((-X, -1), (X, 1)):
        Q = Frame(K, V((x, Y1 if s < 0 else Y0, 0)), V((0, s, 0)), V((s, 0, 0)), Y1 - Y0, "timber")
        K.clad(Q, 5.3, lambda u: sf(x, (Y1 - u) if s < 0 else (Y0 + u)) - 0.08, [g], up=True, step=0.23)
    # The bow window: five panes, shelves of jars behind... in front of the light.
    cx, r = -1.55, 1.45
    pts = [(cx + r * math.cos(a), Y0 + 0.25 + 0.95 * math.sin(a)) for a in [math.pi + math.pi * k / 5 for k in range(6)]]
    K.lathe((cx, Y0 + 0.25, 0), [(r * 0.98, -DEEP), (r * 0.98, 0.0), (r * 0.98, 0.8)], "field", 5, a0=math.pi, a1=math.tau, smooth=False)
    K.bend((len(K.vs) - 18, len(K.solids)), lambda p: V((p.x, Y0 + 0.25 + (p.y - Y0 - 0.25) * 0.95 / r, p.z)))
    for a, b in zip(pts, pts[1:]):
        ln = math.dist(a, b)
        w = Frame(K, V((*a, 0)), (V((*b, 0)) - V((*a, 0))).normalized(), V((b[1] - a[1], a[0] - b[0], 0)).normalized(), ln, "timber")
        K.poly([w.at(0, -0.03, 0.85), w.at(ln, -0.03, 0.85), w.at(ln, -0.03, 2.55), w.at(0, -0.03, 2.55)], [(0, 1, 2, 3)], "glass")
        for z, h in ((0.82, 0.13), (1.42, 0.05), (2.0, 0.05), (2.58, 0.16)):
            K.beam(w.at(0, 0.0, z), w.at(ln, 0.0, z), 0.1, h)
        for u in (0, ln / 2, ln):
            K.beam(w.at(u, 0, 0.8), w.at(u, 0, 2.6), 0.09 if u != ln / 2 else 0.035, 0.09 if u != ln / 2 else 0.035)
        for z in (0.88, 1.45, 2.03):                                  # jars on the shelves
            for u in (0.2, 0.42, ln - 0.22):
                if u < ln - 0.1 and random.random() < 0.75:
                    h = R(0.16, 0.36)
                    K.lathe(w.at(u, 0.06, z), [(0.055, 0), (0.07, h * 0.4), (0.05, h * 0.75), (0.03, h * 0.8), (0.035, h)], random.choice(("glow", "glass", "clay", "bone")), 7)
    ps = [V((*p, 2.62)) for p in pts]
    K.poly(ps + [V((cx, Y0 + 0.05, 3.15))], [(i, i + 1, 6) for i in range(5)], "shingle", (0.7, 0.7, 0.7))
    K.solids.append([(*p, z) for p in pts for z in (-DEEP, 2.6)])
    slump(K, m, 2.1, -0.02, 0.2)
    # Steps, a mortar for a sign, herbs hung to dry, crates and bottles, a cauldron.
    K.stoop(1.3, 2.7, Y0 - 0.1, 4, "field", land=0.5)
    K.beam((0.55, Y0, 3.0), (0.55, Y0 - 1.2, 3.0), 0.06, 0.08, "iron")
    for s in (0.75, 1.1):
        K.beam((0.55, Y0 - s, 3.0), (0.55, Y0 - s, 2.75), 0.02, 0.02, "iron")
    K.lathe((0.55, Y0 - 0.92, 2.15), [(0.16, 0), (0.18, 0.05), (0.1, 0.12), (0.17, 0.2), (0.27, 0.5), (0.29, 0.58), (0.24, 0.58), (0.12, 0.25), (0.001, 0.22)], "bronze", 12)
    K.beam((0.5, Y0 - 0.88, 2.45), (0.72, Y0 - 1.05, 2.98), 0.06, 0.06, "bronze", 7, w2=0.09)
    for i in range(5):
        x = 0.15 + 0.13 * i + 1.05
        K.bush((x * 1.0 + 0.15 * i, Y0 - 0.22, 2.55), (0.07, 0.07, 0.2), 26, 0.0, 0.07)
    K.lathe((3.15, Y0 - 0.75, -0.42), [(0.1, 0.18), (0.3, 0.22), (0.42, 0.45), (0.4, 0.68), (0.33, 0.78), (0.38, 0.84), (0.34, 0.84), (0.3, 0.74), (0.001, 0.72)], "iron", 14)
    K.lathe((3.15, Y0 - 0.75, 0.31), [(0.31, 0), (0.001, 0.01)][::-1][::-1], "glow", 14)
    for i in range(3):
        a = math.tau * i / 3
        K.beam((3.15 + 0.25 * math.cos(a), Y0 - 0.75 + 0.25 * math.sin(a), -0.15), (3.15 + 0.32 * math.cos(a), Y0 - 0.75 + 0.32 * math.sin(a), -0.6), 0.06, 0.06, "iron")
    K.crate(-3.5, Y0 - 0.55, -0.42, 0.6, 0.15)
    K.skull((-3.5, Y0 - 0.6, 0.18), 0.3, 0.3)
    K.stack(2.2, 1.5, 5.6, 10.2, "field", 0.38, 2)
    for x, y_, h in ((-2.9, Y0 - 1.1, 0.3), (-3.1, Y0 - 1.25, 0.2), (3.75, Y0 - 0.35, 0.36)):
        K.shroom((x, y_, -0.45), h, h * 0.6)
    return K


def plaguechapel():
    K = Kit()
    K.roofing = {"shingle": ROT}
    X, Y0, Y1, H = 2.9, -3.0, 4.2, 3.6
    m = K.mark()
    LW = lambda u: Hole(u, 1.1, 0.75, 1.9, "window", 0.6, pointed=True, deep=0.1, trim="timber", proud=0.08, tw=0.11, sill=False, lead=True)
    D = Hole(X, 0, 1.4, 2.6, "door", 0.9, pointed=True, deep=0.08, trim="timber", proud=0.09, tw=0.15)
    hs = {"front": [D], "left": [LW(1.4), LW(3.6), LW(5.8)], "right": [LW(1.4), LW(3.6), LW(5.8)], "back": [LW(2.9)]}
    F = K.body(-X, Y0, X, Y1, 0, H, "timber", base=(0.16, 0.35, "field"), **hs)
    for n, w in F.items():
        K.clad(w, 0.33, H, hs[n], up=True, step=0.24, rag=0.02, miss=0.035, tone=(0.55, 1.1))
        for u in (0.0, w.len):
            K.beam(w.at(u, 0.0, 0.2), w.at(u, 0.0, H), 0.24, 0.24)
    g = Hole(X, 4.4, 0.95, 0.95, "window", 0.475, deep=0.1, trim="timber", proud=0.08, tw=0.1, sill=False, lead=True)
    top, sf = K.roof(-X, Y0, X, Y1, H, 1.45, "shingle", 0.45, 0.4, flare=0.25, sag=0.45, key="timber", axis="y", holes=((g,), ()), opts=({"holes": [(3.0, 3.0, 0.75), (6.2, 1.2, 0.45)]}, {"holes": [(2.2, 1.7, 0.7)]}))
    for y, s in ((Y0, -1), (Y1, 1)):
        Q = Frame(K, V((X * s, y, 0)), V((-s, 0, 0)), V((0, s, 0)), 2 * X, "timber")
        K.clad(Q, H, lambda u: sf(y, u - X) - 0.08, [g] if s < 0 else (), up=True, step=0.24, miss=0.03)
    boarded(K, F["right"], 3.6, 1.1, 0.75, 1.9)
    boarded(K, F["left"], 1.4, 1.1, 0.75, 1.9, 2)
    slump(K, m, 1.4, 0.02, 0.3)
    # The belfry, sliding off: leaning far over, some of its boards gone.
    m = K.mark()
    bz, t, by = 6.6, 0.95, -1.7
    for a, b in (((-t, by - t), (t, by - t)), ((t, by - t), (t, by + t)), ((t, by + t), (-t, by + t)), ((-t, by + t), (-t, by - t))):
        ho = [Hole(t, bz + 1.0, 0.95, 1.25, "open", 0.5, pointed=True)]
        w = Frame(K, V((*a, 0)), (V((*b, 0)) - V((*a, 0))).normalized(), V((b[1] - a[1], a[0] - b[0], 0)).normalized(), 2 * t, "timber")
        K.clad(w, bz - 0.9, bz + 2.5, ho, step=0.2, miss=0.06, rag=0.01)
        i = Frame(K, V((*b, 0)), -w.d, -w.out, 2 * t, "timber")
        K.clad(i, bz + 0.6, bz + 2.5, ho, step=0.25)
        K.beam(w.at(0, 0, bz - 0.9), w.at(0, 0, bz + 2.5), 0.17, 0.17)
    K.box((-t, by - t, bz + 0.5), (t, by + t, bz + 0.6), "timber")
    K.spire(0, by, t + 0.32, bz + 2.5, 2.7, "shingle", 4, flare=0.4, finial="", solid=False)
    K.beam((0, by, bz + 5.0), (0, by, bz + 6.1), 0.06, 0.06, "iron")
    K.beam((-0.25, by, bz + 5.75), (0.22, by, bz + 5.65), 0.05, 0.05, "iron")
    K.lathe((0, by, bz + 1.05), [(0.36, 0), (0.33, 0.08), (0.24, 0.24), (0.18, 0.5), (0.1, 0.62), (0.04, 0.66), (0.04, 0.9)], "bronze", 14, rgb(0.5, 0.75, 0.55))
    K.lathe((0, by, bz + 1.05), [(0.001, 0.5), (0.32, 0.03)], "dark", 12)
    K.bend(m, lambda p: V((p.x + 0.14 * (p.z - bz + 0.9) + 0.1, p.y - 0.05 * (p.z - bz), p.z - 0.16 * p.x)))
    K.solids.append([(x + 0.2, by + y, z) for x in (-t, t) for y in (-t, t) for z in (bz - 1, bz + 3)])
    K.stoop(-1.1, 1.1, Y0 - 0.14, 4, "field", land=0.6)
    f = F["front"]
    shelf(K, f, 0.5, 0.6, 0.22)
    shelf(K, f, 5.2, 1.6, 0.18)
    for s, a, h in ((-1, 0.14, 0.95), (1, -0.2, 0.8)):                 # crosses in the ground, skulls on them
        x = s * 3.6
        K.beam((x, -3.6, -0.9), (x + a, -3.6, h), 0.12, 0.09)
        K.beam((x - 0.32 + a * 0.6, -3.6, h - 0.4 + a), (x + 0.32 + a * 0.6, -3.6, h - 0.4 - a), 0.09, 0.11)
        K.skull((x + a, -3.62, h - 0.04), 0.27, a)
    for x, y_, h in ((2.4, Y0 - 0.6, 0.4), (2.75, Y0 - 0.45, 0.28), (-2.5, Y0 - 0.5, 0.33)):
        K.shroom((x, y_, -0.45), h, h * 0.62)
    return K


def homestead():
    K = Kit()
    K.roofing = {"slate": {"tone": (0.6, 1.15), "miss": 0.02}, "shingle": ROT}
    x0, x1, Y0, Y1 = -4.0, 1.4, -2.6, 3.0
    H = 3.0
    xm, w = (x0 + x1) / 2, x1 - x0
    WS = lambda u, z, w=0.8, h=1.05, **o: Hole(u, z, w, h, "window", **{**dict(deep=0.24, trim="stone", tw=0.15, shutters=True), **o})
    D = Hole(3.75, 0, 1.15, 2.15, "door", 0.0, trim="stone", tw=0.2, deep=0.26)
    F = K.body(x0, Y0, x1, Y1, 0, H, "field", front=[WS(1.35, 0.95), D], left=[WS(1.6, 0.95), WS(4.0, 0.95)], back=[WS(2.7, 0.95)], base=(0.14, 0.3, "field"))
    quoins(K, x0, Y0, x1, Y1, 0.3, H - 0.05)
    # The gable to the street: boards over the stone, two lit windows.
    g = [BW(1.75, 3.45, 0.75, 1.0), BW(3.65, 3.45, 0.75, 1.0)]
    top, sf = K.roof(x0, Y0, x1, Y1, H, 1.12, "slate", 0.42, 0.38, sag=0.2, axis="y", key="timber", holes=(g, ()),
                     opts=({}, {"holes": [(3.6, 2.0, 0.55)]}))
    at = lambda x, y, up=0.0: V((x, y, sf(y, -x) + up))
    G = Frame(K, V((x0, Y0, 0)), V((1, 0, 0)), V((0, -1, 0)), w, "timber")
    B = Frame(K, V((x1, Y1, 0)), V((-1, 0, 0)), V((0, 1, 0)), w, "timber")
    K.clad(G, H, lambda u: sf(Y0, -(x0 + u)) - 0.08, g, up=True, step=0.24, tone=(0.6, 1.1))
    K.clad(B, H, lambda u: sf(Y1, -(x1 - u)) - 0.08, up=True, step=0.24, tone=(0.6, 1.1))
    for Q in (G, B):
        K.beam(Q.at(-0.05, 0.06, H), Q.at(w + 0.05, 0.06, H), 0.16, 0.24)
    # Its roof patched with boards, on both slopes.
    for cx, cy, n in ((-3.1, -0.4, 5), (0.35, 1.1, 4), (0.1, -1.5, 3)):
        s = -1 if cx < xm else 1
        for i in range(n):
            x, c = cx + s * 0.17 * (i - n / 2), R(0.7, 1.15)
            l, r = R(0.55, 0.8), R(0.55, 0.8)
            K.beam(at(x, cy - l, 0.04), at(x, cy + r, 0.04 + R(-0.02, 0.03)), 0.19, 0.19, "board", 0, (c, c, c))
    # The porch: a lantern, garlic against what walks at night, a bench.
    px = x0 + 3.75
    K.porch(px - 1.1, px + 1.1, Y0, Y0 - 1.45, 2.75, 2.3, "shingle", 2, 0.0, w=0.16)
    K.steps(px - 0.65, px + 0.65, Y0 - 1.33, 3, "field")
    K.lantern((px - 0.72, Y0 - 0.95, 1.95))
    for x, n in ((px + 0.62, 7), (px + 0.8, 5)):
        for i in range(n):
            K.ball((x + R(-0.03, 0.03), Y0 - 1.12, 2.0 - 0.1 * i), 0.06, "bone", (1.05, 1.0, 0.95), 7, 5)
    K.bench(x0 + 1.35, Y0 - 0.45, 1.3)
    # The wood shed at its side, open to the street, the winter's logs in it.
    sx = 4.2
    K.lean(-2.6, 1.4, -x1, -sx, 2.75, 1.95, "shingle", 0.2, face="right", sag=0.08)
    for y in (-1.3, 0.6, 2.5):
        K.beam((sx - 0.3, y, -DEEP), (sx - 0.3, y, 2.0), 0.17, 0.17, "log", 8)
        K.solid((sx - 0.4, y - 0.1, -DEEP), (sx - 0.2, y + 0.1, 2.0))
    K.beam((sx - 0.3, -1.5, 1.93), (sx - 0.3, 2.7, 1.93), 0.15, 0.15)
    K.woodpile(x1 + 0.12, x1 + 1.75, 1.9, -0.42, 11, dep=0.7)
    K.woodpile(x1 + 0.12, x1 + 1.3, 1.1, -0.42, 5, dep=0.6)
    K.lathe((2.95, -1.75, -0.45), [(0.34, 0), (0.3, 0.12), (0.28, 0.5), (0.001, 0.5)], "log", 10)       # the chopping block, its axe
    K.solid((2.7, -2.0, -DEEP), (3.2, -1.5, 0.05))
    K.beam((2.95, -1.75, 0.08), (3.45, -1.95, 0.62), 0.045, 0.06, "timber")
    K.beam((2.86, -1.72, 0.02), (3.06, -1.79, 0.2), 0.05, 0.2, "iron")
    K.barrel((x1 + 0.45, Y0 + 0.1, -0.42), 0.32, 0.9)
    K.stack(x0 + 0.75, 1.6, 3.4, 7.0, "field", 0.44, 1)
    return K


def rothouse():
    K = Kit()
    K.roofing = {"thatch": {"thick": 0.34, "lump": 0.09}}
    X, Y0, Y1 = 4.0, -2.4, 2.5
    m = K.mark()
    D = Hole(3.6, 0, 1.15, 2.1, "door", 0.0, deep=0.1)
    fr = [BW(1.6, 0.9, 1.0, 1.0), D, BW(6.2, 0.9, 1.0, 1.0)]
    F = storey(K, -X, Y0, X, Y1, 0, 2.55, front=fr, left=[BW(2.4, 1.0)], right=[BW(2.4, 1.0)], back=[BW(4, 1.0)], brace="k", w=0.2, skew=0.07, base=(0.14, 0.3, "field"))
    top, sf = K.roof(-X, Y0, X, Y1, 2.55, 1.2, "thatch", 0.55, 0.45, flare=0.15, sag=0.7, hips=(0.4, 0.4), holes=((), ()))
    for x, s in ((-X, -1), (X, 1)):
        K.gable_frame(x, Y0, Y1, 2.55, lambda a, b: min(sf(a, b), 4.0), s, posts=4)
    # Moss and mushrooms on the thatch.
    for i in range(420):
        x, y = R(-X + 0.2, X - 0.2), R(Y0 - 0.45, 0.2)
        if math.sin(x * 1.7) + math.sin(y * 2.3 + x) + R(-0.5, 0.5) < 0.2:
            continue
        K.blade(V((x, y, sf(x, y) + 0.36)), V((R(-0.2, 0.2), -0.25, 1)).normalized(), R(0.12, 0.32))
    for x, y, h in ((-2.4, -1.5, 0.5), (-2.0, -1.8, 0.34), (-2.75, -1.75, 0.28), (1.9, -0.9, 0.62), (2.35, -1.25, 0.4), (1.55, -1.3, 0.3), (0.0, -2.0, 0.26)):
        K.shroom((x, y, sf(x, y) + 0.24), h, h * 0.75)
    boarded(K, F["front"], 6.2, 0.9, 1.0, 1.0)
    for u, z, r in ((0.35, 0.5, 0.25), (4.75, 0.35, 0.2), (7.5, 1.3, 0.24)):
        shelf(K, F["front"], u, z, r)
    slump(K, m, 3.3, 0.05, 0.7)
    K.stoop(-1.1, 0.3, Y0 - 0.1, 4, "field", land=0.5)
    K.beam((-3.9, Y0 - 1.1, -DEEP), (-3.55, Y0 - 0.2, 2.3), 0.17, 0.17, "timber", 7)
    K.stack(2.6, 1.0, 3.4, 6.4, "field", 0.42, 0, cap="field")
    K.shroom((3.3, Y0 - 0.9, -0.5), 1.5, 0.75)
    K.solid((3.15, Y0 - 1.05, -1), (3.45, Y0 - 0.75, 1.2))
    for x, y_, h in ((2.7, Y0 - 1.1, 0.55), (2.45, Y0 - 0.8, 0.35), (3.95, Y0 - 1.15, 0.5), (-2.6, Y0 - 0.6, 0.4)):
        K.shroom((x, y_, -0.48), h, h * 0.65)
    K.barrel((-2.0, Y0 - 0.55, -0.42), 0.3, 0.8)
    return K


def ruinhouse():
    K = Kit()
    X, Y0, Y1, t = 4.0, -2.8, 2.8, 0.5
    jag = lambda L, hs: [(L * (1 - i / (len(hs) - 1)), h + R(-0.12, 0.12)) for i, h in enumerate(hs)]
    D = Hole(3.0, 0, 1.2, 2.2, "open", 0.4, trim="stone", tw=0.2)
    K.wall((-X, Y0), (X, Y0), -DEEP, 0, "field", [D, Hole(5.6, 0.95, 0.9, 1.1, "open", 0.2, trim="stone")], t, both=True, broken=True, top=jag(2 * X, [0.5, 0.9, 1.0, 2.3, 2.6, 2.4, 2.9, 3.1, 2.8, 3.2, 3.4, 3.3]))
    K.wall((X, Y0), (X, Y1), -DEEP, 0, "field", (), t, both=True, broken=True, top=jag(Y1 - Y0, [3.2, 2.6, 2.7, 1.8, 1.5, 0.7, 0.5]))
    K.wall((X, Y1), (-X, Y1), -DEEP, 0, "field", [Hole(5.2, 1.0, 0.9, 1.1, "open", 0.2, trim="stone")], t, both=True, broken=True, top=jag(2 * X, [3.2, 3.0, 2.7, 2.8, 1.9, 1.2, 0.8, 0.7, 1.4, 2.4, 3.2]))
    K.wall((-X, Y1), (-X, Y0), -DEEP, 0, "field", [Hole(2.8, 3.4, 0.8, 1.0, "open", 0.3, trim="stone")], t, both=True, broken=True, top=[(5.6, 3.3), (5.0, 3.7), (4.4, 4.5), (3.7, 5.1), (2.9, 5.7), (2.5, 5.5), (1.9, 4.6), (1.3, 4.2), (0.7, 3.6), (0, 3.3)])
    for lo, hi in (((-X, Y0, -DEEP), (-1.6, Y0 + t, 3.0)), ((-0.4, Y0, -DEEP), (2.9, Y0 + t, 2.4)), ((2.9, Y0, -DEEP), (X, Y0 + t, 1.0)), ((X - t, Y0, -DEEP), (X, -0.5, 0.8)), ((X - t, -0.5, -DEEP), (X, Y1, 2.4)), ((-X, Y1 - t, -DEEP), (-1, Y1, 2.6)), ((-1, Y1 - t, -DEEP), (X, Y1, 1.0)), ((-X, Y0, -DEEP), (-X + t, Y1, 4.5)), ((-1.6, Y0, 2.3), (-0.4, Y0 + t, 3.0))):
        K.solid(lo, hi)
    K.block((-X + t, Y0 + t, -DEEP), (X - t, Y1 - t, -0.2), "field", (0.55, 0.55, 0.5))
    K.steps(-1.6, -0.4, Y0, 3, "field")
    # What the fire left of the roof.
    B = (0.28, 0.26, 0.25)
    for x, f in ((-3.4, 1.0), (-2.4, 0.95), (-1.4, 0.72), (-0.4, 0.4)):
        for s, y in ((1, Y0 + 0.25), (-1, Y1 - 0.25)):
            if x > (-1.0 if s > 0 else -2.0):
                continue                                               # (the walls are too low there)
            g = f if s > 0 else f * 0.75
            K.beam((x, y, 3.05), (x + R(-0.1, 0.1), y + s * 2.55 * g, 3.05 + 2.75 * g), 0.16, 0.18, "timber", 0, B, 0.08 if g < 1 else None)
    K.beam((-X + 0.2, 0, 5.75), (-2.1, 0.05, 5.7), 0.18, 0.22, "timber", 0, B, 0.1)
    for a, b in (((-3.4, -1.2, -0.1), (0.6, 0.9, 0.25)), ((0.3, 1.8, -0.1), (2.7, -1.2, 0.9)), ((2.2, 2.2, 1.3), (1.2, 0.2, -0.1))):
        K.beam(a, b, 0.2, 0.2, "timber", 0, B)
    # The chimney stands; rubble, a pot in the hearth, weeds, someone's bones.
    K.box((-X + t - 0.1, -0.6, -0.2), (-X + t + 0.6, 0.9, 2.2), "field")
    K.poly([(-X + t + 0.61, -0.25, 0.0), (-X + t + 0.61, 0.55, 0.0), (-X + t + 0.61, 0.55, 0.9), (-X + t + 0.61, -0.25, 0.9)], [(0, 1, 2, 3)], "dark")
    K.box((-X + 0.1, -0.35, 2.0), (-X + t + 0.35, 0.65, 6.6), "field")
    K.solid((-X, -0.6, -0.2), (-X + t + 0.6, 0.9, 2.2))
    for i in range(46):
        a, r = R(0, 6.28), R(0.09, 0.3)
        x, y = (R(1.2, X + 1.2), R(-1.6, Y1 + 0.8)) if i % 2 else (R(1.8, X + 0.9), R(Y0 - 1.0, Y0 + 1.2))
        inside = abs(x) < X - t and Y0 + t < y < Y1 - t
        c = R(0.75, 1.05)
        K.ball((x, y, (-0.18 if inside else -0.45) + r * 0.35), r, "field", (c, c, c), 7, 5, (R(0.9, 1.4), R(0.8, 1.2), R(0.6, 0.85)))
    for i in range(150):
        x, y = R(-X + t, X - t), R(Y0 + t, Y1 - t)
        if math.sin(x * 2) + math.sin(y * 2.7) > 0.1:
            K.blade(V((x, y, -0.2)), V((R(-0.2, 0.2), R(-0.2, 0.2), 1)), R(0.2, 0.55))
    K.skull((1.0, -1.7, -0.2), 0.27, 0.5)
    for i in range(5):
        p = V((1.5 + R(-0.4, 0.4), -1.6 + R(-0.3, 0.3), -0.15))
        a = R(0, 6.28)
        K.bone(p, p + V((math.cos(a), math.sin(a), 0.05)) * 0.4, 0.026)
    K.climber([(X - 1.2, Y0 - 0.04, -0.8), (X - 1.1, Y0 - 0.04, 0.8), (2.0, Y0 - 0.05, 2.0)], 0.4, 260, 0.0, (0, -1, 0))
    return K


def bonehut():
    K = Kit()
    r, n, H = 2.5, 13, 3.6
    P = lambda a, f: V((r * (1 - 0.92 * f ** 1.5) * math.cos(a), r * (1 - 0.92 * f ** 1.5) * math.sin(a), H * f))
    door = -math.pi / 2
    for i in range(n):                                                # tusks leaning together
        a = door + math.tau * (i + 0.5) / n
        pts = [P(a, f / 7) for f in range(8)]
        pts[0].z = -1.0
        for j, (p, q) in enumerate(zip(pts, pts[1:])):
            w = 0.25 - 0.021 * j
            K.beam(p, q, w, w, "bone", 8, (R(0.88, 1.0),) * 3, w - 0.02)
        e = V((math.cos(a), math.sin(a), 0))
        K.beam(pts[-1], pts[-1] + V((-e.x * 0.35, -e.y * 0.35, 0.95)), 0.11, 0.11, "bone", 7, (0.95, 0.95, 0.95), 0.015)
    for i in range(1, n):                                              # hides between them
        a0, a1 = door + math.tau * (i - 0.5) / n, door + math.tau * (i + 0.5) / n
        for j in range(4):
            if (i * 7 + j * 3) % 11 == 0 and j < 3:
                continue
            c = R(0.55, 0.95)
            f0, f1 = j / 4 - (0.12 if j == 0 else 0.015), (j + 1) / 4 * 0.97 + 0.015
            Q = lambda u, v: P(a0 + (a1 - a0) * u, max(0.0, f0 + (f1 - f0) * v)) * (0.965 - 0.05 * math.sin(math.pi * u)) + V((0, 0, min(0, f0 + (f1 - f0) * v) * H))
            vs = [Q(u / 3, v / 3) for v in range(4) for u in range(4)]
            K.poly(vs, [(v * 4 + u, v * 4 + u + 1, v * 4 + u + 5, v * 4 + u + 4) for v in range(3) for u in range(3)], "cloth", (c, c * 0.92, c * 0.8), smooth=True)
    K.solids.append([tuple(P(math.tau * i / 10, f) + V((0, 0, -1 if f == 0 else 0))) for i in range(10) for f in (0, 0.5, 1)])
    for z, rr in ((0.9, 0.0), (1.9, 0.0)):                              # bones tied across
        f = z / H
        for i in range(1, n):
            a0, a1 = door + math.tau * (i - 0.5) / n, door + math.tau * (i + 0.5) / n
            K.bone(P(a0, f) * 1.03 + V((0, 0, 0)), P(a1, f) * 1.03, 0.05)
    # The way in: two great tusks, a skull over it, a hide pulled aside.
    for s in (-1, 1):
        pts = [V((s * (0.95 - 0.55 * math.sin(math.pi / 2 * k / 6) ** 3), -r - 0.35 + 0.05 * k, -0.9 + 3.6 * k / 6)) for k in range(7)]
        for j, (p, q) in enumerate(zip(pts, pts[1:])):
            K.beam(p, q, 0.3 - 0.035 * j, 0.3 - 0.035 * j, "bone", 9, (1, 1, 1), 0.27 - 0.035 * j)
        K.solid((min(s * 0.8, s * 1.1), -r - 0.5, -1), (max(s * 0.8, s * 1.1), -r - 0.15, 2))
        K.beam((s * 1.9, -r - 0.9, -0.9), (s * 1.95, -r - 0.95, 1.35), 0.09, 0.09, "timber", 6)
        K.skull((s * 1.95, -r - 0.98, 1.28), 0.33, s * -0.3)
    K.skull((0, -r - 0.4, 2.05), 0.85, horns=1.2)
    F = Frame(K, V((-0.8, -r + 0.12, 0)), V((1, 0, 0)), V((0, -1, 0)), 1.6, "cloth")
    K.poly([F.at(0.0, 0, -0.5), F.at(1.6, 0, -0.5), F.at(1.35, -0.28, 2.1), F.at(0.25, -0.28, 2.1)], [(0, 1, 2, 3)], "dark")
    for i in range(6):
        K.poly([F.at(0.1 + 0.1 * i, 0.1 + 0.06 * (i % 2), -0.3), F.at(0.2 + 0.1 * i, 0.1 + 0.06 * ((i + 1) % 2), -0.3), F.at(0.35 + 0.09 * (i + 1), 0.0, 2.1), F.at(0.35 + 0.09 * i, 0.0, 2.1)], [(0, 1, 2, 3)], "cloth", (0.45, 0.36, 0.27))
    # A ring of stones with a dead fire, bones about.
    for i in range(9):
        a = math.tau * i / 9
        K.ball((2.2 + 0.45 * math.cos(a), -r - 1.6 + 0.45 * math.sin(a), -0.36), 0.15, "field", (0.8, 0.8, 0.8), 7, 5, (1, 1, 0.8))
    for i in range(5):
        a = math.tau * i / 5
        K.beam((2.2 + 0.32 * math.cos(a), -r - 1.6 + 0.32 * math.sin(a), -0.38), (2.2, -r - 1.6, -0.1), 0.08, 0.08, "dark", 6)
    for i in range(14):
        a = R(0, 6.28)
        p = V((-1.9 + R(-0.5, 0.4), -r - 0.2 + R(-0.4, 0.3), -0.38 + R(0, 0.16)))
        K.bone(p, p + V((math.cos(a), math.sin(a), R(0, 0.3))) * R(0.3, 0.55), 0.03)
    K.skull((-1.7, -r - 0.5, -0.3), 0.26, 0.6)
    return K


HOUSES = {f.__name__: f for f in (necrotower, plaguehouse, apothecary, plaguechapel, homestead, rothouse, ruinhouse, bonehut)}

build(HOUSES)
