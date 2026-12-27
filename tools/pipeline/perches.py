"""Where birds can sit on each tree model -> game/assets/nature/birds/perches.json (read by Perches,
game/scripts/world/perches.gd). Run again whenever a tree model of TREES changes:

blender -b --python tools/pipeline/perches.py

For three sizes of bird (SIZES), rays straight down through the whole crown find every upper side of
its wood. A spot is a perch when
- the limb is thick enough there for that bird to be seen from afar with it (GIRTH), nearly level, and
  goes on to both sides (never a twig's tip);
- there is room for the bird's body;
- it is seen from the ground around, not hidden in the crown.
Leafy crowns have few such limbs near their outside: there the small birds also sit on top of the foliage,
where real leaves (not the clear parts of their cards) are under the feet and right below from every side.
Each perch: [x, y, z, yaw] in the model's space, yaw: the way the bird faces (0: -z), across its limb.
"""
import json
import math
import random
import struct
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
NATURE = ROOT / "game/assets/nature"
# model: its smallest and middle height in the game (Scatter.KINDS "h")
TREES = {"beech": (12, 14.5), "linden": (10, 12), "birch": (9, 11.5), "oak": (9, 11), "deadtree": (7, 9),
         "rottree": (6, 7.75), "shroomtree": (5, 6.5), "shroomtall": (6, 7.75),
         "pine": (11, 14), "snowpine": (8, 10), "olive": (5, 6.5), "cypress": (9, 11.5)}
SIZES = {"small": 0.38, "middle": 0.6, "large": 1.05}      # m, beak to tail
GIRTH = {"small": 0.035, "middle": 0.055, "large": 0.09}   # m, the limb's least thickness
KEEP = 40
DOWN, UP = Vector((0, -1, 0)), Vector((0, 1, 0))


def read(path):
    """[(is leaves, positions, uvs, triangles)] of a .glb."""
    d = path.read_bytes()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    blob = d[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        size = np.dtype(t).itemsize * w
        at = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = bv.get("byteStride", size)
        raw = np.frombuffer(blob, "u1", count=step * (a["count"] - 1) + size, offset=at)
        rows = np.lib.stride_tricks.as_strided(raw, (a["count"], size), (step, 1)).copy()
        return rows.view(t).reshape(a["count"], w)

    out = []
    for p in j["meshes"][0]["primitives"]:
        m = j["materials"][p["material"]] if "material" in p else {}
        out.append((m.get("alphaMode") == "MASK", acc(p["attributes"]["POSITION"]).astype(float),
                    acc(p["attributes"]["TEXCOORD_0"]).astype(float), acc(p["indices"]).reshape(-1, 3).astype(int)))
    return out


class Tree:
    """The model in metres (as tall as its middle height), its foot's middle at the origin."""

    def __init__(self, name):
        parts = read(NATURE / (name + ".glb"))
        every = np.concatenate([p[1] for p in parts])
        self.lo, self.hi = every.min(0), every.max(0)
        self.k = TREES[name][1] / (self.hi[1] - self.lo[1])
        self.least = TREES[name][0] / TREES[name][1]
        self.height = TREES[name][1]
        self.off = np.array([(self.lo[0] + self.hi[0]) / 2, self.lo[1], (self.lo[2] + self.hi[2]) / 2])
        self.wood = self.leaves = None
        for leafy, v, uv, tri in parts:
            w = (v - self.off) * self.k
            t = BVHTree.FromPolygons([tuple(p) for p in w], [tuple(map(int, f)) for f in tri], all_triangles=True)
            if not leafy:
                self.wood, self.wv, self.wt = t, w, tri
            else:
                self.leaves, self.lv, self.lt, self.luv = t, w, tri, uv
                im = bpy.data.images.load(str(NATURE / f"{name}_{name}_leaves.png"))
                self.iw, self.ih = im.size
                self.alpha = np.array(im.pixels[:], "f4").reshape(self.ih, self.iw, 4)[..., 3]

    def model(self, p):
        return np.array(p) / self.k + self.off

    def leaf(self, a, d, far):
        """The first real leaf along a ray (distance), None for none."""
        if self.leaves is None:
            return None
        gone = 0.0
        while gone < far:
            hit, _n, i, dist = self.leaves.ray_cast(a + d * gone, d, far - gone)
            if hit is None:
                return None
            gone += dist
            A, B, C = (self.lv[x] for x in self.lt[i])
            v0, v1, v2 = B - A, C - A, np.array(hit) - A
            d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
            q = d00 * d11 - d01 * d01
            if abs(q) > 1e-14:
                b, c = (d11 * d20 - d01 * d21) / q, (d00 * d21 - d01 * d20) / q
                u = self.luv[self.lt[i]].T @ np.array([1 - b - c, b, c])
                if self.alpha[int((1 - u[1]) % 1 * self.ih) % self.ih, int(u[0] % 1 * self.iw) % self.iw] > 0.5:
                    return gone
            gone += 1e-3
        return None

    def bark(self, a, d, far):
        return self.wood.ray_cast(a, d, far)[3]

    def any(self, a, d, far):
        x = [t for t in (self.bark(a, d, far), self.leaf(a, d, far)) if t is not None]
        return min(x) if x else None


# Towards those who look: all round, from well below to a little above it.
VIEWS = [Vector((math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)))
         for e in (-0.75, -0.4, -0.12, 0.15) for a in (2 * math.pi * (i + e) / 16 for i in range(16))]


def flat(a):
    return Vector((math.sin(a), 0, math.cos(a)))


def limb(t, p, size, girth):
    """The way the limb under p runs (radians), None if it is no seat for the bird."""
    thick = t.bark(p - UP * 0.004, DOWN, 3.0)          # out at its under side
    if thick is None or thick < girth * 0.8:
        return None
    mid = p - UP * min(thick * 0.5, girth)
    across = []
    for i in range(18):
        a = math.pi * i / 18
        w = [t.bark(mid, flat(a) * s, 1.5) or 1.5 for s in (1, -1)]
        across.append((w[0] + w[1], a))
    width, thin = min(across)
    if width * t.least < girth:
        return None
    run = thin + math.pi / 2
    step = max(0.09 * size, 0.04)
    ends = []
    for s in (-1, 1):                                   # it goes on to both sides, nearly level
        for f in (1, 2):
            q = p + flat(run) * step * s * f
            d = t.bark(q + UP * step * 2.6, DOWN, step * 5.2)
            if d is None:
                return None
            ends.append(step * 2.6 - d)
    steep = 0.65 if size > 0.8 else 0.85
    if abs(ends[1] - ends[3]) > step * 4 * steep or max(map(abs, ends)) > step * 2.2:
        return None
    return run


def room(t, p, size, face):
    """No wood where its body, head and tail are."""
    c = p + UP * 0.27 * size
    if t.bark(p + UP * 0.02, UP, 0.62 * size) is not None:
        return False
    for a, far in ((0, 0.5), (0.35, 0.38), (-0.35, 0.38), (1.57, 0.24), (-1.57, 0.24), (math.pi, 0.42), (2.7, 0.35), (-2.7, 0.35)):
        for y in (0.0, 0.14):
            if t.bark(c + UP * y * size, flat(face + a), far * size) is not None:
                return False
    return True


def seen(t, p, size, on_leaves):
    """From how much of all around the bird is seen; 0 if from some side it would seem to float."""
    n = floats = 0
    body = p + UP * 0.3 * size
    for d in VIEWS:
        if t.any(body + d * 0.17 * size, d, 30.0) is not None:
            continue
        n += 1
        if on_leaves:
            # Leaves all about right under the feet, not one spray that is but a line seen from its edge.
            side = d.cross(UP).normalized()
            at = [p - UP * y + side * x for x, y in ((-0.07, 0.06), (0, 0.05), (0.07, 0.06), (-0.05, 0.13), (0.05, 0.13))]
            floats += sum(t.any(q + d * 3.0, -d, 3.25) is not None for q in at) < 3
    if on_leaves and floats > 0.04 * n:
        return 0.0
    return n / len(VIEWS)


SIDES = 16


def open_to(t, p, size):
    """The sides (bits, i * 360/16 degrees round from +z to +x) from which someone on the ground sees the bird."""
    body = p + UP * 0.3 * size
    bits = 0
    for i in range(SIDES):
        a = 2 * math.pi * i / SIDES
        if all(t.any(body + d * 0.17 * size, d, 30.0) is None for d in
               (Vector((math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e))) for e in (-0.38, -0.15))):
            bits |= 1 << i
    return bits


def spots(t, cls, rng):
    size, girth = SIZES[cls], GIRTH[cls]
    lo, hi = (t.wv if t.leaves is None else np.concatenate([t.wv, t.lv])).min(0), t.wv.max(0)
    # Tried along the wood: triangles by their area (the finest twigs, too thin anyway, seldom).
    c = t.wv[t.wt]
    size_of = np.linalg.norm(np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0]), axis=1) * (c[:, :, 1].max(1) > t.height * 0.35)
    picks = rng.choices(range(len(c)), weights=list(size_of), k=30000)
    out = []
    tried = 0
    bottom = max(2.2, t.height * 0.35)
    for i in picks:
        u, v = sorted((rng.random(), rng.random()))
        a = Vector(c[i][0] * u + c[i][1] * (v - u) + c[i][2] * (1 - v)) + UP * 0.03
        if a.y > bottom:
            hit, nrm, _i, _d = t.wood.ray_cast(a, DOWN, 0.4)
            if hit is None:
                continue
            if nrm.y < 0.45:
                continue
            run = limb(t, hit, size, girth)
            if run is None:
                continue
            tried += 1
            faces = [run + math.pi / 2, run - math.pi / 2]
            faces.sort(key=lambda f: -(flat(f).x * hit.x + flat(f).z * hit.z))      # outward first
            face = next((f for f in faces if room(t, hit, size, f)), None)
            if face is None:
                continue
            s = seen(t, hit, size, False)
            if s >= 0.3:
                out.append((s + 0.4 * hit.y / t.height if t.leaves is None or t.name == "deadtree" else s + 0.15 * hit.y / t.height, hit.copy(), face, "wood"))
        if len(out) > 1500:
            break
    if cls != "large" and t.leaves is not None and t.name != "deadtree":      # (it has hardly any)
        for _ in range(14000):
            x, z = rng.uniform(lo[0], hi[0]), rng.uniform(lo[2], hi[2])
            a = Vector((x, t.height + 1.0, z))
            d = t.any(a, DOWN, a.y - bottom)
            if d is None:
                continue
            p = a + DOWN * d
            near = [t.any(p + flat(k * math.pi / 3) * 0.05 + UP * 0.1, DOWN, 0.2) for k in range(6)]
            if near.count(None) > 1:
                continue
            face = math.atan2(p.x, p.z)
            if not room(t, p, size, face):
                continue
            s = seen(t, p, size, True)
            if s >= 0.3:
                out.append((s + 0.15 * p.y / t.height, p, face, "leaves"))
    # The best ones, well apart: first some for each side they can be seen from, then any.
    out.sort(key=lambda o: -o[0])
    out = [(*o, open_to(t, o[1], size)) for o in out[:500]]
    kept = []
    for want in (1, 2, 3, 0):
        for side in range(SIDES if want else 1):
            for o in out:
                if len(kept) >= KEEP or (want and sum(k[4] >> side & 1 for k in kept) >= want):
                    break
                if (o[4] >> side & 1 if want else o[4]) and all((o[1] - k[1]).length > max(0.5, size) for k in kept):
                    kept.append(o)
    print("PERCH %s %s, perches to be seen from each side: %s" % (t.name, cls, [sum(k[4] >> i & 1 for k in kept) for i in range(SIDES)]))
    print("PERCH %s %s: %d limbs fit, %d good, kept %d (%d on wood), seen %.2f..%.2f" % (t.name, cls, tried, len(out), len(kept),
        sum(k[3] == "wood" for k in kept), min([k[0] for k in kept] or [0]), max([k[0] for k in kept] or [0])), flush=True)
    return kept


result = {}
import sys  # noqa: E402
only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(TREES)
for name in only:
    t = Tree(name)
    t.name = name
    rng = random.Random(name)
    result[name] = {}
    for cls in SIZES:
        rows = []
        for _s, p, face, _on, sides in spots(t, cls, rng):
            m = t.model(p - UP * 0.012 * SIZES[cls])
            # (flat(face) is the way it looks; a node turned by yaw looks along -z turned: yaw = face + pi)
            rows.append([round(float(c), 4) for c in m] + [round((face + math.pi) % (2 * math.pi), 3), sides])
        result[name][cls] = rows
out = NATURE / "birds/perches.json"
if len(only) < len(TREES) and out.exists():
    result = {**json.loads(out.read_text()), **result}
out.write_text("{\n" + ",\n".join(' "%s": {\n%s\n }' % (n, ",\n".join('  "%s": %s' % (c, json.dumps(r, separators=(",", ":"))) for c, r in s.items())) for n, s in result.items()) + "\n}\n")
