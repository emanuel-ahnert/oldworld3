"""The grassland villages' houses: simple, improvised, of what the land has (logs, boards, wattle,
turf, thatch), put up by the people who live in them. Built by grass_houses.py (see there).

alehouse   the village inn: a long log house under thatch, a porch of poles, barrels
logcot     a log cot, moss in its seams, boards for a roof, a lean-to for wood
plankhut   upright boards, no two alike, a patched shingle roof, a stove pipe of clay
wattlehut  wattle and daub between crooked posts, thatch down to the shoulder
turfhut    dug into the ground, its turf roof standing on the earth, a log front
leanto     half a house: one steep slope of boards on poles, its front of wattle
polehouse  on stumps above the wet, boards and a ladder stair, a net hung to dry
"""
from housekit import *

MOSS = (0.72, 0.86, 0.6)
GREY = (0.82, 0.8, 0.78)
H = lambda u, z, w=0.6, h=0.6, **o: Hole(u, z, w, h, "window", **{**dict(deep=0.1, sill=False, trim="timber", tw=0.09, proud=0.05), **o})
DO = lambda u, w=1.05, h=1.95, **o: Hole(u, 0, w, h, "door", 0.0, **{**dict(trim="timber", tw=0.12, proud=0.1, deep=0.06, paint=(0.72, 0.62, 0.5)), **o})


def crooked(K, mk, amount=0.06, phase=0.0):
    """Nothing was put up with a plumb line: all since `mk` leans and sags a little."""
    def f(p):
        k = max(0.0, p.z) / 3.0
        return V((p.x + amount * k * math.sin(p.y * 0.7 + phase) + amount * 0.8 * k, p.y + amount * k * math.sin(p.x * 0.8 + phase * 2), p.z + 0.03 * math.sin(p.x * 1.1 + phase) * min(1, k * 2)))
    K.bend(mk, f)


def gables(K, x0, x1, sf, y0, y1, z, step=0.22, holes=((), ()), key="board", col=(1, 1, 1)):
    for (x, s), hs in zip(((x0, -1), (x1, 1)), holes):
        G = Frame(K, V((x, y0 if s > 0 else y1, 0)), V((0, s, 0)), V((s, 0, 0)), y1 - y0, "timber")
        K.clad(G, z, lambda u, s=s, x=x: sf(x, (y0 + u) if s > 0 else (y1 - u)) - 0.08, hs, up=True, step=step, rag=0.02, key=key, col=col)


def poles(K, pts, z0, z1, d=0.15, lean=0.05):
    for x, y in pts:
        c = R(0.75, 1.0)
        K.beam((x + R(-lean, lean), y + R(-lean, lean), z0), (x, y, z1), d * R(0.9, 1.2), d, "log", 7, (c, c, c * 0.95))
        K.solid((x - d / 2, y - d / 2, z0), (x + d / 2, y + d / 2, z1))


def poleroof(K, x0, y0, x1, y1, sf, n=5):
    """Poles tied over a roof of boards or thatch, to hold it down in the wind."""
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n + R(-0.15, 0.15)
        ym = (y0 + y1) / 2
        for s in (-1, 1):
            ye = y0 - 0.3 if s < 0 else y1 + 0.3
            c = R(0.7, 0.95)
            K.beam((x, ye, sf(x, ye) + 0.2), (x + R(-0.06, 0.06), ym - s * 0.22, sf(x, ym) + 0.42), 0.08, 0.08, "log", 6, (c, c, c))


def alehouse():
    K = Kit()
    mk = K.mark()
    X, Y0, Y1 = 5.6, -3.0, 3.2
    D = DO(6.3, 1.25, 2.1)
    K.logs(-X, Y0, X, Y1, 0.05, 2.65, front=[H(1.6, 1.0, 0.85, 0.75, shutters=True), H(4.0, 1.0, 0.85, 0.75, shutters=True), D, H(9.2, 1.0, 0.85, 0.75, shutters=True)],
           back=[H(2.5, 1.1), H(6.0, 1.1), H(9.0, 1.1)], left=[H(3.1, 1.05, 0.7, 0.65)], right=[], d=0.28, base=(0.12, 0.08, "field"))
    g = H(3.1, 3.35, 0.6, 0.65)
    top, sf = K.roof(-X, Y0, X, Y1, 2.72, 1.02, "thatch", 0.6, 0.5, flare=0.08, sag=0.28, key="timber", holes=((g,), (g,)))
    gables(K, -X, X, sf, Y0, Y1, 2.66, 0.24, ((g,), (g,)), col=(0.9, 0.86, 0.8))
    crooked(K, mk, 0.05, 0.4)
    # A porch of poles along the front, the tap-room's benches and barrels on it, a lantern, the sign.
    K.lean(-1.4, 4.6, Y0 + 0.1, Y0 - 2.0, 2.72, 2.15, "plank", 0.2, sag=0.1)
    poles(K, [(-1.3, Y0 - 1.85), (0.55, Y0 - 1.85), (2.55, Y0 - 1.85), (4.5, Y0 - 1.85)], -0.9, 2.12, 0.17)
    K.beam((-1.6, Y0 - 1.85, 2.12), (4.8, Y0 - 1.85, 2.1), 0.15, 0.15, "log", 7)
    K.block((-1.6, Y0 - 2.05, -DEEP), (4.8, Y0, -0.05), "field")
    for i in range(15):                                               # its floor of boards
        x = -1.6 + 6.4 * i / 15
        c = R(0.7, 1.0)
        K.box((x + 0.012, Y0 - 2.1 + R(-0.06, 0.06), -0.05), (x + 6.4 / 15 - 0.012, Y0 - 0.02, 0.0 + R(-0.006, 0.01)), "board", (c, c, c))
    K.steps(0.0, 1.5, Y0 - 2.1, 4, "timber")
    K.bench(3.4, Y0 - 0.35, 1.6)
    K.table(3.4, Y0 - 1.05, 1.5, 0.6)
    K.barrel((-0.95, Y0 - 0.45, 0), 0.32, 0.9)
    K.barrel((-0.35, Y0 - 0.4, 0), 0.26, 0.7)
    K.barrel((-2.3, Y0 - 0.6, -0.4), 0.34, 0.95)
    K.barrel((-2.95, Y0 - 0.5, -0.28), 0.3, 0.8, lying=True)
    K.lantern((1.55, Y0 - 1.75, 1.95))
    K.sign(-1.45, Y0 - 1.9, 2.0, 0.85)
    K.stack(-3.2, 0.9, 3.2, 6.5, "field", 0.5, 0, cap="field")
    K.woodpile(-5.3, -3.6, Y0 - 0.45, -0.42, 6)
    return K


def logcot():
    K = Kit()
    mk = K.mark()
    X, Y0, Y1 = 3.3, -2.5, 2.4
    K.logs(-X, Y0, X, Y1, 0.0, 2.2, front=[H(1.5, 0.95, 0.65, 0.6, shutters=True), DO(4.3)], back=[H(3.3, 1.0)], left=[H(2.4, 1.0)], right=[], d=0.27, base=(0.08, 0.05, "field"))
    top, sf = K.roof(-X, Y0, X, Y1, 2.28, 0.86, "plank", 0.5, 0.45, sag=0.16, key="timber")
    gables(K, -X, X, sf, Y0, Y1, 2.2, 0.26, col=MOSS)
    poleroof(K, -X, Y0, X, Y1, sf, 4)
    crooked(K, mk, 0.07, 1.3)
    # Moss on the roof, the lean-to for the wood.
    for i in range(16):
        x, y = R(-X, X), R(Y0, 0.1)
        K.ball((x, y, sf(x, y) + 0.17), R(0.1, 0.24), "turf", (0.7, 0.85, 0.5), 7, 5, (1.3, 1.3, 0.28))
    K.lean(-1.9, 1.9, -X + 0.05, -X - 1.55, 2.0, 1.45, "plank", 0.1, face="left")
    poles(K, [(-X - 1.45, -1.7), (-X - 1.45, 1.8)], -0.9, 1.4, 0.13)
    K.woodpile(-1.55, 1.5, X + 0.45, -0.35, 6, axis_y=False) if False else K.woodpile(-4.35, -3.6, -1.0, -0.4, 6)
    K.stack(1.9, 1.0, 2.4, 4.9, "field", 0.38, 0, cap="field")
    K.stoop(0.4, 1.6, Y0 - 0.1, 3, "field", land=0.35)
    K.barrel((2.6, Y0 - 0.45, -0.42), 0.29, 0.8)
    K.bench(-1.9, Y0 - 0.4, 1.3)
    return K


def plankhut():
    K = Kit()
    mk = K.mark()
    X, Y0, Y1 = 2.9, -2.6, 2.7
    D = DO(3.9, 1.05, 2.0)
    ho = {"front": [H(1.5, 0.95, 0.7, 0.7, shutters=True), D], "back": [H(2.9, 1.0)], "left": [H(2.6, 1.0)], "right": [H(2.0, 1.0)]}
    F = K.body(-X, Y0, X, Y1, 0, 2.35, "timber", base=(0.06, 0.05, "field"), **ho)
    for n, W in F.items():
        K.clad(W, 0.05, lambda u: 2.32 + 0.0 * u, ho[n], up=True, step=0.27, rag=0.05, miss=0.03, tone=(0.55, 1.1), col=GREY)
    for x in (-X, X):                                                # corner posts
        for y in (Y0, Y1):
            K.beam((x, y, -0.9), (x, y, 2.4), 0.2, 0.2, "log", 7)
    g = H(2.9, 2.95, 0.5, 0.5)
    top, sf = K.roof(-X, Y0, X, Y1, 2.4, 1.15, "shingle", 0.42, 0.4, sag=0.2, key="timber", axis="y", holes=((g,), ()), opts=({"rag": 0.07}, {"rag": 0.07}))
    for y, s in ((Y0, -1), (Y1, 1)):
        G = Frame(K, V((X * s, y, 0)), V((-s, 0, 0)), V((0, s, 0)), 2 * X, "timber")
        K.clad(G, 2.3, lambda u: sf(y, u - X) - 0.08, [g] if s < 0 else (), up=True, step=0.25, rag=0.03, tone=(0.55, 1.05), col=GREY)
    # Patches: boards nailed over the holes in the roof.
    for (x, y, a) in ((1.4, -1.2, 0.2), (1.9, 0.9, -0.3), (-1.5, 0.3, 0.15)):
        s = 1 if x > 0 else -1
        for k in range(3):
            p = V((x + s * 0.0, y + 0.2 * k, 0))
            z = lambda q: sf(q.y, -q.x) + 0.16
            q0, q1 = p + V((-0.45, a * 0.3, 0)), p + V((0.45, -a * 0.3, 0))
            K.beam((q0.x, q0.y, z(q0)), (q1.x, q1.y, z(q1)), 0.19, 0.03, "board", 0, (R(0.8, 1.2),) * 3)
    crooked(K, mk, 0.09, 2.2)
    K.lathe((1.3, 1.2, 3.4), [(0.17, 0), (0.17, 1.6), (0.22, 1.62), (0.22, 1.8), (0.14, 1.82)], "clay", 10)
    K.stoop(0.35, 1.65, Y0 - 0.1, 3, "timber", land=0.4)
    K.lean(0.2, 1.8, Y0 + 0.05, Y0 - 0.95, 2.35, 2.05, "plank", 0.1)
    for x in (0.25, 1.75):
        K.beam((x, Y0, 1.35), (x, Y0 - 0.8, 2.0), 0.08, 0.08, "log", 6)
    K.crate(-2.2, Y0 - 0.5, -0.42, 0.6, 0.2)
    K.crate(-1.5, Y0 - 0.45, -0.42, 0.45, -0.3)
    K.woodpile(-0.9, 1.6, X + 0.4, -0.42, 5, axis_y=False)
    return K


def wattlehut():
    K = Kit()
    mk = K.mark()
    X, Y0, Y1 = 3.2, -2.3, 2.3
    D = DO(4.0, 1.05, 1.9)
    ho = {"front": [H(1.6, 0.9, 0.6, 0.55), D], "back": [H(3.2, 0.95, 0.5, 0.5)], "left": [H(2.3, 0.95, 0.5, 0.5)], "right": []}
    F = K.body(-X, Y0, X, Y1, 0, 2.05, "mud", base=(0.1, 0.12, "field"), **ho)
    # The daub has come off here and there: the wattle shows.
    for n, W in F.items():
        for u, z, w, h in ((0.45, 0.35, 0.9, 0.6), (W.len - 1.0, 1.35, 0.8, 0.5)):
            if any(abs(u + w / 2 - q.u) < (w + q.w) / 2 + 0.1 for q in ho[n]):
                continue
            for k in range(5):
                zz = z + h * k / 4
                K.beam(W.at(u, 0.03, zz), W.at(u + w, 0.03, zz + R(-0.02, 0.02)), 0.05, 0.07, "reed", 5, (R(0.5, 0.75),) * 3)
            for k in range(4):
                K.beam(W.at(u + w * k / 3, 0.05, z - 0.05), W.at(u + w * k / 3, 0.05, z + h + 0.05), 0.04, 0.04, "log", 5)
        m = max(2, round(W.len / 1.5))
        for k in range(m + 1):
            u = W.len * k / m
            if any(abs(u - q.u) < q.w / 2 + 0.08 for q in ho[n]):
                continue
            c = R(0.65, 0.95)
            K.beam(W.at(u + R(-0.06, 0.06), 0.04, -0.6), W.at(u + R(-0.06, 0.06), 0.04, 2.1), 0.17, 0.17, "log", 7, (c, c, c))
    top, sf = K.roof(-X, Y0, X, Y1, 2.05, 1.12, "thatch", 0.75, 0.45, flare=0.06, sag=0.22, key="mud", hips=(0.55, 0.55))
    crooked(K, mk, 0.08, 0.2)
    K.stoop(0.25, 1.35, Y0 - 0.1, 3, "field", land=0.3)
    K.bench(-1.7, Y0 - 0.4, 1.2)
    K.barrel((2.5, Y0 - 0.45, -0.42), 0.28, 0.8)
    K.bush((-2.9, Y0 - 0.5, 0.0), (0.5, 0.3, 0.45), 150, 0.25, 0.09)
    # A hurdle fence beside it.
    for k in range(6):
        x = X + 0.5 + 0.5 * k
        K.beam((x, Y0 + 0.2, -0.9), (x, Y0 + 0.2, 0.75 + R(-0.05, 0.08)), 0.07, 0.07, "log", 6)
    for k in range(6):
        K.beam((X + 0.35, Y0 + 0.2 + 0.05 * (-1) ** k, -0.15 + 0.14 * k), (X + 3.15, Y0 + 0.2 - 0.05 * (-1) ** k, -0.15 + 0.14 * k + R(-0.03, 0.03)), 0.05, 0.05, "reed", 5, (0.6, 0.55, 0.5))
    K.shift(-1.0)
    return K


def turfhut():
    K = Kit()
    mk = K.mark()
    X, Y0, Y1 = 2.7, -2.8, 3.0
    D = DO(X, 1.1, 1.75)
    K.body(-X, Y0, X, Y1, -0.1, 0.9, "field", front=[], base=(0.3, 0.0, "field"))
    ys = Y0 - 0.0
    top, sf = K.roof(-X, Y0, X, Y1, 0.9, 1.02, "turf", 0.95, 0.35, sag=0.12, key="timber", axis="y", flare=-0.15, holes=((), ()), open_=(), opts=({"tall": 1.3}, {"tall": 1.3}))
    # The front: a wall of logs standing up, the door in it.
    for i in range(20):
        x = -X + 0.1 + (2 * X - 0.2) * i / 19
        t = sf(Y0, -x) - 0.02
        z0 = -0.7
        c = R(0.7, 1.0)
        if abs(x) < 0.66:
            z0 = 1.86
        if t - z0 > 0.1:
            K.beam((x, Y0 - 0.1, z0), (x + R(-0.02, 0.02), Y0 - 0.1, t), 0.29, 0.26, "log", 7, (c, c, c * 0.95))
    F = Frame(K, V((-X, Y0 - 0.16, 0)), V((1, 0, 0)), V((0, -1, 0)), 2 * X, "timber")
    K.box((-0.56, Y0 - 0.14, -0.1), (0.56, Y0 - 0.05, 1.8), "dark")
    for k in range(5):
        x = -0.55 + 1.1 * (k + 0.5) / 5
        K.box((x - 0.105, Y0 - 0.23, 0.0), (x + 0.105, Y0 - 0.15, 1.78), "board", (R(0.7, 1.0),) * 3)
    for z in (0.4, 1.4):
        K.box((-0.53, Y0 - 0.26, z), (0.53, Y0 - 0.23, z + 0.12), "timber")
    for s in (-1, 1):
        K.beam((s * 0.65, Y0 - 0.2, -0.6), (s * 0.65, Y0 - 0.2, 1.95), 0.17, 0.17, "log", 7)
    K.beam((-0.95, Y0 - 0.2, 1.93), (0.95, Y0 - 0.2, 1.95), 0.2, 0.18, "log", 7)
    for y_, s in ((Y0 - 0.33, -1), (Y1 + 0.33, 1)):
        for sx in (-1, 1):
            K.beam((sx * (X + 0.9), y_, sf(y_, -sx * (X + 0.9)) + 0.1), (-sx * 0.3, y_, sf(y_, 0) + 0.45), 0.14, 0.14, "log", 7)
    K.stack(0.6, 1.6, 2.2, 4.3, "field", 0.34, 0, cap="field")
    K.woodpile(0.95, 2.5, Y0 - 0.5, -0.42, 5)
    K.barrel((-1.3, Y0 - 0.6, -0.42), 0.28, 0.75)
    for i in range(18):                                               # stones along its feet
        s, y = (1 if i % 2 else -1), Y0 + (Y1 - Y0) * i / 17
        r = R(0.16, 0.34)
        K.ball((s * (X + 1.0), y, -0.35 + r * 0.3), r, "field", (R(0.8, 1.05),) * 3, 8, 6, (1.1, 1.2, 0.75))
    K.stoop(-0.6, 0.6, Y0 - 0.25, 3, "field", land=0.3)
    return K


def leanto():
    K = Kit()
    mk = K.mark()
    X, Y0, Y1 = 2.6, -1.9, 2.0
    D = DO(3.6, 1.0, 1.9)
    hi, lo = 2.95, 1.35
    ho = [H(1.3, 0.95, 0.65, 0.55), D]
    K.body(-X, Y0, X, Y1, 0, 1.3, "timber", front=[], base=(0.05, 0.05, "field"))
    F = Frame(K, V((-X, Y0 - 0.02, 0)), V((1, 0, 0)), V((0, -1, 0)), 2 * X, "timber")
    K.wall((-X, Y0 - 0.02), (X, Y0 - 0.02), 0, hi - 0.1, "mud", ho)
    for k in range(6):
        u = 2 * X * k / 5
        if all(abs(u - q.u) > q.w / 2 + 0.05 for q in ho):
            K.beam(F.at(u, 0.05, -0.7), F.at(u, 0.05, hi), 0.16, 0.16, "log", 7)
    sl = lambda y: hi + (lo - hi) * (y - Y0) / (Y1 - Y0)
    for s in (-1, 1):
        G = Frame(K, V((s * X, Y0 if s > 0 else Y1, 0)), V((0, s, 0)), V((s, 0, 0)), Y1 - Y0, "timber")
        t = [((Y1 - Y0) * (1 - i / 8), (sl(Y0 + (Y1 - Y0) * (1 - i / 8)) if s > 0 else sl(Y1 - (Y1 - Y0) * (1 - i / 8))) - 0.08) for i in range(9)]
        a, b = ((X, Y0), (X, Y1)) if s > 0 else ((-X, Y1), (-X, Y0))
        K.wall(a, b, 1.25, 0, "timber", (), top=t)
        K.clad(G, 0.03, lambda u, s=s: (sl(Y0 + u) if s > 0 else sl(Y1 - u)) - 0.06, up=True, step=0.24, rag=0.04, tone=(0.6, 1.05), col=GREY)
    B = Frame(K, V((X, Y1, 0)), V((-1, 0, 0)), V((0, 1, 0)), 2 * X, "timber")
    K.clad(B, 0.03, 1.33, up=True, step=0.25, rag=0.04, tone=(0.6, 1.05), col=GREY)
    K.lean(-X, X, -Y0 + 0.5, -Y1 - 0.45, hi + 0.25, lo - 0.05, "plank", 0.3, face="back", sag=0.1)
    for x in (-1.7, -0.2, 1.6):                                       # turf and stones to hold the boards
        for k in range(4):
            y = Y0 + 0.4 + k * 0.95
            K.ball((x + R(-0.15, 0.15), y, sl(y) + 0.3), R(0.12, 0.2), "field", (R(0.8, 1.0),) * 3, 7, 5, (1.2, 1.0, 0.6))
    crooked(K, mk, 0.1, 3.1)
    K.stoop(0.4, 1.6, Y0 - 0.15, 3, "field", land=0.25)
    K.barrel((-2.1, Y0 - 0.5, -0.42), 0.3, 0.8)
    K.crate(2.1, Y0 - 0.5, -0.42, 0.55, 0.3)
    K.lathe((-1.2, 0.6, 2.0), [(0.16, 0), (0.16, 1.5), (0.21, 1.52), (0.21, 1.66), (0.13, 1.7)], "clay", 9)
    return K


def polehouse():
    K = Kit()
    f = 0.75
    X, Y0, Y1 = 2.8, -2.2, 2.6
    for x in (-X + 0.2, 0, X - 0.2):
        for y in (Y0 + 0.2, 0.2, Y1 - 0.2):
            K.beam((x, y, -1.4), (x, y, f - 0.1), 0.34, 0.34, "log", 8, (R(0.7, 0.95),) * 3)
    K.solid((-X, Y0, -DEEP), (X, Y1, f))
    K.box((-X + 0.4, Y0 + 0.4, -0.6), (X - 0.4, Y1 - 0.4, f - 0.15), "dark")
    K.box((-X - 0.1, Y0 - 0.1, f - 0.16), (X + 0.1, Y1 + 0.1, f), "timber")
    mk = K.mark()
    D = Hole(3.7, f + 0.02, 1.05, 1.9, "door", 0.0, trim="timber", tw=0.12, proud=0.1, deep=0.06, paint=(0.72, 0.62, 0.5))
    ho = {"front": [H(1.5, f + 0.9, 0.7, 0.65, shutters=True), D], "back": [H(2.8, f + 0.95)], "left": [H(2.4, f + 0.95)], "right": [H(2.4, f + 0.95)]}
    F = K.body(-X, Y0, X, Y1, f, f + 2.25, "timber", solid=False, **ho)
    K.solid((-X, Y0, f), (X, Y1, f + 2.25))
    for n, W in F.items():
        K.clad(W, f, f + 2.25, ho[n], step=0.23, rag=0.02, tone=(0.6, 1.05), col=GREY)
        for u in (0.0, W.len):
            K.beam(W.at(u, 0.03, f - 0.1), W.at(u, 0.03, f + 2.3), 0.17, 0.17)
    top, sf = K.roof(-X, Y0, X, Y1, f + 2.3, 0.95, "thatch", 0.5, 0.4, sag=0.2, key="timber", flare=0.06)
    gables(K, -X, X, sf, Y0, Y1, f + 2.25, 0.25, col=GREY)
    crooked(K, mk, 0.06, 1.0)
    # The landing and its ladder stair, the net.
    K.block((-X + 0.2, Y0 - 1.3, f - 0.14), (X - 0.1, Y0, f - 0.02), "board", (0.85, 0.82, 0.78))
    poles(K, [(-X + 0.3, Y0 - 1.2), (-0.1, Y0 - 1.2), (X - 0.2, Y0 - 1.2)], -1.2, f + 0.95, 0.14, 0.02)
    K.beam((-X + 0.2, Y0 - 1.2, f + 0.88), (-0.1, Y0 - 1.2, f + 0.9), 0.1, 0.1, "log", 7)
    mk = K.mark()
    K.steps(0.25, 1.65, Y0 - 1.3, 7, "timber", run=0.28, rise=0.17)
    K.bend(mk, lambda p: p + V((0, 0, f)))
    for i in range(9):
        x = -X + 0.45 + 0.25 * i
        K.beam((x, Y0 - 1.24, f + 0.85), (x + 0.1, Y0 - 1.26, f + 0.1 + 0.12 * math.sin(i)), 0.018, 0.018, "reed", 4, (0.7, 0.65, 0.55))
    for k in range(4):
        K.beam((-X + 0.4, Y0 - 1.25, f + 0.25 + 0.16 * k), (-0.3, Y0 - 1.25, f + 0.22 + 0.16 * k), 0.016, 0.016, "reed", 4, (0.7, 0.65, 0.55))
    K.barrel((-X + 0.55, Y0 - 0.4, f - 0.02), 0.24, 0.65)
    K.woodpile(-1.6, 0.7, X + 0.42, -0.42, 5, axis_y=False)
    return K
