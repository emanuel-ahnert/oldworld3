"""The blacksmith's open smithy (Workshop.build_smithy), modelled from shapes in real size like the
towns' houses (housekit.py):

    blender -b -P tools/pipeline/smithy_houses.py -- OUTDIR [KIND ...]        (all: tools/build_houses.sh smithy)

Nothing by the fire burns: stone walls, two stone arches open to the front to walk in through, the
right side open over a low wall, slates (or clay tiles) on three beams from gable to gable. The
forge against the back wall under a stone hood on a stone lintel, its flue going up through the
roof into a chimney that is open at the top.

stone      grey fieldstone under slate (grassland, north, unholy, undead)
warm       limestone under clay tiles (mediterranean, desert, ancient)

The floor's top is at FLOOR; the origin and FLOOR, W, D, WALL are Workshop.SMITHY's. The coals are
the material "coals" (shaders/coals in the game), their heap's middle at Workshop's `heart`.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *

W, D, WALL, FLOOR = 7.0, 5.0, 0.45, 0.12
EAVE, SLOPE = 3.35, 0.8
HW, HD = W / 2, D / 2
SOOT = (0.2, 0.18, 0.17)


def arch(K, F, h, tw=0.3, key="stone", inner=True):
    """Wedge stones round an opening's arch and dressed blocks down its sides, on both faces."""
    i, o = h.outline(0.0), h.outline(tw)
    n = len(i)
    for e, back in ((0.05, False), (-WALL - 0.04, True)):
        if back and not inner:
            continue
        lo = 0.0 if not back else -WALL
        for k in range(1, n - 2):
            c = R(0.82, 1.08)
            p, q, r, s = [V((*x, 0)) for x in (i[k], i[k + 1], o[k + 1], o[k])]
            m = (p + q + r + s) / 4
            f = [x + (m - x) * 0.035 for x in (p, q, r, s)]
            v = [F.at(x.x, e, x.y) for x in f] + [F.at(x.x, lo, x.y) for x in f]
            fs = [(3, 2, 1, 0), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
            K.poly(v, [g if back else g[::-1] for g in fs], key, (c, c, c))
        spring = h.z + h.h - h.arch
        m = max(2, round((spring - h.z) / 0.32))
        for j in range(m):
            for side, s in ((h.u - h.w / 2, -1), (h.u + h.w / 2, 1)):
                w = (tw if j % 2 else tw * 0.7)
                c = R(0.82, 1.08)
                a, b = sorted((side, side + s * w))
                z = h.z + (spring - h.z) * j / m
                F.box(a, b, min(e, lo), max(e, lo), z + 0.008, z + (spring - h.z) / m - 0.008, key, (c, c, c))


def tongs(K, x, y, z, ln=0.55):
    for s in (-1, 1):
        K.beam((x + s * 0.035, y, z), (x - s * 0.012, y - 0.01, z - ln * 0.72), 0.018, 0.018, "iron")
        K.beam((x - s * 0.012, y - 0.01, z - ln * 0.72), (x - s * 0.04, y, z - ln * 0.86), 0.02, 0.02, "iron")
        K.beam((x - s * 0.04, y, z - ln * 0.86), (x - s * 0.008, y, z - ln), 0.02, 0.02, "iron")


def horseshoe(K, x, y, z, r=0.075):
    p = [V((x + math.sin(a) * r, y, z - math.cos(a) * r * 1.15)) for a in (math.radians(-150 + 300 * i / 10) for i in range(11))]
    for a, b in zip(p, p[1:]):
        K.beam(a, b, 0.014, 0.03, "iron")


def smithy(wall, roof, dressed="stone", back="slate", tone=0.62):
    K = Kit()
    K.ground = 0.07
    X0, X1, Y0, Y1 = -HW, HW, -HD, HD
    # The floor: flagstones, worn and sooty, on a footing down into the slope; a ramp to its front.
    K.box((X0 - 0.1, Y0 - 0.1, -DEEP), (X1 + 0.1, Y1 + 0.1, FLOOR - 0.06), wall)
    K.solid((X0 - 0.1, Y0 - 0.1, -DEEP), (X1 + 0.1, Y1 + 0.1, FLOOR))
    y = Y0 - 0.1
    while y < Y1 - 0.1:
        d = min(R(0.55, 0.8), Y1 - y)
        x = X0 + 0.02
        while x < X1 - 0.02:
            w = R(0.55, 1.15)
            w = w if X1 - 0.02 - x - w > 0.35 else X1 - 0.02 - x
            near = max(0.0, 1 - math.hypot(x + w / 2 + 2.1, y + d / 2 - 0.9) / 3.2)      # (sooty by the forge)
            c = R(0.6, 0.8) * (1 - 0.5 * near)
            K.box((x + 0.008, y + 0.008, FLOOR - 0.1), (x + w - 0.008, y + d - 0.008, FLOOR + R(-0.006, 0.0)), "stone", (c, c * 0.98, c * 0.95))
            x += w
        y += d
    r = [(X0 + 0.3, Y0 - 0.1, FLOOR - 0.005), (X1 - 0.3, Y0 - 0.1, FLOOR - 0.005), (X1 - 0.1, Y0 - 1.5, -0.6), (X0 + 0.1, Y0 - 1.5, -0.6)]
    r += [(a, b, -DEEP) for a, b, _ in r]
    K.poly(r, [(0, 3, 2, 1), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)], wall)
    K.solids.append(r)

    # The front: a wide arch before the forge and the anvil, a small one beside it.
    big = Hole(2.65, 0.0, 4.2, 2.8, "open", arch=0.95)                  # x -2.95 .. 1.25
    small = Hole(5.62, 0.0, 1.62, 2.66, "open", arch=0.81)              # x 1.31+0.5 .. 2.93
    q = 0.004
    F = K.wall((X0 + q, Y0), (X1 - q, Y0), 0, EAVE, wall, [big, small], WALL, both=True, ends=False)
    arch(K, F, big, 0.29, dressed)
    arch(K, F, small, 0.25, dressed)
    for a, b in ((X0, -2.95), (1.25, 1.81), (2.93, X1)):                # the piers' feet, and they are solid
        K.box((max(a, X0) - 0.06, Y0 - 0.07, 0), (b + 0.05, Y0 + WALL + 0.06, FLOOR + 0.24), dressed, (0.85, 0.85, 0.85))
        K.solid((a, Y0, 0), (b, Y0 + WALL, EAVE))
    K.solid((X0, Y0, 2.72), (X1, Y0 + WALL, EAVE + 0.1))
    for a, s in ((-2.95, 1), (1.25, -1)):
        K.solids.append([(a, y, z) for y in (Y0, Y0 + WALL) for z in (1.9, 2.8)] + [(a + s * 1.0, y, 2.8) for y in (Y0, Y0 + WALL)])
    # The back; the sides up into the gables: the left one shut but for a slit, the right one open over a low wall.
    K.wall((X1 - q, Y1), (X0 + q, Y1), 0, EAVE, wall, (), WALL, both=True, ends=False)
    K.solid((X0, Y1 - WALL, 0), (X1, Y1, EAVE))
    top, sf = K.roof(X0, Y0, X1, Y1, EAVE, SLOPE, roof, 0.4, 0.3, key=wall, walls=False, rafters=False, verge=None, solid=False, cap="tile" if roof == "tile" else None)
    K.fs = [(f[0], back, (0.42, 0.4, 0.39), *f[3:]) if f[1] == "timber" else f for f in K.fs]      # (slates seen from below: no boards)
    def gable(a, b, side):
        n = 16
        pts = []
        for i in range(n + 1):
            u = D * (1 - i / n)
            yy = (Y1 - u) if side < 0 else (Y0 + u)
            pts.append((u, sf(side * HW, yy) - 0.06))
        return pts
    slit = Hole(2.0, 1.55, 0.34, 0.95, "open", arch=0.17)
    vent = Hole(2.5, 3.55, 0.5, 0.7, "open", arch=0.25)
    side = Hole(2.35, 1.05, 2.7, 1.75, "open", arch=0.75)
    vent2 = Hole(2.5, 3.65, 0.5, 0.7, "open", arch=0.25)
    L = K.wall((X0, Y1), (X0, Y0), 0, EAVE, wall, [slit, vent], WALL, both=True, ends=False, top=gable(0, 0, -1))
    G = K.wall((X1, Y0), (X1, Y1), 0, EAVE, wall, [side, vent2], WALL, both=True, ends=False, top=gable(0, 0, 1))
    for f, h, t in ((L, slit, 0.16), (L, vent, 0.16), (G, side, 0.26), (G, vent2, 0.16)):
        arch(K, f, h, t, dressed)
    G.box(side.u - side.w / 2 - 0.06, side.u + side.w / 2 + 0.06, -WALL - 0.07, 0.09, side.z - 0.12, side.z + 0.015, dressed, (0.9, 0.9, 0.9))      # its sill
    K.solid((X0, Y0, 0), (X0 + WALL, Y1, EAVE))
    K.solid((X1 - WALL, Y0, 0), (X1, Y1, 1.06))
    K.solid((X1 - WALL, Y0, 0), (X1, Y0 + 1.0, EAVE))
    K.solid((X1 - WALL, Y0 + 3.7, 0), (X1, Y1, EAVE))
    K.solid((X1 - WALL, Y0, 2.7), (X1, Y1, EAVE))
    for s in (-1, 1):
        a = sorted((s * HW, s * (HW - WALL)))
        K.solids.append([(x, y, z) for x in a for y, z in ((Y0, EAVE), (Y1, EAVE), (0, EAVE + HD * SLOPE))])
        z0, zr = sf(0, s * (HD + 0.39)), sf(0, 0)
        K.solids.append([(x, y, z + k) for x in (X0 - 0.3, X1 + 0.3) for y, z in ((0, zr), (s * (HD + 0.4), z0)) for k in (-0.05, 0.1)])
        for x in (X0 - 0.17, X1 + 0.17):                                # a stone coping on the gables
            c = [V((x, s * (HD + 0.42) * t, sf(x, s * (HD + 0.39) * t) + 0.05)) for t in (1, 0)]
            K.slab(c, 0.34, 0.2, dressed)
    quoins(K, X0, Y0, X1, Y1, 0.36, EAVE - 0.1, dressed)
    for y, d in ((0.0, 0.26), (-1.3, 0.2), (1.3, 0.2)):                 # the only wood: the ridge beam and two purlins
        K.beam((X0 + 0.1, y, sf(0, y) - 0.09 - d / 2), (X1 - 0.1, y, sf(0, y) - 0.09 - d / 2), d, d)

    # The chimney: a breast on the back wall, up through the roof, and open at its top.
    cx0, cx1, cy0, cy1 = -2.85, -1.3, 1.5, 3.0
    K.block((cx0, Y1 - 0.1, -DEEP), (cx1, cy1, 2.62), wall)
    HT, CT = 2.62, 6.9
    K.box((cx0, cy0, HT), (cx1, cy1, CT - 1.0), wall)
    K.box((cx0 + 0.1, cy0 + 0.1, HT - 0.012), (cx1 - 0.1, Y1 - WALL, HT - 0.002), "dark")          # (its mouth over the hood; the breast past the eave outside)
    sx0, sx1, sy0, sy1, t = cx0 + 0.12, cx1 - 0.12, cy0 + 0.08, cy1 - 0.1, 0.2
    z0 = 4.75
    b, u = [(cx0, cy0), (cx1, cy0), (cx1, cy1), (cx0, cy1)], [(sx0, sy0), (sx1, sy0), (sx1, sy1), (sx0, sy1)]
    K.fs = [f for f in K.fs if not (f[1] == wall and all(abs(K.vs[i].z - (CT - 1.0)) < 1e-6 for i in f[0]))]
    for i in [i for i, v in enumerate(K.vs) if abs(v.z - (CT - 1.0)) < 1e-6 and v.y > 1.0]:
        K.vs[i].z = z0                                                  # (the thick part ends in a weathering)
    ring = [(*p, z0) for p in b] + [(*p, z0 + 0.16) for p in u]
    K.poly(ring, [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], dressed, (0.8, 0.8, 0.8))
    inn = [(sx0 + t, sy0 + t), (sx1 - t, sy0 + t), (sx1 - t, sy1 - t), (sx0 + t, sy1 - t)]
    shell = [(*p, z0 + 0.16) for p in u] + [(*p, CT) for p in u]
    K.poly(shell, [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], wall)
    def rim(o, a, c, col):                                              # a course round the flue
        x0, x1, y0, y1 = sx0 - o, sx1 + o, sy0 - o, sy1 + o
        ix0, ix1, iy0, iy1 = inn[0][0], inn[1][0], inn[0][1], inn[2][1]
        K.box((x0, y0, a), (x1, iy0, c), dressed, col)
        K.box((x0, iy1, a), (x1, y1, c), dressed, col)
        K.box((x0, iy0, a), (ix0, iy1, c), dressed, col)
        K.box((ix1, iy0, a), (x1, iy1, c), dressed, col)
    rim(0.06, CT - 0.3, CT - 0.17, (0.8, 0.8, 0.8))
    rim(0.13, CT - 0.17, CT, (0.88, 0.88, 0.88))
    rim(0.02, CT, CT + 0.12, (0.4, 0.38, 0.37))                          # (black with soot round the mouth)
    flue = [(*p, CT - 0.95) for p in inn] + [(*p, CT + 0.1) for p in inn]
    for i in range(4):                                                  # its inside, darker down
        j = (i + 1) % 4
        K.poly([flue[i], flue[j], flue[4 + j], flue[4 + i]], [(3, 2, 1, 0)], wall, (0.16, 0.15, 0.14))
    K.poly(flue[:4], [(0, 1, 2, 3)], "dark", (0.1, 0.1, 0.1))
    K.solid((cx0, cy0, HT), (cx1, cy1, z0))
    K.solid((sx0, sy0, z0), (sx1, sy1, CT + 0.1))

    # The forge: a stone hearth with a pit of coals, the hood over it on a stone lintel.
    fx0, fx1, fy0, fy1 = X0 + WALL, -1.3, 0.85, Y1 - WALL
    H, RIM = FLOOR + 0.82, 0.2
    PIT = H - 0.16
    K.box((fx0, fy0, 0), (fx1, fy1, PIT), wall, (0.75, 0.73, 0.7))
    for lo, hi in (((fx0, fy0 - 0.05, PIT), (fx1 + 0.05, fy0 + RIM, H)), ((fx0, fy1 - RIM, PIT), (fx1 + 0.05, fy1, H)),
                   ((fx0, fy0 + RIM, PIT), (fx0 + RIM, fy1 - RIM, H)), ((fx1 - RIM, fy0 + RIM, PIT), (fx1 + 0.05, fy1 - RIM, H))):
        K.box(lo, hi, dressed, (0.5, 0.47, 0.45))
    K.solid((fx0, fy0, 0), (fx1, fy1, H))
    hole = Hole(0.88, FLOOR, 0.7, 0.45, "open", arch=0.2)               # the ash hole under it
    A = Frame(K, V((fx0, fy0, 0)), V((1, 0, 0)), V((0, -1, 0)), fx1 - fx0, wall)
    A.box(hole.u - 0.3, hole.u + 0.3, 0, 0.012, FLOOR, FLOOR + 0.4, "dark")
    for a, b_, c, d_ in ((-0.42, -0.3, 0, 0.4), (0.3, 0.42, 0, 0.4), (-0.46, 0.46, 0.4, 0.52)):
        A.box(hole.u + a, hole.u + b_, 0, 0.05, FLOOR + c, FLOOR + d_, dressed, (0.6, 0.57, 0.55))
    HB = 1.72
    fr, rt, th = fy0 - 0.14, fx1 + 0.16, 0.13
    lint = (0.72, 0.69, 0.66)
    K.box((fx0, fr - 0.06, HB - 0.22), (rt + 0.06, fr + 0.2, HB), dressed, lint)
    K.box((rt - 0.2, fr + 0.2, HB - 0.22), (rt + 0.06, fy1, HB), dressed, lint)
    K.box((fx1 - 0.06, fr - 0.02, 0), (rt + 0.02, fr + 0.2, HB - 0.36), wall)      # the pier under its free corner
    K.box((fx1 - 0.12, fr - 0.05, HB - 0.36), (rt + 0.05, fr + 0.24, HB - 0.22), dressed, lint)
    bot = [(fx0, fr, HB), (rt, fr, HB), (rt, fy1, HB), (fx0, fy1, HB)]
    tp = [(cx0, cy0, HT + 0.01), (cx1, cy0, HT + 0.01), (cx1, fy1, HT + 0.01), (cx0, fy1, HT + 0.01)]
    m = 5
    for i, j in ((0, 1), (1, 2), (3, 0)):                               # outside, in courses (for the baked shadow)
        for k in range(m):
            p = [V(bot[i]).lerp(V(tp[i]), k / m), V(bot[j]).lerp(V(tp[j]), k / m), V(bot[j]).lerp(V(tp[j]), (k + 1) / m), V(bot[i]).lerp(V(tp[i]), (k + 1) / m)]
            K.poly(p, [(0, 1, 2, 3)], wall, (0.8, 0.78, 0.75))
            s = [q_ + V((0, th, 0)) if (i, j) == (0, 1) else q_ - V((th if i == 1 else -0.01, 0, 0)) for q_ in p]
            K.poly(s, [(3, 2, 1, 0)], wall, SOOT)
    K.box((fx0 - 0.001, fy1 - 0.012, H), (fx1, fy1 - 0.002, HT), wall, (0.24, 0.22, 0.21))      # soot on the walls behind the fire
    K.box((fx0 + 0.002, fy0, H), (fx0 + 0.012, fy1, HT), wall, (0.3, 0.28, 0.26))
    K.solids.append([(fx0, fr, HB - 0.2), (rt, fr, HB - 0.2), (rt, fy1, HB - 0.2), (fx0, fy1, HB - 0.2)] + tp)
    K.solid((fx1 - 0.06, fr - 0.02, 0), (rt + 0.02, fr + 0.2, HB))
    K.solid((fx0, fr, H - 0.1), (rt, fy1, HB))                          # (the fire itself: the hero got stuck between hearth and hood)
    px0, px1, py0, py1 = fx0 + RIM, fx1 - RIM, fy0 + RIM, fy1 - RIM
    cx, cy = (px0 + px1) / 2, (py0 + py1) / 2
    K.box((px0, py0, PIT), (px1, py1, PIT + 0.05), "coals")
    for k in range(75):
        x, y, r_ = R(px0 + 0.03, px1 - 0.03), R(py0 + 0.03, py1 - 0.03), R(0.04, 0.08)
        heap = 0.1 * max(0.0, 1 - ((x - cx) / (px1 - cx)) ** 2 - ((y - cy) / (py1 - cy)) ** 2)
        z = PIT + heap * 0.5
        K.box((x - r_, y - r_ * R(0.7, 1.2), z), (x + r_, y + r_, z + r_ * 1.2 + heap * 0.5), "coals")

    # The bellows on a stone block by the hearth's side, its nozzle into the fire.
    bx0, bx1, by0, by1, bz = rt + 0.06, rt + 1.1, fy1 - 0.64, fy1 - 0.08, FLOOR + 0.66
    ym = (by0 + by1) / 2
    K.box((bx0 + 0.12, by0 + 0.04, 0), (bx1 - 0.12, by1 - 0.04, bz), wall, (0.85, 0.83, 0.8))
    K.box((bx0 + 0.08, by0 + 0.02, bz), (bx1, by1 - 0.02, bz + 0.05), "board", (0.7, 0.6, 0.5))
    hide = (0.13, 0.062, 0.03)
    lw = [(bx0 + 0.22, by0 + 0.1, bz + 0.05), (bx1 - 0.02, by0 + 0.04, bz + 0.05), (bx1 - 0.02, by0 + 0.04, bz + 0.36), (bx0 + 0.22, by0 + 0.1, bz + 0.1),
          (bx0 + 0.22, by1 - 0.1, bz + 0.05), (bx1 - 0.02, by1 - 0.04, bz + 0.05), (bx1 - 0.02, by1 - 0.04, bz + 0.36), (bx0 + 0.22, by1 - 0.1, bz + 0.1)]
    K.poly(lw, [(0, 1, 2, 3), (5, 4, 7, 6), (1, 5, 6, 2), (3, 2, 6, 7), (0, 3, 7, 4)], "cloth", hide)
    for f in (0.3, 0.6):                                                # its folds
        a = V(lw[1]).lerp(V(lw[2]), f)
        c = V(lw[0]).lerp(V(lw[3]), f)
        K.beam(c + V((0, -0.008, 0)), a + V((0, -0.008, 0)), 0.02, 0.025, "cloth", 0, tuple(v * 0.6 for v in hide))
    tb = [(bx0 + 0.2, by0 + 0.06, bz + 0.1), (bx1 + 0.05, by0 + 0.02, bz + 0.38), (bx1 + 0.05, by1 - 0.02, bz + 0.38), (bx0 + 0.2, by1 - 0.06, bz + 0.1)]
    K.poly(tb + [(x, y, z + 0.05) for x, y, z in tb], [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], "board", (0.7, 0.6, 0.5))
    K.beam((bx1 - 0.02, ym, bz + 0.45), (bx1 + 0.5, ym, bz + 0.47), 0.05, 0.05, "iron")
    K.beam((fx1 - 0.1, ym, bz + 0.09), (bx0 + 0.26, ym, bz + 0.09), 0.08, 0.08, "iron", 8)
    K.solid((bx0, by0, 0), (bx1, by1, bz + 0.45))

    # A stone trough to quench in.
    tx0, tx1, ty0, ty1, tz = 0.75, 1.75, Y1 - WALL - 0.62, Y1 - WALL - 0.05, FLOOR + 0.6
    for lo, hi in (((tx0, ty0), (tx1, ty0 + 0.1)), ((tx0, ty1 - 0.1), (tx1, ty1)), ((tx0, ty0 + 0.1), (tx0 + 0.1, ty1 - 0.1)), ((tx1 - 0.1, ty0 + 0.1), (tx1, ty1 - 0.1))):
        K.box((*lo, 0), (*hi, tz), dressed, (0.7, 0.69, 0.67))
    K.box((tx0 + 0.1, ty0 + 0.1, 0), (tx1 - 0.1, ty1 - 0.1, tz - 0.09), "glass")
    K.solid((tx0, ty0, 0), (tx1, ty1, tz))

    # On the back wall: an iron rail with tongs, hammers and horseshoes.
    yb = Y1 - WALL
    K.beam((0.25, yb - 0.09, 1.95), (2.85, yb - 0.09, 1.95), 0.035, 0.035, "iron", 6)
    for x in (0.3, 1.55, 2.8):
        K.beam((x, yb + 0.02, 1.95), (x, yb - 0.1, 1.95), 0.03, 0.03, "iron")
    for i, x in enumerate((0.5, 0.72, 0.95)):
        tongs(K, x, yb - 0.09, 1.99, (0.62, 0.55, 0.7)[i])
    for x, ln in ((1.25, 0.42), (1.42, 0.36)):
        K.beam((x, yb - 0.1, 1.9), (x, yb - 0.1, 1.9 - ln), 0.032, 0.032, "timber")
        K.beam((x - 0.08, yb - 0.1, 1.92), (x + 0.08, yb - 0.1, 1.92), 0.06, 0.07, "iron")
    for i in range(4):
        horseshoe(K, 1.75 + 0.22 * i, yb - 0.1, 1.86)
    for x, z in ((2.62, 1.98), (2.75, 1.98)):                           # two blades, still black
        K.beam((x, yb - 0.1, z), (x, yb - 0.1, z - 0.16), 0.03, 0.03, "iron")
        K.beam((x - 0.07, yb - 0.1, z - 0.17), (x + 0.07, yb - 0.1, z - 0.17), 0.03, 0.03, "iron")
        K.beam((x, yb - 0.1, z - 0.17), (x, yb - 0.1, z - 0.95), 0.05, 0.02, "iron", w2=0.015)

    # A stone bench along the right wall with iron stock on it, coal in the corner.
    x1 = X1 - WALL
    for y in (-0.75, 0.75):
        K.box((x1 - 0.5, y - 0.14, 0), (x1, y + 0.14, FLOOR + 0.7), wall)
    K.box((x1 - 0.58, -1.05, FLOOR + 0.7), (x1, 1.05, FLOOR + 0.82), dressed, (0.8, 0.78, 0.75))
    K.solid((x1 - 0.58, -1.05, 0), (x1, 1.05, FLOOR + 0.82))
    zt = FLOOR + 0.82
    for i in range(6):
        K.beam((x1 - 0.12 - 0.055 * i, -0.95 + 0.04 * i, zt + 0.02), (x1 - 0.1 - 0.055 * i, 0.35 - 0.05 * i, zt + 0.02), 0.035, 0.035, "iron")
    for i in range(3):
        K.beam((x1 - 0.16 - 0.06 * i, -0.85, zt + 0.055), (x1 - 0.14 - 0.06 * i, 0.2, zt + 0.055), 0.035, 0.035, "iron")
    for i in range(3):
        K.box((x1 - 0.42, 0.5 + 0.17 * i, zt), (x1 - 0.12, 0.63 + 0.17 * i, zt + 0.07), "iron")
    for lo, hi in (((x1 - 1.0, yb - 0.75, 0), (x1, yb - 0.65, FLOOR + 0.4)), ((x1 - 1.1, yb - 0.75, 0), (x1 - 1.0, yb, FLOOR + 0.4))):
        K.box(lo, hi, wall, (0.8, 0.8, 0.8))
    for i in range(70):
        x, y, s = R(x1 - 0.95, x1 - 0.05), R(yb - 0.6, yb - 0.05), R(0.05, 0.1)
        z = FLOOR + 0.12 + 0.35 * max(0, 1 - abs(x - x1 + 0.4) / 0.7) * R(0.7, 1)
        K.beam((x - s, y, z), (x + s, y + R(-0.04, 0.04), z + R(-0.03, 0.03)), s * 1.5, s * 1.4, "dark", 0, (0.9, 0.9, 0.95))
    K.box((x1 - 1.0, yb - 0.65, 0), (x1, yb, FLOOR + 0.14), "dark")
    K.solid((x1 - 1.1, yb - 0.75, 0), (x1, yb, FLOOR + 0.45))
    K.fs = [(f[0], f[1], tuple(c * tone for c in f[2]), *f[3:]) if f[1] == dressed else f for f in K.fs]
    return K


def stone():
    return smithy("field", "slate")


def warm():
    return smithy("rubble", "flat", back="tile", tone=0.8)


HOUSES = {f.__name__: f for f in (stone, warm)}

build(HOUSES)
