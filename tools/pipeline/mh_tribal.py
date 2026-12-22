"""The shaman's own gear for the MakeHuman body, in the style of the Plains nations: a fringed
buckskin war shirt with beaded strips and a bone breastplate, a beaded belt, fringed leggings with
a breechcloth, gauntlets with beaded cuffs, moccasins.

  blender -b --python tools/pipeline/mh_tribal.py -- <male dir (body.glb, shoes.glb, gear/)> <out_dir>

Made on the shells of mh_body.py (leather_coat, leather_legs, leather_hands, shoes): the strips and
fringes are laid on their surface and take its bone weights. Drawn by shaders/cloth.gdshaderinc:
kind 8 buckskin (UV.x >= 10: fringe, UV.x - 10 in strands, UV.y from root to tip), kind 7 beadwork
(UV in beads), kind 9 the breastplate (floor(UV.x) 0 bone, 1 thong, 2 the sheet drawn
instead of the pipes from further off), kind 0 the breechcloth.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import common  # noqa: E402

DIR, OUT = (Path(x) for x in common.args())
(OUT / "gear").mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(DIR / "body.glb"), bone_heuristic="BLENDER")
body = bpy.data.objects["Body"]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
J = {b.name: rig.matrix_world @ b.head_local for b in rig.data.bones}
WAIST, HEM, ANKLE = J["Spine"].z - 0.02, J["LeftUpperLeg"].z + 0.01, J["LeftFoot"].z
UP, DOWN, FRONT, BACK = Vector((0, 0, 1)), Vector((0, 0, -1)), Vector((0, -1, 0)), Vector((0, 1, 0))
BEAD = 0.0030                                  # (strips 14 beads wide: 4.2 cm)


def ss(lo, hi, x):
    t = min(max((x - lo) / (hi - lo), 0.0), 1.0)
    return t * t * (3 - 2 * t)


class Surface:
    """A finished shell: its mesh, bone weights and a tree to lay things on it."""

    def __init__(self, path):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(path), bone_heuristic="BLENDER")
        new = [o for o in bpy.data.objects if o not in before]
        ob = max((o for o in new if o.type == "MESH" and o.vertex_groups), key=lambda o: len(o.data.vertices))
        me = ob.data
        names = {g.index: g.name for g in ob.vertex_groups}
        self.co = [ob.matrix_world @ v.co for v in me.vertices]
        self.w = [{names[g.group]: g.weight for g in v.groups if g.weight > 1e-4} for v in me.vertices]
        self.faces = [tuple(p.vertices) for p in me.polygons]
        self.uv, self.col = [(0.0, 0.0)] * len(self.co), [(1, 1, 0.5, 0.5)] * len(self.co)
        ca = me.color_attributes[0].data if me.color_attributes else None
        for lp in me.loops:
            self.uv[lp.vertex_index] = tuple(me.uv_layers[0].data[lp.index].uv)
            if ca:
                self.col[lp.vertex_index] = tuple(ca[lp.index].color)
        self.tree = BVHTree.FromPolygons(self.co, self.faces)
        for o in new:
            bpy.data.objects.remove(o)

    def weights(self, i, p):
        """The face's weights at p, by nearness to its corners."""
        out, total = {}, 0.0
        for v in self.faces[i]:
            k = 1.0 / ((self.co[v] - p).length + 1e-4)
            total += k
            for n, x in self.w[v].items():
                out[n] = out.get(n, 0.0) + x * k
        return {n: x / total for n, x in out.items()}

    def ray(self, c, d):
        """The surface seen from outside along -d toward c: (point, outward normal, weights)."""
        d = d.normalized()
        p, n, i, _ = self.tree.ray_cast(c + d * 0.4, -d)
        if p is None:
            return self.near(c + d * 0.1)
        return p, (n if n.dot(d) > 0 else -n), self.weights(i, p)

    def near(self, q):
        p, n, i, _ = self.tree.find_nearest(q)
        return p, (n if n.dot(q - p) >= 0 else -n), self.weights(i, p)


class Piece:
    def __init__(self, name):
        self.name, self.v, self.f, self.uv, self.col, self.w = name, [], [], [], [], []

    def add(self, p, uv, w, col=(1, 1, 0.5, 0.5)):
        self.v.append(Vector(p))
        self.uv.append(uv)
        self.w.append(w)
        self.col.append(col)
        return len(self.v) - 1

    def shell(self, s):
        o = len(self.v)
        for p, uv, w, c in zip(s.co, s.uv, s.w, s.col):
            self.add(p, uv, w, c)
        self.f += [tuple(i + o for i in f) for f in s.faces]
        return self

    def grid(self, rows, close=False):
        """rows of [(p, uv, w, col?)...] joined into a sheet."""
        ids = [[self.add(*x) for x in r] for r in rows]
        for a, b in zip(ids, ids[1:]):
            for j in range(len(a) - 1):
                self.f.append((a[j], a[j + 1], b[j + 1], b[j]))
        return self

    def write(self):
        m = bpy.data.meshes.new(self.name)
        inv = body.matrix_world.inverted()
        m.from_pydata([inv @ p for p in self.v], [], self.f)
        uv = m.uv_layers.new(name="UVMap")
        for lp in m.loops:
            uv.data[lp.index].uv = self.uv[lp.vertex_index]
        at = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for c, x in zip(at.data, self.col):
            c.color = x
        m.color_attributes.active_color = at
        for p in m.polygons:
            p.use_smooth = True
        m.materials.append(bpy.data.materials.new(self.name))
        ob = body.copy()
        ob.data = m
        ob.name = self.name
        bpy.context.scene.collection.objects.link(ob)
        ob.vertex_groups.clear()
        for vg in body.vertex_groups:
            ob.vertex_groups.new(name=vg.name)
        for i, w in enumerate(self.w):
            for n, x in w.items():
                ob.vertex_groups[n].add([i], x, "REPLACE")
        common.export_glb([rig, ob], OUT / "gear" / f"{self.name}.glb", animations=False)
        print("TRIBAL", self.name, len(self.v), "verts", sum(len(f) - 2 for f in self.f), "tris")


def smooth(pts, n=3):
    a = np.array([tuple(p) for p in pts])
    for _ in range(n):
        a[1:-1] = (a[:-2] + 2 * a[1:-1] + a[2:]) / 4
    return [Vector(p) for p in a]


def strip(piece, surf, rays, width=14 * BEAD, lift=0.0035, uv=None, bow=0.0015):
    """A band laid on surf along `rays` [(centre, direction out)...]. uv(s m, x -1..1)."""
    hits = [surf.ray(c, d) for c, d in rays]
    mid = smooth([h[0] for h in hits])
    s, rows = 0.0, []
    for k, (p, (_, n, w)) in enumerate(zip(mid, hits)):
        if k:
            s += (p - mid[k - 1]).length
        along = (mid[min(k + 1, len(mid) - 1)] - mid[max(k - 1, 0)]).normalized()
        d = rays[k][1].normalized()
        side = along.cross(d).normalized()
        out = side.cross(along).normalized()
        row = []
        for x in (-1, -0.5, 0, 0.5, 1):
            q = p + side * (x * width / 2)
            h, hn, hw = surf.near(q + out * 0.01)
            # (on the surface, but never sunk under its own middle: folds and hollows bridged)
            z = max((h - p).dot(out), -0.35 * abs(x) * width / 2)
            row.append((q + out * (z + lift + bow * (1 - x * x)), uv(s, x) if uv else (s / BEAD, 7 + 6.99 * x), hw))
        rows.append(row)
    piece.grid(rows)


STRAND = 0.0085


def fringe(piece, roots, hang, length, segs=4, surf=None, at=0.0, droop=0.0, lift=0.004, strand=STRAND):
    """Fringe from roots [(point, normal, weights)...]: hang(k) its direction; surf: it lies on it
    (never under it); droop: how much further it turns down toward the tips. (V runs down here: the
    glTF export turns it over, the shader has 0 at the root.)"""
    pts = smooth([r[0] + r[1] * 0.001 for r in roots])
    s, cols = at, []
    for k, p in enumerate(pts):
        if k:
            s += (p - pts[k - 1]).length
        d, q, col = hang(k).normalized(), p.copy(), []
        for i in range(segs + 1):
            t = i / segs
            if i:
                q = q + (d + DOWN * droop * t).normalized() * (length / segs)
            r = q
            if surf is not None:
                h, hn, _ = surf.near(q + roots[k][1] * 0.03)
                r = q + roots[k][1] * max(0.0, (h - q).dot(roots[k][1]) + lift)
            col.append((r, (10 + s / strand, 0.999 - 0.998 * t), roots[k][2]))
        cols.append(col)
    piece.grid(cols)


def line(a, b, n):
    return [a.lerp(b, i / (n - 1)) for i in range(n)]


SIDES = (("Left", 1), ("Right", -1))
coat = Surface(DIR / "gear" / "leather_coat.glb")
legs = Surface(DIR / "gear" / "leather_legs.glb")
hands = Surface(DIR / "gear" / "leather_hands.glb")
shoes = Surface(DIR / "shoes.glb")

# --- the war shirt --------------------------------------------------------------------------------
shirt = Piece("shaman_shirt").shell(coat)
beads = Piece("shaman_shirt_beads")
for side, sg in SIDES:
    ua, la, ha = J[side + "UpperArm"], J[side + "LowerArm"], J[side + "Hand"]
    out = Vector((sg, 0, 0))
    # Down the arm: from the shoulder's top to the cuff.
    rays = []
    for k in range(6):
        a_ = math.radians(80 - 80 * k / 5)
        rays.append((ua + Vector((sg * (-0.055 + 0.055 * k / 5), 0, -0.05)), out * math.cos(a_) + UP * math.sin(a_)))
    arm = line(ua + DOWN * 0.05, la, 8)[1:] + line(la, ha.lerp(la, 0.36), 7)[1:]
    rays += [(c, out + UP * 0.12) for c in arm]
    strip(beads, coat, rays)
    # Over the shoulder, down the chest and the back.
    x = sg * 0.128
    rays = [(Vector((x, 0.03, z)), FRONT) for z in np.linspace(1.185, 1.43, 11)]
    rays += [(Vector((x, 0.03, 1.43)), FRONT * math.cos(a_) + UP * math.sin(a_)) for a_ in np.linspace(0, math.pi, 11)[1:-1]]
    rays += [(Vector((x, 0.03, z)), BACK) for z in np.linspace(1.43, 1.185, 11)]
    strip(beads, coat, rays)
    # Fringe down the back of the sleeve.
    od = (out * 0.35 + BACK * 0.93)                      # (backward: the shield is on the forearm's outer side)
    arm = line(ua + DOWN * 0.01, la, 9) + line(la, ha.lerp(la, 0.20), 8)[1:]
    roots = [coat.ray(c, od) for c in arm]
    fringe(shirt, roots, lambda k: od + DOWN * 0.55, 0.115, droop=0.45, strand=0.0125)
# A yoke of fringe across the back (the hero is seen from behind) and a short one on the chest.
for d, z0, dip, ln, half in ((BACK, 1.440, 0.055, 0.125, 0.175), (FRONT, 1.432, 0.0, 0.085, 0.175)):
    xs = np.linspace(-half, half, 27)
    roots = [coat.ray(Vector((x, 0.03, z0 - dip * (1 - abs(x) / half))), d) for x in xs]
    roots = [(p, d, w) for p, n, w in roots]
    fringe(shirt, roots, lambda k: DOWN, ln, segs=5, surf=coat)
# The hem.
roots = []
for k in range(65):
    a_ = 2 * math.pi * k / 64
    d = Vector((math.sin(a_), -math.cos(a_), 0))
    p, n, w = coat.ray(Vector((0, 0.035, HEM + 0.006)), d)
    # (the arms hang beside the hips: never on a sleeve)
    if abs(p.x) > 0.235 or any("Arm" in n_ and x_ > 0.2 for n_, x_ in w.items()):
        p, n, w = coat.near(Vector((0, 0.035, HEM + 0.006)) + d * 0.18)
    roots.append((p, d, w))
fringe(shirt, roots, lambda k: DOWN + roots[k][1] * 0.16, 0.085)
shirt.write()
beads.write()

# --- the beaded belt ------------------------------------------------------------------------------
belt = Piece("shaman_belt")
N = 96
tall = 14 * BEAD
ring = []
for k in range(N):
    a_ = 2 * math.pi * k / N
    d = Vector((math.sin(a_), -math.cos(a_), 0))
    r, w = 0.0, {}
    for z in np.linspace(WAIST - 0.012 - tall / 2, WAIST - 0.012 + tall / 2, 4):
        c = Vector((0, 0.035, z))
        p, _, w = coat.ray(c + d * -0.2, d) if False else coat.tree.ray_cast(c, d)[:3]
        if p is not None:
            i = coat.tree.ray_cast(c, d)[2]
            r, w = max(r, (p - c).length), coat.weights(i, p)
    ring.append([r, d, w])
rr = [x[0] for x in ring]
for _ in range(4):
    rr = [max(rr[j], (rr[j - 1] + rr[(j + 1) % N]) / 2) for j in range(N)]
wide = round(2 * math.pi * sum(rr) / N / BEAD / 28) * 28
rows = []
for z, off, v in ((-0.5, 0.003, 0.01), (-0.47, 0.0085, 0.01), (0.47, 0.0085, 13.99), (0.5, 0.003, 13.99)):
    rows.append([(Vector((0, 0.035, WAIST - 0.012 + z * tall)) + ring[j % N][1] * (rr[j % N] + off), (j / N * wide, v), ring[j % N][2])
                 for j in range(N + 1)])
belt.grid(rows)
belt.write()

# --- the breastplate of bone pipes ----------------------------------------------------------------
plate = Piece("shaman_breastplate")
ROWS, STEP, TOP = 21, 0.0132, 1.462
xs = np.linspace(-0.083, 0.083, 11)
Y = np.zeros((ROWS, len(xs)))
W = [[None] * len(xs) for _ in range(ROWS)]
for r in range(ROWS):
    for j, x in enumerate(xs):
        p, _, w = coat.ray(Vector((x, 0.03, TOP - STEP * r)), FRONT)
        Y[r, j], W[r][j] = p.y, w
for _ in range(12):                                      # (stiff: over the hollows, bent evenly)
    Y[:, 1:-1] = np.minimum(Y[:, 1:-1], (Y[:, :-2] + Y[:, 2:]) / 2)
    Y[1:-1] = np.minimum(Y[1:-1], (Y[:-2] + Y[2:]) / 2)


def pt(r, x, lift):
    r0 = min(max(r, 0), ROWS - 1)
    k = int(r0)
    k1 = min(k + 1, ROWS - 1)
    y = np.interp(x, xs, Y[k]) * (1 - r0 + k) + np.interp(x, xs, Y[k1]) * (r0 - k)
    return Vector((x, y - lift, TOP - STEP * r)), W[k][int(np.argmin(abs(xs - x)))]


for r in range(ROWS):
    for sg in (1, -1):
        a_, b_ = sg * 0.0065, sg * 0.0765
        rows = []
        for i in range(8):
            t = i / 7
            x = a_ + (b_ - a_) * t
            c, w = pt(r, x, 0.0095)
            rad = 0.0050 * (0.50 + 0.50 * ss(0, 0.22, t) * ss(1, 0.78, t))
            rows.append([(c + FRONT * (math.sin(q) * rad) + UP * (math.cos(q) * rad), (0.02 + 0.96 * t, r + 0.02 + 0.96 * j / 7), w)
                         for j, q in enumerate(np.linspace(0, 2 * math.pi, 8))])
        plate.grid(rows)
# From further off (the pipes a few pixels high, the gaps between them less: they flickered) the shader
# draws this sheet instead, the pipes painted on it.
for sg in (1, -1):
    plate.grid([[(pt(r, sg * (0.0065 + 0.07 * t), 0.0105)[0], (2.02 + 0.96 * t, r + 0.5), pt(r, sg * (0.0065 + 0.07 * t), 0)[1])
                 for t in np.linspace(0, 1, 8)[::-sg]] for r in np.linspace(-0.4, ROWS - 0.6, 2 * ROWS)])
for x0 in (-0.081, 0.0, 0.081):                          # the thongs they are strung on
    rows = []
    for r in np.linspace(-0.8, ROWS - 0.2, 24):
        rows.append([(pt(r, x0 + x * 0.0065, 0.0155 - 0.004 * abs(x))[0], (1.5 + 0.48 * x, r), pt(r, x0, 0)[1]) for x in (-1, 0, 1)])
    plate.grid(rows)
for sg in (1, -1):                                       # and hung from the shoulders
    rays = [(Vector((sg * (0.081 + 0.012 * t), 0.03, 1.455 + 0.06 * t)), FRONT * (1 - t) + UP * (0.2 + 1.2 * t)) for t in np.linspace(0, 1, 7)]
    strip(plate, coat, rays, width=0.012, lift=0.008, uv=lambda s, x: (1.5 + 0.48 * x, 100.45))
plate.write()

# --- leggings, their fringe and beads -------------------------------------------------------------
Piece("shaman_leggings").shell(legs).write()
fr, lb = Piece("shaman_leg_fringe"), Piece("shaman_leg_beads")
for side, sg in SIDES:
    ul, kn, an = J[side + "UpperLeg"], J[side + "LowerLeg"], J[side + "Foot"]
    out = Vector((sg, 0, 0))
    path = line(ul.lerp(kn, 0.10), kn, 13) + line(kn, an.lerp(kn, 0.22), 12)[1:]
    path = [p + BACK * 0.012 for p in path]
    strip(lb, legs, [(c, out + FRONT * 0.25) for c in path], lift=0.003)
    od = out * 0.86 + BACK * 0.5
    roots = [legs.ray(c, od) for c in path]
    fringe(fr, roots, lambda k: od + DOWN * 0.6, 0.090, droop=0.45, strand=0.0125)
fr.write()
lb.write()

# --- the breechcloth ------------------------------------------------------------------------------
flap = Piece("shaman_breechcloth")
ZT, ZB, HALF = HEM + 0.03, 0.615, 0.095
for d in (FRONT, BACK):
    zs = np.linspace(ZT, ZB, 17)
    y, rows = None, []
    for z in zs:
        hit = [legs.ray(Vector((x, 0.03, z)), d)[0].y for x in np.linspace(-HALF - 0.02, HALF + 0.02, 9)]
        far = min(hit) if d is FRONT else max(hit)
        if z > HEM - 0.002:                              # under the shirt's hem
            under = [coat.ray(Vector((x, 0.03, z + 0.004)), d)[0].y for x in np.linspace(-HALF, HALF, 9)]
            top = max(under) if d is FRONT else min(under)
            row_y = top - d.y * 0.012
            y = None
            far = row_y
        y = far if y is None else (min(y, far) if d is FRONT else max(y, far))
        row = []
        for x in np.linspace(-1, 1, 11):
            leg = 0.85 * ss(HEM + 0.01, HEM - 0.15, z)
            half = HALF * (0.86 + 0.14 * ss(ZT, ZB, z))
            mid = 0.5 + 0.5 * x * 0.8
            p = Vector((x * half, y + d.y * (0.001 + 0.011 * ss(HEM, HEM - 0.12, z) - 0.008 * x * x + 0.003 * math.sin(x * 7 + z * 9)), z))
            w = {"Hips": 1 - leg, "LeftUpperLeg": leg * mid, "RightUpperLeg": leg * (1 - mid)}
            edge = min((1 - abs(x)) * half, z - ZB) / 0.06
            row.append((p, (0.5 + p.x / 1.5, z / 1.5), w, (min(max(edge, 0), 1), 1, z / 2, 0.5 + x * half / 0.95)))
        rows.append(row)
    flap.grid(rows)
flap.write()

# --- the gauntlets --------------------------------------------------------------------------------
glove, cuff = Piece("shaman_gauntlets").shell(hands), Piece("shaman_cuffs")
CB = 0.0034
for side, sg in SIDES:
    el, wr = J[side + "LowerArm"], J[side + "Hand"]
    ax = (el - wr).normalized()
    o1 = Vector((sg, 0, 0))
    o1 = (o1 - ax * o1.dot(ax)).normalized()
    o2 = ax.cross(o1)
    M, base, n = 40, 0.045, 28 * CB
    prof = []
    for t in np.linspace(0, 1, 8):
        c = wr + ax * (base + n * t)
        r = []
        for j in range(M):
            q = 2 * math.pi * j / M
            d = o1 * math.cos(q) + o2 * math.sin(q)
            best = 0.03
            for s_ in (coat, hands):
                p = s_.tree.ray_cast(c, d, 0.09)[0]
                if p is not None:
                    best = max(best, (p - c).length)
            r.append(best)
        prof.append(r)
    R = np.array(prof)
    for _ in range(6):
        R = np.maximum(R, (np.roll(R, 1, 1) + np.roll(R, -1, 1)) / 2)
    R = np.maximum.accumulate(R, axis=0)
    rows = []
    wide = round(2 * math.pi * R.mean() / CB / 28) * 28
    for k, t in enumerate(np.linspace(0, 1, 8)):
        c = wr + ax * (base + n * t)
        w = {side + "LowerArm": 1.0} if t > 0.15 else {side + "LowerArm": 0.8, side + "Hand": 0.2}
        rows.append([(c + (o1 * math.cos(q) + o2 * math.sin(q)) * (R[k][j % M] + 0.0045 + 0.013 * t * t), (j / M * wide, 0.01 + 27.98 * t), w)
                     for j, q in enumerate(np.linspace(0, 2 * math.pi, M + 1))])
    cuff.grid(rows)
    # Its fringe, down the outer side toward the back.
    j0 = [j for j in range(M + 1) if (rows[4][j][0] - (wr + ax * (base + n * 0.55))).normalized().dot((o1 * 0.25 + BACK * 0.97).normalized()) > 0.985]
    j0 = j0[len(j0) // 2] if j0 else 0
    od = (rows[4][j0][0] - (wr + ax * (base + n * 0.55))).normalized()
    roots = [(rows[k][j0][0], od, {side + "LowerArm": 1.0}) for k in range(8)]
    fringe(glove, roots, lambda k: od + DOWN * 0.6, 0.085, droop=0.45, strand=0.0125)
glove.write()
cuff.write()

# --- the moccasins --------------------------------------------------------------------------------
moc, mb = Piece("shaman_moccasins").shell(shoes), Piece("shaman_moccasin_beads")
for side, sg in SIDES:
    f, toe = J[side + "Foot"], J[side + "Toes"]
    fwd = Vector((toe.x - f.x, toe.y - f.y, 0)).normalized()
    tip = toe + fwd * 0.045
    rays = []
    for t in np.linspace(0, 1, 13):
        c = Vector((tip.x, tip.y, 0.02)).lerp(Vector((f.x, f.y, 0.055)) + fwd * 0.035, t)
        rays.append((c, UP * (0.8 + 0.2 * t) + fwd * 0.5))
    strip(mb, shoes, rays, lift=0.003)
    # The cuff turned down round the ankle, and its fringe.
    ztop, rows, M = max(p.z for p in shoes.co), [], 36
    c0 = Vector((f.x, f.y, 0))
    pts = [p for p in shoes.co if p.x * sg > 0 and p.z > ztop - 0.02]
    c0 = sum(pts, Vector()) / len(pts)
    for i, (z, off) in enumerate(((ztop + 0.002, 0.002), (ztop + 0.002, 0.009), (ztop - 0.018, 0.0105), (ztop - 0.036, 0.012))):
        row = []
        for j in range(M + 1):
            q = 2 * math.pi * j / M
            d = Vector((math.cos(q), math.sin(q), 0))
            c = Vector((c0.x, c0.y, min(z, ztop - 0.003)))
            h = shoes.tree.ray_cast(c, d, 0.2)
            p = h[0] if h[0] is not None else c + d * 0.05
            row.append((Vector((p.x, p.y, z)) + d * off, (q * 0.05, 0.3 + z), {side + "LowerLeg": 0.6, side + "Foot": 0.4}))
        rows.append(row)
    moc.grid([list(reversed(r)) for r in rows])          # (its outside out)
    roots = [(r[0], (r[0] - Vector((c0.x, c0.y, r[0].z))).normalized(), r[2]) for r in rows[-1]]
    fringe(moc, roots, lambda k: DOWN + roots[k][1] * 0.35, 0.035, segs=2)
moc.write()
mb.write()
