"""The villages' houses of the other lands: simple, improvised, of what each land has. Built by
<land>_houses.py (see there), into its folder. The grassland's own: grass_huts.py; north, unholy and
undead take some of those over (alike: poor people's wooden houses are), under their own roofs and in
their own timber (TownHouse.LANDS).

north    snowhall (the inn), snowcot, snowhut: logs and boards under turf and snow
desert   mudinn (the inn), mudcube, clayhut (round, a cone of clay), palmhut (mats of palm leaves), goathair (a tent)
ancient  diginn (the inn), brickcot, matroof, digtent: the diggers' mud brick, palm trunks and canvas
med      fishinn (the inn), drystone (a round hut of dry stones), boathouse (under an old hull), shepherd, limecot
unholy   darkinn (the inn), blackcot, wedgehut (its roof down to the ground), boghut (on stilts), wryhut
undead   lastinn (the inn), blockhouse (its upper floor standing out, slits for windows), patchcot, patchhut, mudcot
"""
from housekit import *
import grass_huts as G

H = lambda u, z, w=0.6, h=0.6, **o: Hole(u, z, w, h, "window", **{**dict(deep=0.12, sill=False, trim="timber", tw=0.09, proud=0.05), **o})
DO = lambda u, w=1.05, h=1.95, **o: Hole(u, 0, w, h, "door", 0.0, **{**dict(trim="timber", tw=0.12, proud=0.1, deep=0.1, paint=(0.72, 0.62, 0.5)), **o})
RED, BLUE, CREAM, GOLD = rgb(0.68, 0.22, 0.15), rgb(0.18, 0.40, 0.56), rgb(0.93, 0.87, 0.72), rgb(0.84, 0.60, 0.26)


def under(fn, name, swap, **extra):
    """A grassland house with other roofs: {kind: kind}, `extra` for every gabled roof (snow=..)."""
    def f():
        was = Kit.roof, Kit.lean
        def roof(self, x0, y0, x1, y1, z, slope, kind, *a, **o):
            k = swap.get(kind, kind)
            if k != kind:
                o.pop("opts", None)
                a = a if kind != "thatch" else a
            if k not in ("thatch", "turf"):
                o.pop("hips", None)
            return was[0](self, x0, y0, x1, y1, z, slope, k, *a, **{**o, **extra})
        Kit.roof = roof
        try:
            return fn()
        finally:
            Kit.roof, Kit.lean = was
    f.__name__ = name
    f.__module__ = fn.__module__
    return f


# --- the North ------------------------------------------------------------------------------------
snowhall = under(G.alehouse, "snowhall", {"thatch": "turf"}, snow=1.1)
snowcot = under(G.logcot, "snowcot", {}, snow=1.3)
snowhut = under(G.plankhut, "snowhut", {}, snow=1.2)
# --- the Unholy lands -----------------------------------------------------------------------------
darkinn = under(G.alehouse, "darkinn", {"thatch": "shingle"})
blackcot = under(G.logcot, "blackcot", {"plank": "shingle"})
boghut = under(G.polehouse, "boghut", {"thatch": "shingle"})
wryhut = under(G.leanto, "wryhut", {})
# --- the Undead lands (people live there) ---------------------------------------------------------
lastinn = under(G.alehouse, "lastinn", {})
patchcot = under(G.logcot, "patchcot", {"plank": "thatch"})
patchhut = under(G.plankhut, "patchhut", {})
mudcot = under(G.wattlehut, "mudcot", {})


def wedgehut():
    """Nothing but a roof: black boards down to the ground, a dark gable to the lane."""
    K = Kit()
    X, Y0, Y1 = 3.0, -2.9, 3.1
    mk = K.mark()
    K.block((-X - 0.3, Y0 - 0.1, -DEEP), (X + 0.3, Y1 + 0.1, 0.0), "field")
    g = [H(X, 2.75, 0.65, 0.8, arch=0.4, pointed=True, lead=True)]
    D = DO(X, 1.1, 2.0)
    top, sf = K.roof(-X, Y0, X, Y1, 0.02, 1.85, "shingle", 0.35, 0.55, flare=0.25, sag=0.18, key="timber", axis="y", holes=([D] + g, ()), verge="timber")
    F = Frame(K, V((-X, Y0, 0)), V((1, 0, 0)), V((0, -1, 0)), 2 * X, "timber")
    K.clad(F, 0.02, lambda u: sf(Y0, X - u) - 0.1, [D] + g, up=True, step=0.25, rag=0.03, tone=(0.5, 1.0))
    B = Frame(K, V((X, Y1, 0)), V((-1, 0, 0)), V((0, 1, 0)), 2 * X, "timber")
    K.clad(B, 0.02, lambda u: sf(Y1, u - X) - 0.1, (), up=True, step=0.25, rag=0.03, tone=(0.5, 1.0))
    for y in (Y0 - 0.6, Y1 + 0.6):                                    # the gable's boards cross over the ridge
        for s in (-1, 1):
            K.beam((s * 0.75, y, sf(y, 0.75) + 0.1), (-s * 0.5, y, sf(y, 0) + 0.95), 0.1, 0.2, "timber")
    G.crooked(K, mk, 0.07, 0.9)
    K.stack(1.3, 1.5, 2.2, 6.4, "field", 0.38, 0, cap="field")
    K.stoop(-0.75, 0.75, Y0 - 0.1, 3, "field", land=0.4)
    K.lantern((1.0, Y0 - 0.35, 1.9))
    K.barrel((1.9, Y0 - 0.55, -0.42), 0.29, 0.8)
    K.woodpile(-2.9, -1.5, Y0 - 0.5, -0.42, 4)
    return K


def blockhouse():
    """A house to hold out in: logs below, a wider floor of logs over it with slits, a stout roof."""
    K = Kit()
    X, Y0, Y1 = 2.6, -2.4, 2.6
    K.logs(-X, Y0, X, Y1, 0, 2.3, front=[DO(1.7, 1.05, 1.95), H(3.9, 1.1, 0.5, 0.45)], back=[H(2.6, 1.2, 0.45, 0.4)], left=[H(2.5, 1.2, 0.45, 0.4)], right=[H(2.5, 1.2, 0.45, 0.4)], d=0.29, base=(0.12, 0.1, "field"))
    o = 0.55
    K.box((-X - o, Y0 - o, 2.26), (X + o, Y1 + o, 2.46), "timber", (0.8, 0.8, 0.8))
    S = lambda u: H(u, 3.35, 0.24, 0.6)
    L, Q = 2 * (X + o), Y1 - Y0 + 2 * o
    K.logs(-X - o, Y0 - o, X + o, Y1 + o, 2.45, 4.35, front=[S(1.2), H(L / 2, 3.25, 0.75, 0.7, shutters=True), S(L - 1.2)], back=[S(1.5), S(L - 1.5)], left=[S(1.4), S(Q - 1.4)], right=[S(1.4), S(Q - 1.4)], d=0.27)
    for s in (-1, 1):                                                 # braces under it
        for y in (Y0 - 0.02, ):
            K.beam((s * (X - 0.3), Y0 - 0.1, 1.45), (s * (X - 0.3), Y0 - o, 2.3), 0.16, 0.18, "timber")
    top, sf = K.roof(-X - o, Y0 - o, X + o, Y1 + o, 4.4, 0.8, "shingle", 0.5, 0.45, sag=0.12, key="timber", opts=({"rag": 0.06, "miss": 0.02}, {"rag": 0.06}))
    G.gables(K, -X - o, X + o, sf, Y0 - o, Y1 + o, 4.35, 0.25)
    G.poleroof(K, -X - o, Y0 - o, X + o, Y1 + o, sf, 4)
    K.stack(1.5, 1.4, 4.4, 7.0, "field", 0.4, 0, cap="field")
    K.stoop(-1.6, -0.2, Y0 - 0.1, 3, "field", land=0.35)
    K.lantern((0.15, Y0 - 0.35, 1.85))
    for i in range(5):                                                # stakes before the corner
        x = 1.9 + 0.42 * i
        K.beam((x, Y0 - 0.35, -0.9), (x + 0.15, Y0 - 1.15, 1.0 + R(-0.1, 0.1)), 0.13, 0.13, "log", 7, (0.85, 0.82, 0.75), 0.02)
    K.woodpile(-X + 0.1, -X + 1.0, Y0 - 0.5, -0.42, 4) if False else K.barrel((-2.25, Y0 - 0.55, -0.42), 0.3, 0.85)
    return K


# --- mud and palm ---------------------------------------------------------------------------------
def shade(K, x0, x1, y0, y1, z, key="weave", drop=0.15, posts=None, d=0.13):
    """Mats on palm poles."""
    for x in posts or (x0 + 0.15, x1 - 0.15):
        c = R(0.8, 1.0)
        K.beam((x + R(-0.05, 0.05), y0 + 0.15, -1.2), (x, y0 + 0.15, z - drop), d, d, "log", 7, (c, c * 0.95, c * 0.85))
        K.solid((x - 0.08, y0 + 0.07, -1.2), (x + 0.08, y0 + 0.23, z - drop))
    K.beam((x0 - 0.1, y0 + 0.15, z - drop), (x1 + 0.1, y0 + 0.15, z - drop + 0.02), d, d, "log", 7)
    n = max(3, round((x1 - x0) / 0.55))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        K.beam((x, y1, z + 0.04), (x + R(-0.05, 0.05), y0 - 0.15, z - drop + 0.08), 0.07, 0.07, "log", 6, (0.9, 0.85, 0.7))
    K.sheet((x0 - 0.15, y0 - 0.1, z - drop + 0.14), (x1 + 0.15, y0 - 0.1, z - drop + 0.14), (x1 + 0.15, y1, z + 0.1), (x0 - 0.15, y1, z + 0.1), 0.05, key, n=5)


def fronds(K, x0, x1, y, z, out, n):
    """Palm leaves hanging over an edge."""
    for i in range(n):
        x = R(x0, x1)
        a = V((x, y + R(0.0, 0.3) * -out, z + R(0.0, 0.08)))
        e = a + V((R(-0.12, 0.12), out * R(0.15, 0.4), -R(0.2, 0.55)))
        w = R(0.03, 0.06)
        c = R(0.7, 1.15)
        K.poly([a - V((w, 0, 0)), a + V((w, 0, 0)), e], [(0, 1, 2) if out < 0 else (1, 0, 2)], "straw", (c, c * 0.96, c * 0.8))


def mudbox(K, x0, y0, x1, y1, h, para=0.35, lean=0.02, n=7, **ho):
    """A room of mud brick with soft corners, beams standing out, a low wall round the roof."""
    mk = K.mark()
    F = K.body(x0, y0, x1, y1, 0, h, "mud", round_=0.2, base=(0.1, 0.16, "mud"), **ho)
    K.box((x0 + 0.08, y0 + 0.08, h - 0.1), (x1 - 0.08, y1 - 0.08, h - 0.02), "mud")
    if para:
        K.parapet(x0 + 0.02, y0 + 0.02, x1 - 0.02, y1 - 0.02, h, para, 0.26, "mud")
        K.coping(x0 + 0.15, y0 + 0.15, x1 - 0.15, y1 - 0.15, h + para, 0.3, 0.22, "mud")
    K.batter(mk, (x0 + x1) / 2, (y0 + y1) / 2, lean)
    K.vigas(x0 + 0.3, x1 - 0.3, y0 + 0.05, h - 0.25, n, 0.32, 0.13, "log")
    return F


def mudinn():
    K = Kit()
    mudbox(K, -5.4, -2.6, 2.4, 3.2, 3.2, front=[H(1.5, 1.2, 0.75, 0.8, shutters=True), DO(3.9, 1.3, 2.2), H(6.2, 1.2, 0.75, 0.8, shutters=True)], left=[H(2.9, 1.5, 0.5, 0.5)], back=[H(2.0, 1.6, 0.5, 0.5), H(5.6, 1.6, 0.5, 0.5)], n=11)
    mudbox(K, 2.2, -1.9, 5.2, 2.6, 2.6, front=[H(1.5, 1.1, 0.6, 0.6)], right=[H(2.2, 1.3, 0.5, 0.5)], n=5)
    mudbox(K, -5.2, 0.4, -2.0, 3.0, 5.4, para=0.3, front=[H(1.6, 3.9, 0.7, 0.8)], left=[H(1.3, 4.1, 0.5, 0.5)], right=[H(1.3, 4.1, 0.5, 0.5)], n=5)
    K.block((-5.3, -5.0, -DEEP), (2.2, -2.5, -0.05), "mud")
    shade(K, -5.2, 2.1, -4.9, -2.45, 2.75, posts=(-5.0, -2.6, -0.3, 1.9))
    fronds(K, -5.3, 2.2, -5.0, 2.68, -1, 150)
    K.steps(-2.2, -0.8, -5.0, 3, "mud")
    K.table(-3.9, -3.8, 1.3, 0.7)
    K.bench(-3.9, -3.15, 1.2)
    K.bench(-3.9, -4.45, 1.2)
    for x, h in ((0.5, 0.95), (1.0, 0.8), (1.55, 0.9)):
        K.amphora((x, -2.95, -0.05), h)
    K.lantern((-0.3, -4.75, 2.25))
    K.sign(2.5, -4.9, 2.1, 0.8)
    K.sheet((2.5, -4.0, 2.0), (5.2, -4.0, 2.0), (5.2, -1.9, 2.45), (2.5, -1.9, 2.45), 0.15, "cloth", (RED, CREAM, RED, CREAM, RED))
    for x in (2.6, 5.1):
        K.beam((x, -3.95, -1.2), (x, -3.95, 2.02), 0.1, 0.1, "log", 7)
    K.crate(3.4, -2.6, -0.42, 0.6, 0.2)
    K.crate(4.2, -2.5, -0.42, 0.5, -0.3)
    return K


def mudcube():
    K = Kit()
    mudbox(K, -3.6, -2.3, 1.7, 2.5, 2.7, front=[H(1.3, 1.25, 0.55, 0.55), DO(3.5)], left=[H(2.4, 1.4, 0.45, 0.45)], back=[H(2.6, 1.4, 0.45, 0.45)], n=7)
    m, run = 10, 0.3
    for k in range(-2, m):                                            # the stairs to the roof, where one sleeps
        x = 1.7 + (m - k) * run
        K.box((x - run, 0.9, -DEEP if k < 2 else -0.3), (x, 2.1, 0.275 * (k + 1)), "mud", (0.96, 0.96, 0.96))
    K.solids.append([(1.7 + 12 * run, y, z) for y in (0.9, 2.1) for z in (-DEEP, -0.55)] + [(1.7, y, z) for y in (0.9, 2.1) for z in (-DEEP, 2.75)])
    shade(K, -3.3, -0.6, -0.4, 2.2, 4.75, drop=0.1)
    for x in (-3.1, -0.8):
        K.beam((x, 2.1, 2.6), (x, 2.1, 4.75), 0.11, 0.11, "log", 7)
    K.stoop(-0.75, 0.65, -2.35, 3, "mud", land=0.35)
    K.amphora((1.15, -2.75, -0.42), 0.85)
    K.lathe((2.9, -1.4, -0.45), [(0.55, 0), (0.57, 0.35), (0.45, 0.7), (0.22, 0.9), (0.2, 1.0), (0.14, 1.0), (0.13, 0.8), (0.001, 0.8)], "mud", 14)      # the oven
    K.solid((2.4, -1.9, -0.6), (3.4, -0.9, 0.5))
    K.shift(-0.9)
    return K


def clayhut():
    K = Kit()
    r = 2.9
    P = lambda k: r * (1 - k ** 1.9) + 0.02
    hh = 5.2
    K.lathe((0, 0, 0), [(r + 0.25, -DEEP), (r + 0.18, 0.0), (r + 0.05, 0.25)] + [(P(k / 18), 0.25 + hh * k / 18) for k in range(1, 18)] + [(0.16, hh + 0.2), (0.001, hh + 0.22)], "mud", 40)
    for lv in range(1, 8):                                            # the steps in the clay one climbs to mend it
        z = 0.25 + hh * lv / 9.5
        rr = P(lv / 9.5)
        for i in range(12):
            a = math.tau * (i + 0.5 * (lv % 2)) / 12
            K.ball((rr * math.cos(a), rr * math.sin(a), z), 0.15, "mud", (0.95, 0.93, 0.9), 7, 5, (1, 1, 0.7))
    K.solids.append([(rr * math.cos(math.tau * i / 12), rr * math.sin(math.tau * i / 12), z) for i in range(12) for rr, z in ((r + 0.15, -DEEP), (r, 1.0), (P(0.55), 0.25 + hh * 0.55), (0.3, hh))])
    K.body(-0.95, -r - 0.75, 0.95, -1.9, 0, 2.3, "mud", round_=0.16, front=[DO(0.95, 1.0, 1.85, trim=None)], base=(0.08, 0.1, "mud"))
    K.box((-0.9, -r - 0.7, 2.2), (0.9, -1.5, 2.34), "mud")
    K.coping(-0.82, -r - 0.62, 0.82, -1.9, 2.3, 0.3, 0.22, "mud", ("back",))
    K.stoop(-0.65, 0.65, -r - 0.8, 3, "mud", land=0.3)
    for i, c in enumerate((RED, CREAM, RED, CREAM)):                 # painted bands round the door
        w = 0.62 + 0.09 * i
        K.beam((-w, -r - 0.77, 0.0), (-w, -r - 0.77, 1.95 + 0.07 * i), 0.07, 0.03, "white", 0, c)
        K.beam((w, -r - 0.77, 0.0), (w, -r - 0.77, 1.95 + 0.07 * i), 0.07, 0.03, "white", 0, c)
    K.amphora((1.5, -r - 0.35, -0.42), 0.8)
    K.amphora((-1.55, -r - 0.3, -0.42), 0.65)
    K.lathe((2.9, -1.9, -0.45), [(0.5, 0), (0.55, 0.6), (0.5, 1.1), (0.2, 1.5), (0.001, 1.6)], "mud", 14)      # a grain jar as tall as a child
    K.solid((2.4, -2.4, -0.6), (3.4, -1.4, 1.1))
    return K


def palmhut():
    K = Kit()
    X, Y0, Y1, h = 3.1, -2.2, 2.3, 2.3
    D = DO(4.2, 1.1, 1.9, trim="timber")
    F = K.body(-X, Y0, X, Y1, 0, h, "weave", front=[H(1.6, 1.05, 0.75, 0.6), D], back=[H(3.1, 1.1, 0.6, 0.5)], left=[H(2.2, 1.1, 0.6, 0.5)], base=(0.14, 0.1, "mud"))
    for n, W in F.items():
        m = max(2, round(W.len / 1.1))
        for k in range(m + 1):
            u = W.len * k / m
            if n == "front" and (abs(u - 4.2) < 0.7 or abs(u - 1.6) < 0.45) or n in ("back", "left") and abs(u - W.len / 2) < 0.4:
                continue
            c = R(0.8, 1.05)
            K.beam(W.at(u, 0.04, -0.7), W.at(u, 0.04, h + 0.05), 0.13, 0.13, "log", 7, (c, c * 0.95, c * 0.85))
        for z in (0.55, 1.95, h):
            for a, b in K._free(0, W.len, z, {"front": [H(1.6, 1.05, 0.75, 0.6), D], "back": [H(3.1, 1.1, 0.6, 0.5)], "left": [H(2.2, 1.1, 0.6, 0.5)]}.get(n, ()), 0.06):
                K.beam(W.at(a, 0.07, z), W.at(b, 0.07, z), 0.07, 0.07, "log", 6, (0.95, 0.9, 0.75))
    top, sf = K.roof(-X, Y0, X, Y1, h, 0.62, "thatch", 0.7, 0.55, sag=0.2, key="weave")
    for s in (-1, 1):
        y = Y0 - 0.7 if s < 0 else Y1 + 0.7
        fronds(K, -X - 0.5, X + 0.5, y, sf(0, y) + 0.12, s, 130)
    shade(K, -0.2, 3.3, -4.2, Y0 - 0.45, 2.1, posts=(0.0, 3.15))
    fronds(K, -0.3, 3.4, -4.3, 2.05, -1, 70)
    K.box((0.0, -4.0, -0.44), (3.1, Y0, -0.3), "mud")
    K.stoop(0.45, 1.75, Y0 - 0.15, 3, "mud", land=0.3)
    K.amphora((-2.4, Y0 - 0.5, -0.42), 0.85)
    K.amphora((-1.9, Y0 - 0.45, -0.42), 0.65)
    K.crate(2.6, Y0 - 0.55, -0.3, 0.5, 0.2)
    return K


def tent(K, X, Y, hm, he, col, poles=3, side=1.0):
    """A long black tent: a cloth over poles, its edges held by ropes."""
    xs = [-X + 2 * X * i / (poles + 1) for i in range(poles + 2)]
    z = lambda x: max(he + (hm - he) * (1 - abs(((x + X) / (2 * X) * (poles + 1)) % 1.0 - 0.0) * 1.0) if False else 0, 0)
    def top(x):
        t = (x + X) / (2 * X) * (poles + 1)
        k = int(min(poles, t))
        f = t - k
        zs = [he] + [hm - 0.25 * abs(i - (poles - 1) / 2) for i in range(poles)] + [he]
        a, b = zs[k], zs[k + 1]
        return a + (b - a) * f - 0.55 * f * (1 - f)
    N = 28
    for s in (-1, 1):
        prof = [(0.0, 0.0), (0.35, 0.1), (0.7, 0.06), (1.0, 0.0)]
        vs = []
        for i in range(N + 1):
            x = -X + 2 * X * i / N
            for v, sg in prof:
                y = s * Y * v
                vs.append(V((x, y, top(x) + (he - 0.0 - top(x)) * v - sg * 1.3)))
        fs = []
        for i in range(N):
            for j in range(3):
                o = i * 4 + j
                fs.append((o, o + 4, o + 5, o + 1) if s > 0 else (o, o + 1, o + 5, o + 4))
        for j, c in zip(range(3), (1.0, 0.92, 0.85)):
            K.poly(vs, [f for k, f in enumerate(fs) if k % 3 == j], "cloth", tuple(q * c for q in col), smooth=True)
    K.solids.append([(x, y, zz) for x, y, zz in [(-X, -Y, he - 0.1), (X, -Y, he - 0.1), (-X, Y, he - 0.1), (X, Y, he - 0.1), (-X * 0.5, 0, hm - 0.2), (X * 0.5, 0, hm - 0.2)]])
    for i, x in enumerate(xs[1:-1]):
        K.beam((x, 0, -1.2), (x, 0, top(x) + 0.35), 0.11, 0.11, "log", 7)
    for s in (-1, 1):
        for x in xs:
            K.beam((x, s * Y, -1.0), (x, s * Y, he + 0.1), 0.09, 0.09, "log", 7)
            K.beam((x, s * Y, he), (x * 1.06, s * (Y + 1.5), -0.5), 0.025, 0.025, "reed", 4)
    return top


def goathair():
    K = Kit()
    dark = rgb(0.24, 0.18, 0.15)
    X, Y = 4.0, 2.5
    tent(K, X, Y, 2.9, 1.75, dark)
    stripe = (dark, RED, dark, CREAM, dark, RED, dark, dark)
    for (a, b) in (((X - 0.05, -Y), (X - 0.05, Y)), ((X, Y), (-X, Y)), ((-X + 0.05, Y), (-X + 0.05, -Y)), ((-X, -Y), (-0.6, -Y))):      # the walls of woven strips
        a, b = V((*a, 0)), V((*b, 0))
        n = len(stripe)
        for i in range(n):
            z0, z1 = -0.6 + 2.35 * i / n, -0.6 + 2.35 * (i + 1) / n
            K.poly([V((a.x, a.y, z0)), V((b.x, b.y, z0)), V((b.x, b.y, z1)), V((a.x, a.y, z1))], [(0, 1, 2, 3)], "cloth", stripe[i])
    K.solid((X - 0.1, -Y, -0.6), (X + 0.02, Y, 1.7))
    K.solid((-X - 0.02, -Y, -0.6), (-X + 0.1, Y, 1.7))
    K.solid((-X, Y - 0.06, -0.6), (X, Y + 0.06, 1.7))
    K.solid((-X, -Y - 0.06, -0.6), (-0.6, -Y + 0.06, 1.7))
    K.box((-X + 0.15, -Y + 0.15, -0.38), (X - 0.15, Y - 0.1, -0.28), "cloth", RED)
    K.box((-X + 0.5, -Y + 0.5, -0.3), (X - 0.5, Y - 0.5, -0.26), "cloth", CREAM)
    K.solid((-X, -Y, -DEEP), (X, Y, -0.27))
    for x, y, c in ((-2.8, 1.6, GOLD), (-1.9, 1.75, RED), (-0.9, 1.7, BLUE), (1.0, 1.7, GOLD), (2.2, 1.6, RED)):
        K.ball((x, y, -0.05), 0.36, "cloth", c, 12, 7, (1.1, 0.7, 0.6))
    K.amphora((3.2, 0.9, -0.28), 0.8)
    K.crate(3.0, -1.5, -0.28, 0.6, 0.3)
    K.lantern((1.3, -Y + 0.1, 1.5))
    return K


def diginn():
    K = Kit()
    mudbox(K, -5.2, -2.3, 3.4, 3.0, 3.0, front=[H(1.6, 1.25, 0.7, 0.7), DO(4.3, 1.3, 2.15), H(7.0, 1.25, 0.7, 0.7)], back=[H(3, 1.5, 0.5, 0.5), H(6, 1.5, 0.5, 0.5)], left=[H(2.6, 1.5, 0.5, 0.5)], right=[H(2.6, 1.5, 0.5, 0.5)], para=0.45, lean=0.045, n=0 or 9)
    F = Frame(K, V((-5.2, -2.3, 0)), V((1, 0, 0)), V((0, -1, 0)), 8.6, "mud")
    K.band(F, 2.35, 0.14, (RED, CREAM, BLUE, CREAM), step=0.3, u0=0.6, u1=8.0, o=0.05)
    K.block((-5.0, -4.9, -DEEP), (3.2, -2.2, -0.05), "mud")
    shade(K, -4.9, 3.1, -4.8, -2.3, 2.55, posts=(-4.7, -2.0, 0.6, 2.95), d=0.2)
    fronds(K, -5.0, 3.2, -4.9, 2.48, -1, 170)
    K.steps(-1.4, 0.1, -4.9, 3, "mud")
    K.table(-3.4, -3.6, 1.4, 0.7)
    K.bench(-3.4, -3.0, 1.3)
    K.bench(-3.4, -4.2, 1.3)
    for x, h in ((1.5, 1.0), (2.05, 0.85), (2.6, 0.95)):
        K.amphora((x, -2.75, -0.05), h)
    K.sheet((-3.0, 0.2, 4.9), (1.0, 0.2, 4.9), (1.0, 2.7, 5.05), (-3.0, 2.7, 5.05), 0.2, "cloth", (CREAM, GOLD, CREAM, GOLD))      # an awning on the roof
    for x in (-3.0, 1.0):
        for y, z in ((0.2, 4.9), (2.7, 5.05)):
            K.beam((x, y, 2.9), (x, y, z + 0.05), 0.1, 0.1, "log", 7)
    K.lantern((0.6, -4.65, 2.1))
    K.sign(3.35, -4.8, 2.05, 0.8)
    return K


def brickcot():
    K = Kit()
    mudbox(K, -2.9, -2.2, 2.5, 2.4, 2.55, front=[DO(1.7), H(3.9, 1.25, 0.55, 0.5)], right=[H(2.3, 1.4, 0.45, 0.45)], left=[H(2.3, 1.4, 0.45, 0.45)], lean=0.055, para=0.3, n=7)
    K.lathe((1.1, 0.8, 2.5), [(0.95, 0), (0.95, 0.35), (0.86, 0.75), (0.65, 1.1), (0.35, 1.35), (0.001, 1.45)], "mud", 22)      # a low dome over the store
    K.solids.append([(1.1 + 0.9 * math.cos(math.tau * i / 8), 0.8 + 0.9 * math.sin(math.tau * i / 8), z) for i in range(8) for z in (2.5, 3.2)] + [(1.1, 0.8, 3.9)])
    K.stoop(-1.9, -0.5, -2.3, 3, "mud", land=0.35)
    for i in range(3):                                                # bricks laid out to dry
        for j in range(5):
            K.box((2.95 + 0.42 * i, -2.1 + 0.27 * j, -0.46), (3.3 + 0.42 * i, -1.92 + 0.27 * j, -0.3), "mud", (R(0.85, 1.05),) * 3)
    K.amphora((0.1, -2.7, -0.42), 0.8)
    K.amphora((0.55, -2.65, -0.42), 0.65)
    K.bench(1.6, -2.75, 1.1)
    K.shift(-0.4)
    return K


def matroof():
    """Low mud walls, trunks over them, a roof of mats and palm leaves."""
    K = Kit()
    X, Y0, Y1 = 3.0, -2.1, 2.3
    D = DO(4.1, 1.05, 1.8)
    mk = K.mark()
    K.body(-X, Y0, X, Y1, 0, 2.0, "mud", round_=0.18, front=[H(1.5, 1.05, 0.55, 0.5), D], back=[H(3.0, 1.1, 0.5, 0.45)], left=[H(2.2, 1.1, 0.5, 0.45)], base=(0.1, 0.14, "mud"))
    K.batter(mk, 0, 0, 0.03)
    for x in (-X + 0.1, -1.0, 1.0, X - 0.1):
        for y in (Y0 - 0.12, Y1 + 0.12):
            K.beam((x, y, -1.0), (x, y, 2.45), 0.17, 0.17, "log", 7, (R(0.8, 1.0),) * 3)
            K.solid((x - 0.09, y - 0.09, -1.0), (x + 0.09, y + 0.09, 2.4))
    top, sf = K.roof(-X, Y0, X, Y1, 2.35, 0.34, "thatch", 0.65, 0.5, sag=0.12, key="weave")
    for s in (-1, 1):
        y = Y0 - 0.65 if s < 0 else Y1 + 0.65
        fronds(K, -X - 0.45, X + 0.45, y, sf(0, y) + 0.12, s, 140)
    K.stoop(0.45, 1.75, Y0 - 0.2, 3, "mud", land=0.3)
    K.amphora((-2.3, Y0 - 0.55, -0.42), 0.9)
    K.crate(2.5, Y0 - 0.6, -0.42, 0.55, 0.25)
    for i in range(3):                                                # the digger's tools against the wall
        x = -0.6 + 0.28 * i
        K.beam((x, Y0 - 0.5, -0.42), (x + 0.05, Y0 - 0.12, 1.15), 0.045, 0.045, "timber", 6)
        K.beam((x - 0.18, Y0 - 0.5 + 0.02, -0.28 + 1.35), (x + 0.22, Y0 - 0.15, 1.1), 0.05, 0.06, "bronze")
    return K


def digtent():
    K = Kit()
    sand = rgb(0.86, 0.76, 0.56)
    X, Y = 3.2, 2.2
    tent(K, X, Y, 2.8, 1.6, sand, poles=2)
    for (a, b) in (((X - 0.05, -Y), (X - 0.05, Y)), ((X, Y), (-X, Y)), ((-X + 0.05, Y), (-X + 0.05, -Y)), ((-X, -Y), (-0.8, -Y)), ((0.9, -Y), (X, -Y))):
        K.poly([V((a[0], a[1], -0.6)), V((b[0], b[1], -0.6)), V((b[0], b[1], 1.62)), V((a[0], a[1], 1.62))], [(0, 1, 2, 3)], "cloth", tuple(q * 0.85 for q in sand))
    K.solid((X - 0.1, -Y, -0.6), (X, Y, 1.6))
    K.solid((-X, -Y, -0.6), (-X + 0.1, Y, 1.6))
    K.solid((-X, Y - 0.06, -0.6), (X, Y + 0.06, 1.6))
    K.solid((-X, -Y - 0.06, -0.6), (-0.8, -Y + 0.06, 1.6))
    K.solid((0.9, -Y - 0.06, -0.6), (X, -Y + 0.06, 1.6))
    K.box((-X + 0.15, -Y + 0.1, -0.38), (X - 0.15, Y - 0.1, -0.28), "weave")
    K.solid((-X, -Y, -DEEP), (X, Y, -0.27))
    K.table(-1.6, 1.0, 1.4, 0.7)
    K.crate(2.3, 1.2, -0.28, 0.7, 0.2)
    K.crate(1.6, 1.5, -0.28, 0.5, -0.2)
    K.crate(3.9, -1.2, -0.42, 0.65, 0.4)
    K.amphora((2.5, -2.7, -0.42), 0.75)
    K.lantern((0.95, -Y - 0.05, 1.45))
    return K


# --- the Mediterranean ----------------------------------------------------------------------------
def fishinn():
    K = Kit()
    T = dict(trim="stone", tw=0.12)
    K.body(-5.2, -2.3, 2.6, 2.7, 0, 2.9, "rubble", front=[H(1.5, 0.95, 0.8, 0.95, shutters=True, **T), DO(3.9, 1.25, 2.15, trim="stone", tw=0.18), H(6.3, 0.95, 0.8, 0.95, shutters=True, **T)], left=[H(2.5, 1.1, 0.6, 0.7, **T)], back=[H(2, 1.3, 0.6, 0.6, **T), H(5.6, 1.3, 0.6, 0.6, **T)], base=(0.1, 0.2, "rubble"))
    K.gable(-5.2, -2.3, 2.6, 2.7, 2.9, 0.42, "rubble")
    K.body(2.5, -1.5, 5.3, 2.2, 0, 2.3, "wall", front=[H(1.4, 1.0, 0.65, 0.7, shutters=True, **T)], right=[H(1.8, 1.1, 0.6, 0.6, **T)], base=(0.08, 0.2, "rubble"))
    K.gable(2.5, -1.5, 5.3, 2.2, 2.3, 0.36, "wall", open_=("left",))
    K.block((-5.3, -5.1, -DEEP), (2.7, -2.2, -0.05), "rubble")
    K.pergola(-5.2, -5.0, 2.6, -2.3, 2.45, [(-5.0, -4.8), (-2.5, -4.8), (0.0, -4.8), (2.4, -4.8)], vine=0, post_w=0.15)
    K.sheet((-5.2, -5.05, 2.78), (2.6, -5.05, 2.78), (2.6, -2.3, 2.8), (-5.2, -2.3, 2.8), 0.04, "weave", n=6)
    K.steps(-2.0, -0.6, -5.1, 3, "stone")
    for x in (-4.0, 1.2):
        K.table(x, -3.7, 1.3, 0.75)
        for s in (-1, 1):
            K.bench(x, -3.7 + s * 0.62, 1.2)
    K.barrel((2.25, -2.75, -0.05), 0.33, 0.9)
    K.amphora((-4.95, -2.7, -0.05), 0.9)
    K.sign(2.85, -4.9, 2.2, 0.85)
    K.lantern((-0.35, -4.65, 2.1))
    K.chimney(-3.9, 1.5, 3.0, 5.6, "rubble")
    for i in range(14):                                               # a net hung to dry on the wing
        x = 2.8 + 0.18 * i
        K.beam((x, -1.56, 2.2), (x + 0.05, -1.62, 1.35 + 0.15 * math.sin(i * 0.7)), 0.014, 0.014, "reed", 4, (0.6, 0.55, 0.45))
    for k in range(6):
        K.beam((2.8, -1.6, 2.15 - 0.13 * k), (5.2, -1.6, 2.1 - 0.13 * k), 0.014, 0.014, "reed", 4, (0.6, 0.55, 0.45))
    return K


def drystone():
    """A round hut of stones without mortar, ring upon ring to a point."""
    K = Kit()
    r = 2.9
    K.lathe((0, 0, 0), [(r + 0.15, -DEEP), (r + 0.1, 0), (r, 1.9), (r + 0.16, 1.92), (r + 0.16, 2.06)], "rubble", 36)
    hh, n = 3.6, 15
    for k in range(n):                                                # each ring a step further in
        a, b = (r + 0.12) * (1 - (k / n) ** 1.15), (r + 0.12) * (1 - ((k + 1) / n) ** 1.15)
        z = 2.05 + hh * k / n
        c = R(0.86, 1.02)
        K.lathe((0, 0, 0), [(a, z), (a - 0.03, z + hh / n), (max(0.02, b - 0.03), z + hh / n)], "field", 36, (c, c, c), smooth=False)
    K.lathe((0, 0, 2.05 + hh - 0.05), [(0.2, 0), (0.1, 0.15), (0.22, 0.32), (0.2, 0.5), (0.001, 0.62)], "white", 12)
    K.solids.append([(rr * math.cos(math.tau * i / 12), rr * math.sin(math.tau * i / 12), z) for i in range(12) for rr, z in ((r, -DEEP), (r, 2.0), (0.3, 5.5))])
    D = DO(1.0, 1.05, 1.9, trim="stone", tw=0.16)
    K.body(-1.0, -r - 0.55, 1.0, -2.0, 0, 2.25, "rubble", front=[D], base=(0.06, 0.1, "rubble"))
    K.gable(-1.0, -r - 0.55, 1.0, -1.3, 2.25, 0.55, "rubble", open_=("right",)) if False else K.roof(-1.0, -r - 0.55, 1.0, -1.4, 2.2, 0.7, "plank", 0.2, 0.15, key="rubble", axis="y", open_=("right",), rafters=False)
    K.stoop(-0.7, 0.7, -r - 0.6, 3, "stone", land=0.3)
    K.stack(1.9, 0.9, 1.9, 4.5, "rubble", 0.34, 0, cap="stone")
    K.pot((1.35, -r - 0.45, -0.42), 0.24, 0.5, 0.35)
    K.pot((-1.4, -r - 0.4, -0.42), 0.2, 0.42, 0.7)
    for i in range(9):                                                # a low wall of the same stones
        K.ball((2.9 + 0.36 * i * 0.8, -2.3 - 0.1 * i, -0.2), R(0.2, 0.3), "field", (R(0.85, 1.05),) * 3, 8, 5, (1.2, 0.9, 0.8))
    return K


def boathouse():
    """An old hull turned over on low walls of stone."""
    K = Kit()
    X, Y0, Y1 = 2.0, -3.0, 3.0
    D = DO(X, 1.1, 1.9, trim="timber")
    K.body(-X, Y0, X, Y1, 0, 1.3, "rubble", front=[], left=[H(3.0, 0.5, 0.55, 0.5)], right=[H(3.0, 0.5, 0.55, 0.5)], base=(0.1, 0.1, "rubble"))
    N, M = 26, 14
    L = 3.9
    def hull(t, a, o=0.0):
        """t -1 (the stern, at the front) .. 1 (the bow), a 0..pi round it."""
        k = 1.0 if t < -0.2 else 1 - ((t + 0.2) / 1.2) ** 2.3
        w = (2.35 + o) * (0.25 + 0.75 * k) * (0.93 + 0.07 * min(1, (t + 1) * 4))
        hgt = (2.1 + o) * (0.72 + 0.28 * k)
        c, s = math.cos(a), max(0.0, math.sin(a))
        return V((-w * (abs(c) ** 0.8) * (1 if c > 0 else -1), t * L, 1.15 + 0.35 * max(0, t) ** 2 + hgt * max(0.0, s) ** 0.9))
    for j in range(M):                                                # its planks, lapped
        c = R(0.75, 1.05)
        col = (c * 0.55, c * 0.8, c * 0.95) if j in (2, M - 3) else (c * 0.95, c * 0.92, c * 0.85)
        vs = [hull(-1 + 2 * i / N, math.pi * (j + e) / M, 0.05 * ((e if j < M / 2 else 1 - e) < 0.5)) for i in range(N + 1) for e in (-0.06, 1.06)]
        fs = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(N)]
        uv = [[(0, i * 0.3), (0.25, i * 0.3), (0.25, i * 0.3 + 0.3), (0, i * 0.3 + 0.3)] for i in range(N)]
        K.poly(vs, fs, "board", col, uvs=uv, smooth=True)
    pts = [hull(-1 + 2 * i / N, math.pi / 2, 0.08) for i in range(N + 1)]
    for a, b in zip(pts, pts[1:]):                                    # the keel
        K.beam(a, b, 0.14, 0.22, "timber")
    K.solids.append([tuple(hull(t, math.pi * k / 6)) for t in (-1, 0, 0.6, 1) for k in range(7)])
    # Its front: upright boards to the hull, the door in them.
    F = Frame(K, V((-2.3, Y0 - 0.1, 0)), V((1, 0, 0)), V((0, -1, 0)), 4.6, "timber")
    def topz(u):
        x = min(0.999, abs(u - 2.3) / 2.2)
        return 1.2 + 2.0 * (1 - x ** 2.5) ** 0.45
    D = DO(2.3, 1.1, 1.95, trim="timber")
    K.wall((-2.1, Y0 - 0.1), (2.1, Y0 - 0.1), 0, 0, "timber", [Hole(2.1, 0, 1.1, 1.95, "door", 0.0, trim="timber", tw=0.12, proud=0.1, deep=0.06, paint=(0.42, 0.64, 0.86))], top=[(2.1 + 2.1 * math.cos(math.pi * k / 16), max(0.4, topz(2.3 + 2.1 * math.cos(math.pi * k / 16)))) for k in range(17)])
    K.clad(F, 0.02, topz, [D], up=True, step=0.24, rag=0.03, tone=(0.65, 1.1), u0=0.2, u1=4.4)
    K.solid((-2.1, Y0 - 0.15, -0.5), (2.1, Y0 + 0.1, 1.3))
    K.stoop(-0.75, 0.75, Y0 - 0.15, 3, "stone", land=0.35)
    for s, x in ((1, 2.7),):                                          # oars and a barrel against it
        for k in range(2):
            K.beam((x + 0.2 * k, Y0 + 0.2, -0.45), (x - 0.35 + 0.2 * k, Y0 + 0.5, 2.5), 0.05, 0.05, "timber", 6)
            K.beam((x - 0.26 + 0.2 * k, Y0 + 0.43, 2.0), (x - 0.36 + 0.2 * k, Y0 + 0.5, 2.65), 0.16, 0.03, "timber")
    K.barrel((-2.0, Y0 - 0.6, -0.42), 0.3, 0.85)
    K.crate(1.75, Y0 - 0.65, -0.42, 0.55, 0.3)
    return K


def shepherd():
    K = Kit()
    X, Y0, Y1 = 3.3, -2.2, 2.4
    K.body(-X, Y0, X, Y1, 0, 2.05, "rubble", front=[H(1.5, 0.95, 0.6, 0.6, trim="stone"), DO(4.3, 1.05, 1.85, trim="stone", tw=0.16)], left=[H(2.3, 1.0, 0.5, 0.5, trim="stone")], back=[H(3.3, 1.0, 0.5, 0.5, trim="stone")], base=(0.12, 0.15, "rubble"))
    top, sf = K.roof(-X, Y0, X, Y1, 2.05, 0.78, "thatch", 0.5, 0.35, sag=0.15, key="rubble")
    G.poleroof(K, -X, Y0, X, Y1, sf, 5)
    K.stack(-2.3, 1.2, 2.0, 4.6, "rubble", 0.36, 0, cap="stone")
    K.stoop(0.3, 1.7, Y0 - 0.12, 3, "stone", land=0.35)
    for a, b in (((X + 0.1, Y0 + 0.2), (X + 3.0, Y0 + 0.2)), ((X + 3.0, Y0 + 0.2), (X + 3.0, Y1)), ((X + 3.0, Y1), (X + 0.1, Y1))):      # the fold beside it
        n = max(3, round(math.dist(a, b) / 0.33))
        for lv in range(3):
            for i in range(n + 1 - (lv == 2)):
                t = (i + 0.5 * (lv % 2)) / n
                if t > 1:
                    continue
                K.ball((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, -0.35 + 0.27 * lv), R(0.19, 0.25), "field", (R(0.85, 1.08),) * 3, 7, 5, (1.15, 1.0, 0.8))
        K.solid((min(a[0], b[0]) - 0.15, min(a[1], b[1]) - 0.15, -0.8), (max(a[0], b[0]) + 0.15, max(a[1], b[1]) + 0.15, 0.4))
    K.bench(-2.0, Y0 - 0.45, 1.3)
    K.amphora((2.5, Y0 - 0.5, -0.42), 0.8)
    K.shift(-1.4)
    return K


def limecot():
    K = Kit()
    mk = K.mark()
    K.body(-2.8, -2.1, 2.2, 2.4, 0, 2.6, "white", round_=0.16, front=[H(1.3, 1.0, 0.65, 0.75, shutters=True, trim=None), DO(3.5, paint=(0.42, 0.64, 0.86), trim="stone")], left=[H(2.2, 1.1, 0.5, 0.6, trim=None)], back=[H(2.5, 1.2, 0.5, 0.5, trim=None)], base=(0.08, 0.14, "rubble"))
    K.batter(mk, -0.3, 0, 0.012)
    K.box((-2.7, -2.0, 2.5), (2.1, 2.3, 2.58), "white")
    K.coping(-2.62, -1.92, 2.02, 2.22, 2.6, 0.32, 0.26, "white")
    K.chimney(1.3, 1.5, 2.6, 3.7, "white")
    shade(K, -2.7, 0.0, -4.0, -2.1, 2.3, posts=(-2.5, -0.2))
    K.block((-2.8, -4.1, -DEEP), (0.1, -2.0, -0.06), "rubble")
    K.bench(-1.5, -2.55, 1.4)
    K.stoop(0.0, 1.4, -2.15, 3, "stone", land=0.35)
    K.pot((1.85, -2.55, -0.42), 0.24, 0.5, 0.5)
    for k in range(3):                                                # lobster pots
        K.lathe((2.9, -1.6 + 0.75 * k, -0.45), [(0.3, 0), (0.34, 0.2), (0.28, 0.42), (0.12, 0.5)], "reed", 10)
    K.shift(0.0)
    return K
