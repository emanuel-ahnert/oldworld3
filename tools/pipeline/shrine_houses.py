"""The road shrines (Settlement._shrine), one for each land, modelled from shapes in real size (the
ground at 0, the front to -y):

    blender -b -P tools/pipeline/shrine_houses.py -- OUTDIR [LAND ...]       (all: tools/build_houses.sh shrine)

grass    a niche of mossy fieldstone under shingles, a candle, flowers
north    a rune stone under a snowed roof on two posts
desert   a domed pavilion, turquoise ribs, a lamp in it
ancient  a painted naos with the cat goddess
med      a marble aedicula with an urn
unholy   a small black chapel, red within
undead   a broken arch, a hooded saint, candles people have left, a few skulls
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from grave_houses import candle, pinnacle, cross
from ancient_houses import cat
from unholy_houses import SL


def kit():
    K = Kit()
    K.ground = 0.0
    return K


def niche(K, F, h, back, key="stone", col=(0.7, 0.7, 0.7)):
    F.box(h.u - h.w / 2 - 0.05, h.u + h.w / 2 + 0.05, -back - 0.04, -back, h.z - 0.05, h.z + h.h, key, col)


def tussocks(K, n, r0, r1, key="grass"):
    for _ in range(n):
        a, r = R(0, 6.28), R(r0, r1)
        q = V((r * math.cos(a), r * math.sin(a) * 0.8, -0.03))
        for _ in range(5):
            K.blade(q + V((R(-0.06, 0.06), R(-0.06, 0.06), 0)), V((0, 0, 1)), R(0.12, 0.28), key)


def grass():
    K = kit()
    K.block((-0.85, -0.62, -1.0), (0.85, 0.62, 0.42), "field")
    K.box((-0.93, -0.7, 0.4), (0.93, 0.66, 0.52), "stone")
    X, Y0, Y1 = 0.68, -0.42, 0.5
    h = Hole(X, 0.72, 0.62, 0.92, "open", None, deep=0.42, trim="stone", tw=0.1)
    F = K.body(-X, Y0, X, Y1, 0.5, 1.8, "field", front=[h])
    niche(K, F["front"], h, 0.42, "wall", (0.85, 0.8, 0.7))
    top, sf = K.roof(-X, Y0, X, Y1, 1.8, 0.95, "shingle", 0.24, 0.24, flare=0.05, sag=0.04, key="field", axis="y", rafters=False, opts=({"row": 0.17, "wid": 0.14, "thick": 0.022},) * 2)
    candle(K, -0.14, -0.2, 0.72, 0.24)
    candle(K, 0.16, -0.12, 0.72, 0.15)
    K.lathe((0.02, -0.3, 0.72), [(0.05, 0), (0.1, 0.05), (0.09, 0.05), (0.001, 0.02)], "clay", 10)
    for i in range(4):                                                  # a wooden figure's outline: a cross of twigs
        pass
    K.beam((0.0, -0.05, 0.75), (0.0, -0.05, 1.4), 0.045, 0.045, "timber")
    K.beam((-0.14, -0.05, 1.22), (0.14, -0.05, 1.22), 0.045, 0.045, "timber")
    for x, y in ((-0.62, -0.66), (0.6, -0.68), (0.42, -0.7)):
        K.bush((x, y, 0.62), (0.17, 0.13, 0.12), 60, 0.45, 0.05)
    for i in range(70):                                                 # moss on its shoulders
        x, y = R(-0.9, 0.9), R(-0.68, 0.64)
        if abs(x) > 0.7 or y < -0.45:
            K.ball((x, y, 0.52), R(0.03, 0.07), "grass", (0.7, 0.8, 0.5), 6, 4, (1, 1, 0.35))
    K.climber([(0.72, 0.1, 0.1), (0.72, 0.15, 0.9), (0.72, 0.0, 1.7)], 0.28, 190, 0.06, (1, 0, 0), 0.06)
    tussocks(K, 26, 0.95, 1.25)
    return K


def north():
    K = kit()
    K.roofing = {"shingle": {"row": 0.2, "wid": 0.15, "thick": 0.025}}
    for i in range(9):                                                  # the stones round its foot
        a = math.tau * i / 9 + R(-0.15, 0.15)
        K.ball((0.62 * math.cos(a), 0.5 * math.sin(a), 0.03), R(0.16, 0.25), "field", (R(0.75, 1.0),) * 3, 8, 6, (1, 1, 0.8))
    mk = K.mark()                                                       # the stone: rough, tapering, its top slanted
    f = [(-0.42, -0.6), (0.42, -0.6), (0.45, 0.5), (0.36, 1.35), (0.16, 1.98), (-0.12, 2.06), (-0.36, 1.5), (-0.46, 0.6)]
    n = len(f)
    K.poly([(x, -0.17, z) for x, z in f] + [(x, 0.15, z) for x, z in f], [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [((j + 1) % n, j, n + j, n + (j + 1) % n) for j in range(n)], "stone")
    K.solid((-0.45, -0.18, -0.6), (0.45, 0.18, 2.0))
    # Its band of runes, cut and painted: a ribbon looping round.
    q = [V((0.3 * math.cos(a) * (1 - 0.25 * max(0, math.sin(a))), -0.185, 0.98 + 0.72 * math.sin(a))) for a in [math.pi * 1.62 + math.tau * 0.88 * k / 26 for k in range(27)]]
    for a, b in zip(q, q[1:]):
        K.beam(a, b, 0.02, 0.16, "paint", col=(0.9, 0.9, 0.9))
    r = random.Random(5)
    for i in range(1, 26):
        p, d = q[i], (q[i + 1] - q[i - 1]).normalized()
        m = V((d.z, 0, -d.x))
        K.beam(p - m * 0.055 + V((0, -0.014, 0)), p + m * 0.055 + V((0, -0.014, 0)), 0.013, 0.02, "glow")
        s = r.choice((-1, 1))
        K.beam(p + m * 0.02 * s + V((0, -0.014, 0)), p + m * 0.055 * s + d * 0.035 + V((0, -0.014, 0)), 0.012, 0.018, "glow")
    for s in (-1, 1):                                                   # the wolf's cross within
        K.beam((s * 0.12, -0.18, 0.86), (-s * 0.12, -0.18, 1.12), 0.03, 0.03, "paint")
    for s in (-1, 1):
        for y in (-0.42, 0.42):
            K.beam((s * 0.82, y, -0.8), (s * 0.78, y, 2.12), 0.15, 0.15, "log", 8)
            K.solid((s * 0.82 - 0.08, y - 0.08, -0.5), (s * 0.82 + 0.08, y + 0.08, 2.1))
        K.beam((s * 0.8, -0.62, 2.12), (s * 0.8, 0.62, 2.12), 0.14, 0.15)
    K.beam((-1.0, -0.42, 2.1), (1.0, -0.42, 2.1), 0.13, 0.15)
    K.beam((-1.0, 0.42, 2.1), (1.0, 0.42, 2.1), 0.13, 0.15)
    top, sf = K.roof(-0.8, -0.5, 0.8, 0.5, 2.2, 1.15, "shingle", 0.22, 0.25, flare=0.04, axis="y", rafters=False, walls=False, snow=0.05)
    for y in (-0.72,):                                                  # two boards crossed on the gable, dragons' heads
        for s in (-1, 1):
            K.beam((s * 1.0, y, 2.1), (-s * 0.2, y, top + 0.2), 0.05, 0.14, "board")
            K.dragon((-s * 0.2, y, top + 0.18), (-s, 0, 0.5), 0.2, "board")
    K.drip((-1.0, -0.4, 2.02), (-1.0, 0.6, 2.02), 9, "ice", (0.1, 0.32), 0.02)
    K.drip((1.0, -0.4, 2.02), (1.0, 0.6, 2.02), 9, "ice", (0.1, 0.32), 0.02)
    K.ball((0, -0.55, 0.0), 0.5, "snow", n=14, m=8, sq=(1.5, 0.75, 0.24))
    K.lathe((0, -0.55, 0.1), [(0.1, 0), (0.2, 0.1), (0.18, 0.1), (0.001, 0.05)], "bronze", 12)
    candle(K, -0.32, -0.5, 0.05, 0.22)
    candle(K, 0.34, -0.46, 0.05, 0.15)
    return K


def desert():
    K = kit()
    K.box((-1.05, -1.05, -1.0), (1.05, 1.05, 0.16), "ashlar")
    K.block((-0.88, -0.88, -1.0), (0.88, 0.88, 0.3), "stone")
    r, H = 0.72, 1.62
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box((sx * r - 0.13, sy * r - 0.13, 0.3), (sx * r + 0.13, sy * r + 0.13, 0.44), "white")
            K.lathe((sx * r, sy * r, 0.44), [(0.1, 0), (0.1, 0.05), (0.075, 0.1), (0.085, 0.5), (0.07, H - 0.72), (0.11, H - 0.62), (0.13, H - 0.52)], "white", 12)
            K.solid((sx * r - 0.12, sy * r - 0.12, 0.2), (sx * r + 0.12, sy * r + 0.12, H))
    for q in range(4):                                                  # pointed arches between them
        mk = K.mark()
        h = Hole(0.88, H - 0.75, 1.18, 0.98, "open", 0.62, pointed=True, reveal="wall")
        K.wall((-0.88, -0.88), (0.88, -0.88), H - 0.74, H + 0.5, "wall", [h], 0.24, both=True, cell=0.3)
        o = h.outline(0.05)
        for a, b in zip(o[1:], o[2:-1]):
            K.beam((a[0] - 0.88, -0.89, a[1]), (b[0] - 0.88, -0.89, b[1]), 0.03, 0.05, "dome")
        for i in range(9):                                              # a frieze of tiles
            x = -0.8 + 0.2 * i
            K.poly([(x, -0.892, H + 0.27), (x + 0.075, -0.892, H + 0.36), (x, -0.892, H + 0.45), (x - 0.075, -0.892, H + 0.36)], [(0, 1, 2, 3)], "dome", (1, 1, 1) if i % 2 else (2.2, 1.5, 0.5))
        K.turn(mk, q)
    # (cut the walls' lower strip away beside the columns: only the arches' feet stand on them)
    K.box((-0.98, -0.98, H + 0.5), (0.98, 0.98, H + 0.58), "white")
    K.merlons(-0.96, -0.96, 0.96, 0.96, H + 0.58, 0.2, 0.16, 0.06, "white", "step")
    K.lathe((0, 0, H + 0.58), [(0.72, 0), (0.72, 0.16), (0.76, 0.17), (0.76, 0.22)], "white", 24)
    K.dome((0, 0, H + 0.8), 0.72, 0.78, "dome", 32, "onion", ribs=14)
    K.lathe((0, 0, H + 1.54), [(0.03, 0), (0.02, 0.06), (0.065, 0.12), (0.02, 0.18), (0.045, 0.24), (0.012, 0.29), (0.001, 0.42)], "bronze", 10)
    K.block((-0.2, -0.2, 0.3), (0.2, 0.2, 0.72), "white")
    K.box((-0.25, -0.25, 0.72), (0.25, 0.25, 0.78), "dome")
    K.lathe((0, 0, 0.78), [(0.09, 0), (0.04, 0.05), (0.14, 0.11), (0.16, 0.16), (0.12, 0.17), (0.001, 0.13)], "bronze", 14)
    K.lathe((0, 0, 0.9), [(0.05, 0), (0.08, 0.07), (0.04, 0.2), (0.001, 0.34)], "glow", 8)
    K.beam((0, 0, H + 0.5), (0, 0, H + 0.12), 0.014, 0.014, "bronze")
    K.lathe((0, 0, H - 0.1), [(0.02, 0), (0.08, 0.05), (0.085, 0.16), (0.03, 0.23), (0.001, 0.25)], "glow", 8)
    K.steps(-0.5, 0.5, -0.86, 1, "stone", 0.32, 0.16)
    K.pot((0.72, -1.2, 0.0), 0.17, 0.32, 0.25)
    return K


RED, BLUE, GRN, GOLD, CREAM = rgb(0.72, 0.28, 0.17), rgb(0.16, 0.38, 0.56), rgb(0.26, 0.48, 0.32), rgb(0.93, 0.70, 0.28), rgb(1.0, 0.93, 0.76)


def ancient():
    K = kit()
    K.block((-0.95, -0.95, -1.0), (0.95, 0.75, 0.2), "ashlar")
    K.block((-0.78, -0.72, 0.1), (0.78, 0.62, 0.36), "ashlar")
    X, Y0, Y1 = 0.62, -0.5, 0.5
    h = Hole(X, 0.42, 0.78, 1.25, "open", 0, deep=0.7)
    mk = K.mark()
    F = K.body(-X, Y0, X, Y1, 0.34, 1.95, "ashlar", front=[h])
    niche(K, F["front"], h, 0.7, "white", BLUE)
    for s in (-1, 1):                                                   # painted jambs, a lintel with the winged sun
        F["front"].box(X + s * 0.5 - 0.09, X + s * 0.5 + 0.09, 0, 0.015, 0.4, 1.7, "white", CREAM)
        for i in range(8):
            z = 0.46 + 0.155 * i
            F["front"].box(X + s * 0.5 - 0.055, X + s * 0.5 + 0.055, 0.01, 0.025, z, z + 0.1, "white", (RED, BLUE, GOLD, GRN)[i % 4])
    F["front"].box(0.05, 2 * X - 0.05, 0, 0.018, 1.7, 1.93, "white", BLUE)
    for s in (-1, 1):
        for i in range(6):
            a = F["front"].at(X + s * 0.08, 0.03, 1.83 - 0.012 * i)
            K.beam(a, F["front"].at(X + s * (0.5 - 0.045 * i), 0.03, 1.87 - 0.03 * i), 0.02, 0.028, "white", 0, (GOLD, RED)[i % 2])
    K.ball(F["front"].at(X, 0.02, 1.82), 0.09, "white", RED, 12, 8, (1, 0.5, 1))
    for n in ("left", "right"):
        K.band(F[n], 0.42, 0.14, (RED, CREAM, BLUE, CREAM), step=0.1)
        K.band(F[n], 1.72, 0.14, (RED, CREAM, BLUE, CREAM), step=0.1)
    K.batter(mk, 0, 0, 0.045, 0.34)
    K.cavetto(-0.57, -0.46, 0.57, 0.46, 1.95, 0.34, 0.2, "ashlar", (RED, CREAM, BLUE, CREAM, GRN, CREAM), 0.1)
    K.box((-0.55, -0.44, 1.9), (0.55, 0.44, 2.3), "ashlar")
    # The goddess: a sitting cat, black and gold.
    cat(K, 0, -0.12, 0.42, 0.62, "stone")
    for s in (-1, 1):
        K.lathe((s * 0.72, -0.84, 0.2), [(0.09, 0), (0.05, 0.04), (0.045, 0.24), (0.13, 0.34), (0.12, 0.34), (0.001, 0.3)], "bronze", 12)
        K.lathe((s * 0.72, -0.84, 0.52), [(0.05, 0), (0.07, 0.06), (0.03, 0.18), (0.001, 0.28)], "glow", 7)
    K.steps(-0.45, 0.45, -0.93, 1, "ashlar", 0.3, 0.1)
    return K


def med():
    K = kit()
    W = (1.0, 0.98, 0.95)
    for i, o in enumerate((0.36, 0.18, 0.0)):
        K.box((-0.8 - o, -0.62 - o, -1.0 if i == 0 else 0), (0.8 + o, 0.62 + o, 0.14 * (i + 1)), "white", W)
    K.solid((-1.0, -0.8, -1), (1.0, 0.8, 0.42))
    z0, z1 = 0.42, 2.12
    K.wall((-0.66, 0.16), (0.66, 0.16), z0, z1, "wall", [], 0.3)
    K.block((-0.66, 0.17, z0), (0.66, 0.5, z1), "white", W)
    h = Hole(0.66, 0.8, 0.72, 1.12, "open", None, deep=0.01, trim="stone", tw=0.09, proud=0.04)
    K.wall((-0.66, 0.15), (0.66, 0.15), z0, z1, "wall", [h], 0.3)
    n = 12                                                              # the niche behind it, a half round
    c = V((0, 0.16, 0))
    for i in range(n):
        a, b = math.pi * i / n, math.pi * (i + 1) / n
        q = lambda t: V((0.36 * math.cos(t), 0.16 + 0.2 * math.sin(t), 0))
        K.poly([q(b) + V((0, 0, 0.8)), q(a) + V((0, 0, 0.8)), q(a) + V((0, 0, 1.56)), q(b) + V((0, 0, 1.56))][::-1], [(0, 1, 2, 3)], "dome", (0.9, 0.9, 0.9), smooth=True)
    for i in range(12):                                                 # its shell
        a, b = math.pi * i / 12, math.pi * (i + 1) / 12
        s = 1.0 if i % 2 else 0.8
        K.poly([(0, 0.28, 1.56), (0.36 * math.cos(a), 0.16, 1.56 + 0.36 * math.sin(a)), (0.36 * math.cos(b), 0.16, 1.56 + 0.36 * math.sin(b))], [(0, 2, 1), (0, 1, 2)], "white", (s, s, s))
    for s in (-1, 1):
        x = s * 0.62
        K.box((x - 0.15, -0.5, z0), (x + 0.15, -0.2, z0 + 0.1), "white", W)
        K.lathe((x, -0.35, z0 + 0.1), [(0.14, 0), (0.145, 0.03), (0.11, 0.07), (0.105, 0.12), (0.108, 0.6), (0.092, 1.3), (0.1, 1.33), (0.11, 1.36), (0.15, 1.44)], "white", 18, W)
        for i in range(12):                                              # flutes
            t = math.tau * i / 12
            K.beam((x + 0.106 * math.cos(t), -0.35 + 0.106 * math.sin(t), z0 + 0.24), (x + 0.092 * math.cos(t), -0.35 + 0.092 * math.sin(t), z0 + 1.38), 0.018, 0.018, "white", 0, (0.72, 0.7, 0.68))
        K.box((x - 0.16, -0.51, z0 + 1.54), (x + 0.16, -0.19, z0 + 1.62), "white", W)
        for k in (-1, 1):                                                # volutes
            K.beam((x + k * 0.13, -0.5, z0 + 1.49), (x + k * 0.13, -0.2, z0 + 1.49), 0.1, 0.1, "white", 10, W)
        K.solid((x - 0.14, -0.5, z0), (x + 0.14, -0.2, z1))
    K.box((-0.84, -0.56, 2.04), (0.84, 0.54, 2.2), "white", W)
    for i in range(13):
        x = -0.78 + 0.13 * i
        K.box((x - 0.035, -0.62, 2.2), (x + 0.035, 0.56, 2.26), "white", (0.92, 0.9, 0.88))
    K.box((-0.94, -0.66, 2.26), (0.94, 0.6, 2.33), "white", W)
    K.poly([(-0.86, -0.54, 2.33), (0.86, -0.54, 2.33), (0, -0.54, 2.76), (-0.86, 0.54, 2.33), (0.86, 0.54, 2.33), (0, 0.54, 2.76)], [(0, 1, 2), (4, 3, 5)], "wall")
    top, sf = K.roof(-0.86, -0.54, 0.86, 0.5, 2.33, 0.5, "flat", 0.1, 0.12, axis="y", walls=False, rafters=False, verge="stone", opts=({"row": 0.18, "wid": 0.14, "thick": 0.02},) * 2)
    K.lathe((0, -0.56, 2.5), [(0.001, -0.0), (0.09, 0.0), (0.001, 0.01)], "bronze", 14)
    # The urn, a wreath on it; a dish of oil burning before it.
    K.box((-0.2, -0.22, z0), (0.2, 0.14, z0 + 0.36), "white", W)
    K.lathe((0, -0.03, z0 + 0.36), [(0.1, 0), (0.05, 0.05), (0.05, 0.09), (0.17, 0.25), (0.2, 0.4), (0.15, 0.52), (0.08, 0.58), (0.08, 0.64), (0.13, 0.69), (0.1, 0.7), (0.03, 0.78), (0.001, 0.83)], "clay", 18, (1.0, 0.9, 0.8))
    K.lathe((0, -0.03, z0 + 0.36), [(0.172, 0.245), (0.2, 0.33), (0.203, 0.4), (0.19, 0.46)], "dark", 18, (3, 2.4, 2))
    for s in (-1, 1):
        K.lathe((s * 0.3, -0.42, z0), [(0.05, 0), (0.1, 0.05), (0.09, 0.05), (0.001, 0.02)], "clay", 12)
        K.lathe((s * 0.3, -0.42, z0 + 0.04), [(0.02, 0), (0.03, 0.04), (0.001, 0.13)], "glow", 6)
        K.climber([(s * 0.7, 0.3, 0.3), (s * 0.7, 0.3, 1.2), (s * 0.68, 0.1, 2.1)], 0.26, 150, 0.35, (s, 0, 0), 0.055)
    return K


def unholy():
    K = kit()
    K.roofing = {"slate": {**SL, "row": 0.17, "wid": 0.14, "thick": 0.02}}
    K.block((-0.85, -0.85, -1.0), (0.85, 0.8, 0.26), "ashlar")
    K.box((-0.75, -0.72, 0.26), (0.75, 0.7, 0.36), "stone")
    X, Y0, Y1, H = 0.56, -0.48, 0.56, 1.75
    h = Hole(X, 0.75, 0.56, 1.05, "open", 0.5, pointed=True, deep=0.5, trim="stone", tw=0.09)
    lw = [Hole(0.52, 0.85, 0.24, 0.75, "window", 0.24, pointed=True, deep=0.08, trim="stone", tw=0.05, sill=False)]
    F = K.body(-X, Y0, X, Y1, 0.34, H, "ashlar", front=[h], left=lw, right=lw)
    niche(K, F["front"], h, 0.5, "paint", (1, 1, 1))
    top, sf = K.roof(-X, Y0, X, Y1, H, 1.9, "slate", 0.12, 0.0, flare=0.08, key="ashlar", axis="y", verge="", rafters=False)
    for s in (-1, 1):
        K.beam((s * (X + 0.14), Y0 + 0.02, H - 0.16), (0, Y0 + 0.02, top + 0.12), 0.14, 0.16, "stone")
        for y in (Y0 + 0.02, Y1 - 0.02):
            K.box((s * X - 0.09, y - 0.09, 0.3), (s * X + 0.09, y + 0.09, H + 0.05), "ashlar")
            pinnacle(K, s * X, y, H, 0.09, 0.85, 0.1)
    K.spire(0, 0.1, 0.17, top - 0.1, 0.75, "slate", 4, flare=0.08, solid=False, finial=None, row=0.12, wid=0.1)
    cross(K, 0, Y0 + 0.02, top + 0.1, 0.36, "iron")
    for x, y, q in ((-0.16, -0.2, 0.3), (0.0, -0.12, 0.42), (0.15, -0.22, 0.22), (0.07, -0.32, 0.14), (-0.08, -0.34, 0.17)):
        candle(K, x, y, 0.75, q, col=(0.55, 0.08, 0.06))
    for x, q in ((-0.6, 0.2), (0.62, 0.26), (0.5, 0.13)):
        candle(K, x, -0.72, 0.26, q, col=(0.55, 0.08, 0.06))
    K.climber([(0.6, 0.35, 0.1), (0.6, 0.3, 0.9), (0.6, 0.1, 1.7)], 0.25, 130, 0.0, (1, 0, 0), 0.055)
    return K


def saint(K, x, y, z, s=1.0, key="stone"):
    """A hooded figure, its hands folded."""
    mk = K.mark()
    K.lathe((0, 0, 0), [(0.26, 0), (0.25, 0.08), (0.2, 0.5), (0.19, 0.8), (0.23, 1.0), (0.2, 1.1), (0.09, 1.17)], key, 16)
    K.bend(mk, lambda p: V((p.x, p.y * 0.72, p.z)) + V((p.x, p.y, 0)).normalized() * 0.02 * math.cos(9 * math.atan2(p.y, p.x)) * max(0, 1 - p.z))
    K.ball((0, 0.01, 1.26), 0.15, key, n=12, m=8, sq=(0.9, 1.0, 1.15))
    K.ball((0, -0.09, 1.23), 0.095, key, (0.35, 0.35, 0.35), 10, 7, (0.8, 0.8, 1.1))
    for k in (-1, 1):
        K.beam((k * 0.2, 0.0, 1.02), (k * 0.17, -0.13, 0.76), 0.11, 0.12, key, 8)
        K.beam((k * 0.17, -0.13, 0.76), (0, -0.2, 0.9), 0.1, 0.11, key, 8, (1, 1, 1), 0.06)
    K.beam((0, -0.21, 0.86), (0, -0.19, 1.02), 0.07, 0.05, key, 6)
    K.bend(mk, lambda p: V((x, y, z)) + p * s)


def undead():
    K = kit()
    K.block((-1.05, -0.6, -1.0), (1.05, 0.62, 0.2), "field")
    K.box((-0.95, -0.52, 0.18), (0.95, 0.55, 0.32), "stone")
    # The arch: its right half fallen.
    h = Hole(0, 0.3, 1.24, 2.0, "open", 1.0, pointed=True).outline(0.14)
    n = len(h)
    left, right = h[:n // 2 + 1], h[n // 2 + 1:]
    def run(pts, stop):
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            m = max(1, round(math.dist(a, b) / 0.3))
            for j in range(m):
                p, q = V((*a, 0)).lerp(V((*b, 0)), j / m), V((*a, 0)).lerp(V((*b, 0)), (j + 0.96) / m)
                if stop(p.y):
                    continue
                c = R(0.82, 1.08)
                K.beam((p.x, 0.12, p.y), (q.x, 0.12, q.y), 0.42, 0.3, "stone", 0, (c, c, c))
    run(left, lambda z: False)
    run(right[::-1], lambda z: z > 1.15)
    K.solid((-0.9, -0.12, 0), (-0.6, 0.35, 1.6))
    K.solid((0.6, -0.12, 0), (0.9, 0.35, 1.2))
    for x, y, a in ((0.92, -0.42, 0.4), (1.25, -0.15, 1.2), (1.2, 0.45, 2.2), (0.62, -0.75, 0.9)):       # what fell from it
        d = V((math.cos(a), math.sin(a), 0.1)) * 0.16
        z = 0.42 if abs(x) < 1.0 and abs(y) < 0.5 else 0.1
        K.beam(V((x, y, z)) - d, V((x, y, z)) + d, 0.28, 0.22, "stone", 0, (0.85, 0.85, 0.8))
    K.box((-0.36, -0.2, 0.3), (0.36, 0.45, 0.62), "field")
    K.box((-0.41, -0.25, 0.62), (0.41, 0.5, 0.7), "stone")
    saint(K, 0, 0.15, 0.7, 1.12, "ashlar")
    swap_from = None
    K.solid((-0.3, -0.1, 0.3), (0.3, 0.4, 2.1))
    for x, y, z, q in ((-0.3, -0.16, 0.7, 0.2), (0.3, -0.14, 0.7, 0.13), (-0.5, -0.36, 0.32, 0.3), (-0.62, -0.26, 0.32, 0.18), (0.46, -0.38, 0.32, 0.22), (0.1, -0.42, 0.32, 0.12), (-0.18, -0.4, 0.32, 0.2), (-0.8, -0.4, 0.32, 0.12)):
        candle(K, x, y, z, q)
    K.skull((0.7, -0.3, 0.3), 0.24, -0.4)
    K.skull((0.27, -0.42, 0.3), 0.2, 0.3)
    K.ball((-0.2, -0.3, 0.72), 0.05, "flower", (0.6, 0.5, 0.4), 7, 5)
    for i in range(3):
        K.bush((-0.22 + 0.03 * i, -0.24, 0.76), (0.09, 0.06, 0.05), 14, 0.5, 0.04)
    K.climber([(-0.82, -0.08, 0.2), (-0.8, -0.1, 1.2), (-0.45, -0.1, 2.0)], 0.22, 150, 0.0, (0, -1, 0), 0.055)
    tussocks(K, 24, 1.05, 1.4)
    return K


HOUSES = {f.__name__: f for f in (grass, north, desert, ancient, med, unholy, undead)}

build(HOUSES)
