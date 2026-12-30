"""The farms' barns (Farm), one for each land, modelled from shapes in real size (the front, its gate,
to -y):

    blender -b -P tools/pipeline/barn_houses.py -- OUTDIR [LAND ...]         (all: tools/build_houses.sh barn)

grass    boards on fieldstone, thatch, a hay loft with its hoist, a cart shed
north    logs, a turf roof
desert   mud, flat roofed, an arched gate, a shade of matting
ancient  mud with reeds, grain hatches on the roof
med      rubble and clay tiles
unholy   black boards under a steep hanging roof of slate
undead   boards gone grey, holes in the roof, propped up
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from housekit import *
from unholy_houses import SL


def gate(u, w=3.0, h=3.0, **o):
    return Hole(u, 0, w, h, "door", **{**dict(trim="timber", tw=0.2, deep=0.12, proud=0.07), **o})


def leaves(K, F, h, key="paint"):
    """The two leaves' frames and braces on a gate."""
    o = -h.deep + 0.12
    for s in (-1, 1):
        a, b = h.u + s * 0.05, h.u + s * (h.w / 2 - 0.05)
        t = h.z + h.h - h.arch
        for u in (a + s * 0.07, b - s * 0.07):
            F.bar(u, h.z + 0.04, u, t - 0.04, o, 0.15, 0.06, key, (0.8, 0.8, 0.8))
        for z in (h.z + 0.12, h.z + t * 0.5, t - 0.12):
            F.bar(min(a, b), z, max(a, b), z, o, 0.16, 0.06, key, (0.8, 0.8, 0.8))
        for z0, z1 in ((h.z + 0.18, t * 0.5 - 0.06), (t * 0.5 + 0.06, t - 0.18)):
            K.beam(F.at(a + s * 0.1, o, z0), F.at(b - s * 0.1, o, z1), 0.05, 0.13, key, 0, (0.75, 0.75, 0.75))
        for z in (h.z + 0.5, t - 0.5):
            F.bar(b - s * 0.75, z, b, z, o + 0.045, 0.07, 0.02, "iron")
    F.box(h.u - 0.3, h.u + 0.3, o + 0.03, o + 0.1, h.z + 1.15, h.z + 1.27, "timber")


def hay(K, x, y, r, h, z=-0.42, key="thatch"):
    """A heap of hay."""
    mk = K.mark()
    K.lathe((0, 0, 0), [(r * 1.0, -0.2), (r, 0.0), (r * 0.9, h * 0.35), (r * 0.62, h * 0.75), (r * 0.25, h * 0.97), (0.001, h)], key, 18)
    ph = R(0, 6)
    K.bend(mk, lambda p: V((p.x * (1 + 0.1 * math.sin(3 * math.atan2(p.y, p.x) + ph)), p.y * (1 + 0.08 * math.sin(4 * math.atan2(p.y, p.x) + ph)), p.z)))
    for i in range(int(170 * r)):
        a, k = R(0, 6.28), R(0, 1) ** 0.6
        q = V((r * k * math.cos(a), r * k * math.sin(a), h * (1 - k ** 2.2)))
        K.blade(q, V((math.cos(a) * 0.7 + R(-0.5, 0.5), math.sin(a) * 0.7 + R(-0.5, 0.5), R(0.1, 0.8))).normalized(), R(0.14, 0.3), "straw")
    K.bend(mk, lambda p: p + V((x, y, z)))
    K.solids.append([(x + r * 0.85 * f * math.cos(math.tau * i / 8), y + r * 0.85 * f * math.sin(math.tau * i / 8), z + q) for i in range(8) for f, q in ((1, -0.1), (0.95, h * 0.35), (0.3, h * 0.95))])


def ladder(K, x, y, z0, z1, lean=0.7):
    for s in (-0.22, 0.22):
        K.beam((x + s, y - lean, z0), (x + s, y, z1), 0.06, 0.06)
    n = round((z1 - z0) / 0.32)
    for i in range(1, n):
        k = i / n
        K.beam((x - 0.25, y - lean * (1 - k), z0 + (z1 - z0) * k), (x + 0.25, y - lean * (1 - k), z0 + (z1 - z0) * k), 0.04, 0.04, "timber", 6)


def pen_rail(K, a, b, z=-0.4):
    a, b = V((*a, z)), V((*b, z))
    n = max(1, round((b - a).length / 1.6))
    for i in range(n + 1):
        p = a.lerp(b, i / n)
        K.beam(p - V((0, 0, 0.5)), p + V((0, 0, 1.05)), 0.12, 0.12)
    for h in (0.4, 0.8):
        K.beam(a + V((0, 0, h)), b + V((0, 0, h)), 0.05, 0.13, "board")


def wooden(roof, slope, up=True, flare=0.0, sag=0.1, over=0.5, opts=({}, {}), base="field", miss=0.0, tone=(0.75, 1.08), key="board", H=3.6, hips=(0.0, 0.0), roofing=None, door=1.0, shed=True, stone=0.7, logs=False, snow=None, rag=0.02, cap=None):
    K = Kit()
    K.roofing = roofing or {}
    X, Y0, Y1 = 3.3, -4.6, 4.6
    g = gate(X, 2.9, 2.9, paint=(door,) * 3)
    loft = Hole(X, H + 0.5, 1.15, 1.35, "door", trim="timber", deep=0.1, tw=0.13, paint=(door,) * 3)
    bw = lambda u: Hole(u, 1.5, 0.6, 0.6, "window", trim="timber", deep=0.1, tw=0.1, sill=False)
    side = [bw(2.0), bw(4.6), bw(7.2)]
    if logs:
        F = K.logs(-X, Y0, X, Y1, 0, H, front=[g], left=side, right=side, d=0.32)
        F = {"front": Frame(K, V((-X, Y0, 0)), V((1, 0, 0)), V((0, -1, 0)), 2 * X, "log")}
        K.box((-X - 0.2, Y0 - 0.2, -DEEP), (X + 0.2, Y1 + 0.2, 0.05), base)
    else:
        F = K.body(-X, Y0, X, Y1, 0, H, "timber", front=[g], left=side, right=side, base=(0.14, stone * 0.35, base))
        for n, ho in (("front", [g]), ("left", side), ("right", side), ("back", [])):
            K.clad(F[n], stone if n != "front" else 0.3, H, ho, up=up, step=0.23, key=key, miss=miss, tone=tone, rag=rag)
            if stone > 0.35 and n != "front":
                F[n].box(-0.06, F[n].len + 0.06, 0, 0.12, 0, stone, base)
    top, sf = K.roof(-X, Y0, X, Y1, H, slope, roof, over, 0.55, flare=flare, sag=sag, hips=hips, key="timber", axis="y", opts=opts, holes=((loft,), ()), snow=snow, **({"cap": cap} if cap else {}))
    for y, s in ((Y0, -1), (Y1, 1)):                                    # boards on the gables
        W = Frame(K, V((-X if s < 0 else X, y, 0)), V((-s, 0, 0)), V((0, s, 0)), 2 * X, key)
        K.clad(W, H, lambda u: sf(y, (u - X) if s < 0 else (X - u)) - 0.12, [loft] if s < 0 else [], up=True, step=0.23, key=key, miss=miss, tone=tone, rag=rag)
        W.box(-0.1, 2 * X + 0.1, 0, 0.09, H - 0.1, H + 0.1, "timber")
    leaves(K, F["front"], g)
    for s in (-1, 1):
        for y in (Y0, Y1):
            if not logs:
                K.beam((s * X, y, -0.2), (s * X, y, H), 0.26, 0.26)
    zt = top - 0.75                                                     # the hoist over the loft
    K.beam((0, Y0 + 0.2, zt), (0, Y0 - 1.15, zt), 0.18, 0.2)
    K.beam((0, Y0 - 0.05, zt - 0.6), (0, Y0 - 0.65, zt - 0.08), 0.1, 0.1)
    K.lathe((0, Y0 - 1.0, zt - 0.28), [(0.1, -0.04), (0.13, 0), (0.1, 0.04)], "iron", 10)
    K.beam((0, Y0 - 1.0, zt - 0.1), (0, Y0 - 1.0, 2.35), 0.025, 0.025, "straw")
    K.beam((-0.09, Y0 - 1.0, 2.3), (0.09, Y0 - 1.0, 2.22), 0.03, 0.03, "iron")
    K.steps(-1.6, 1.6, Y0 - 0.05, 4, base, 0.45, 0.16)
    if shed:                                                            # a lean-to with hay on its right side
        mk = K.mark()
        sx0, sx1 = -3.2, 2.2                                             # (as if in front; turned to the right)
        K.lean(sx0, sx1, -X - 0.05, -X - 2.6, 2.95, 1.95, roof if roof not in ("turf",) else "shingle", 0.2, **({k: v for k, v in opts[0].items() if k not in ("holes",)}))
        for i in range(4):
            x = sx0 + 0.1 + (sx1 - sx0 - 0.2) * i / 3
            K.beam((x, -X - 2.35, -DEEP), (x, -X - 2.35, 1.92), 0.18, 0.18)
            K.solid((x - 0.1, -X - 2.45, -1), (x + 0.1, -X - 2.25, 2))
        K.beam((sx0 - 0.1, -X - 2.35, 1.9), (sx1 + 0.1, -X - 2.35, 1.9), 0.15, 0.18)
        K.turn(mk, 1)
        hay(K, X + 1.3, -1.6, 1.0, 1.25)
        hay(K, X + 1.4, 0.3, 0.85, 0.95)
        K.barrel((X + 0.6, 1.75, -0.42), 0.32, 0.9)
    ladder(K, -X + 0.7, Y0 - 0.12, -0.45, 3.1)
    K.crate(2.55, Y0 - 0.65, -0.42, 0.62, 0.2)
    K.barrel((-X - 0.5, -3.6, -0.42), 0.33, 0.9)
    return K


def grass():
    return wooden("thatch", 1.05, sag=0.14, hips=(0.0, 0.35))


def north():
    return wooden("turf", 0.75, logs=True, sag=0.12, H=3.5)


def unholy():
    return wooden("slate", 1.45, flare=0.55, sag=0.3, roofing={"slate": {**SL, "row": 0.4, "wid": 0.34}}, tone=(0.6, 0.95), stone=0.6)


def undead():
    rot = {"row": 0.34, "wid": 0.27, "rag": 0.06, "tone": (0.5, 1.15), "miss": 0.05}
    K = wooden("shingle", 0.95, sag=0.4, roofing={"shingle": rot}, opts=({"holes": ((3.0, 3.0, 0.7), (6.4, 1.8, 0.5))}, {"holes": ((5.5, 2.6, 0.75),)}), miss=0.07, tone=(0.55, 1.1), rag=0.1)
    for y in (-2.2, 1.6):                                                 # props against its leaning side
        K.beam((-5.0, y, -0.6), (-3.35, y, 2.7), 0.18, 0.18)
        K.solids.append([(x, y + d, z) for d in (-0.1, 0.1) for x, z in ((-5.1, -0.6), (-4.8, -0.6), (-3.4, 2.7), (-3.3, 2.5))])
    return K


def med():
    K = Kit()
    X, Y0, Y1, H = 3.4, -4.6, 4.6, 3.7
    g = gate(X, 2.7, 3.0, arch=0.7, trim="stone", tw=0.26, deep=0.2)
    loft = Hole(X, H + 0.25, 1.0, 1.15, "door", trim="stone", deep=0.15, tw=0.15)
    sw = lambda u: Hole(u, 1.7, 0.45, 0.8, "window", trim="stone", deep=0.25, tw=0.1)
    F = K.body(-X, Y0, X, Y1, 0, H, "rubble", front=[g], left=[sw(2.2), sw(4.6), sw(7.0)], right=[sw(2.2), sw(7.0)], base=(0.12, 0.3, "rubble"))
    quoins(K, -X, Y0, X, Y1, 0.3, H - 0.05)
    top, sf = K.roof(-X, Y0, X, Y1, H, 0.55, "flat", 0.45, 0.3, sag=0.08, key="rubble", axis="y", holes=((loft,), ()))
    leaves(K, F["front"], g)
    K.beam((0, Y0 + 0.1, top - 0.35), (0, Y0 - 0.9, top - 0.35), 0.16, 0.18)
    K.steps(-1.6, 1.6, Y0 - 0.05, 4, "stone", 0.45, 0.16)
    # A shed on posts at its right side: jars, hay, a press's beam.
    mk = K.mark()
    K.lean(-3.0, 2.6, -X - 0.05, -X - 2.6, 3.0, 2.1, "flat", 0.2)
    for i in range(3):
        x = -2.9 + 2.7 * i
        K.block((x - 0.2, -X - 2.5, -DEEP), (x + 0.2, -X - 2.1, 2.05), "rubble")
    K.beam((-3.1, -X - 2.3, 2.08), (2.7, -X - 2.3, 2.08), 0.18, 0.2)
    K.turn(mk, 1)
    hay(K, X + 1.3, 1.2, 1.0, 1.2)
    for i in range(4):
        K.amphora((X + 0.5 + R(0, 0.3), -2.4 + 0.62 * i, -0.42), R(0.85, 1.05))
    K.climber([(-3.0, Y0 - 0.03, -0.7), (-2.9, Y0 - 0.03, 1.6), (-2.3, Y0 - 0.03, 3.2)], 0.6, 420, 0.25, (0, -1, 0))
    ladder(K, -2.3, Y0 - 0.12, -0.45, 3.0)
    K.barrel((2.7, Y0 - 0.6, -0.42), 0.34, 0.95)
    K.crate(3.3, Y0 - 0.8, -0.42, 0.55, 0.3)
    return K


def mud(arch, hatch, shade="weave"):
    K = Kit()
    X, Y0, Y1, H = 3.5, -4.5, 4.5, 3.8
    g = gate(X, 2.7, 2.95, arch=arch, pointed=arch > 0, deep=0.3, trim="timber" if not arch else "stone", tw=0.2)
    sl = lambda u: Hole(u, 2.5, 0.4, 0.5, "window", deep=0.3, sill=False, trim="timber", tw=0.07)
    mk = K.mark()
    F = K.body(-X, Y0, X, Y1, 0, H, "mud", front=[g, sl(0.8), sl(6.2)], left=[sl(2), sl(4.5), sl(7)], right=[sl(2), sl(7)], round_=0.0 if not arch else 0.3, base=(0.16, 0.25, "mud"))
    if arch:
        F["front"].u0 = 0.3
    K.batter(mk, 0, 0, 0.012, 0)
    K.box((-X + 0.2, Y0 + 0.2, H - 0.05), (X - 0.2, Y1 - 0.2, H), "mud", (0.85, 0.85, 0.85))
    K.parapet(-X + 0.04, Y0 + 0.05, X - 0.04, Y1 - 0.05, H - 0.02, 0.55, 0.28, "mud")
    if arch:
        K.merlons(-X + 0.04, Y0 + 0.05, X - 0.04, Y1 - 0.05, H + 0.5, 0.55, 0.42, 0.24, "mud", "round")
    K.vigas(-X + 0.3, X - 0.3, Y0 + 0.05, H - 0.35, 9, 0.4, 0.17)
    K.vigas(-X + 0.3, X - 0.3, Y1 - 0.05, H - 0.35, 9, 0.4, 0.17, s=1)
    leaves(K, Frame(K, F["front"].a - V((0.0, 0, 0)), V((1, 0, 0)), V((0, -1, 0)), F["front"].len, "mud"), g)
    K.steps(-1.6, 1.6, Y0 - 0.05, 4, "mud", 0.45, 0.16)
    if hatch:                                                           # round grain bins on the roof
        for x, y in ((-1.7, 1.6), (0.4, 2.2), (-0.6, -0.8)):
            K.lathe((x, y, H), [(0.95, 0), (0.98, 0.5), (0.8, 1.05), (0.45, 1.4), (0.3, 1.45), (0.3, 1.55), (0.001, 1.55)], "mud", 18)
            K.solid((x - 0.7, y - 0.7, H), (x + 0.7, y + 0.7, H + 1.3))
        K.steps(0, 0, 0, 0, "mud") if False else None
    # A shade of matting on poles at its right side: hay, jars.
    mk = K.mark()
    K.lean(-3.2, 2.4, -X - 0.02, -X - 2.6, 2.75, 2.35, "thatch" if hatch else "plank", 0.15, verge=None, **({"thick": 0.14} if hatch else {}))
    for i in range(4):
        x = -3.1 + 1.8 * i
        K.beam((x, -X - 2.35, -DEEP), (x, -X - 2.35, 2.28), 0.15, 0.15, "log", 7)
        K.solid((x - 0.1, -X - 2.45, -1), (x + 0.1, -X - 2.25, 2.3))
    K.beam((-3.3, -X - 2.35, 2.26), (2.5, -X - 2.35, 2.26), 0.14, 0.15, "log", 7)
    K.turn(mk, 1)
    hay(K, X + 1.3, 0.9, 1.0, 1.15)
    hay(K, X + 1.4, -0.9, 0.75, 0.8)
    for i in range(3):
        K.pot((X + 0.6, -2.9 + 0.62 * i, -0.42), 0.27, R(0.6, 0.8))
    ladder(K, -X + 0.75, Y0 - 0.14, -0.45, 4.4, 0.95)
    K.pot((2.6, Y0 - 0.6, -0.42), 0.3, 0.75)
    K.pot((3.2, Y0 - 0.75, -0.42), 0.22, 0.5)
    return K


def desert():
    return mud(0.9, False)


def ancient():
    return mud(0.0, True)


HOUSES = {f.__name__: f for f in (grass, north, desert, ancient, med, unholy, undead)}

build(HOUSES)
