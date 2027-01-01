"""What the creatures on MakeHuman's body wear and grow (mh_kinds.py, mh_body.py goblin|troll|yeti|corpse|brute):
fur in layers, manes, fangs, tusks, claws, hides, belts, wraps, bones, ice.

  blender -b --python tools/pipeline/mh_creature_gear.py -- <dir> <goblin|troll|yeti|corpse|brute>

<dir> has the body.glb and joints.json mh_body.py wrote; the pieces go beside them (skinned like
the body). The name's first word tells the game what a piece is made of (Humanoid.mh_kind,
shaders/cloth.gdshaderinc): fur and hair in layers, horn (fangs, claws, bone; UV.y 0 the root, 1
the tip), ice, hide (its edges ragged: COLOR.r runs out there), wrap and rag cloth, belt leather.
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import common  # noqa: E402
import mh_kinds  # noqa: E402

DIR, KIND = Path(common.args()[0]), common.args()[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(DIR / "body.glb"), bone_heuristic="BLENDER")
body = bpy.data.objects["Body"]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
INFO = json.loads((DIR / "joints.json").read_text())
MARKS = INFO["marks"]
J = {k: np.array(v) for k, v in INFO["joints"].items()}
HS = MARKS["scale"]
rng = np.random.default_rng(11)

# --- the body's skin, welded (the glb splits it along the UV seams) ---------------------------------
me = body.data
skin_mat = next(i for i, m in enumerate(me.materials) if m.name.startswith("skin"))
names = {g.index: g.name for g in body.vertex_groups}
key, P, W, idx = {}, [], [], {}
for poly in me.polygons:
    if poly.material_index != skin_mat:
        continue
    for vi in poly.vertices:
        if vi in idx:
            continue
        co = body.matrix_world @ me.vertices[vi].co
        k = tuple(round(c, 5) for c in co)
        if k not in key:
            key[k] = len(P)
            P.append(tuple(co))
            W.append({names[g.group]: g.weight for g in me.vertices[vi].groups if g.weight > 1e-3})
        idx[vi] = key[k]
P = np.array(P)
F = []
for poly in me.polygons:
    if poly.material_index == skin_mat:
        f = [idx[v] for v in poly.vertices]
        if len(set(f)) == len(f):
            F += [(f[0], f[i], f[i + 1]) for i in range(1, len(f) - 1)]
F = np.array(F)
NBR = [set() for _ in P]
for a, b, c in F:
    NBR[a] |= {b, c}
    NBR[b] |= {a, c}
    NBR[c] |= {a, b}
NBR = [np.array(sorted(s)) for s in NBR]


def normals(pts):
    n = np.zeros_like(pts)
    fn = np.cross(pts[F[:, 1]] - pts[F[:, 0]], pts[F[:, 2]] - pts[F[:, 0]])
    for k in range(3):
        np.add.at(n, F[:, k], fn)
    return n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)


def smooth(a, n, k=1.0):
    for _ in range(n):
        a = a * (1 - k) + k * np.array([(a[i] + a[nb].sum(0)) / (1 + len(nb)) for i, nb in enumerate(NBR)])
    return a


N = normals(P)
NS = smooth(N, 6)
NS /= np.linalg.norm(NS, axis=1)[:, None]
DOM = [max(w, key=w.get) if w else "Hips" for w in W]
ARMS = ("LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand")
in_arm = np.array([d in ARMS for d in DOM])
is_head = np.array([d == "Head" for d in DOM])
trunk_faces = [tuple(f) for f in F if not in_arm[f].any() and not is_head[f].any()]
TREE = BVHTree.FromPolygons([tuple(p) for p in P], trunk_faces)
ALL = BVHTree.FromPolygons([tuple(p) for p in P], [tuple(f) for f in F])


def ss(lo, hi, x):
    t = np.clip((np.asarray(x, dtype=float) - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def hsh(q):
    h = np.sin(q[..., 0] * 127.1 + q[..., 1] * 311.7 + q[..., 2] * 74.7) * 43758.5453
    return (h - np.floor(h)) * 2 - 1


def noise(p, size):
    p = np.asarray(p, dtype=float) / size
    i = np.floor(p)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for d in np.ndindex(2, 2, 2):
        w = np.prod(np.where(np.array(d), f, 1 - f), axis=-1)
        out = out + hsh(i + np.array(d)) * w
    return out


def blend(ws, ks):
    out, total = {}, sum(ks) + 1e-9
    for w, k in zip(ws, ks):
        for n, x in w.items():
            out[n] = out.get(n, 0.0) + x * k / total
    return {n: x for n, x in out.items() if x > 1e-3}


class Piece:
    def __init__(self, name):
        self.name, self.v, self.f, self.uv, self.col, self.w = name, [], [], [], [], []

    def add(self, p, uv, w, col=(1, 1, 0.5, 0.5)):
        self.v.append(tuple(p))
        self.uv.append(uv)
        self.w.append(w)
        self.col.append(col)
        return len(self.v) - 1

    def tube(self, pts, radii, w, around=7, v0=0.0, v1=1.0, col=(1, 1, 0.5, 0.5), flat=1.0, up=None, tip=True):
        """A tapering tube along pts (w: weights, or one per point); flat < 1: flattened (`up` its thin way)."""
        pts = [np.array(p, dtype=float) for p in pts]
        ids = []
        ref = np.array(up if up is not None else (0.13, 0.21, 0.97))
        for i, p in enumerate(pts):
            t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
            t /= np.linalg.norm(t) + 1e-9
            a = np.cross(t, ref)
            a = a / np.linalg.norm(a) if np.linalg.norm(a) > 1e-3 else np.array((1.0, 0, 0))
            b = np.cross(t, a)
            v = v0 + (v1 - v0) * i / (len(pts) - 1)
            wi = w[i] if isinstance(w, list) else w
            ids.append([self.add(p + (a * math.cos(2 * math.pi * j / around) + b * math.sin(2 * math.pi * j / around) * flat) * radii[i], (j / around, v), wi, col) for j in range(around + 1)])
        for r0, r1 in zip(ids, ids[1:]):
            for j in range(around):
                self.f.append((r0[j], r1[j], r1[j + 1], r0[j + 1]))
        if tip:
            for r, at, s in ((ids[-1], pts[-1], 1), (ids[0], pts[0], -1)):
                c = self.add(at, (0.5, v1 if s > 0 else v0), w[-1 if s > 0 else 0] if isinstance(w, list) else w, col)
                self.f += [(r[j], c, r[j + 1]) if s > 0 else (r[j + 1], c, r[j]) for j in range(around)]
        return self

    def grid(self, rows, close=True):
        ids = [[self.add(*x) for x in r] for r in rows]
        for a, b in zip(ids, ids[1:]):
            for j in range(len(a) - (0 if close else 1)):
                k = (j + 1) % len(a)
                self.f.append((a[j], b[j], b[k], a[k]))
        return self

    def write(self, two=False):
        if not self.f:
            return
        m = bpy.data.meshes.new(self.name)
        inv = body.matrix_world.inverted()
        m.from_pydata([inv @ Vector(p) for p in self.v], [], self.f)
        layers = [m.uv_layers.new(name=n) for n in (("UVMap", "UV2") if two else ("UVMap",))]
        for lp in m.loops:
            for u in layers:
                u.data[lp.index].uv = self.uv[lp.vertex_index]
        m.uv_layers.active_index = 0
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
        common.export_glb([rig, ob], DIR / f"{self.name}.glb", animations=False)
        print("PIECE", self.name, len(self.v), "verts", sum(len(f) - 2 for f in self.f), "tris")
        bpy.data.objects.remove(ob)


# --- fur --------------------------------------------------------------------------------------------
def limb(a, b):
    a, b = J[a], J[b]
    return a, (b - a) / np.linalg.norm(b - a), float(np.linalg.norm(b - a))


REGION = {"Head": 0, "Neck": 1, "LeftUpperArm": 2, "LeftLowerArm": 3, "LeftHand": 3, "RightUpperArm": 4, "RightLowerArm": 5, "RightHand": 5,
          "LeftUpperLeg": 6, "LeftLowerLeg": 7, "LeftFoot": 7, "LeftToes": 7, "RightUpperLeg": 8, "RightLowerLeg": 9, "RightFoot": 9, "RightToes": 9}
AXES = [(J["Head"] + np.array((0, 0, 0.06 * HS)), np.array((0.0, 1.0, 0.0)), 0.10 * HS), (J["Neck"], np.array((0.0, 0.0, -1.0)), 0.09)]
for s in ("Left", "Right"):
    AXES += [(*limb(s + "UpperArm", s + "LowerArm")[:2], 0.06), (*limb(s + "LowerArm", s + "Hand")[:2], 0.05)]
for s in ("Left", "Right"):
    AXES += [(*limb(s + "UpperLeg", s + "LowerLeg")[:2], 0.09), (*limb(s + "LowerLeg", s + "Foot")[:2], 0.06)]
AXES.append(((J["Hips"] + J["Chest"]) / 2, np.array((0.0, 0.0, -1.0)), 0.18))


def fur(name, dens, length, flow, layers=9, thin=0.7, tile=0.075, off=0.0, lift=0.45, sag=0.35, base=None, part=None):
    """A coat over the skin (or over `base`, points as many as the skin's) where dens > 0: dens and
    length arrays by vertex, flow(points, normals) -> the hairs' way along the body. Each layer is
    the skin once more, further out along the hairs, which sag with their length. The strands'
    pattern goes round each limb (seams only where limbs meet, lost in the fur)."""
    B = P if base is None else base
    way = flow(P, NS)
    way = way - NS * (way * NS).sum(1)[:, None]
    way /= np.linalg.norm(way, axis=1)[:, None] + 1e-9
    way = smooth(way, 3)
    way -= NS * (way * NS).sum(1)[:, None]
    way /= np.linalg.norm(way, axis=1)[:, None] + 1e-9
    tuft = noise(P, 0.035) * 0.5 + noise(P, 0.012) * 0.5
    L = length * (0.35 + 0.65 * np.clip(dens, 0, 1)) * (1 + 0.28 * tuft)
    use = [f for f in F if dens[f].max() > 0.03]
    pc = Piece(name)
    verts = {}
    tris = []
    for f in use:
        rs = [REGION.get(DOM[i], 10) for i in f]
        r = max(set(rs), key=rs.count)
        c, ax, R = AXES[r]
        ref = np.cross(ax, (1.0, 0, 0))
        if np.linalg.norm(ref) < 0.2:
            ref = np.cross(ax, (0, 1.0, 0))
        ref /= np.linalg.norm(ref)
        oth = np.cross(ax, ref)
        per = max(1, round(2 * math.pi * R / tile))          # (whole tiles round the limb: no seam)
        q = P[f] - c
        an = np.arctan2(q @ oth, q @ ref) / (2 * math.pi)
        an = an - np.round(an - an[0])                       # (the triangle on one side of the wrap)
        wrap = int(math.floor(an.min()))
        ids = []
        for i, a_, t_ in zip(f, an, q @ ax):
            k = (int(i), r, round(float(a_ - wrap), 4))
            if k not in verts:
                verts[k] = (int(i), ((a_ - wrap) * per, t_ / (tile * 2.6) + 7.0))
            ids.append(k)
        tris.append(ids)
    order = {k: n for n, k in enumerate(verts)}
    for h_ in range(layers - 1, -1, -1):
        h = h_ / (layers - 1)
        o = len(pc.v)
        for k in verts:
            i, uv = verts[k]
            p = B[i] + NS[i] * (off + 0.001 + L[i] * lift * h ** 0.8) + way[i] * (L[i] * 0.8 * h ** 1.4)
            p = p + np.array((0, 0, -1.0)) * (L[i] * sag * h ** 2.2)
            if p[2] < 0.004:
                p[2] = 0.004
            pc.add(p, uv, W[i], (float(np.clip(dens[i], 0, 1)), 0.6 + 0.4 * min(1.0, N[i][2] + 1.0), h, thin))
        # (Where it is short no stack of layers.)
        pc.f += [tuple(o + order[k] for k in t) for t in tris if h_ < 2 or max(L[k[0]] for k in t) > 0.006]
    if part:
        part(pc, layers)
    pc.write(two=True)


def ridge(name, pts, nrms, ws, height, wide, layers, lean, tile=0.075, thin=0.75):
    """A mane: layers of locks standing along a line over the body (pts, their outward way)."""
    pc = Piece(name)
    n = len(pts)
    run = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])])])
    for h_ in range(layers - 1, -1, -1):
        h = h_ / (layers - 1)
        rows = []
        for i in range(n):
            t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
            t = t / np.linalg.norm(t)
            side = np.cross(nrms[i], t)
            side /= np.linalg.norm(side)
            e = math.sin(math.pi * min(1.0, (i + 0.7) / (n * 0.45))) if i < n * 0.22 else (1.0 if i < n * 0.75 else math.cos((i - n * 0.75) / (n * 0.25) * 1.35))
            row = []
            m = 9
            for j in range(m):
                u = 2 * j / (m - 1) - 1
                hgt = height[i] * h ** 0.9 * (1 - 0.35 * u * u) * (1 + 0.22 * float(noise(np.array((i * 0.9, j * 0.8, 3.0)), 1.0)))
                p = pts[i] + side * (u * wide[i] * (1 - 0.45 * h)) + nrms[i] * (hgt - 0.004 - 0.3 * u * u * wide[i]) + t * (hgt * lean * h)
                row.append((p, (u * wide[i] / tile + 3.0, run[i] / (tile * 2.0) + 3.0), ws[i], (float(max(0.0, e * (1 - 0.65 * abs(u) ** 3))), 0.95, h, thin)))
            rows.append(row)
        pc.grid(rows, close=False)
    pc.write(two=True)


# --- hides, belts, skirts ----------------------------------------------------------------------------
def ring(z, off, n=56, cy=None, tilt=0.0, soft=3):
    """The trunk's outline at height z (front lower by tilt), off m out: [(point, weights, angle)]."""
    if cy is None:
        near = P[(np.abs(P[:, 2] - z) < 0.03) & ~in_arm]
        cy = (near[:, 1].min() + near[:, 1].max()) / 2
    out, rad, ws = [], [], []
    for j in range(n):
        a = 2 * math.pi * j / n
        d = Vector((math.sin(a), -math.cos(a), 0))
        zz = z - tilt * math.cos(a)
        hit, _, fi, _ = TREE.ray_cast(Vector((0, cy, zz)) + d * 0.9, -d, 0.9)
        if hit is None:
            rad.append(0.0)
            ws.append({"Hips": 1.0})
        else:
            rad.append((hit - Vector((0, cy, zz))).length)
            f = trunk_faces[fi]
            ws.append(blend([W[i] for i in f], [1 / (np.linalg.norm(P[i] - np.array(hit)) + 1e-3) for i in f]))
    rad = np.array(rad)
    for _ in range(soft):
        rad = np.maximum(rad, (np.roll(rad, 1) + np.roll(rad, -1)) / 2)
    for j in range(n):
        a = 2 * math.pi * j / n
        out.append((np.array((math.sin(a) * (rad[j] + off), cy - math.cos(a) * (rad[j] + off), z - tilt * math.cos(a))), ws[j], a, rad[j]))
    return out, cy


def girdle(name, z, h, off, tilt=0.03, thick=0.007, pc=None, write=True):
    """A belt round the waist: a band with a rounded edge."""
    pc = pc or Piece(name)
    rows = []
    for dz, o in ((-0.5, -0.004), (-0.5, thick), (-0.2, thick * 1.35), (0.2, thick * 1.35), (0.5, thick), (0.5, -0.004)):
        r, _ = ring(z + dz * h, off + o, tilt=tilt)
        rows.append([(p, (a / 2.6, (dz + 0.5) * h / 1.5), w, (0.35, 1.0, z / 2, a / (2 * math.pi))) for p, w, a, _ in r])
    pc.grid(rows[::-1])
    if write:
        pc.write()
    return pc


def flaps(name, top, bottom, off, flare, open_=0.0, ragged=0.05, tilt=0.03, n=64, rows=14, second=False):
    """A loincloth of hide all round, slit at the sides (open_: the slits' half width at the hem,
    radians), its hem ragged; hangs from the hips, follows the thighs."""
    pc = Piece(name)
    prev, cy = None, None
    grid = []
    for k in range(rows + 1):
        t = k / rows
        z = top + (bottom - top) * t
        r, cy = ring(max(z, J["LeftLowerLeg"][2] + 0.03), 0.0, n=n, cy=cy, tilt=tilt * (1 - t), soft=12)
        rad = np.array([x[3] for x in r])
        rad = np.maximum(rad, prev) if prev is not None else rad
        prev = rad
        row = []
        for j in range(n):
            a = 2 * math.pi * j / n
            fold = 0.007 * t * math.sin(a * 9 + 1.3) + 0.005 * t * math.sin(a * 17)
            rr = rad[j] + off + flare * t * t + fold
            long_ = 1 + ragged * (math.sin(a * 3 + 0.7) + 0.6 * math.sin(a * 7 + 2) + 0.4 * math.sin(a * 13)) * t
            p = np.array((math.sin(a) * rr, cy - math.cos(a) * rr, top + (bottom - top) * t * long_ - tilt * (1 - t) * math.cos(a)))
            side = "Left" if p[0] > 0 else "Right"
            other = "Right" if side == "Left" else "Left"
            leg = 0.68 * min(1.0, t * 1.9)
            mid = min(abs(p[0]) / 0.09, 1.0)
            w = {"Hips": 1 - leg, side + "UpperLeg": leg * (0.5 + 0.5 * mid)}
            if mid < 1:
                w[other + "UpperLeg"] = leg * 0.5 * (1 - mid)
            slit = abs(abs(math.atan2(math.sin(a), math.cos(a))) - math.pi / 2)          # radians from the side
            e = min((1 - t) * abs(bottom - top) / 0.06, 1.0) if not second else 1.0
            e = min(e, (slit - open_ * t) / 0.18) if open_ > 0 else e
            row.append((p, (a * 0.12, t * abs(bottom - top) / 1.5), w, (float(np.clip(e, 0, 1)), 1.0, p[2] / 2, a / (2 * math.pi))))
        grid.append(row)
    pc.grid(grid[::-1])
    pc.write()


def hide(name, dens, off, thick=None):
    """A hide lying on the skin where dens > 0, its edge ragged (the shader's, from COLOR.r)."""
    pc = Piece(name)
    o = off if thick is None else off + thick
    ids = {}
    B = smooth(P + NS * np.reshape(o, (-1, 1)), 3)
    B = B + NS * np.maximum(0.004 - ((B - P) * NS).sum(1), 0)[:, None]
    for f in F:
        if dens[f].max() <= 0.02:
            continue
        for i in f:
            if i not in ids:
                p = P[i]
                ids[i] = pc.add(B[i], ((abs(math.atan2(p[0], -p[1])) if KIND in ("corpse", "brute") else math.atan2(p[0], -p[1])) * 0.14 + (0.3 if in_arm[i] else 0), p[2] / 1.5), W[i], (float(np.clip(dens[i], 0, 1)), 0.7 + 0.3 * min(1.0, N[i][2] + 1), p[2] / 2, 0.5))
        pc.f.append(tuple(ids[i] for i in f))
    pc.write()
    return B


def bands(name, limbs, off, turns, wide, seed=0):
    """Strips wound round forearms or shins: slanting bands, each its own height."""
    pc = Piece(name)
    for a_, b_, t0, t1 in limbs:
        a, ax, ln = limb(a_, b_)
        ref = np.cross(ax, (1.0, 0, 0))
        ref /= np.linalg.norm(ref)
        oth = np.cross(ax, ref)
        side = a_[:4]
        part = [tuple(f) for f in F if all(DOM[i].startswith(side) and DOM[i].endswith(("Arm", "Hand") if a_.endswith("Arm") else ("Leg", "Foot")) for i in f)]
        tree = BVHTree.FromPolygons([tuple(p) for p in P], part)          # (that limb only: the rays met the thigh beside the hand)
        n, steps = 18, 18 * turns
        rows = [[], [], []]
        for s in range(steps + 1):
            an = 2 * math.pi * s / n
            t = t0 + (t1 - t0) * s / steps
            d = ref * math.cos(an) + oth * math.sin(an)
            for m, k in enumerate((-0.5, 0.0, 0.5)):
                c = a + ax * (ln * t + k * wide)
                hit, nr, fi, _ = tree.ray_cast(Vector(c + d * 0.25), Vector(-d), 0.25)
                if hit is None:
                    hit, w = Vector(c + d * 0.05), {a_: 1.0}
                else:
                    w = W[max((i for i in part[fi]), key=lambda i: -np.linalg.norm(P[i] - np.array(hit)))]
                rows[m].append((np.array(hit) + d * (off + (0.003 if k == 0 else 0.0) + 0.0015 * math.sin(s * 1.7 + seed)), (s / n * 0.2, (k + 0.5) * wide / 1.5 + 0.05 * (s // n)), w, (0.35 + 0.3 * (k == 0), 0.95, 0.5, 0.5)))
        pc.grid(rows, close=False)
    pc.write()



# --- teeth, tusks, claws ------------------------------------------------------------------------------
def curve(p0, d0, bend, ln, n=7):
    """Points from p0 along d0, bending toward `bend`."""
    p, d = np.array(p0, dtype=float), np.array(d0, dtype=float)
    d /= np.linalg.norm(d)
    out = [p.copy()]
    for _ in range(n - 1):
        d = d + np.array(bend) / (n - 1)
        d /= np.linalg.norm(d)
        p = p + d * ln / (n - 1)
        out.append(p.copy())
    return out


def taper(r, n=7, k=0.75):
    return [r * max(0.04, (1 - (i / (n - 1)) ** 1.6)) ** k for i in range(n)]


def claws(name, hand, foot, r=0.5):
    pc = Piece(name)
    for nl in MARKS["nails"]:
        at, way, s = np.array(nl["at"]), np.array(nl["way"]), max(nl["size"], 0.012)
        ln = (hand if nl["bone"].endswith("Hand") else foot) * s
        down = np.array((0, 0, -0.35)) if nl["bone"].endswith("Toes") else np.array((0, 0, 0)) + np.array((-0.3 if at[0] > 0 else 0.3, -0.15, 0))
        pc.tube(curve(at - way * s * 0.55, way, down * 1.6, ln + s * 0.55), taper(s * r), {nl["bone"]: 1.0}, around=6, flat=0.75)
    pc.write()


def front_of_mouth(x, z):
    hit = ALL.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)), 2.0)[0]
    return np.array(hit) if hit else np.array((x, MARKS["lips"]["front"], z))


LIP = MARKS["lips"]
CX, CZ = LIP["corner"][0], LIP["corner"][2]
LZ = (LIP["top"] + LIP["bottom"]) / 2
HEAD_W = {"Head": 1.0}


def tooth(pc, x, ln, r, up=True, out=0.35, lean=0.0, sink=0.35):
    for s in (1, -1):
        p = front_of_mouth(s * x, CZ * 0.6 + LZ * 0.4)
        sg = 1 if up else -1
        p = p + np.array((0, r * 0.35, -sg * ln * sink))
        pc.tube(curve(p, (s * lean, -out, sg), (0, 0.55 * out, 0.2 * sg), ln * (1 + sink)), taper(r), HEAD_W, around=7)


def skull(pc, c, r, w, face=(0, -1, 0)):
    """A little animal skull (a bead of bone with two pits is too fine to see: a snouted drop)."""
    c, f = np.array(c), np.array(face, dtype=float)
    pts = [c - f * r * 1.0, c - f * r * 0.6, c, c + f * r * 0.7, c + f * r * 1.4, c + f * r * 1.9]
    pc.tube(pts, [r * 0.35, r * 0.9, r, r * 0.72, r * 0.42, r * 0.25], w, around=8, v0=0.25, v1=0.95)


# --- where things are on the body -----------------------------------------------------------------------
x, y, z = P[:, 0], P[:, 1], P[:, 2]
WAIST, HEM = J["Spine"][2] - 0.01, J["LeftUpperLeg"][2]
KNEE = J["LeftLowerLeg"][2]
SHZ = (J["LeftUpperArm"][2] + J["RightUpperArm"][2]) / 2
NECK = J["Neck"]
back = ss(-0.1, 0.55, N[:, 1])
rel = P - NECK
nz = noise(P, 0.05)


def along(name_a, name_b):
    a, d, ln = limb(name_a, name_b)
    return (P - a) @ d / ln


def down_flow(p, n):
    return np.tile(np.array((0.0, 0.05, -1.0)), (len(p), 1))


def limb_flow(p, n):
    """Down the trunk, along each limb toward its end, back over the head."""
    out = np.tile(np.array((0.0, 0.1, -1.0)), (len(p), 1))
    for i, d in enumerate(DOM):
        r = REGION.get(d, 10)
        if 2 <= r <= 9:
            out[i] = AXES[r][1] + np.array((0, 0.25, -0.25))
        elif r == 0:
            out[i] = np.array((0.25 * np.sign(p[i][0]), 1.0, -0.55 if p[i][2] < J["Head"][2] + 0.10 * HS else 0.05))
        elif d.endswith("Shoulder"):
            out[i] = np.array((0.8 * np.sign(p[i][0]), 0.2, -0.6))
    return smooth(out, 4)


def head_front():
    """How far round the head from the face's middle, degrees."""
    c = J["Head"] + np.array((0, 0.02, 0))
    return np.degrees(np.arctan2(np.abs(x - c[0]), -(y - c[1])))


# --- the goblins --------------------------------------------------------------------------------------------
if KIND == "goblin":
    teeth = Piece("horn_teeth")
    tooth(teeth, CX * 0.62, 0.021 * HS, 0.0042 * HS, True, 0.5, 0.15)
    tooth(teeth, CX * 0.30, 0.010 * HS, 0.0030 * HS, True, 0.4, -0.1)
    tooth(teeth, CX * 0.80, 0.012 * HS, 0.0032 * HS, False, 0.4, 0.1)
    teeth.write()
    claws("horn_claws", 1.5, 1.2)
    # A scruffy crest of black hair from the forehead to the nape.
    top_line = []
    for t in np.linspace(0, 1, 16):
        a = math.radians(52 + 150 * t)                        # from the forehead over the crown to the nape
        c = J["Head"] + np.array((0, 0.02, 0.085 * HS))
        d = Vector((0, -math.cos(a), math.sin(a)))
        hit, nr, *_ = ALL.ray_cast(Vector(c) + d * 0.5, -d, 0.5)
        if hit:
            top_line.append((np.array(hit), np.array(d) * 0.75 + np.array(nr) * 0.25))
    n_ = len(top_line)
    ridge("hair_crest", [a for a, _ in top_line], [b / np.linalg.norm(b) for _, b in top_line], [HEAD_W] * n_,
          [0.075 * HS * (0.6 + 0.4 * math.sin(math.pi * (i + 1) / n_)) for i in range(n_)], [0.026 * HS] * n_, 11, 0.75)
    girdle("belt_rope", WAIST, 0.045, 0.012)
    flaps("hide_loin", WAIST + 0.01, KNEE + 0.02, 0.010, 0.05, open_=0.38, ragged=0.09)
    # A ragged hide over the left shoulder and the back, held by a strap across the chest.
    d_ = (x * 1.0 + 0.0) + 0.55 * (z - SHZ) + 0.02 * nz
    vest = ss(-0.02, 0.05, d_ + 0.10) * ss(WAIST + 0.03, WAIST + 0.09, z + 0.03 * nz) * (1 - ss(NECK[2] - 0.02, NECK[2] + 0.01, z)) * ~is_head
    arm = np.array([d in ("LeftUpperArm", "RightUpperArm") for d in DOM])
    up = np.maximum(along("LeftUpperArm", "LeftLowerArm") * (x > 0), along("RightUpperArm", "RightLowerArm") * (x < 0))
    vest = vest * np.where(in_arm, np.where(arm & (x > 0), 1 - ss(0.15, 0.4, up + 0.08 * nz), 0), 1)
    B = hide("hide_vest", vest, 0.012)
    collar = vest * np.exp(-((z - SHZ - 0.02) / 0.10) ** 2) * ss(-0.02, 0.06, x + 0.05)
    fur("fur_vest", np.clip(collar * 1.5, 0, 1) * (vest > 0.5), np.full(len(P), 0.045), limb_flow, layers=7, base=B, off=0.002)
    bands("wrap_arms", [("LeftLowerArm", "LeftHand", 0.30, 0.92), ("RightLowerArm", "RightHand", 0.30, 0.92)], 0.004, 5, 0.034)
    bands("wrap_legs", [("LeftLowerLeg", "LeftFoot", 0.30, 0.95), ("RightLowerLeg", "RightFoot", 0.30, 0.95)], 0.005, 5, 0.040, 2)
    # A string of teeth and little skulls round the neck (the hexer's, the king's).
    neck = Piece("horn_necklace")
    for j in range(2, 15):                       # (laid on the chest in a bow: the ring round the neck hid under the chin)
        u = j / 8 - 1
        z_ = NECK[2] + 0.005 - 0.135 * (1 - u * u) ** 0.8
        hit, nrm, fi, _ = TREE.ray_cast(Vector((u * 0.105, -0.9, z_)), Vector((0, 1, 0)), 1.5)
        if hit is None:
            continue
        w = W[trunk_faces[fi][0]]
        p, f_ = np.array(hit), np.array(nrm)
        if j % 4 == 0:
            skull(neck, p + f_ * 0.014 - np.array((0, 0, 0.012)), 0.017, w, f_ * 0.35 + np.array((0, 0, -0.9)))
        else:
            neck.tube(curve(p + f_ * 0.007, (f_[0] * 0.3, f_[1] * 0.3, -1), f_ * 0.2, 0.036), taper(0.006), w, around=6)
    neck.write()
    # Spiked shoulder plates for the brute and the king: a bowl of iron on each, bone spikes on it.
    pads, spikes = Piece("plate_pads"), Piece("horn_spikes")
    for s, sg in (("Left", 1), ("Right", -1)):
        c = J[s + "UpperArm"] + np.array((sg * 0.012, 0, 0.0))
        w = {s + "Shoulder": 0.45, s + "UpperArm": 0.55}
        rows = []
        for i in range(8):
            th = math.radians(8 + 78 * i / 7)
            row = []
            for j in range(25):
                a = 2 * math.pi * j / 24
                d = np.array((math.sin(th) * math.cos(a) * 0.95 + sg * 0.55 * math.cos(th), math.sin(th) * math.sin(a), math.cos(th) * 0.85 - sg * 0.45 * math.sin(th) * math.cos(a)))
                d /= np.linalg.norm(d)
                R_ = 0.104 + (0.006 if i == 7 else 0.0)
                row.append((c + d * R_, (a * 0.07, th * 0.1), w, (min(1.0, (7 - i) * 0.0145 / 0.06), 1.0, 0.75, 0.5)))
            rows.append(row)
        pads.grid(rows if sg < 0 else rows, close=False)
        for k, (da, ln) in enumerate(((0.0, 0.085), (0.75, 0.06), (-0.75, 0.06))):
            d = np.array((sg * 0.75, math.sin(da) * 0.8, 0.75 * math.cos(da)))
            d /= np.linalg.norm(d)
            spikes.tube(curve(c + d * 0.095, d, (0, 0, 0.35), ln), taper(0.016), w, around=8)
    pads.write()
    spikes.write()
    # The king's mantle: a red cloak from the shoulders to the calves, a fur collar on it.
    cloak, hang = [], [-9.0] * 27
    top_z, bot_z = SHZ + 0.035, KNEE - 0.10
    for k in range(19):
        t = k / 18
        row = []
        for j in range(27):
            u = j / 26 * 2 - 1
            half = 0.20 + 0.06 * t
            zz = top_z + (bot_z - top_z) * t - 0.02 * u * u * (1 - t) + 0.02 * math.sin(j * 1.9) * t
            yb = TREE.ray_cast(Vector((u * half * 0.7, 0.9, max(zz, HEM))), Vector((0, -1, 0)), 1.5)[0]
            hang[j] = max(hang[j], yb.y if yb and zz > HEM else -9.0)          # (it hangs from the furthest out of the back above)
            yy = hang[j] + 0.026 + 0.05 * t
            yy -= 0.09 * abs(u) ** 3 * (1 - 0.5 * t)
            yy += (0.014 * math.sin(u * 15) + 0.008 * math.sin(u * 27 + 1)) * min(1, t * 2)
            tt = max(0.0, (HEM - zz) / 0.4)
            hi = ss(J["Spine"][2], J["UpperChest"][2], zz)
            w = {"UpperChest": float(hi), "Hips": float((1 - hi) * (1 - 0.5 * min(1, tt)))}
            if tt > 0:
                m = min(1, max(0, 0.5 + u * 1.2))
                w["LeftUpperLeg"], w["RightUpperLeg"] = float((1 - hi) * 0.5 * min(1, tt) * m), float((1 - hi) * 0.5 * min(1, tt) * (1 - m))
            e = min(1.0, (1 - t) * abs(bot_z - top_z) / 0.06, (1 - abs(u)) * half / 0.06 + 0.02)
            row.append((np.array((u * half, yy, zz)), (u * half / 1.5, t * 0.6), {a: b for a, b in w.items() if b > 1e-3}, (e, 1.0, zz / 2, 0.5)))
        cloak.append(row)
    pc = Piece("rag_cloak")
    pc.grid(cloak, close=False)
    pc.write()
    col = np.exp(-((np.linalg.norm(rel * np.array((0.62, 0.9, 1.0)) + np.array((0, 0, 0.045)), axis=1) - 0.085) / 0.055) ** 2) * ~is_head * ss(-0.35, 0.1, N[:, 2] + 0.3)
    col = col * (1 - ss(0.13, 0.19, np.abs(x)) ) * ~in_arm
    fur("fur_collar", np.clip(col * 1.6, 0, 1), np.full(len(P), 0.075), limb_flow, layers=10, off=0.016)
    # The hexer's hood and shoulder rag.
    hood = is_head * ss(48, 62, head_front() + 6 * nz) * ss(J["Head"][2] - 0.06 * HS, J["Head"][2] - 0.02 * HS, z)
    hood = np.maximum(hood, is_head * ss(J["Head"][2] + 0.105 * HS, J["Head"][2] + 0.125 * HS, z))
    ear_ = is_head & (np.abs(x) > 0.088 * HS)
    shoulders = (~is_head) * ss(NECK[2] - 0.17, NECK[2] - 0.12, z + 0.03 * nz) * np.where(in_arm, 1 - ss(0.10, 0.3, up + 0.1 * nz), 1)
    hide("rag_hood", np.where(ear_, 0, np.maximum(hood, shoulders)), 0.016)

# --- the troll ----------------------------------------------------------------------------------------------
if KIND == "troll":
    teeth = Piece("horn_tusks")
    tooth(teeth, CX * 0.78, 0.075 * HS, 0.0098 * HS, True, 0.75, 0.42, 0.22)
    tooth(teeth, CX * 0.40, 0.018 * HS, 0.0050 * HS, True, 0.5, 0.1)
    teeth.write()
    claws("horn_claws", 1.0, 0.8, 0.55)
    # A mane from the forehead over the nape and down the spine.
    line = []
    c = J["Head"] + np.array((0, 0.02, 0.08 * HS))
    for t in np.linspace(0, 1, 13):
        a = math.radians(62 + 128 * t)
        d = Vector((0, -math.cos(a), math.sin(a)))
        hit, nr, *_ = ALL.ray_cast(Vector(c) + d * 0.6, -d, 0.6)
        if hit:
            line.append((np.array(hit), np.array(d)))
    for zz in np.arange(line[-1][0][2] - 0.035, WAIST + 0.12, -0.035):
        hit, nr, *_ = TREE.ray_cast(Vector((0, 1.2, zz)), Vector((0, -1, 0)), 2.0)
        if hit:
            line.append((np.array(hit), np.array(nr) * 0.6 + np.array((0, 0.5, 0.25))))
    pts, nr = np.array([a for a, _ in line]), np.array([b / np.linalg.norm(b) for _, b in line])
    for _ in range(3):
        nr[1:-1] = (nr[:-2] + 2 * nr[1:-1] + nr[2:]) / 4
    nr /= np.linalg.norm(nr, axis=1)[:, None]
    ws = [W[int(np.argmin(np.linalg.norm(P - p, axis=1)))] for p in pts]
    n_ = len(pts)
    ridge("hair_mane", list(pts), list(nr), ws, [0.12 * (0.65 + 0.35 * math.sin(math.pi * (i + 1.5) / (n_ + 1))) for i in range(n_)], [0.055] * n_, 12, 0.95, tile=0.09)
    # A beard of the same under the jaw.
    jaw = is_head * ss(LIP["bottom"] - 0.012 * HS, LIP["bottom"] - 0.028 * HS, z) * (1 - ss(75, 92, head_front())) * ss(J["Head"][2] - 0.14 * HS, J["Head"][2] - 0.10 * HS, z)
    fur("hair_beard", jaw, np.full(len(P), 0.085) * (1 - 0.5 * ss(0.03, 0.09, np.abs(x))), down_flow, layers=11, lift=0.30, sag=0.6)
    girdle("belt_hide", WAIST - 0.02, 0.085, 0.014, tilt=0.05, thick=0.010)
    flaps("hide_loin", WAIST - 0.01, KNEE + 0.00, 0.014, 0.05, open_=0.30, ragged=0.08, tilt=0.05)
    loin = np.array([d in ("Hips", "LeftUpperLeg", "RightUpperLeg", "Spine") for d in DOM]) * ss(WAIST - 0.30, WAIST - 0.22, z + 0.05 * nz) * (1 - ss(WAIST - 0.03, WAIST + 0.01, z))
    fur("fur_loin", loin * ss(0.0, 0.3, loin), np.full(len(P), 0.07), down_flow, layers=8, off=0.024, lift=0.35)
    # A pelt over the right shoulder.
    d_ = -x + 0.5 * (z - SHZ) + 0.02 * nz
    up = along("RightUpperArm", "RightLowerArm")
    pelt = ss(-0.03, 0.04, d_ + 0.02) * ss(SHZ - 0.26, SHZ - 0.18, z + 0.04 * nz) * ~is_head * (1 - ss(NECK[2] + 0.01, NECK[2] + 0.05, z))
    pelt = pelt * np.where(in_arm, np.where((x < 0) & np.array([d == "RightUpperArm" for d in DOM]), 1 - ss(0.35, 0.6, up + 0.08 * nz), 0), 1)
    fur("fur_pelt", pelt, np.full(len(P), 0.080), limb_flow, layers=10, off=0.012, lift=0.4)
    bands("wrap_arms", [("LeftLowerArm", "LeftHand", 0.35, 0.92), ("RightLowerArm", "RightHand", 0.35, 0.92)], 0.006, 4, 0.052)
    # Ice grown out of its back and left shoulder.
    ice = Piece("ice_spikes")
    spots = [(0.05, 0.02, 0.17), (0.115, 0.0, 0.13), (0.17, -0.02, 0.10), (-0.07, -0.01, 0.12), (0.09, -0.07, 0.15), (-0.03, -0.09, 0.10), (0.15, -0.09, 0.09), (0.03, -0.15, 0.10), (-0.11, -0.08, 0.08)]
    for i, (dx, dz, ln) in enumerate(spots):
        hit, nrm, fi, _ = TREE.ray_cast(Vector((dx * 1.2, 1.2, SHZ + 0.02 + dz)), Vector((0, -1, 0)), 2.4)
        if hit is None:
            continue
        w = W[trunk_faces[fi][0]]
        d = np.array(nrm) + np.array((dx * 2.0, 0.25, 0.9))
        for k in range(3):
            j_ = rng.normal(size=3) * 0.28 * (k > 0)
            l_ = ln * (1.0 if k == 0 else rng.uniform(0.35, 0.6))
            q = np.array(hit) + np.array((rng.normal() * 0.014, 0, rng.normal() * 0.014)) * (k > 0)
            dd = (d + j_) / np.linalg.norm(d + j_)
            r0 = l_ * 0.17
            ice.tube([q - dd * 0.02, q + dd * l_ * 0.25, q + dd * l_ * 0.7, q + dd * l_], [r0, r0 * 1.05, r0 * 0.66, 0.001], w, around=6)
    ice.write()

# --- the yeti -------------------------------------------------------------------------------------------------
if KIND == "yeti":
    teeth = Piece("horn_teeth")
    tooth(teeth, CX * 0.60, 0.030 * HS, 0.0060 * HS, False, 0.35, 0.05, 0.3)
    tooth(teeth, CX * 0.70, 0.024 * HS, 0.0056 * HS, True, 0.45, 0.1, 0.3)
    tooth(teeth, CX * 0.25, 0.010 * HS, 0.0040 * HS, False, 0.3, 0.0)
    teeth.write()
    claws("horn_claws", 1.4, 1.1, 0.55)
    # White fur all over but the face, the palms and the soles.
    hf = head_front()
    eye_z = np.mean([e[2] for e in MARKS["eyes"]])
    face = is_head * (1 - ss(46, 62, hf + 5 * nz)) * (1 - ss(eye_z + 0.030 * HS, eye_z + 0.044 * HS, z)) * ss(LIP["bottom"] - 0.036 * HS, LIP["bottom"] - 0.022 * HS, z)
    dens = 1 - face
    hand = np.zeros(len(P))
    for s in ("Left", "Right"):
        a, ax, ln = limb(s + "LowerArm", s + "Hand")
        t = (P - a) @ ax / ln
        on = np.array([d == s + "Hand" for d in DOM])
        hand = np.maximum(hand, on * ss(1.10, 1.32, t + 0.05 * nz))
        foot_t = -(P[:, 1] - J[s + "Foot"][1])
        hand = np.maximum(hand, np.array([d in (s + "Foot", s + "Toes") for d in DOM]) * np.maximum(ss(0.03, 0.10, foot_t), 1 - ss(0.012, 0.035, z)))
    ear_ = is_head & (np.abs(x) > 0.083 * HS) & (z < J["Head"][2] + 0.10 * HS)
    dens = np.clip(dens - hand, 0, 1) * np.where(ear_, 0.35, 1.0)
    ln = np.full(len(P), 0.060)
    ln += 0.030 * np.array([d in ("LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm") for d in DOM])     # shaggy arms,
    ln += 0.045 * np.exp(-(np.linalg.norm(rel * np.array((0.6, 1, 1)), axis=1) / 0.17) ** 2)                              # a ruff,
    ln += 0.020 * np.array([d in ("LeftLowerLeg", "RightLowerLeg") for d in DOM])
    ln = np.where(is_head, 0.034 + 0.03 * ss(60, 120, hf), ln)
    ln = smooth(ln, 4)
    fur("fur_coat", dens, ln, limb_flow, layers=11, thin=0.75, tile=0.085, lift=0.42, sag=0.4)
    # A goatee and brows, longer.
    chin = is_head * ss(LIP["bottom"] - 0.018 * HS, LIP["bottom"] - 0.032 * HS, z) * (1 - ss(50, 70, hf))
    fur("fur_beard", chin, np.full(len(P), 0.095), down_flow, layers=9, lift=0.28, sag=0.6)

# --- the walking dead --------------------------------------------------------------------------------------------
if KIND == "corpse":
    claws("horn_claws", 0.7, 0.0001, 0.45)
    hole = ss(0.34, 0.50, noise(P + 3.1, 0.085) * 0.7 + noise(P + 1.7, 0.03) * 0.3)        # (where they are torn through)
    armup = np.maximum(along("LeftUpperArm", "LeftHand"), along("RightUpperArm", "RightHand"))
    frayed = 0.10 * noise(P, 0.05) + 0.05 * noise(P, 0.018)
    top = ~is_head * ss(HEM - 0.05, HEM + 0.02, z + frayed) * (1 - ss(NECK[2] - 0.015, NECK[2] + 0.03, z))
    sleeve = np.where(x > 0, 1 - ss(0.62, 0.74, armup + frayed), 1 - ss(0.34, 0.46, armup + frayed))      # (one sleeve torn off)
    shirt = top * np.where(in_arm, sleeve, 1)
    hide("rag_shirt", shirt * (1 - 0.95 * hole), 0.012)
    legs = np.array([d in ("Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg") for d in DOM]) * (1 - ss(WAIST - 0.03, WAIST + 0.0, z))
    cut = np.where(x > 0, KNEE - 0.22, KNEE - 0.05)
    hips = ss(HEM - 0.16, HEM - 0.08, z)                                                    # (whole round the hips)
    hide("rag_trousers", legs * ss(cut - 0.04, cut + 0.04, z + frayed) * (1 - 0.95 * hole * (1 - hips)), 0.008)
    girdle("belt_rope", WAIST - 0.02, 0.026, 0.016, tilt=0.02, thick=0.008)
    hf = head_front()
    scalp = is_head * ss(70, 92, hf) * ss(J["Head"][2] + 0.0 * HS, J["Head"][2] + 0.05 * HS, z) * ss(-0.12, 0.12, noise(P + 8.0, 0.035))
    scalp = np.where(np.abs(x) > 0.083 * HS, 0, scalp)
    fur("hair_strands", scalp, np.full(len(P), 0.10), down_flow, layers=9, thin=0.85, lift=0.16, sag=0.7)

# --- the abomination ---------------------------------------------------------------------------------------------
if KIND == "brute":
    frayed = 0.10 * noise(P, 0.05) + 0.05 * noise(P, 0.018)
    hole = ss(0.36, 0.52, noise(P + 3.1, 0.085) * 0.7 + noise(P + 1.7, 0.03) * 0.3)
    legs = np.array([d in ("Hips", "Spine", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg") for d in DOM]) * (1 - ss(WAIST - 0.05, WAIST - 0.02, z))
    cut = np.where(x > 0, KNEE - 0.06, KNEE - 0.16)
    hips = ss(HEM - 0.16, HEM - 0.08, z)
    covered = legs * ss(cut - 0.04, cut + 0.04, z + frayed)
    hide("rag_trousers", covered * (1 - 0.95 * hole * (1 - hips)), 0.008)
    flaps("hide_apron", WAIST - 0.03, KNEE - 0.04, 0.016, 0.05, open_=0.55, ragged=0.07, tilt=0.06)
    girdle("belt_rope", WAIST - 0.04, 0.036, 0.020, tilt=0.06, thick=0.012)
    bands("wrap_arms", [("LeftLowerArm", "LeftHand", 0.30, 0.90)], 0.006, 4, 0.05)
    # The threads: where an edge of the body's mesh crosses from one patch to another, one every 4 cm,
    # across the seam, standing a little off the skin.
    mine, _, _ = mh_kinds.patches(P, J)
    S = np.array([np.array(J[j]) + np.array(o) for j, o, _ in mh_kinds.PATCHES])
    cross = []
    for i, nb in enumerate(NBR):
        for k in nb[nb > i]:
            a, b = mine[i], mine[k]
            if a == b or covered[i] > 0.3 or (z[i] < WAIST and z[i] > KNEE and not in_arm[i]):
                continue
            # (Halved to the seam by the same function the skin's painted with.)
            lo, hi = P[i], P[k]
            for _ in range(7):
                m = (lo + hi) / 2
                if mh_kinds.patches(m[None], J)[0][0] == a:
                    lo = m
                else:
                    hi = m
            n_ = NS[i] + NS[k]
            n_ = n_ / np.linalg.norm(n_)
            d = (S[b] - S[a]) / np.linalg.norm(S[b] - S[a])
            d = d - n_ * (d @ n_)
            if np.linalg.norm(d) > 0.25:
                cross.append(((lo + hi) / 2, n_, d / np.linalg.norm(d), W[i]))
    rng.shuffle(cross)
    thread, kept = Piece("belt_stitches"), []
    for p, n_, d, w in cross:
        small = 0.55 if p[2] > NECK[2] + 0.02 else 1.0
        if kept and np.min(np.linalg.norm(np.array(kept) - p, axis=1)) < 0.036 * small:
            continue
        kept.append(p)
        ln = 0.019 * small * rng.uniform(0.85, 1.2)
        d = d + np.cross(n_, d) * rng.normal() * 0.18
        pts = [p + d * ln * u + n_ * (0.0045 * (1 - u * u) - 0.0015) for u in (-1, -0.5, 0.5, 1)]
        thread.tube(pts, [0.0026 * small ** 0.5] * 4, w, around=5, tip=False)
    print("STITCHES", len(kept))
    thread.write()
