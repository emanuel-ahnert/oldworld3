"""The shaman's feather headdress for the MakeHuman body: a war bonnet of eagle feathers.

  blender -b --python tools/pipeline/mh_headdress.py -- <male/body.glb> <out_dir>

Writes gear/shaman_feathers.glb (the feathers round the crown, white with dark tips, red cloth
wound round their feet and down at each foot; ermine tails at the temples) and
gear/shaman_brow.glb (the beaded brow band and a rosette at each temple), both on the head bone.
shaders/cloth.gdshaderinc draws them (kinds 6 and 7) from the UVs. Feathers: floor(x) 0 a feather,
1 the down at its foot, 2 an ermine tail; fract(x) across; floor(y) its number, fract(y) from foot
to tip. Beads: x along the band and y across it, in beads.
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
GLB, OUT = Path(a[0]), Path(a[1])
(OUT / "gear").mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(GLB), bone_heuristic="BLENDER")
body = bpy.data.objects["Body"]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
V = [body.matrix_world @ v.co for v in body.data.vertices]
TOP = max(v.z for v in V)
tree = BVHTree.FromPolygons(V, [tuple(p.vertices) for p in body.data.polygons])
LOW, HIGH = TOP - 0.090, TOP - 0.056                 # the band, on the forehead under the hairline
AXIS = Vector((0, 0.006, 0))
N = 128
rng = random.Random(4)


def around(an, z, off):
    """The point off m outside the head at angle an (0 the face, positive the left) and height z."""
    d = Vector((math.sin(an), -math.cos(an), 0))
    hit = tree.ray_cast(AXIS + Vector((0, 0, z)) + d * 0.3, -d)[0]
    r = (hit - AXIS - Vector((0, 0, z))).length if hit else 0.09
    return AXIS + Vector((0, 0, z)) + d * (r + off), d


def export(name, verts, faces, uvs):
    m = bpy.data.meshes.new(name)
    m.from_pydata([body.matrix_world.inverted() @ v for v in verts], [], faces)
    uv = m.uv_layers.new(name="UVMap")
    for lp in m.loops:
        uv.data[lp.index].uv = uvs[lp.vertex_index]
    at = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for c in at.data:
        c.color = (1, 1, 0.5, 0.5)
    m.color_attributes.active_color = at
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
    print("HEADDRESS", name, len(verts), "verts", sum(len(f) - 2 for f in faces), "tris")


def ss(lo, hi, x):
    t = min(max((x - lo) / (hi - lo), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# --- the band ------------------------------------------------------------------------------------
BEAD = 0.0024
verts, faces, uvs = [], [], []
# (Its height over the skin, smoothed round the head: a stiff band, not the skull's bumps.)
rad = [max((around(2 * math.pi * j / N, z, 0)[0] - AXIS - Vector((0, 0, z))).length for z in (LOW, HIGH)) for j in range(N)]
for _ in range(6):
    rad = [max(rad[j], (rad[j - 1] + rad[(j + 1) % N]) / 2) for j in range(N)]


def band(an, z, off):
    j = (an / (2 * math.pi) * N) % N
    k = int(j)
    r = rad[k % N] * (1 - j + k) + rad[(k + 1) % N] * (j - k)
    d = Vector((math.sin(an), -math.cos(an), 0))
    return AXIS + Vector((0, 0, z)) + d * (r + off), d


rows = [(LOW, 0.006, 0.0), (LOW + 0.001, 0.0125, 0.0), (HIGH - 0.001, 0.0125, 1.0), (HIGH, 0.006, 1.0)]
circ = 2 * math.pi * sum(rad) / N
wide = round(circ / BEAD / 28) * 28                   # (whole repeats of the pattern: no seam)
tall = round((HIGH - LOW) / BEAD)
for z, off, v in rows:
    for j in range(N + 1):
        verts.append(band(2 * math.pi * j / N, z, off)[0])
        uvs.append((j / N * wide, v * tall))
for k in range(len(rows) - 1):
    for j in range(N):
        q = k * (N + 1) + j
        faces.append((q, q + 1, q + N + 2, q + N + 1))
for sg in (1, -1):                                    # the rosettes: rings of beads
    c, d = band(sg * math.radians(68), (LOW + HIGH) / 2, 0.0155)
    t = Vector((0, 0, 1)).cross(d)
    o, rings = len(verts), 6
    for k in range(rings + 1):
        r = 0.025 * k / rings
        for j in range(25):
            q = 2 * math.pi * j / 24
            verts.append(c + (t * math.cos(q) + Vector((0, 0, 1)) * math.sin(q)) * r + d * (0.004 * (1 - (k / rings) ** 2)))
            uvs.append((j / 24 * 56, 0.001 + (1 - k / rings) * tall * 0.5))
    for k in range(rings):
        for j in range(24):
            q = o + k * 25 + j
            faces.append((q, q + 1, q + 26, q + 25))
export("shaman_brow", verts, faces, uvs)

# --- the feathers --------------------------------------------------------------------------------
verts, faces, uvs = [], [], []
UP = Vector((0, 0, 1))


def strip(foot, way, face, length, width, bend, num, kind, segs, cup):
    """A flat piece from foot along way, its broad side to `face`, bending over toward it."""
    o = len(verts)
    side = way.cross(face).normalized()
    for k in range(segs + 1):
        t = k / segs
        if kind == 0:
            w = width * (0.16 + 0.84 * ss(0.03, 0.30, t)) * (1 - 0.10 * t) * math.sqrt(max(0.0, 1 - ((t - 0.80) / 0.205) ** 2) if t > 0.80 else 1.0)
        else:
            w = width * (0.35 + 0.65 * ss(0, 0.5, t))
        c = foot + way * (length * t) + face * (bend * t * t)
        for x in (-1, -0.5, 0, 0.5, 1):
            verts.append(c + side * (x * w / 2) - face * (cup * abs(x) * w))
            uvs.append((kind + 0.5 + 0.48 * x, num + 0.005 + 0.99 * t))
    for k in range(segs):
        for j in range(4):
            q = o + k * 5 + j
            faces.append((q, q + 1, q + 6, q + 5))




def LEAN(b):
    """How far a feather b degrees round from the brow leans out from the head (degrees)."""
    return 2 + 26 * ss(10, 85, b) + 30 * ss(95, 180, b)


def SWEEP(b):
    """And how far back."""
    return 0.42 - 0.12 * ss(60, 180, b)


COUNT = 17                                           # few and large, leaning back over the head
for i in range(COUNT):
    an = 2 * math.pi * (i / COUNT)
    an = an - 2 * math.pi if an > math.pi else an
    b = abs(math.degrees(an))
    foot, d = band(an, HIGH - 0.010, 0.0075 + 0.0022 * (i % 2))
    # Fanned out to the sides, all of them swept back, lowest at the back of the head.
    lean = math.radians(LEAN(b) + rng.uniform(-1.5, 1.5))
    way = (UP * math.cos(lean) + d * math.sin(lean) + Vector((0, SWEEP(b), 0))).normalized()
    way = (way + Vector((d.y, -d.x, 0)) * rng.uniform(-0.025, 0.025)).normalized()
    face = (d - way * d.dot(way)).normalized()
    length = 0.365 - 0.035 * ss(20, 100, b) - 0.03 * ss(110, 180, b) + rng.uniform(-0.006, 0.006)
    # (the front ones curve back too, the others outward)
    strip(foot, way, face, length, 0.096, -0.030 + 0.058 * ss(25, 100, b), i, 0, 16, 0.10)
    strip(foot + d * 0.003 + way * 0.036, way, face, 0.080, 0.054, 0.010, i, 1, 4, 0.12)
# The red cloth the feathers stand in: a ring behind their feet (no hair to be seen between them).
o = len(verts)
for k in range(4):
    for j in range(N + 1):
        an = 2 * math.pi * j / N
        b = abs(math.degrees(an if an <= math.pi else an - 2 * math.pi))
        lean = math.radians(LEAN(b))
        p, d = band(an, HIGH - 0.008, 0.0045)
        verts.append(p + (UP * math.cos(lean) + d * math.sin(lean) + Vector((0, SWEEP(b), 0))).normalized() * 0.0135 * k)
        uvs.append((0.7, COUNT + 0.02 + 0.03 * k))
for k in range(3):
    for j in range(N):
        q = o + k * (N + 1) + j
        faces.append((q, q + 1, q + N + 2, q + N + 1))
# The ermine tails: from under each rosette, hanging in front of the ears.
for sg in (1, -1):
    for k, deg in enumerate((60, 69, 78)):
        top, d = band(sg * math.radians(deg), LOW + 0.006, 0.013)
        o, m = len(verts), 12
        ln = 0.150 + 0.018 * k
        for s_ in range(m + 1):
            t = s_ / m
            r = 0.0058 * (0.6 + 0.4 * ss(0, 0.15, t)) * (1 - 0.75 * ss(0.86, 1.0, t))
            c = top - UP * (ln * t) + d * (0.012 * math.sin(math.pi * min(t * 1.2, 1)) + 0.002)
            e = Vector((0, 0, 1)).cross(d)
            for j in range(9):
                q = 2 * math.pi * j / 8
                verts.append(c + (e * math.cos(q) + d * math.sin(q)) * r)
                uvs.append((2.02 + 0.96 * j / 8, k + 3 * (sg > 0) + 0.005 + 0.99 * t))
        for s_ in range(m):
            for j in range(8):
                q = o + s_ * 9 + j
                faces.append((q, q + 1, q + 10, q + 9))
export("shaman_feathers", verts, faces, uvs)
