"""The rogue's Shadow Cowl for the MakeHuman body: gear/rogue_head (the cowl) and gear/rogue_veil
(the mask in it,
over nose and mouth, the eyes free).

  blender -b --python tools/pipeline/mh_cowl.py -- <male dir (body.glb, gear/)> <out_dir>

Close on the head (half a centimetre off it: at twice that, hanging straight down from the
temples, it looked too wide), smooth over it (the ears aren't drawn under it: shaders/mh_skin
"hooded"), a soft point at the back of the crown, the rim standing a little over the brow; loose
round the neck, and a collar with a wavy hem over the shoulders. (It was the body's own skin blown
up by 2 to 5 cm, which stood round the head like a balloon and, closer, showed its ears.)
Drawn as leather (shaders/cloth.gdshaderinc kind 1): its seams fall down the front and the back.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

from mh_piece import DIR, DOWN, FRONT, J, UP, Piece, Surface, ss  # noqa: E402

skin = Surface(DIR / "body.glb")
tops = [Surface(DIR / "gear" / f"{n}.glb") for n in ("leather_chest", "leather_coat", "shaman_shirt")]
head = [p for p, w in zip(skin.co, skin.w) if w.get("Head", 0) > 0.5]
NECK_Z = J["Neck"].z
TOP = max(p.z for p in head)
CHIN = min(p.z for p in head if p.y < J["Head"].y - 0.08)
EYE = CHIN + 0.52 * (TOP - CHIN)
# (What of the head is drawn under it: without the ears, COLOR.r there, up to where that fades out
# between two corners.)
ear = [c[0] > 0.5 and c[1] < 0.5 for c in skin.col]
bm = bmesh.new()
for i, (p, w) in enumerate(zip(skin.co, skin.w)):
    if w.get("Head", 0) > 0.5 and not ear[i]:
        bm.verts.new(p)
for f in skin.faces:
    for i, j in zip(f, f[1:] + f[:1]):
        if ear[i] != ear[j]:
            bm.verts.new((skin.co[i] + skin.co[j]) / 2)
bmesh.ops.convex_hull(bm, input=bm.verts)
bm.normal_update()
hull = BVHTree.FromBMesh(bm)
CY = (min(p.y for p in head) + max(p.y for p in head)) / 2
print("COWL chin %.3f eye %.3f top %.3f neck %.3f  middle %.3f" % (CHIN, EYE, TOP, NECK_Z, CY))

OFF = 0.0045                                     # off the head
BROW, FOOT = EYE + 0.030, CHIN - 0.010           # the opening's top and bottom
HALF = 0.72                                      # and its half width (radians round the head)
N = 96


def opening(z):
    """The opening's half angle at height z: a rounded arch, a little narrower at the chin."""
    if not FOOT < z < BROW:
        return 0.0
    q = (z - FOOT) / (BROW - FOOT)
    return HALF * (0.80 + 0.20 * ss(0, 0.6, q)) * (1 - abs(2 * q - 1) ** 2.6) ** 0.5


def flat(a):
    return Vector((math.sin(a), -math.cos(a), 0))


def hull_r(c, d):
    """The head's own reach from c along d."""
    p = hull.ray_cast(c + d * 0.5, -d)[0]
    return (p - c).length if p is not None else 0.0


def neck_r(c, a):
    """The body's reach (from outside: inside there is the mouth's cavity)."""
    p = skin.tree.ray_cast(c + flat(a) * 0.20, -flat(a), 0.20)[0]
    return (p - c).length if p is not None else 0.055


CC = Vector((0, 0.045, 1.42))


def shoulder(a, e):
    """Over whatever is worn on the shoulders: from inside the chest at angle a, elevation e."""
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    r = 0.0
    for s in tops + [skin]:
        at = 0.0
        while True:
            h = s.tree.ray_cast(CC + d * at, d, 0.30 - at)
            if h[0] is None:
                break
            at += h[3] + 1e-4
            r = max(r, at)
    return CC + d * (r + 0.007)


# --- the rows, from the crown down: (kind, value).
rows = [("dome", math.radians(e)) for e in np.linspace(88, 8, 15)]
mid, h = (BROW + FOOT) / 2, (BROW - FOOT) / 2
rows += [("head", mid + h * math.cos(q)) for q in np.linspace(0, math.pi, 25)]
rows += [("neck", z) for z in np.linspace(FOOT - 0.008, NECK_Z + 0.004, 6)]
rows += [("cape", t) for t in np.linspace(0, 1, 11)]
H = Vector((0, CY, BROW))


def end_of(a):
    """The collar's hem (elevation): lower in front and behind, waving."""
    f = abs(((a + math.pi) % (2 * math.pi)) - math.pi)
    return math.radians(35 - 22 * abs(math.cos(f)) ** 1.5 + 2.2 * math.cos(f * 8))


P = np.zeros((len(rows), N + 1, 3))
A = np.zeros((len(rows), N + 1))
last = {}                                        # (how far out the cloth is, by angle, on its way down)


FALL = 0.75


def hang(a, z, r):
    """It hangs: from where it was further up it comes in by at most FALL m a metre (drawn in
    under the cheekbones to the jaw)."""
    k = round((a % (2 * math.pi)) / (2 * math.pi) * 180) % 180
    z0, r0 = last.get(k, (z, 0.0))
    r = max(r, r0 - FALL * (z0 - z))
    last[k] = (z, r)
    return r


for i, (kind, v) in enumerate(rows):
    go = opening(v) if kind == "head" else 0.0
    for j in range(N + 1):
        # (the columns closer together at the rim)
        s = j / N
        s = s - 0.10 * math.sin(2 * math.pi * s) / (2 * math.pi) * 4 * 0.5
        a = go + (2 * math.pi - 2 * go) * s
        A[i, j] = a
        back = 0.5 - 0.5 * math.cos(a)                       # 0 in front .. 1 behind
        if kind == "dome":
            d = flat(a) * math.cos(v) + UP * math.sin(v)
            up = math.sin(v)
            r = hull_r(H, d) + OFF + 0.006 * up
            p = H + d * r
            # The point: drawn up and back behind the crown's middle.
            k = max(0.0, up) ** 6
            p += Vector((0, 0.020, 0.016)) * k + Vector((0, 0.010, 0)) * back * up
        elif kind == "head":
            c = Vector((0, CY, v))
            # (under the ears the skin itself, not the hull: that runs straight from ear to jaw)
            low = ss(EYE - 0.055, EYE - 0.085, v)
            r = hang(a, v, hull_r(c, flat(a)) * (1 - low) + max(neck_r(c, a), hull_r(c, flat(a)) - 0.012) * low)
            if math.cos(a) < -0.55:                  # (behind the ears: never under the nape's skin, which the hull leaves out)
                r = max(r, hang(a, v, neck_r(c, a) + 0.004))
            low = ss(CHIN + 0.075, FOOT, v)
            p = c + flat(a) * (r + OFF + 0.006 * low * back)
        elif kind == "neck":
            t = (FOOT - v) / (FOOT - NECK_Z)
            c = Vector((0, CY, v))
            top = c + flat(a) * (hang(a, v, max(neck_r(c, a) + 0.006, hull_r(Vector((0, CY, CHIN + 0.012)), flat(a)) - 0.012 - FALL * (CHIN - v))) + OFF + 0.006 * back)
            c = Vector((0, 0.03, NECK_Z))
            low = c + flat(a) * (neck_r(c, a) + 0.017)
            p = top.lerp(low, ss(0.3, 1, t) * 0.5)
            p.z = v
            p += flat(a) * 0.0035 * math.sin(a * 7 + 1.0 + t * 2.5) * ss(0, 0.5, t)      # (slack)
        else:
            e = math.radians(47) + (end_of(a) - math.radians(47)) * v
            p = shoulder(a, e) + flat(a) * 0.003 * math.sin(a * 7 + 3.5) * v * (1 - v) * 4
        P[i, j] = p
kinds = [k for k, _ in rows]
n0 = kinds.index("neck")
# The folds from the neck to the shoulders eased; the collar free of hollows.
for _ in range(14):
    Q = P.copy()
    Q[n0 + 1:-1] = (P[n0:-2] + 2 * P[n0 + 1:-1] + P[n0 + 2:]) / 4
    w = np.ones(len(rows))
    w[kinds.index("cape") + 5:] = 0.15
    P[n0 + 1:-1] += (Q - P)[n0 + 1:-1] * w[n0 + 1:-1, None, None]
for _ in range(3):
    P[:, 1:-1] = (P[:, :-2] + 2 * P[:, 1:-1] + P[:, 2:]) / 4
# (never under what is worn there)
for i in range(kinds.index("cape") + 3, len(rows)):
    for j in range(N + 1):
        q = Vector(P[i, j]) - CC
        d = q.normalized()
        a, e = math.atan2(d.x, -d.y), math.asin(d.z)
        m = (shoulder(a, e) - CC).length
        if q.length < m:
            P[i, j] = CC + d * m
for i in range(n0 - 6, len(rows)):
    for j in range(N + 1):
        p = Vector(P[i, j])
        for t in tops + [skin]:
            h_, n_, _, d_ = t.tree.find_nearest(p)
            if d_ < 0.05 and (p - h_).dot(n_) < 0.007 and (kinds[i] != "head" or t is skin):
                p += n_ * (0.007 - (p - h_).dot(n_))
        P[i, j] = p
# The seam in front, where it is closed: both ends on one point.
for i, (kind, v) in enumerate(rows):
    if kind != "head" or opening(v) == 0.0:
        m = (P[i, 0] + P[i, -1]) / 2
        P[i, 0] = P[i, -1] = m
# The rim: standing forward over the brow and down the cheeks, less at the chin.
rim = np.array([Vector(P[i, 0]) for i, k in enumerate(kinds) if k == "head"])
for i in range(len(rows)):
    for j in range(N + 1):
        p = P[i, j]
        near = np.min(np.linalg.norm(rim * (1 if p[0] >= 0 else 1) * np.array((np.sign(rim[:, 0]) * np.sign(p[0]) if p[0] else np.ones(len(rim)),
                                                                              np.ones(len(rim)), np.ones(len(rim)))).T - p, axis=1))
        g = math.exp(-(near / 0.030) ** 2) * ss(FOOT + 0.005, FOOT + 0.06, p[2])
        P[i, j] = p + np.array((0, -0.020, -0.004)) * g

out = Piece("rogue_head")
hem = len(rows) - 1


def weights(p):
    _, _, w = skin.near(p)
    # The head's above, the skin's own from under the ears down (with the head's to the chin it stood
    # off the nape when the head tilted back in the run, the neck bare between it and the collar).
    t = ss(EYE - 0.02, CHIN + 0.02, p.z)
    r = {n: x * t for n, x in w.items()}
    r["Head"] = r.get("Head", 0.0) + 1 - t
    return r


def row_of(i, inner=0.0):
    r = []
    for j in range(N + 1):
        p = Vector(P[i, j])
        a = A[i, j]
        rimd = min(np.linalg.norm(rim - P[i, j], axis=1).min(), np.linalg.norm(rim * (-1, 1, 1) - P[i, j], axis=1).min())
        d = min(rimd, (Vector(P[hem, j]) - p).length) / 0.06
        shut = 0.8 if kinds[i] == "neck" else 1.0
        r.append((p, (a / math.pi * 0.2, (p.z - 1.52) / 2.0 + 1 / 7), weights(p), (min(d, 1.0), shut, p.z / 2, 0.5)))
    return r


all_rows = [row_of(i) for i in range(len(rows))]
out.grid(all_rows)
# The rim turned in, so it has a thickness.
for side in (0, -1):
    fold = []
    for i, k in enumerate(kinds):
        if k != "head":
            continue
        p, uv, w, c = all_rows[i][side]
        back = Vector((0, CY, p.z)) - p
        back.z = 0
        q = p + back.normalized() * 0.006 + Vector((0, 0.004, 0))
        s = p + back.normalized() * 0.011 + Vector((0, 0.022, 0))
        fold.append([(p, uv, w, c), (q, uv, w, (0.0, 0.6, c[2], 0.5)), (s, uv, w, (0.0, 0.3, c[2], 0.5))])
    out.grid(fold if side else [list(reversed(f)) for f in fold])
# (its hem turned under)
out.grid([all_rows[hem], [(p + DOWN * 0.004 + (CC - p).normalized() * 0.006, uv, w, (0.0, 0.5, c[2], 0.5)) for p, uv, w, c in all_rows[hem]]])
# Its faces outward: the crown's first face tells.
a, b, c, d = (out.v[i] for i in out.f[N * 6 + N // 2])
if (c - a).cross(d - b).dot((a + c) / 2 - H) < 0:
    out.f = [tuple(reversed(f)) for f in out.f]
out.write()

# --- the mask: a cloth drawn tight over nose, cheeks and chin, wider than the opening; its top edge
# over the bridge of the nose, a little lower on the cheeks.
veil = Piece("rogue_veil")
NR, NC, SPAN = 26, 49, HALF + 0.30
AN = np.linspace(-SPAN, SPAN, NC)


def top_of(a):
    return EYE - 0.013 - 0.010 * ss(0.05, 0.40, abs(a))


Z = np.array([[top_of(a) + (FOOT - 0.004 - top_of(a)) * i / (NR - 1) for a in AN] for i in range(NR)])
R = np.zeros((NR, NC))
for i in range(NR):
    for j, a in enumerate(AN):
        c = Vector((0, CY, max(Z[i, j], CHIN + 0.006)))
        R[i, j] = neck_r(c, a)
FACE = R.copy()
for _ in range(10):                                            # (bridging the hollows beside the nose and the mouth)
    m = R.copy()
    m[:, 1:-1] = (R[:, :-2] + R[:, 2:]) / 2
    m[1:-1] = (m[1:-1] + (R[:-2] + R[2:]) / 2) / 2
    R = np.maximum(FACE, m * 0.8 + R * 0.2)
g = []
for i in range(-1, NR):
    row = []
    for j, a in enumerate(AN):
        k = max(i, 0)
        # (its first row turned in at the top: an edge with a thickness)
        p = Vector((0, CY, Z[k, j] - (0.001 if i < 0 else 0))) + flat(a) * (R[k, j] + (0.0005 if i < 0 else 0.004))
        row.append((p, (a * 0.08, p.z / 1.5), {"Head": 1.0}, (min((Z[0, j] - p.z) / 0.06, 1.0), 1.0, p.z / 2, 0.5)))
    g.append(row)
veil.grid(g)
veil.write()
