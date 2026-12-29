"""What the pirates carry (Enemy kinds "pirate", "pirate_captain"): a cutlass and their hats: the
captain's three-cornered one, and beside it the crew's (tricorne_brown, tricorne_black, bicorne_black,
bicorne_red).

  blender -b --python tools/pipeline/pirate_gear.py -- <mh/male/body.glb> <cutlass.glb> <tricorne.glb>

The cutlass: its origin at the grip, along +Z (glTF +Y), like sword.py, its edge toward -Y (glTF
+Z). The hat: in metres on the body's own head, its origin the head bone's (Enemy "head_model").
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import common  # noqa: E402

BODY, CUTLASS, HAT = common.args()[:3]
TAU = math.tau


def material(name, color, metallic, roughness, two=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    m.use_backface_culling = not two
    return m


def mesh(name, vs, fs, mat, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    me.validate()
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    common.select_only([ob])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def tube(name, pts, radii, mat, seg=8):
    vs, fs = [], []
    for i, p in enumerate(pts):
        p = Vector(p)
        d = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        a = d.cross(Vector((1, 0, 0)) if abs(d.x) < 0.8 else Vector((0, 1, 0))).normalized()
        b = d.cross(a)
        vs += [p + (a * math.cos(TAU * k / seg) + b * math.sin(TAU * k / seg)) * radii[i] for k in range(seg)]
    for i in range(len(pts) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
    fs += [tuple(reversed(range(seg))), tuple((len(pts) - 1) * seg + k for k in range(seg))]
    return mesh(name, vs, fs, mat)


# ---- The cutlass: a short, broad, curved blade, clipped at the point; a brass bowl over the hand.
common.reset()
steel = material("steel", (0.62, 0.62, 0.6), 1.0, 0.38)
brass = material("brass", (0.6, 0.42, 0.16), 1.0, 0.42)
leather = material("leather", (0.1, 0.06, 0.04), 0.0, 0.8)
vs, fs = [], []
n, l = 18, 0.6
for i in range(n + 1):
    t = i / n
    z = 0.065 + l * t
    bend = 0.075 * t * t                         # swept back toward the spine
    w = 0.021 + 0.013 * math.sin(math.pi * min(1.0, t * 0.62 + 0.18)) + 0.006 * t
    spine, edge = bend + w, bend - w
    if t > 0.8:                                  # the clipped point
        k = (t - 0.8) / 0.2
        edge = edge + (spine - 0.004 - edge) * k ** 2.2
        spine = spine - 0.012 * k
    th = 0.0042 * (1 - 0.45 * t)
    mid = edge + (spine - edge) * 0.55
    vs += [(0, edge, z), (th, mid, z), (th * 0.9, spine, z), (-th * 0.9, spine, z), (-th, mid, z)]
for i in range(n):
    for k in range(5):
        j = (k + 1) % 5
        fs.append((i * 5 + k, i * 5 + j, i * 5 + 5 + j, i * 5 + 5 + k))
fs += [(4, 3, 2, 1, 0), tuple(n * 5 + k for k in range(5))]
parts = [mesh("blade", vs, fs, steel, False)]
parts.append(tube("grip", [(0, 0.004 * math.sin(k / 6 * math.pi), -0.06 + 0.02 * k) for k in range(7)], [0.0145, 0.0165, 0.0155, 0.0165, 0.0155, 0.016, 0.0145], leather, 10))
parts.append(tube("pommel", [(0, 0, -0.092), (0, 0, -0.086), (0, 0, -0.072), (0, 0, -0.058)], [0.008, 0.017, 0.021, 0.013], brass, 12))
# The bowl: a dish under the blade's foot, drawn down over the knuckles (the edge's side) to the pommel.
vs, fs = [], []
nr, na = 5, 20
for i in range(nr + 1):
    for k in range(na):
        a = TAU * k / na
        r = i / nr
        y, x = -math.cos(a), math.sin(a)
        reach = 0.05 + 0.02 * max(0.0, y * -1)
        vs.append((x * r * 0.043, y * r * reach, 0.066 - 0.024 * r ** 2.2))
for i in range(nr):
    for k in range(na):
        j = (k + 1) % na
        fs.append((i * na + k, i * na + j, (i + 1) * na + j, (i + 1) * na + k))
dish = mesh("dish", vs, fs, brass)
md = dish.modifiers.new("t", "SOLIDIFY")
md.thickness = 0.003
common.select_only([dish])
bpy.ops.object.modifier_apply(modifier="t")
parts.append(dish)
bow = [(0, -0.064, 0.044), (0, -0.074, 0.015), (0, -0.07, -0.02), (0, -0.052, -0.055), (0, -0.02, -0.078), (0, 0.0, -0.08)]
parts.append(tube("bow", bow, [0.008, 0.0085, 0.008, 0.007, 0.006, 0.006], brass, 8))
cut = common.join(parts)
cut.name = "Cutlass"
common.apply_transforms(cut)
common.export_glb([cut], CUTLASS)

# ---- The hat, round the body's own head.
common.reset()
bpy.ops.import_scene.gltf(filepath=BODY, bone_heuristic="BLENDER")
body = bpy.data.objects["Body"]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
V = [body.matrix_world @ v.co for v in body.data.vertices]
TOP = max(v.z for v in V)
tree = BVHTree.FromPolygons(V, [tuple(p.vertices) for p in body.data.polygons])
bone = rig.matrix_world @ rig.data.bones["Head"].head_local
base = TOP - 0.078                               # the hat sits this low, just over the brow
c = Vector((0, 0, base))
hits = []
for k in range(64):
    d = Vector((math.sin(TAU * k / 64), -math.cos(TAU * k / 64), 0))
    h = tree.ray_cast(c + Vector((0, 0.01, 0)) + d * 0.4, -d)[0]
    hits.append(h)
y0 = (max(h.y for h in hits) + min(h.y for h in hits)) / 2
rx, ry = max(h.x for h in hits) + 0.012, (max(h.y for h in hits) - min(h.y for h in hits)) / 2 + 0.012
print("REPORT head", round(TOP, 3), "bone", [round(x, 3) for x in bone], "radii", round(rx, 3), round(ry, 3))
bone_m = material("bone", (0.72, 0.68, 0.56), 0.0, 0.8)
black = material("black", (0.012, 0.01, 0.01), 0.0, 0.95)
red = material("plume", (0.36, 0.03, 0.03), 0.0, 0.95, True)
NA = 72


def at(a, r_add, z):
    return Vector((math.sin(a) * (rx + r_add), y0 - math.cos(a) * (ry + r_add), base + z - bone.z)) - Vector((bone.x, bone.y, 0))


def ball(r, p, m, sc=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=14, ring_count=10, location=p)
    s = bpy.context.object
    s.scale = sc
    s.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return s


def make_hat(path, two, color, trim, trim_metal, skull, plume):
    """`two`: a bicorne (corners over the ears, the front turned up high), else three-cornered; `skull`
    0 none, 1 a small one pinned on, 2 a big one over crossed bones; `plume`: a red feather."""
    felt = material("felt", color, 0.0, 0.95, True)
    braid = material("braid", trim, trim_metal, 0.45 if trim_metal else 0.9, True)

    def brim(a, t):
        """t 0 at the head .. 1 the edge."""
        if two:
            k = (math.sin(a) ** 2) ** 1.6
            out, up = 0.028 + 0.1 * k, 0.172 - 0.105 * k - (0.03 if math.cos(a) < 0 else 0.0) * (1 - k)
        else:       # three corners: the brow and behind each ear, the sides between turned up
            k = (0.5 + 0.5 * math.cos(3 * a)) ** 0.8
            out, up = 0.045 + 0.085 * k, 0.118 - 0.066 * k
        return at(a, 0.004 + out * math.sin(t * math.pi / 2) ** 0.8, -0.012 + up * (1 - math.cos(t * math.pi / 2)))

    vs, fs = [], []
    prof = [(0.0, -0.012), (0.004, 0.02), (0.002, 0.055), (-0.012, 0.086), (-0.045, 0.104), (-0.075, 0.108)]
    for r, z in prof:
        vs += [at(TAU * k / NA, r, z) for k in range(NA)]
    for i in range(len(prof) - 1):
        fs += [(i * NA + k, i * NA + (k + 1) % NA, (i + 1) * NA + (k + 1) % NA, (i + 1) * NA + k) for k in range(NA)]
    fs.append(tuple((len(prof) - 1) * NA + k for k in range(NA)))
    hat = [mesh("crown", vs, fs, felt)]
    vs, fs = [], []
    nt = 10
    for i in range(nt + 1):
        vs += [brim(TAU * k / NA, i / nt) for k in range(NA)]
    for i in range(nt):
        fs += [(i * NA + k, i * NA + (k + 1) % NA, (i + 1) * NA + (k + 1) % NA, (i + 1) * NA + k) for k in range(NA)]
    b = mesh("brim", vs, fs, felt)
    md = b.modifiers.new("t", "SOLIDIFY")
    md.thickness = 0.004
    common.select_only([b])
    bpy.ops.object.modifier_apply(modifier="t")
    hat.append(b)
    hat.append(tube("braid", [brim(TAU * k / NA, 1.0) for k in range(NA + 1)], [0.0055] * (NA + 1), braid, 6))
    hat.append(tube("band", [at(TAU * k / NA, 0.007, 0.012) for k in range(NA + 1)], [0.006] * (NA + 1), braid, 6))
    # The skull: on the side turned up over his left brow, or big in the middle of the front.
    a = 0.0 if two else TAU / 6
    p = brim(a, 0.8 if two else 0.75)
    o = Vector((math.sin(a), -math.cos(a), 0.1)).normalized()
    side = Vector((0, 0, 1)).cross(o).normalized()
    if skull:
        z = Vector((0, 0, 1))
        g = 1.45 if skull == 2 else 1.0
        flat = (1, 0.6, 1) if skull == 2 else (1, 1, 1)
        q = p + o * 0.008 + z * (0.012 if skull == 2 else 0.004)
        hat.append(ball(0.021 * g, q, bone_m, flat))
        hat.append(ball(0.013 * g, q - z * 0.018 * g, bone_m, flat))
        for x in (-0.008, 0.008):
            hat.append(ball(0.0058 * g, q + o * (0.0185 * g * flat[1]) + side * x * g, black))
        if skull == 2:
            for s in (-1, 1):
                u = (side * s + z * 0.5).normalized()
                c0 = q - z * 0.038 + o * 0.006
                hat.append(tube("bone", [c0 - u * 0.042, c0 + u * 0.042], [0.0052, 0.0052], bone_m, 6))
                for e in (-1, 1):
                    hat.append(ball(0.0085, c0 + u * 0.044 * e, bone_m))
    if plume:
        vs, fs = [], []
        root = brim(a, 0.8) - o * 0.01
        back = Vector((math.sin(a + 1.5), -math.cos(a + 1.5), 0)).normalized()
        m = 16
        for i in range(m + 1):
            t = i / m
            q = root + back * (0.02 + 0.26 * t) + Vector((0, 0, 0.05 + 0.13 * math.sin(t * 2.2)))
            w = 0.036 * math.sin(math.pi * min(1, 0.12 + t * 0.88)) ** 0.7 * (1 + 0.16 * math.sin(i * 2.4))
            up = Vector((0, 0, 1)) * 0.8 + o * 0.5
            vs += [q - up * w, q + o * 0.006, q + up * w]
        for i in range(m):
            for k in range(2):
                fs.append((i * 3 + k, i * 3 + k + 1, i * 3 + 4 + k, i * 3 + 3 + k))
        hat.append(mesh("plume", vs, fs, red))
    hat = common.join(hat)
    hat.name = Path(path).stem.capitalize()
    common.apply_transforms(hat)
    common.export_glb([hat], path)
    print("REPORT", path, "tris", sum(len(p.vertices) - 2 for p in hat.data.polygons))
    bpy.data.objects.remove(hat)


DIR = Path(HAT).parent
GOLD, LINEN = (0.55, 0.38, 0.12), (0.5, 0.45, 0.35)
make_hat(HAT, False, (0.022, 0.018, 0.018), GOLD, 0.8, 1, True)                      # the captain's
make_hat(str(DIR / "tricorne_brown.glb"), False, (0.085, 0.045, 0.024), (0.03, 0.018, 0.012), 0.0, 0, False)
make_hat(str(DIR / "tricorne_black.glb"), False, (0.02, 0.019, 0.022), LINEN, 0.0, 1, False)
make_hat(str(DIR / "bicorne_black.glb"), True, (0.018, 0.016, 0.017), LINEN, 0.0, 2, False)
make_hat(str(DIR / "bicorne_red.glb"), True, (0.17, 0.02, 0.02), GOLD, 0.5, 2, False)
