"""The druid's antlered wreath for the MakeHuman body: twigs woven round the brow, oak leaves and
acorns in them, a pair of antlers.

  blender -b --python tools/pipeline/mh_antlers.py -- <male/body.glb> <male/hair_wild.glb> <out_dir>

Writes gear/druid_wreath.glb (twigs and acorn cups), gear/druid_leaves.glb, gear/druid_leaves2.glb
(the turning ones and the acorns) and gear/druid_antlers.glb, all on the head bone. It is laid round
the head and the druid's hair together, so it neither floats nor sinks into either.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import common  # noqa: E402

a = common.args()
GLB, HAIR, OUT = Path(a[0]), Path(a[1]), Path(a[2])
(OUT / "gear").mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(GLB), bone_heuristic="BLENDER")
body = bpy.data.objects["Body"]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
known = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(HAIR), bone_heuristic="BLENDER")
hair = [o for o in bpy.data.objects if o not in known and o.type == "MESH" and len(o.data.vertices) > 100]


def tree_of(obs):
    vs, fs = [], []
    for o in obs:
        n = len(vs)
        vs += [o.matrix_world @ v.co for v in o.data.vertices]
        fs += [tuple(n + i for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(vs, fs), vs


SKIN, V = tree_of([body])
BOTH, _ = tree_of([body] + hair)
TOP = max(v.z for v in V)
AXIS = Vector((0, 0.006, 0))
UP = Vector((0, 0, 1))
N = 96
rng = random.Random(11)


def seat(an):
    """The wreath's height at angle an (0 the face, positive the left): over the brow in front, a
    little lower at the back of the head."""
    return TOP - 0.066 - 0.022 * (0.5 - 0.5 * math.cos(an))


def reach(tree, an, z):
    d = Vector((math.sin(an), -math.cos(an), 0))
    hit = tree.ray_cast(AXIS + UP * z + d * 0.35, -d)[0]
    return (hit - AXIS - UP * z).length if hit else 0.09


# How far out the wreath runs: the hair's outside less the bit it presses in, never into the skin,
# evened out round the head.
rad = []
for j in range(N):
    an = 2 * math.pi * j / N
    z = seat(an)
    skin = max(reach(SKIN, an, z + dz) for dz in (-0.012, 0, 0.012))
    both = sorted(reach(BOTH, an + da, z + dz) for dz in (-0.01, 0, 0.01) for da in (-0.04, 0, 0.04))[5]
    rad.append(max(skin + 0.007, min(both - 0.003, skin + 0.045)))
for _ in range(10):
    rad = [max(rad[j] - 0.002, (rad[j - 1] + rad[j] + rad[(j + 1) % N]) / 3) for j in range(N)]
print("WREATH radius mm", [round(r * 1000) for r in rad[::8]])


def at(an, off=0.0, dz=0.0):
    """[point, outward] on the wreath's line at angle an, off m out and dz m up."""
    j = (an / (2 * math.pi) * N) % N
    k = int(j)
    r = rad[k % N] * (1 - j + k) + rad[(k + 1) % N] * (j - k)
    d = Vector((math.sin(an), -math.cos(an), 0))
    return AXIS + UP * (seat(an) + dz) + d * (r + off), d


def export(name, verts, faces, uvs):
    m = bpy.data.meshes.new(name)
    m.from_pydata([body.matrix_world.inverted() @ v for v in verts], [], faces)
    uv = m.uv_layers.new(name="UVMap")
    for lp in m.loops:
        uv.data[lp.index].uv = uvs[lp.vertex_index]
    col = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for c in col.data:
        c.color = (1, 1, 0.5, 0.5)
    m.color_attributes.active_color = col
    for p in m.polygons:
        p.use_smooth = True
    m.materials.append(bpy.data.materials.new(name))
    ob = body.copy()
    ob.data = m
    ob.name = name
    bpy.context.scene.collection.objects.link(ob)
    ob.vertex_groups.clear()
    for vg in body.vertex_groups:
        ob.vertex_groups.new(name=vg.name)
    ob.vertex_groups["Head"].add(list(range(len(verts))), 1.0, "REPLACE")
    common.export_glb([rig, ob], OUT / "gear" / f"{name}.glb", animations=False)
    print("WREATH", name, len(verts), "verts", sum(len(f) - 2 for f in faces), "tris")


def tube(mesh, path, radii, sides=7, rough=0.0, scale=6.0):
    """A round stick along path; rough: its bark's bumps (a share of the radius)."""
    verts, faces, uvs = mesh
    o, n = len(verts), len(path)
    x = None
    run = 0.0
    for k in range(n):
        d = (path[min(k + 1, n - 1)] - path[max(k - 1, 0)]).normalized()
        if x is None:
            x = d.orthogonal().normalized()
        x = (x - d * x.dot(d)).normalized()
        y = d.cross(x)
        run += (path[k] - path[k - 1]).length if k else 0.0
        for j in range(sides):
            q = 2 * math.pi * j / sides
            r = radii[k] * (1 + rough * rng.uniform(-1, 1))
            verts.append(path[k] + (x * math.cos(q) + y * math.sin(q)) * r)
            uvs.append((j / sides * 0.12, run * scale * 0.3))
    for k in range(n - 1):
        for j in range(sides):
            p, q = o + k * sides + j, o + k * sides + (j + 1) % sides
            faces.append((p, q, q + sides, p + sides))
    faces.append(tuple(o + (n - 1) * sides + j for j in range(sides)))
    faces.append(tuple(o + sides - 1 - j for j in range(sides)))


def bez(p, n):
    out = []
    for k in range(n + 1):
        t = k / n
        out.append(p[0] * (1 - t) ** 3 + p[1] * (3 * (1 - t) ** 2 * t) + p[2] * (3 * (1 - t) * t * t) + p[3] * t ** 3)
    return out


# --- the twigs: three woven round one another, all the way round, and loose ends sticking out ------
wood = ([], [], [])
for s in range(3):
    path, rr = [], []
    for k in range(121):
        an = 2 * math.pi * k / 120
        w = 7 * an + 2 * math.pi * s / 3
        path.append(at(an, 0.0055 + 0.0048 * math.cos(w), 0.0075 * math.sin(w))[0])
        rr.append(0.0046 - 0.0006 * s)
    tube(wood, path, rr, rough=0.10)
for k in range(15):
    an = rng.uniform(0, 2 * math.pi)
    if abs((an + math.pi) % (2 * math.pi) - math.pi) < 0.35:
        continue                                        # (none over the eyes)
    way = rng.choice((-1, 1))
    p0, d = at(an, 0.007, rng.uniform(-0.004, 0.005))
    t = UP.cross(d) * way
    ln = rng.uniform(0.03, 0.055)
    lift = rng.uniform(-0.1, 0.6)
    tube(wood, bez([p0, p0 + t * ln * 0.4 + d * 0.004, p0 + t * ln * 0.7 + d * 0.010 + UP * ln * lift * 0.5,
                    p0 + t * ln + d * 0.014 + UP * ln * lift], 6), [0.0026 - 0.0018 * i / 6 for i in range(7)], 5, 0.12)


# --- oak leaves: a lobed outline either side of a raised midrib -------------------------------------
def leaf(mesh, foot, way, face, length, curl, fold):
    verts, faces, uvs = mesh
    o, m = len(verts), 14
    side = way.cross(face).normalized()
    for k in range(m + 1):
        t = k / m
        w = 0.0 if k == 0 else length * 0.30 * math.sin(math.pi * min(1.0, 0.10 + 0.86 * t)) ** 0.7 * (0.70 + 0.38 * abs(math.sin(math.pi * 3.5 * t)))
        if k == m:
            w = length * 0.03
        c = foot + way * (length * t) + face * (curl * length * (t - 0.35 * t * t * 2))
        for x in (-1, -0.5, 0, 0.5, 1):
            wave = 0.10 * w * math.sin(9 * t + 2 * x)
            verts.append(c + side * (x * w) + face * (fold * abs(x) * w + wave * abs(x)))
            uvs.append((0.2 + 0.05 * x + 0.01 * rng.random(), 0.2 + 0.2 * t))
    for k in range(m):
        for j in range(4):
            q = o + k * 5 + j
            faces.append((q, q + 1, q + 6, q + 5))


green, turned = ([], [], []), ([], [], [])
COUNT = 46
for i in range(COUNT):
    an = 2 * math.pi * (i + rng.uniform(-0.3, 0.3)) / COUNT
    row = i % 2
    foot, d = at(an, 0.010 + 0.003 * row, 0.004 if row else -0.003)
    # They all lie back along the wreath, from the brow round to the nape on both sides.
    back = UP.cross(d) * (1 if math.sin(an) >= 0 else -1)
    b = abs((an + math.pi) % (2 * math.pi) - math.pi)   # 0 the face
    tilt = rng.uniform(0.35, 0.85) if row else rng.uniform(-0.45, 0.05)
    if b < 0.5:
        tilt = rng.uniform(0.7, 1.1) if row else rng.uniform(0.0, 0.3)       # (clear of the eyes)
    way = (back * math.cos(tilt) + UP * math.sin(tilt) + d * 0.22).normalized()
    face = (d - way * d.dot(way)).normalized()
    leaf(turned if rng.random() < 0.28 else green, foot, way, face, rng.uniform(0.040, 0.056), rng.uniform(-0.05, 0.22), rng.uniform(0.12, 0.4))

# Acorns in pairs, by each antler and at the back.
for an in (0.62, -0.60, 2.5, -2.6):
    for k in (-1, 1):
        p, d = at(an + 0.05 * k, 0.017, -0.004 - 0.003 * k)
        w = (UP * -0.8 + d * 0.5 + UP.cross(d) * 0.35 * k).normalized()
        tube(wood, [p, p + w * 0.002, p + w * 0.006, p + w * 0.0075], [0.003, 0.0066, 0.0070, 0.0055], 9, 0.08)
        tube(turned, [p + w * q for q in (0.006, 0.010, 0.014, 0.0175, 0.0195)], [0.0056, 0.0058, 0.0050, 0.0030, 0.0008], 9)

# --- the antlers: from the wreath over the temples, out and up, sweeping back, four points each ------
horn = ([], [], [])
for sg in (1, -1):
    root, d = at(sg * math.radians(58), -0.002, 0.004)
    X, B = Vector((sg, 0, 0)), Vector((0, 1, 0))          # outward, back
    beam = [root, root + X * 0.060 + UP * 0.055 + B * 0.020, root + X * 0.135 + UP * 0.105 + B * 0.075, root + X * 0.085 + UP * 0.235 + B * 0.060]
    pts = bez(beam, 26)
    rr = [0.0158 * (1 - 0.70 * (k / 26) ** 1.1) for k in range(27)]
    rr[0], rr[1] = 0.0205, 0.0185                         # the burr at its foot
    rr[-1] = 0.0015
    rr[-2] = 0.0040
    tube(horn, pts, rr, 10, 0.05)
    # The points: [where on the beam, direction (outward, up, back), length]
    for k, way, ln in ((3, (0.25, 0.55, -0.85), 0.075), (10, (0.35, 0.85, -0.55), 0.085), (17, (0.75, 0.75, -0.15), 0.080), (21, (-0.35, 0.95, 0.25), 0.060)):
        p = pts[k]
        w = (X * way[0] + UP * way[1] + B * way[2]).normalized()
        q = bez([p, p + w * ln * 0.35, p + w * ln * 0.7 + UP * ln * 0.10, p + w * ln + UP * ln * 0.26], 9)
        r0 = rr[k] * 0.80
        tube(horn, q, [r0 * (1 - 0.88 * (i / 9) ** 1.2) for i in range(10)], 8, 0.05)

export("druid_wreath", *wood)
export("druid_leaves", *green)
export("druid_leaves2", *turned)
export("druid_antlers", *horn)
