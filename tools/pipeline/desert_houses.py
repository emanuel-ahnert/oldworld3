"""The desert towns' houses (TownHouse), modelled from shapes in real size like med_houses.py's:

    blender -b -P tools/pipeline/desert_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh desert)

caravanserai the inn: a tall gate with a pointed arch and a band of glazed tiles, an arcade, a dome
domehouse   two plastered cubes under domes
bazaar      a merchant's house: striped awnings on poles, carpets, a lattice bay over the shop
towerhouse  tall, leaning in, bands of white gypsum, stepped battlements
windhouse   a low vaulted house with a wind tower
rooftop     flat roofed, stairs outside to a terrace under a sun sail
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from land_huts import mudinn, mudcube, clayhut, palmhut, goathair        # (the villages')

W = lambda u, z, w=0.7, h=1.1, **o: Hole(u, z, w, h, "window", **{**dict(arch=0.4, pointed=True, trim="white", tw=0.1, sill=False, deep=0.22), **o})
BLUE, TEAL, WHITE, GOLD, RED = rgb(0.16, 0.32, 0.58), rgb(0.12, 0.52, 0.52), rgb(0.97, 0.94, 0.86), rgb(0.86, 0.62, 0.24), rgb(0.68, 0.20, 0.15)


def carpet(K, x, y, z, w, h, cols, out=(0, -1, 0)):
    """A carpet hung on a wall (its top at z): a border, a field, lozenges, fringes."""
    out = V(out)
    t = V((0, 0, 1)).cross(out)
    o = V((x, y, z))
    q = lambda u, v, e=0.0: o + t * (u - 0.5) * w - V((0, 0, v * h)) + out * (0.03 + e + 0.015 * math.sin(u * 9))
    n = 6
    for i in range(n):
        K.poly([q(i / n, 1), q((i + 1) / n, 1), q((i + 1) / n, 0), q(i / n, 0)], [(0, 1, 2, 3)], "cloth", cols[0])
        a, b = 0.1 + 0.8 * i / n, 0.1 + 0.8 * (i + 1) / n
        K.poly([q(a, 0.93, 0.006), q(b, 0.93, 0.006), q(b, 0.07, 0.006), q(a, 0.07, 0.006)], [(0, 1, 2, 3)], "cloth", cols[1])
    for k in range(3):
        c = 0.22 + 0.28 * k
        for s, col in ((0.13, cols[2]), (0.075, cols[0]), (0.035, cols[1])):
            K.poly([q(0.5, c + s, 0.012 + 0.08 * (0.13 - s)), q(0.5 + s * 2.4, c, 0.012 + 0.08 * (0.13 - s)), q(0.5, c - s, 0.012 + 0.08 * (0.13 - s)), q(0.5 - s * 2.4, c, 0.012 + 0.08 * (0.13 - s))], [(0, 1, 2, 3)], "cloth", col)
    for i in range(int(w / 0.05)):
        u = (i + 0.5) * 0.05 / w
        K.poly([q(u - 0.012, 1), q(u + 0.012, 1), q(u, 1 + 0.1 / h)], [(0, 1, 2)], "cloth", cols[2])


def tiled(K, F, u0, u1, z0, z1, n=None):
    """A band of glazed tiles: stars of two blues on white."""
    h = z1 - z0
    n = n or max(1, round((u1 - u0) / h))
    w = (u1 - u0) / n
    K.poly([F.at(u0, 0.015, z0), F.at(u1, 0.015, z0), F.at(u1, 0.015, z1), F.at(u0, 0.015, z1)], [(0, 1, 2, 3)], "white", WHITE)
    for i in range(n):
        cx, cz = u0 + w * (i + 0.5), (z0 + z1) / 2
        r = min(w, h) * 0.46
        for j, col in ((0, BLUE), (1, TEAL)):
            p = []
            for k in range(8 if j == 0 else 4):
                a = math.tau * k / (8 if j == 0 else 4) + (math.pi / 4 if j else 0)
                rr = r * (1 if k % 2 == 0 else 0.62) if j == 0 else r * 0.45
                p.append(F.at(cx + rr * math.cos(a), 0.02 + 0.004 * j, cz + rr * math.sin(a)))
            K.poly(p, [tuple(range(len(p)))], "white", col)
    for z in (z0, z1):
        F.box(u0 - 0.03, u1 + 0.03, 0, 0.06, z - 0.05, z + 0.05, "stone")


def palmpot(K, at, h=1.7):
    x, y, z = at
    K.pot(at, 0.3, 0.55)
    K.beam((x, y, z + 0.45), (x + 0.05, y, z + 0.45 + h * 0.45), 0.13, 0.13, "timber", 7, (0.8, 0.7, 0.5), 0.09)
    top = V((x + 0.05, y, z + 0.45 + h * 0.45))
    for i in range(11):
        a, r = math.tau * i / 11 + R(-0.2, 0.2), h * R(0.42, 0.6)
        d = V((math.cos(a), math.sin(a), 0))
        s = V((-d.y, d.x, 0))
        up = R(0.35, 0.95)
        P = lambda t: top + d * r * t + V((0, 0, r * (up * 1.5 * t - 1.5 * t * t)))
        for k in range(9):                                            # the leaflets either side of the rib
            t = 0.15 + 0.85 * k / 9
            for e in (-1, 1):
                q = P(t)
                l = 0.3 * h / 1.7 * (1 - 0.55 * t)
                c = R(0.75, 1.15)
                K.poly([q, q + d * 0.035 + V((0, 0, 0.01)), q + s * e * l + d * l * 0.6 - V((0, 0, l * 0.35))], [(0, 1, 2)], "leaf", (c, c, c), normal=(V((0, 0, 1)) + d * 0.3).normalized())


def caravanserai():
    K = Kit()
    X, YF, YM, YB = 6.6, -4.3, -1.7, 4.3
    H = 6.4
    low = [W(1.4, 1.1, 0.8, 1.2), W(3.4, 1.1, 0.8, 1.2), Hole(X, 0, 1.6, 2.7, "door", 0.9, pointed=True, trim="white", deep=0.2), W(9.8, 1.1, 0.8, 1.2), W(11.8, 1.1, 0.8, 1.2)]
    up = [W(1.4, 4.0, 0.8, 1.4), Hole(3.35, 3.55, 1.0, 2.0, "door", 0.6, pointed=True, trim="white", deep=0.2), Hole(9.85, 3.55, 1.0, 2.0, "door", 0.6, pointed=True, trim="white", deep=0.2), W(11.8, 4.0, 0.8, 1.4)]
    F = K.body(-X, YM, X, YB, 0, H, "wall", front=low + up, back=[W(u, z) for u in (2.2, 6.6, 11.0) for z in (1.2, 4.0)], left=[W(u, z) for u in (1.6, 4.4) for z in (1.2, 4.0)], right=[W(u, z) for u in (1.6, 4.4) for z in (1.2, 4.0)], base=(0.08, 0.3, "ashlar"))
    K.box((-X + 0.1, YM + 0.1, H - 0.55), (X - 0.1, YB - 0.1, H - 0.5), "mud")
    K.parapet(-X, YM, X, YB, H - 0.02, 0.4, 0.3, "wall")
    K.merlons(-X, YM, X, YB, H + 0.38, 0.55, 0.55, 0.3, "wall")
    for n in ("front", "left", "right", "back"):
        F[n].box(0, F[n].len, 0, 0.07, H - 0.35, H - 0.22, "stone")
    K.vigas(-X + 0.4, -2.2, YM, 5.75, 8)
    K.vigas(2.2, X - 0.4, YM, 5.75, 8)
    # The arcade either side of the gate, a terrace over it.
    pier = 0.55
    for s in (-1, 1):
        a, b = (-X, -1.95) if s < 0 else (1.95, X)
        w = (b - a - pier * 3) / 2
        ar = [Hole(pier + w / 2 + i * (w + pier), 0, w, 2.75, "open", w * 0.62, pointed=True, trim="white", tw=0.14, reveal="ashlar") for i in range(2)]
        K.wall((a, YF), (b, YF), 0, 3.3, "ashlar", ar, 0.45, both=True)
        e0, e1 = ((-X, YM), (-X, YF + 0.45)) if s < 0 else ((X, YF + 0.45), (X, YM))
        K.wall(e0, e1, 0, 3.3, "ashlar", [Hole((YM - YF - 0.45) / 2, 0, 1.4, 2.6, "open", 0.85, pointed=True, trim="white", tw=0.12, reveal="ashlar")], 0.45, both=True)
        for i in range(3):
            x = a + i * (w + pier)
            K.solid((x, YF, -DEEP), (x + pier, YF + 0.45, 3.3))
            K.box((x - 0.04, YF - 0.04, -0.02), (x + pier + 0.04, YF + 0.49, 0.25), "stone")
        K.box((a + 0.05, YF + 0.05, 3.2), (b - 0.05, YM, 3.3), "timber")
        K.box((a - 0.06, YF - 0.06, 3.3), (b + 0.06, YM, 3.44), "stone")
        K.solid((a, YF, 2.9), (b, YM, 3.44))
        K.parapet(a, YF, b, YM, 3.44, 0.62, 0.22, "wall", gaps=("back", "right" if s < 0 else "left"))
        K.merlons(a, YF, b, YM, 4.05, 0.42, 0.36, 0.22, "wall", "round", gaps=("back", "right" if s < 0 else "left"))
        for i in range(5):
            x = a + 0.5 + i * (b - a - 1.0) / 4
            K.beam((x, YF + 0.4, 3.12), (x, YM, 3.12), 0.15, 0.15, "timber", 8)
        G = Frame(K, V((a, YF, 0)), V((1, 0, 0)), V((0, -1, 0)), b - a, "wall")
        K.lantern((a + pier + w / 2, YF + 0.8, 2.7))
    # The gate.
    gx, gy, gh = 1.95, YF - 0.55, 7.3
    arch = Hole(gx, 0, 2.5, 5.1, "open", 2.3, pointed=True, trim="white", tw=0.2, reveal="wall")
    G = K.wall((-gx, gy), (gx, gy), 0, gh, "wall", [arch], 0.6, both=True)
    for s in (-1, 1):
        a, b = ((-gx, YM), (-gx, gy)) if s < 0 else ((gx, gy), (gx, YM))
        K.wall(a, b, 0, gh, "wall", [Hole((YM - gy) / 2 + (0.35 if s < 0 else -0.35) * 0, 0, 1.3, 2.6, "open", 0.8, pointed=True, trim="white", tw=0.1, reveal="wall")] if False else [], 0.4, both=True)
        x0, x1 = sorted((s * gx, s * (gx - 0.7)))
        K.solid((x0, gy, -DEEP), (x1, YM, gh))
    K.wall((gx, YM), (-gx, YM), H, gh, "wall", (), 0.4, both=True)
    K.solid((-gx, gy, 5.2), (gx, gy + 0.6, gh))
    K.box((-gx + 0.1, gy + 0.1, gh - 0.4), (gx - 0.1, YM, gh - 0.3), "mud")
    tiled(K, G, 0.15, 2 * gx - 0.15, 6.15, 6.75, 7)
    for u in (0.05, 2 * gx - 0.65):                                    # upright bands beside the arch
        pass
    for s in (0.32, 2 * gx - 0.32):
        for k in range(9):
            z = 0.9 + k * 0.56
            c = (BLUE, TEAL)[k % 2]
            K.poly([G.at(s, 0.02, z - 0.2), G.at(s + 0.14, 0.02, z), G.at(s, 0.02, z + 0.2), G.at(s - 0.14, 0.02, z)], [(0, 1, 2, 3)], "white", c)
        G.box(s - 0.22, s - 0.18, 0, 0.04, 0.55, 5.9, "stone")
        G.box(s + 0.18, s + 0.22, 0, 0.04, 0.55, 5.9, "stone")
    K.merlons(-gx, gy, gx, YM, gh, 0.5, 0.6, 0.3, "wall")
    K.box((-gx - 0.08, gy - 0.08, gh - 0.16), (gx + 0.08, YM, gh), "stone")
    K.lantern((0, gy + 1.1, 4.1))
    K.beam((0, gy + 1.1, 4.4), (0, gy + 1.1, 6.9), 0.02, 0.02, "iron")
    # The dome on its drum.
    c = (0, 1.6, 0)
    K.lathe(c, [(2.35, H - 0.5), (2.35, H + 0.5), (2.2, H + 0.55), (2.2, H + 1.25), (2.32, H + 1.32), (2.32, H + 1.45), (2.1, H + 1.5)], "wall", 32)
    for i in range(12):
        a = math.tau * (i + 0.5) / 12
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        o = V((0, 1.6, H + 0.62)) + d * 2.215
        K.poly([o - t * 0.16, o + t * 0.16, o + t * 0.16 + V((0, 0, 0.35)), o + V((0, 0, 0.55)), o - t * 0.16 + V((0, 0, 0.35))], [(0, 1, 2, 3, 4)], "glass")
    K.dome((0, 1.6, H + 1.48), 2.12, 2.3, "dome", kind="point", ribs=14)
    K.lathe((0, 1.6, H + 3.72), [(0.12, 0), (0.05, 0.12), (0.13, 0.24), (0.05, 0.36), (0.09, 0.46), (0.02, 0.56), (0.012, 0.95), (0.001, 1.0)], "bronze", 10)
    # Floor, steps, things.
    K.block((-X - 0.05, YF - 0.05, -DEEP), (X + 0.05, YM, -0.02), "ashlar")
    K.block((-gx - 0.05, gy - 0.05, -DEEP), (gx + 0.05, YF, -0.02), "ashlar")
    K.box((-X - 0.1, YF - 0.1, -0.1), (X + 0.1, YM, 0.0), "stone")
    K.box((-gx - 0.1, gy - 0.1, -0.1), (gx + 0.1, YF, 0.0), "stone")
    K.steps(-gx + 0.2, gx - 0.2, gy - 0.1, 5, "stone")
    for s in (-1, 1):
        palmpot(K, (s * 2.45, gy + 0.15 - 0.5, -0.42), 2.0)
        carpet(K, s * 4.25, YF - 0.0, 4.35, 1.1, 1.55 - 0.45, ((RED, GOLD, BLUE) if s < 0 else (BLUE, RED, GOLD)))
        K.bench(s * 4.3, YM - 0.45, 1.6)
        K.amphora((s * 6.0 - 0.1 * s, YM - 0.4, 0), 0.95)
        K.amphora((s * 5.55, YM - 0.3, 0), 0.8)
        K.lattice(F["front"], X + s * 5.2, 4.0, 1.1, 1.3) if False else None
    return K


def domehouse():
    K = Kit()
    r = 0.3
    mk = K.mark()
    K.body(-4.0, -2.8, 1.4, 2.8, 0, 3.3, "wall", round_=r, front=[W(1.1, 1.1), Hole(2.9, 0, 1.1, 2.2, "door", 0.65, pointed=True, trim="white", tw=0.16)], left=[W(1.4, 1.2), W(3.6, 1.2)], back=[W(1.6, 1.3), W(3.6, 1.3)], base=(0.06, 0.25, "ashlar"))
    K.batter(mk, -1.3, 0, 0.012)
    K.box((-3.85, -2.65, 2.95), (1.25, 2.65, 3.0), "mud")
    K.coping(-3.78, -2.6, 1.2, 2.6, 3.28, 0.34, 0.3, "wall")
    for x0, y0, x1, y1 in ((-3.78, -2.6, 1.2, -2.6), (-3.78, 2.6, 1.2, 2.6)):
        K.box((x0, y0 - 0.12, 2.95), (x1, y0 + 0.12, 3.25), "wall")
    for x in (-3.78, 1.2):
        K.box((x - 0.12, -2.6, 2.95), (x + 0.12, 2.6, 3.25), "wall")
    K.lathe((-1.3, 0, 0), [(2.2, 2.95), (2.2, 3.5), (2.28, 3.55), (2.28, 3.68), (2.1, 3.72)], "wall", 28)
    K.dome((-1.3, 0, 3.7), 2.1, 2.0, "white", 32, "point")
    K.lathe((-1.3, 0, 5.64), [(0.1, 0), (0.04, 0.1), (0.1, 0.2), (0.03, 0.32), (0.012, 0.6), (0.001, 0.62)], "bronze", 8)
    for i in range(8):                                                # small lights in the dome's foot
        a = math.tau * (i + 0.5) / 8
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        o = V((-1.3, 0, 3.12)) + d * 2.21
        K.poly([o - t * 0.1, o + t * 0.1, o + t * 0.1 + V((0, 0, 0.22)), o + V((0, 0, 0.34)), o - t * 0.1 + V((0, 0, 0.22))], [(0, 1, 2, 3, 4)], "glass")
    mk = K.mark()
    K.body(1.2, -1.9, 4.4, 1.9, 0, 2.5, "wall", round_=r, front=[W(1.35, 1.0, 0.65, 0.95)], right=[W(1.6, 1.0, 0.65, 0.95)], back=[W(1.4, 1.1, 0.6, 0.8)], base=(0.06, 0.25, "ashlar"))
    K.batter(mk, 2.8, 0, 0.012)
    K.box((1.3, -1.75, 2.44), (4.25, 1.75, 2.5), "wall")
    K.lathe((2.85, 0, 0), [(1.5, 2.45), (1.5, 2.7), (1.42, 2.74)], "wall", 24)
    K.dome((2.85, 0, 2.72), 1.42, 1.35, "white", 26, "point")
    F = Frame(K, V((-4.0, -2.8, 0)), V((1, 0, 0)), V((0, -1, 0)), 5.4, "wall")
    for u in (0.55, 1.95 + 0.15, 4.15, 4.8):
        K.poly([F.at(u, 0.015 - 0.03, 2.55), F.at(u + 0.12, 0.015 - 0.03, 2.67), F.at(u, 0.015 - 0.03, 2.79), F.at(u - 0.12, 0.015 - 0.03, 2.67)], [(0, 1, 2, 3)], "white", TEAL)
    K.vigas(-3.8, 1.2, -2.72, 2.95, 9, 0.3, 0.13)
    # A shade of palm mats before the side room, a clay oven, jars.
    K.pergola(1.7, -3.5, 4.3, -1.8, 2.05, [(1.85, -3.3), (4.15, -3.3)], vine=0, post_w=0.11)
    K.sheet((1.65, -3.65, 2.36), (4.35, -3.65, 2.36), (4.35, -1.75, 2.4), (1.65, -1.75, 2.4), 0.03, "weave", n=3)
    K.block((1.55, -3.6, -DEEP), (4.4, -1.8, -0.06), "ashlar")
    K.lathe((3.7, -2.5, -0.05), [(0.5, 0), (0.52, 0.3), (0.42, 0.62), (0.2, 0.8), (0.18, 0.95), (0.13, 0.95), (0.12, 0.7), (0.001, 0.7)], "mud", 14)
    K.poly([(3.7 - 0.16, -3.03, 0.05), (3.7 + 0.16, -3.03, 0.05), (3.7 + 0.13, -3.0, 0.35), (3.7 - 0.13, -3.0, 0.35)], [(0, 1, 2, 3)], "dark")
    K.amphora((2.1, -2.2, -0.05), 0.85)
    K.amphora((2.55, -2.1, -0.05), 0.7)
    K.stoop(-1.75, -0.45, -2.85, 4, "stone", land=0.55)
    palmpot(K, (-3.4, -3.35, -0.42), 1.6)
    K.bench(-2.55, -3.15, 0.95) if False else None
    return K


def bazaar():
    K = Kit()
    X, Y0, Y1 = 3.9, -2.3, 3.3
    hs = [Hole(2.1, 0.85, 2.3, 1.7, "window", 0.0, trim="timber", tw=0.12, sill=True, deep=0.35), Hole(5.6, 0, 1.2, 2.3, "door", 0.7, pointed=True, trim="white", tw=0.16)]
    F = K.body(-X, Y0, X, Y1, 0, 3.2, "wall", front=hs, left=[W(1.6, 1.2), W(4.0, 1.2)], right=[W(1.6, 1.2), W(4.0, 1.2)], back=[W(2.5, 1.2), W(5.2, 1.2)], base=(0.06, 0.3, "ashlar"))
    up = [W(1.2, 4.0, 0.65, 1.2), W(6.6, 4.0, 0.65, 1.2)]
    G = K.body(-X, Y0, X, Y1, 3.2, 6.2, "wall", front=up, left=[W(1.6, 4.1), W(4.0, 4.1)], right=[W(1.6, 4.1), W(4.0, 4.1)], back=[W(2.5, 4.1), W(5.2, 4.1)])
    K.box((-X - 0.05, Y0 - 0.05, 3.14), (X + 0.05, Y1 + 0.05, 3.26), "stone")
    K.box((-X + 0.1, Y0 + 0.1, 5.75), (X - 0.1, Y1 - 0.1, 5.8), "mud")
    K.parapet(-X, Y0, X, Y1, 6.18, 0.3, 0.28, "wall")
    K.merlons(-X, Y0, X, Y1, 6.46, 0.5, 0.42, 0.28, "wall", "point")
    K.vigas(-X + 0.2, X - 0.2, Y0, 5.7, 11)
    K.lattice(G["front"], 3.9, 3.75, 1.9, 1.6, 0.65)
    tiled(K, G["front"], 0.3, 7.5, 5.98 - 0.02, 6.32, 20) if False else None
    # Awnings on poles.
    for x0, x1, y, out, z, cols in ((-3.75, 0.0, Y0, 2.1, 3.05, (WHITE, RED)), (0.35, 3.75, Y0, 1.7, 3.0, (WHITE, TEAL))):
        n = 12
        for i in range(n):
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            c = cols[i % 2]
            rows = [(y - out * k / 6, z - 0.62 * k / 6 - 0.16 * math.sin(math.pi * k / 6)) for k in range(7)]
            for (ya, za), (yb, zb) in zip(rows, rows[1:]):
                K.poly([(a, yb, zb), (b, yb, zb), (b, ya, za), (a, ya, za)], [(0, 1, 2, 3)], "cloth", c)
            ye, ze = rows[-1]
            K.poly([(a, ye, ze), (a, ye - 0.01, ze - 0.2), ((a + b) / 2, ye - 0.01, ze - 0.3), (b, ye - 0.01, ze - 0.2), (b, ye, ze)], [(0, 1, 2, 3, 4)], "cloth", c)
        for x in (x0 + 0.05, x1 - 0.05):
            K.beam((x, y - out + 0.02, -DEEP), (x, y - out + 0.02, z - 0.58), 0.09, 0.09, "timber", 8)
            K.solid((x - 0.06, y - out - 0.04, -1), (x + 0.06, y - out + 0.08, z - 0.6))
        K.beam((x0, y - out + 0.02, z - 0.66), (x1, y - out + 0.02, z - 0.66), 0.06, 0.06, "timber", 6)
    # The counter: bales of cloth, spices in bowls, jars; carpets on the wall and over the parapet.
    K.box((-3.4, Y0 - 1.15, 0.62), (-0.35, Y0 - 0.35, 0.7), "board")
    for x in (-3.3, -1.9, -0.45):
        K.box((x - 0.05, Y0 - 1.1, -0.6), (x + 0.05, Y0 - 0.4, 0.62), "timber")
    K.solid((-3.4, Y0 - 1.15, -0.6), (-0.35, Y0 - 0.35, 0.7))
    for i, c in enumerate((rgb(0.85, 0.45, 0.12), rgb(0.88, 0.70, 0.18), rgb(0.62, 0.14, 0.1), rgb(0.42, 0.46, 0.16), rgb(0.75, 0.52, 0.35))):
        x = -3.1 + 0.36 * i
        K.lathe((x, Y0 - 0.9, 0.7), [(0.08, 0), (0.15, 0.1), (0.16, 0.12)], "clay", 10)
        K.lathe((x, Y0 - 0.9, 0.8), [(0.15, 0), (0.08, 0.1), (0.001, 0.17)], "white", 10, c)
    for i, c in enumerate((RED, BLUE, GOLD, TEAL, WHITE, RED)):
        K.beam((-1.15 + 0.17 * (i % 4) + 0.08 * (i // 4), Y0 - 1.05, 0.79 + 0.15 * (i // 4)), (-1.15 + 0.17 * (i % 4) + 0.08 * (i // 4), Y0 - 0.45, 0.79 + 0.15 * (i // 4)), 0.17, 0.17, "cloth", 8, c)
    carpet(K, 3.35 - 0.05, Y0, 2.35, 0.75, 1.75, (BLUE, GOLD, RED))
    carpet(K, -2.7, Y0 - 0.02, 5.55 - 0.1, 0.0 + 1.0, 1.4, (RED, BLUE, GOLD)) if False else None
    carpet(K, X, -0.4, 3.1, 1.1, 1.9, (RED, GOLD, BLUE), (1, 0, 0))
    K.stoop(1.05, 2.4, Y0 - 0.05, 4, "stone", land=0.5)
    K.amphora((2.95, Y0 - 0.5, -0.42), 1.0)
    K.crate(-3.5, Y0 - 1.75, -0.42, 0.55, 0.3) if False else None
    K.barrel((0.1, Y0 - 0.5, -0.42), 0.27, 0.7)
    # On the roof a sail, and a washing line.
    for x in (-3.3, 0.2):
        for y in (0.2, 2.8):
            K.beam((x, y, 5.7), (x, y, 8.0 if y > 1 else 7.6), 0.09, 0.09, "timber", 6)
    K.sheet((-3.4, 0.1, 7.55), (0.3, 0.1, 7.55), (0.3, 2.9, 7.95), (-3.4, 2.9, 7.95), 0.45, "cloth", (WHITE, GOLD, WHITE, WHITE), 12)
    return K


def towerhouse():
    K = Kit()
    X, Y0, Y1, H = 2.9, -2.7, 2.7, 10.6
    mk = K.mark()
    D = Hole(1.75, 0, 1.2, 2.3, "door", 0.6, trim="white", tw=0.2)
    fan = lambda u, z, w=0.8, h=1.7: Hole(u, z, w, h, "window", w / 2, trim="white", tw=0.17, sill=False, deep=0.2)
    fr = [D] + [fan(u, z) for z in (5.2, 7.8) for u in (1.5, 4.3)] + [W(4.2, 1.4, 0.45, 0.9), W(1.5, 3.3, 0.5, 0.9), W(4.3, 3.3, 0.5, 0.9)]
    sd = lambda: [fan(u, z) for z in (5.2, 7.8) for u in (1.5, 3.9)] + [W(1.5, 3.3, 0.5, 0.9), W(3.9, 3.3, 0.5, 0.9)]
    F = K.body(-X, Y0, X, Y1, 0, H, "wall", front=fr, back=sd(), left=sd(), right=sd(), base=(0.12, 0.9, "ashlar"))
    for n, w in F.items():                                            # gypsum: bands of zigzag under each floor
        for z in (2.75, 4.75, 7.35, 9.85):
            w.box(-0.04, w.len + 0.04, 0, 0.05, z - 0.16, z - 0.1, "white")
            w.box(-0.04, w.len + 0.04, 0, 0.05, z + 0.12, z + 0.18, "white")
            m = round(w.len / 0.32)
            for i in range(m):
                a, b = w.len * i / m, w.len * (i + 1) / m
                K.poly([w.at(a, 0.02, z - 0.1), w.at(b, 0.02, z - 0.1), w.at((a + b) / 2, 0.02, z + 0.12)], [(0, 1, 2)], "white")
    K.box((-X + 0.1, Y0 + 0.1, H - 0.4), (X - 0.1, Y1 - 0.1, H - 0.35), "mud")
    K.parapet(-X, Y0, X, Y1, H - 0.02, 0.35, 0.3, "wall")
    K.merlons(-X, Y0, X, Y1, H + 0.32, 0.6, 0.6, 0.3, "white")
    K.batter(mk, 0, 0, 0.018)
    # The wing: a stable, a wall round its yard with a gate.
    mk = K.mark()
    bx = 6.3
    K.body(X - 0.2, -0.9, bx, 2.5, 0, 2.7, "mud", front=[Hole(2.0, 0, 1.1, 2.0, "door", 0.5, pointed=True, trim="timber")], right=[W(1.7, 1.3, 0.5, 0.6, trim="timber")], round_=0.0, base=(0.05, 0.2, "ashlar"))
    K.box((X, -0.8, 2.4), (bx - 0.1, 2.4, 2.45), "mud")
    K.coping(X, -0.78, bx - 0.12, 2.38, 2.7, 0.26, 0.2, "mud", ("left",))
    K.vigas(X + 0.2, bx - 0.1, -0.9, 2.35, 6)
    for a, b in (((X, -2.6), (4.2, -2.6)), ((5.6, -2.6), (bx, -2.6)), ((bx, -2.6), (bx, -0.9))):
        K.wall(a, b, -DEEP, 1.6, "mud", (), 0.28, both=True)
        K.solid((a[0] - (0.28 if a[0] == b[0] else 0), a[1], -DEEP), (b[0], b[1] + (0.28 if a[1] == b[1] else 0), 1.6))
        c = V((0, 0.14, 1.6)) if a[1] == b[1] else V((-0.14, 0, 1.6))
        K.beam(V((*a, 0)) + c, V((*b, 0)) + c, 0.32, 0.22, "mud", 10)
    for x in (4.2, 5.6):
        K.box((x - 0.2, -2.72, -DEEP), (x + 0.2, -2.2, 2.0), "mud")
        K.lathe((x, -2.46, 2.0), [(0.25, 0), (0.2, 0.18), (0.001, 0.34)], "white", 10)
        K.solid((x - 0.2, -2.72, -DEEP), (x + 0.2, -2.2, 2.0))
    K.box((X, -2.4, -DEEP), (bx - 0.1, -0.9, -0.3), "mud")
    K.solid((X, -2.4, -DEEP), (bx - 0.1, -0.9, -0.3))
    palmpot(K, (3.4, -2.0, -0.3), 2.1)
    K.amphora((5.95, -1.3, -0.3), 0.9)
    K.stoop(-1.85, -0.45, Y0 - 0.12, 5, "stone", land=0.6)
    carpet(K, 1.95, Y0 + 0.02, 2.4, 0.7, 1.4, (RED, BLUE, GOLD)) if False else None
    K.lantern((-0.25, Y0 - 0.35, 2.35))
    K.beam((-0.25, Y0, 2.7), (-0.25, Y0 - 0.38, 2.7), 0.03, 0.03, "iron")
    K.shift(-1.6)
    return K


def windhouse():
    K = Kit()
    X, Y0, Y1 = 4.7, -2.5, 2.7
    D = Hole(5.4, 0, 1.15, 2.2, "door", 0.65, pointed=True, trim="white", tw=0.16)
    # The door's tall niche.
    F = K.body(-X, Y0, X, Y1, 0, 3.0, "mud", front=[W(1.3, 1.1, 0.7, 1.1), W(3.2, 1.1, 0.7, 1.1), D, W(7.9, 1.1, 0.7, 1.1)], left=[W(1.6, 1.2), W(3.6, 1.2)], right=[W(1.6, 1.2), W(3.6, 1.2)], back=[W(2.2, 1.3), W(6.8, 1.3)], base=(0.07, 0.3, "ashlar"))
    n = 14
    for k in range(4):                                                # four little vaults side by side
        x0, x1 = -X + 0.12 + k * (2 * X - 0.24) / 4, -X + 0.12 + (k + 1) * (2 * X - 0.24) / 4
        cx, r = (x0 + x1) / 2, (x1 - x0) / 2
        vs = [(cx - r * math.cos(math.pi * i / n), y, 2.9 + 1.0 * math.sin(math.pi * i / n)) for y in (Y0 + 0.02, Y1 - 0.02) for i in range(n + 1)]
        K.poly(vs, [(i, n + 1 + i, n + 2 + i, i + 1)[::-1] for i in range(n)], "mud", smooth=True)
        K.poly(vs[:n + 1], [tuple(range(n + 1))[::-1]], "mud")
        K.poly(vs[n + 1:], [tuple(range(n + 1))], "mud")
        K.solids.append(vs)
        K.box((cx - 0.16, Y0 - 0.0, 3.25), (cx + 0.16, Y0 + 0.03, 3.55), "dark")
        for a in range(6):                                            # its brick rim
            p, q = math.pi * a / 6, math.pi * (a + 1) / 6
            K.beam((cx - r * math.cos(p), Y0, 2.92 + math.sin(p)), (cx - r * math.cos(q), Y0, 2.92 + math.sin(q)), 0.16, 0.12, "wall")
    K.box((-X - 0.04, Y0 - 0.05, 2.78), (X + 0.04, Y1 + 0.05, 2.92), "wall")
    # The wind tower.
    tx, ty, w, z0, z1 = -2.4, 1.0, 1.15, 0.0, 9.2
    K.box((tx - w, ty - w, 2.5), (tx + w, ty + w, 6.0), "mud")
    K.solid((tx - w, ty - w, 2.5), (tx + w, ty + w, z1))
    for o, za in ((0.08, 5.9), (0.16, 6.02)):
        K.box((tx - w - o, ty - w - o, za), (tx + w + o, ty + w + o, za + 0.12), "wall")
    K.box((tx - w + 0.35, ty - w + 0.35, 6.1), (tx + w - 0.35, ty + w - 0.35, 8.5), "dark")
    for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        for i in range(6):
            u = -w + 0.11 + (2 * w - 0.22) * i / 5
            for d in (0.0,):
                p = (tx + (sx * (w - 0.2) if sx else u), ty + (sy * (w - 0.2) if sy else u))
                e = (0.2, 0.09) if sx else (0.09, 0.2)
                K.box((p[0] - e[0], p[1] - e[1], 6.1), (p[0] + e[0], p[1] + e[1], 8.4), "mud", (0.98, 0.97, 0.95))
        for i in range(5):                                            # the slots' pointed heads
            u0, u1 = -w + 0.2 + (2 * w - 0.22) * i / 5, -w + 0.02 + (2 * w - 0.22) * (i + 1) / 5
            m = (u0 + u1) / 2
            q = lambda u, z: (tx + sx * (w - 0.02), ty + u * sx, z) if sx else (tx - u * sy, ty + sy * (w - 0.02), z)
            for a, b in ((u0, m), (m, u1)):
                K.poly([q(a, 8.45), q(a, 8.1 if a == u0 else 8.4), q(b, 8.4 if a == u0 else 8.1), q(b, 8.45)], [(0, 1, 2, 3)], "mud")
    K.box((tx - w, ty - w, 8.4), (tx + w, ty + w, 8.95), "mud")
    for o, za in ((0.08, 8.75), (0.15, 8.87)):
        K.box((tx - w - o, ty - w - o, za), (tx + w + o, ty + w + o, za + 0.12), "wall")
    for z in (6.7, 7.6):                                              # scaffold poles through it
        for u in (-0.5, 0.5):
            K.beam((tx + u, ty - w - 0.5, z), (tx + u, ty + w + 0.5, z), 0.08, 0.08, "timber", 7)
            K.beam((tx - w - 0.5, ty + u, z + 0.12), (tx + w + 0.5, ty + u, z + 0.12), 0.08, 0.08, "timber", 7)
    # The portal: a taller wall with a pointed niche round the door.
    P = K.wall((0.7 - 1.35, Y0 - 0.32), (0.7 + 1.35, Y0 - 0.32), 0, 3.95, "wall", [Hole(1.35, 0, 1.75, 3.1, "open", 1.25, pointed=True, trim="white", tw=0.12, reveal="wall")], 0.32, both=True)
    K.merlons(0.7 - 1.35, Y0 - 0.32, 0.7 + 1.35, Y0, 3.95, 0.42, 0.4, 0.32, "wall", gaps=("left", "right", "back"))
    for s in (-1, 1):
        x0, x1 = sorted((0.7 + s * 0.9, 0.7 + s * 1.35))
        K.solid((x0, Y0 - 0.32, -DEEP), (x1, Y0, 3.9))
        K.box((x0, Y0 - 0.32, -DEEP), (x1, Y0, 0), "ashlar")
    tiled(K, P, 0.12, 2.58, 3.42, 3.74, 7)
    K.stoop(-0.15, 1.55, Y0 - 0.05, 4, "stone", land=0.6)
    K.pergola(-4.5, Y0 - 1.5, -1.0, Y0, 2.35, [(-4.3, Y0 - 1.35), (-1.2, Y0 - 1.35)], vine=0, post_w=0.11)
    for i in range(44):
        K.beam((-4.55 + 3.6 * i / 43, Y0 - 1.65 + R(-0.08, 0.08), 2.66), (-4.55 + 3.6 * i / 43, Y0, 2.66), 0.07, 0.05, "reed", 5, (R(0.75, 1.1),) * 3)
    K.block((-4.6, Y0 - 1.5, -DEEP), (-0.9, Y0, -0.08), "ashlar")
    K.box((-3.4, Y0 - 1.05, -0.08), (-1.6, Y0 - 0.25, 0.3), "timber")
    K.solid((-3.4, Y0 - 1.05, -0.08), (-1.6, Y0 - 0.25, 0.3))
    for i, c in enumerate((RED, GOLD, BLUE)):
        K.beam((-3.1 + 0.6 * i, Y0 - 0.35, 0.42), (-2.65 + 0.6 * i, Y0 - 0.35, 0.42), 0.26, 0.26, "cloth", 8, c)
    K.sheet((-3.4, Y0 - 1.06, 0.325), (-1.6, Y0 - 1.06, 0.325), (-1.6, Y0 - 0.24, 0.325), (-3.4, Y0 - 0.24, 0.325), 0.0, "cloth", (RED, GOLD, RED, BLUE), 8)
    K.amphora((3.0, Y0 - 0.45, -0.42), 1.0)
    K.amphora((3.5, Y0 - 0.4, -0.42), 0.85)
    palmpot(K, (4.3, Y0 - 0.6, -0.42), 1.7)
    return K


def rooftop():
    K = Kit()
    r = 0.12
    # The big low cube, its roof a terrace; an upper room at the back left.
    K.body(-4.3, -2.7, 2.3, 3.3, 0, 3.1, "wall", front=[W(1.3, 1.1), Hole(3.3, 0, 1.15, 2.25, "door", 0.65, pointed=True, trim="white", tw=0.16), W(5.3, 1.1)], left=[W(1.7, 1.2), W(4.3, 1.2)], back=[W(2.0, 1.3), W(4.7, 1.3)], right=[W(5.0, 1.2)], base=(0.07, 0.3, "ashlar"), solid=False)
    K.solid((-4.3, -2.7, -DEEP), (2.3, 3.3, 3.12))
    K.box((-4.2, -2.6, 3.06), (2.2, 3.2, 3.12), "mud")
    K.parapet(-4.3, -2.7, 2.3, 3.3, 3.1, 0.65, 0.26, "wall", gaps=("right",))
    K.wall((2.3, -1.0), (2.3, 3.3), 3.1, 3.75, "wall", (), 0.26, both=True)
    K.solid((2.04, -1.0, 2.9), (2.3, 3.3, 3.75))
    K.merlons(-4.3, -2.7, 2.3, 3.3, 3.74, 0.5, 0.36, 0.26, "wall", "round", gaps=("right",))
    K.vigas(-4.1, 2.1, -2.7, 2.72, 10)
    up = [Hole(2.6, 3.12, 1.0, 2.05, "door", 0.6, pointed=True, trim="white", tw=0.12), W(1.1, 4.1, 0.6, 1.0)]
    K.body(-4.3, 0.2, -0.6, 3.3, 3.1, 6.1, "wall", front=up, left=[W(1.5, 4.2)], right=[W(1.5, 4.2)], back=[W(1.8, 4.2)])
    K.box((-4.2, 0.3, 5.75), (-0.7, 3.2, 5.8), "mud")
    K.merlons(-4.3, 0.2, -0.6, 3.3, 6.08, 0.5, 0.42, 0.26, "wall")
    K.vigas(-4.1, -0.8, 0.2, 5.65, 6)
    # The stairs up the right side.
    m, rise, run = 12, 3.12 / 12, 0.31
    low = 3
    x0 = 2.3 + m * run
    for k in range(-low, m):
        K.box((x0 - run * (k + 1), -2.6, -DEEP if k < 2 else 0), (x0 - run * k, -1.05, rise * (k + 1)), "wall")
        K.box((x0 - run * (k + 1), -2.57, rise * (k + 1)), (x0 - run * k + 0.02, -1.08, rise * (k + 1) + 0.03), "stone")
    xf, zf = x0 + low * run, -low * rise
    K.solids.append([(xf, y, z) for y in (-2.6, -1.05) for z in (-DEEP, zf)] + [(2.3, y, z) for y in (-2.6, -1.05) for z in (-DEEP, 3.12)])
    pr = [(xf + 0.05, -DEEP), (xf + 0.05, zf + 0.6), (2.3, 3.75), (2.3, -DEEP)]
    vs = [(x, y, z) for y in (-2.8, -2.6) for x, z in pr]
    K.poly(vs, [(3, 2, 1, 0)[::-1], (4, 5, 6, 7)[::-1], (0, 4, 5, 1)[::-1], (1, 5, 6, 2)[::-1]], "wall")
    K.beam((xf + 0.05, -2.7, zf + 0.6), (2.25, -2.7, 3.77), 0.26, 0.16, "wall", 10)
    K.solids.append([(xf + 0.05, y, z) for y in (-2.8, -2.6) for z in (-DEEP, zf + 0.6)] + [(2.3, y, z) for y in (-2.8, -2.6) for z in (-DEEP, 3.75)])
    # The sail over the terrace, cushions round a tray, washing, pots.
    for x, y, z in ((-0.35, 3.0, 6.0), (2.1, 3.1, 5.6), (2.12, -0.8, 5.3), (-0.3, -2.4, 5.2)):
        K.beam((x, y, 3.0), (x, y, z), 0.1, 0.1, "timber", 7)
        K.solid((x - 0.06, y - 0.06, 3.0), (x + 0.06, y + 0.06, z))
    K.sheet((-0.3, -2.4, 5.15), (2.12, -0.8, 5.25), (2.1, 3.1, 5.55), (-0.35, 3.0, 5.95), 0.3, "cloth", (WHITE, WHITE, TEAL), 9)
    K.lathe((0.9, 1.6, 3.12), [(0.12, 0), (0.05, 0.1), (0.05, 0.25), (0.38, 0.3), (0.4, 0.33), (0.001, 0.32)], "bronze", 16)
    K.lathe((0.85, 1.6, 3.45), [(0.07, 0), (0.12, 0.08), (0.08, 0.18), (0.03, 0.24), (0.001, 0.3)], "bronze", 10)
    for i, c in enumerate((RED, GOLD, BLUE, TEAL)):
        a = math.tau * i / 4 + 0.5
        K.ball((0.9 + 0.8 * math.cos(a), 1.6 + 0.8 * math.sin(a), 3.24), 0.28, "cloth", c, 10, 6, (1, 1, 0.45))
    K.stoop(-1.65, -0.35, -2.75, 4, "stone", land=0.5)
    palmpot(K, (-3.75, -2.2, 3.12), 1.5)
    K.pot((0.4, -3.1, -0.42), 0.26, 0.55, 0.5)
    K.amphora((-3.6, -3.15, -0.42), 1.0)
    K.amphora((-3.1, -3.05, -0.42), 0.8)
    carpet(K, 1.45, -2.7, 3.6, 0.95, 1.5, (BLUE, RED, GOLD)) if False else None
    K.awning(0.35, 1.75, -2.7, 2.6, 0.9, 0.4, (WHITE, RED)) if False else None
    K.shift(-1.3)
    return K


HOUSES = {f.__name__: f for f in (caravanserai, domehouse, bazaar, towerhouse, windhouse, rooftop, mudinn, mudcube, clayhut, palmhut, goathair)}

build(HOUSES)
