"""The waylaid merchant's wagon (world/side_quests.gd, Wreck): a planked wagon slumped on its
snapped front axle, spoked wheels (one off and lying broken beside it, one splayed), a torn canvas
on bent hoops, a snapped shaft, arrows in its side and its load spilled: a barrel, sacks, one
split open. Real size in metres, on the ground at z 0; its front toward +X.

    blender -b -P tools/pipeline/wagon.py -- OUT.glb TEX_DIR [PREVIEW.png]

TEX_DIR: planks.png, hewn.png (game/assets/wood).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from woodwork import *  # noqa: E402,F403

random.seed(11)


# ---- The wagon, in its own upright frame: the bed's middle at x 0, its floor at z BED.
L, WID, BED = 2.9, 1.35, 0.82
RR, FR = 0.58, 0.48                           # rear and front wheels
# Slumped: the front down on the ground where the axle snapped, more so on the near (left) side.
SLUMP = T((-1.0, 0, RR)) @ rot(0.225, "Y") @ rot(-0.10, "X") @ T((1.0, 0, -RR))
W = Mesh("wagon")

# The floor's boards along it, the bearers under them.
for k in range(6):
    y = -WID / 2 + WID * (k + 0.5) / 6
    short = {1: 0.5, 2: 0.25}.get(k, 0.0)     # two snapped at the front
    l = L - short
    W.board(SLUMP @ T((-short / 2, y, BED)) @ rot(R(-0.012, 0.012), "X"), (l, WID / 6 - 0.012, 0.04), "board", (1,) if short else ())
for x in (-1.25, -0.45, 0.4, 1.2):
    beam(W, SLUMP, (x, -WID / 2 - 0.05, BED - 0.06), (x, WID / 2 + 0.05, BED - 0.06), 0.09, 0.08, "dark")
for y in (-0.4, 0.4):
    beam(W, SLUMP, (-L / 2, y, BED - 0.14), (L / 2 - 0.1, y, BED - 0.14), 0.09, 0.1, "dark")
# The sides: three boards on posts, leaning out a little; near front broken in.
SIDE_H = 0.56
for s in (-1, 1):
    lean = rot(-s * 0.16, "X")
    base = SLUMP @ T((0, s * (WID / 2 + 0.01), BED + 0.02)) @ lean
    for k in range(3):
        z = 0.09 + k * 0.185
        br, x0, x1 = (), -L / 2, L / 2
        if s > 0 and k == 2:
            x1, br = 0.55, (1,)
        if s > 0 and k == 1:
            x1, br = 0.95, (1,)
        if s < 0 and k == 2:
            x0, br = -0.6, (-1,)
        W.board(base @ T(((x0 + x1) / 2, 0, z)) @ rot(math.pi / 2, "X") @ rot(R(-0.008, 0.008), "Z"), (x1 - x0, 0.172, 0.032), "board", br)
    for x in (-1.3, -0.45, 0.4, 1.3):
        short = 0.22 if s > 0 and x > 1 else 0.0
        beam(W, base, (x, s * 0.04, -0.1), (x, s * 0.04, SIDE_H + 0.05 - short), 0.05, 0.07, "dark", (1,) if short else ())
        W.board(base @ T((x, s * 0.082, 0.18)) @ rot(math.pi / 2, "Y"), (0.24, 0.05, 0.01), "iron")
# The back board, let down and hanging by one hinge; the front board with the driver's bench.
back = SLUMP @ T((-L / 2 - 0.03, 0.05, BED - 0.02)) @ rot(0.13, "X") @ rot(-0.35, "Y")
for k in range(3):
    W.board(back @ T((0, 0, -0.1 - k * 0.165)) @ rot(math.pi / 2, "Z") @ rot(math.pi / 2, "X"), (WID - 0.06, 0.155, 0.03), "board")
for y in (-0.45, 0.45):
    beam(W, back, (-0.03, y, 0.0), (-0.03, y, -0.5), 0.06, 0.03, "dark")
for k in range(3):
    W.board(SLUMP @ T((L / 2 - 0.02, 0, BED + 0.11 + k * 0.18)) @ rot(math.pi / 2, "Z") @ rot(math.pi / 2, "X"), (WID, 0.17, 0.032), "board")
W.board(SLUMP @ T((L / 2 - 0.35, 0, BED + 0.5)) @ rot(math.pi / 2, "Z") @ rot(0.03, "X"), (WID + 0.1, 0.32, 0.04), "board")

# Axles: the back one whole, the front one snapped by its near end.
beam(W, SLUMP, (-1.0, -WID / 2 - 0.2, RR), (-1.0, WID / 2 + 0.2, RR), 0.11, 0.11, "dark")
beam(W, SLUMP, (-1.0, -0.5, RR + 0.12), (-1.0, 0.5, RR + 0.12), 0.14, 0.2, "dark")
beam(W, SLUMP, (1.0, -WID / 2 - 0.16, FR + 0.03), (1.0, 0.36, FR + 0.03), 0.11, 0.11, "dark", (1,))
beam(W, SLUMP, (1.0, -0.42, FR + 0.17), (1.0, 0.42, FR + 0.17), 0.14, 0.2, "dark")


def standing(x, y, r, splay, turn=0.0):
    """A wheel on the ground below the slumped wagon's axle end at (x, y)."""
    p = SLUMP @ Vector((x, y, RR if x < 0 else FR))
    return T((p.x, p.y, r * math.cos(splay) + 0.0)) @ rot(turn, "Z") @ rot(splay, "X")


wheel(W, standing(-1.0, WID / 2 + 0.2, RR, 0.05), RR)
wheel(W, standing(-1.0, -WID / 2 - 0.2, RR, -0.04) @ rot(0.4, "Y"), RR)
wheel(W, standing(1.0, -WID / 2 - 0.24, FR, 0.36, 0.22) @ rot(0.2, "Y"), FR)          # splayed under the load
# The fourth, off: lying by the front, a third of its rim gone.
wheel(W, T((1.75, 1.75, 0.13)) @ rot(0.13, "X") @ rot(0.5, "Z") @ rot(math.pi / 2, "X"), FR, (2, 3, 4))
beam(W, Matrix(), (2.42, 1.62, 0.035), (2.62, 1.98, 0.035), 0.085, 0.07, "board", (-1, 1))       # a piece of it

# The shaft: a stump on the wagon, the rest on the road.
tip = SLUMP @ Vector((L / 2 - 0.1, 0.0, BED - 0.16))
beam(W, Matrix(), tip, (tip.x + 0.75, 0.05, 0.14), 0.09, 0.09, "dark", (1,))
beam(W, Matrix(), (2.35, -0.25, 0.05), (4.0, -0.8, 0.05), 0.085, 0.085, "dark", (-1,))
beam(W, Matrix(), (3.75, -1.2, 0.09), (3.98, -0.38, 0.12), 0.06, 0.06, "dark")
# Boards torn off, on the ground.
for x, y, a, l in ((0.75, 1.65, 0.7, 0.8), (1.0, 2.35, -0.35, 0.55), (-0.5, -1.75, 0.15, 0.7)):
    W.board(T((x, y, 0.025)) @ rot(a, "Z") @ rot(0.03, "Y"), (l, 0.16, 0.032), "board", (1,) if l < 0.6 else (-1, 1))

# The hoops, and the canvas over the back half of them: torn off in front, sagging between.
HX = [-1.32, -0.45, 0.42, 1.28]
HR, HZ = WID / 2 + 0.09, BED + SIDE_H + 0.02
RISE = 0.92


def arch(t, r=1.0):
    """t 0..1 over the wagon from near to far side."""
    a = math.pi * t
    c, s = math.cos(a), math.sin(a)
    return Vector((0, HR * r * math.copysign(abs(c) ** 0.8, c), HZ - 0.12 + RISE * r * abs(s) ** 0.85))


for i, x in enumerate(HX):
    n = 16
    stop = {3: 7}.get(i, n)                   # the front one snapped at the top
    lean = rot(R(-0.04, 0.04) + (0.16 if i == 3 else 0), "Y")
    for k in range(stop):
        a, b = arch(k / n), arch((k + 1) / n)
        d = (b - a).normalized() * 0.012
        o = Vector((x, 0, 0))
        q = SLUMP @ T(o) @ T((0, 0, HZ)) @ lean @ T((0, 0, -HZ))
        beam(W, q, a - d, b + d, 0.045, 0.028, "dark", (1,) if k == stop - 1 and stop < n else ())

NT, NX = 40, 46
X0 = HX[0] - 0.12
vs, fs, us = [], [], []
ends = []
for j in range(NT + 1):
    t = j / NT
    # How far forward the canvas still reaches: whole on the far side, ripped back on the near one.
    e = 0.62 - 0.75 * (1 - t) ** 1.4 + 0.2 * noise.noise(Vector((t * 7, 3.1, 0))) + 0.13 * noise.noise(Vector((t * 23, 9.0, 0)))
    ends.append(e)
for i in range(NX + 1):
    for j in range(NT + 1):
        t = j / NT
        x = X0 + (ends[j] - X0) * i / NX
        p = arch(t, 1.05)
        p.z += 0.03
        # Sag between the hoops, more on top; flapping where it is loose.
        sag = 0.0
        for a, b in zip(HX, HX[1:]):
            if a < x < b:
                sag = math.sin(math.pi * (x - a) / (b - a))
        top = math.sin(math.pi * t)
        p.z -= sag * 0.07 * top
        p.y *= 1 - sag * 0.05 * (1 - top)
        loose = max(0.0, (x - HX[1]) / 0.9) ** 1.5 if x > HX[1] else 0.0
        p.z -= loose * (0.34 * top ** 0.6) * (0.55 + 0.6 * noise.noise(Vector((x * 2.5, t * 4, 1.0))))
        w = noise.noise(Vector((x * 3.0, t * 9, 5.0))) * 0.03
        p.y += w * (1 if t < 0.5 else -1)
        p.z += w * 0.6
        # Out over the leaning side boards and their posts.
        low = max(0.0, 1 - min(t, 1 - t) / 0.16)
        p.y += (0.1 * low) * (1 if t < 0.5 else -1)
        # The hem hangs over the side boards, uneven.
        if j in (0, NT):
            p.z -= 0.2 + 0.07 * noise.noise(Vector((x * 4, t, 0)))
            p.y *= 1.16
        vs.append((x, p.y, p.z))
for i in range(NX):
    for j in range(NT):
        a = i * (NT + 1) + j
        q = (a, a + NT + 1, a + NT + 2, a + 1)
        fs.append(q)
        us.append([(vs[k][0] * 0.8, (k % (NT + 1)) / NT * 2.4) for k in q])
C = Mesh("canvas")
C.add(SLUMP, vs, fs, us, "canvas", True)
# A rag of it on the near side board and one trodden into the road.
for m, sx, sy, seed in ((T((1.5, -1.55, 0.03)) @ rot(0.4, "Z"), 0.95, 0.7, 4.0),):
    n = 14
    vs, fs, us = [], [], []
    for i in range(n + 1):
        for j in range(n + 1):
            u, v = i / n * 2 - 1, j / n * 2 - 1
            edge = 1 + 0.35 * noise.noise(Vector((math.atan2(v, u) * 2, seed, 0)))
            h = max(0.0, 0.07 + 0.13 * noise.noise(Vector((u * 2.2, v * 2.2, seed)))) * (1 - max(abs(u), abs(v)) ** 2)
            vs.append((u * sx * edge * 0.6, v * sy * edge * 0.6, h + 0.015))
    for i in range(n):
        for j in range(n):
            a = i * (n + 1) + j
            q = (a, a + n + 1, a + n + 2, a + 1)
            fs.append(q)
            us.append([(vs[k][0], vs[k][1]) for k in q])
    C.add(m, vs, fs, us, "canvas", True)
C.done()

# The load: in the wagon and spilled over the broken side.
G = Mesh("load")
sack(G, SLUMP @ T((-0.95, -0.25, BED + 0.02)) @ rot(1.4, "Z"), 0.4, 0.25, 0.4, 1)
sack(G, SLUMP @ T((-0.5, 0.2, BED + 0.02)) @ rot(0.3, "Z"), 0.4, 0.26, 0.4, 2)
barrel(G, SLUMP @ T((0.72, -0.3, BED + 0.36)) @ rot(math.pi / 2, "Y"), 0.25, 0.66)
barrel(G, T((-0.35, 1.75, 0.27)) @ rot(0.5, "Z"), 0.27, 0.72)
sack(G, T((0.25, 1.2, 0)) @ rot(-0.4, "Z"), 0.4, 0.26, 0.42, 3)
sack(G, T((-1.6, 1.55, 0)) @ rot(2.3, "Z"), 0.38, 0.25, 0.3, 4)
# The split one: its grain in a heap from it.
n, rings = 22, 7
vs, fs, us = [(0, 0, 0.14)], [], []
for r in range(1, rings + 1):
    f = r / rings
    for i in range(n):
        a = TAU * i / n
        e = 1 + 0.3 * noise.noise(Vector((math.cos(a) * 1.6, math.sin(a) * 1.6, 8)))
        vs.append((math.cos(a) * 0.62 * f * e, math.sin(a) * 0.4 * f * e, 0.14 * (1 - f) ** 1.3 + (0.006 if r < rings else -0.02)))
for i in range(n):
    j = (i + 1) % n
    fs.append((0, 1 + i, 1 + j))
    for r in range(rings - 1):
        a = 1 + r * n
        fs.append((a + i, a + n + i, a + n + j, a + j))
us = [[(vs[k][0] * 3, vs[k][1] * 3) for k in f] for f in fs]
G.add(T((-2.1, 1.95, 0)) @ rot(2.3, "Z"), vs, fs, us, "grain", True)
# Arrows in the near side and the ground.
for a, d in (((-0.75, WID / 2 + 0.12, BED + 0.3), (-0.25, 1, 0.42)), ((-0.1, WID / 2 + 0.1, BED + 0.2), (0.15, 1, 0.3)), ((0.35, WID / 2 + 0.13, BED + 0.12), (-0.1, 1, 0.5))):
    a = SLUMP @ Vector(a)
    b = a + Vector(d).normalized() * 0.55
    G.board(along(a, b), (0.6, 0.012, 0.012), "raw")
    for k in range(3):
        G.board(along(a, b) @ rot(TAU * k / 3, "X") @ T((0.22, 0, 0.022)), (0.12, 0.004, 0.035), "fletch")
a, b = Vector((-1.5, 2.6, -0.05)), Vector((-1.75, 2.75, 0.45))
G.board(along(a, b), (0.6, 0.012, 0.012), "raw")
for k in range(3):
    G.board(along(a, b) @ rot(TAU * k / 3, "X") @ T((0.22, 0, 0.022)), (0.12, 0.004, 0.035), "fletch")
G.done()
W.done()
finish([(4.2, 5.2, 2.6), (-5, 4, 2.4), (3.5, -5.5, 2.5), (6.2, 0.6, 1.8)])
