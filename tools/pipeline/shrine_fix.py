"""Repairs two of the generated road shrines (game_src/batch32.sh, Settlement.SHRINES).

  blender -b --python tools/pipeline/shrine_fix.py -- desert|mediterranean <in.glb> <out.glb>

desert: a fifth column that had grown between the others is cut out; a brass oil lamp burns on a
block under the dome. mediterranean: the bowl under the pediment is cut out; an amphora on a marble
block in its place.
"""
import math
import sys

import bpy
import bmesh

kind, src, out = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = next(o for o in bpy.data.objects if o.type == "MESH")


def cut(lo, hi):
    """Takes out every face whose middle lies in the box."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    m = ob.matrix_world
    gone = [f for f in bm.faces if all(lo[i] < (m @ f.calc_center_median())[i] < hi[i] for i in range(3))]
    print("CUT", len(gone), "faces")
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()


def mat(name, color, rough, metal=0.0, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def add(name, verts, faces, m, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    for p in me.polygons:
        p.use_smooth = smooth
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def lathe(name, at, prof, m, n=24):
    """(radius, height) pairs turned about the vertical through `at`."""
    v = [(at[0] + r * math.cos(2 * math.pi * j / n), at[1] + r * math.sin(2 * math.pi * j / n), at[2] + z) for r, z in prof for j in range(n)]
    f = [(k * n + j, k * n + (j + 1) % n, (k + 1) * n + (j + 1) % n, (k + 1) * n + j) for k in range(len(prof) - 1) for j in range(n)]
    return add(name, v, f, m)


def tube(name, pts, r, m, n=8):
    from mathutils import Vector
    pts = [Vector(p) for p in pts]
    v, f = [], []
    for k, p in enumerate(pts):
        d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
        x = Vector((0, 1, 0)).cross(d).normalized()
        y = d.cross(x)
        rr = r[k] if isinstance(r, list) else r
        v += [tuple(p + (x * math.cos(2 * math.pi * j / n) + y * math.sin(2 * math.pi * j / n)) * rr) for j in range(n)]
    for k in range(len(pts) - 1):
        f += [(k * n + j, k * n + (j + 1) % n, (k + 1) * n + (j + 1) % n, (k + 1) * n + j) for j in range(n)]
    return add(name, v, f, m)


def block(name, lo, hi, m, bevel=0.008):
    v = [(x, y, z) for z in (lo[2], hi[2]) for y in (lo[1], hi[1]) for x in (lo[0], hi[0])]
    o = add(name, v, [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)], m, False)
    md = o.modifiers.new("b", "BEVEL")
    md.width = bevel
    md.segments = 2
    return o


if kind == "desert":
    cut((0.150, -0.135, -0.4035), (0.42, 0.085, -0.035))
    cut((0.300, -0.075, -0.47), (0.42, 0.075, -0.30))                    # (its foot, down the base's edge)
    cut((0.215, -0.13, -0.06), (0.42, 0.11, 0.022))                      # (and its head, under the cornice)
    mud = mat("mud", (0.175, 0.105, 0.072), 0.95)
    brass = mat("brass", (0.72, 0.42, 0.12), 0.35, 0.9)
    edge = [(0.14, -0.4035), (0.305, -0.4035), (0.328, -0.411), (0.345, -0.428), (0.362, -0.452), (0.385, -0.49), (0.14, -0.49)]
    k = len(edge)                                                        # (over the hole it left: the base's own outline)
    add("patch", [(x, y, z) for y in (-0.145, 0.095) for x, z in edge],
        [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))] + [(j, j + k, (j + 1) % k + k, (j + 1) % k) for j in range(k)], mud, False)
    c = (0.0, 0.0)
    block("lintel", (0.165, -0.17, -0.040), (0.234, 0.15, 0.045), mud, 0.006)     # (the cornice closed again where its head hung)
    block("plinth", (c[0] - 0.085, c[1] - 0.085, -0.42), (c[0] + 0.085, c[1] + 0.085, -0.225), mud, 0.012)
    z = -0.225
    lathe("lamp", (c[0], c[1], z), [(0.0, 0.0), (0.04, 0.0), (0.042, 0.006), (0.018, 0.016), (0.018, 0.022), (0.045, 0.034), (0.058, 0.050),
                                    (0.052, 0.066), (0.030, 0.076), (0.026, 0.080), (0.016, 0.092), (0.006, 0.100), (0.008, 0.106), (0.0, 0.112)], brass)
    tube("spout", [(c[0] + 0.045, c[1], z + 0.045), (c[0] + 0.075, c[1], z + 0.052), (c[0] + 0.095, c[1], z + 0.068), (c[0] + 0.106, c[1], z + 0.078)], [0.018, 0.013, 0.010, 0.011], brass)
    tube("handle", [(c[0] - 0.05 - 0.028 * math.sin(math.pi * t / 8), c[1], z + 0.036 + 0.034 * t / 8) for t in range(9)], 0.005, brass)
    lathe("flame", (c[0] + 0.107, c[1], z + 0.080), [(0.0, 0.0), (0.009, 0.008), (0.010, 0.016), (0.006, 0.030), (0.0, 0.045)], mat("flame", (1.0, 0.55, 0.12), 1.0, 0.0, 4.0), 10)
else:
    cut((-0.115, -0.165, -0.352), (0.125, 0.085, -0.02))
    marble = mat("marble", (0.62, 0.60, 0.56), 0.6)
    clay = mat("clay", (0.50, 0.17, 0.065), 0.55)
    black = mat("glaze", (0.025, 0.02, 0.018), 0.3)
    block("floor", (-0.12, -0.17, -0.40), (0.13, 0.09, -0.343), marble)
    block("plinth", (-0.07, -0.10, -0.40), (0.08, 0.05, -0.255), marble)
    at = (0.005, -0.025, -0.255)
    prof = [(0.0, 0.0), (0.030, 0.0), (0.031, 0.008), (0.017, 0.016), (0.030, 0.040), (0.052, 0.085), (0.062, 0.125), (0.058, 0.160),
            (0.036, 0.190), (0.022, 0.205), (0.020, 0.245), (0.028, 0.258), (0.030, 0.266), (0.020, 0.266), (0.016, 0.240)]
    lathe("amphora", at, prof, clay, 28)
    for a, b in ((0.100, 0.112), (0.146, 0.158)):                      # two black bands, a meander's worth of ticks between
        def r_at(z):
            for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
                if z0 <= z <= z1 and z1 > z0:
                    return r0 + (r1 - r0) * (z - z0) / (z1 - z0) + 0.0012
        lathe("band", at, [(r_at(a), a), (r_at((a + b) / 2), (a + b) / 2), (r_at(b), b)], black, 28)
    for j in range(14):
        q = 2 * math.pi * j / 14
        for s in range(3):
            aa, zz = q + 0.11 * s, 0.117 + 0.011 * (s % 2)
            rr = 0.0632
            v = [(at[0] + rr * math.cos(aa + dx), at[1] + rr * math.sin(aa + dx), at[2] + zz + dz) for dx, dz in ((0, 0), (0.09, 0), (0.09, 0.011), (0, 0.011))]
            add("tick", v, [(0, 1, 2, 3)], black, False)
    for sg in (1, -1):
        tube("ear", [(at[0] + sg * x, at[1], at[2] + z) for x, z in ((0.020, 0.250), (0.040, 0.254), (0.056, 0.240), (0.060, 0.210), (0.054, 0.170))], 0.0055, clay)
bpy.ops.object.select_all(action="DESELECT")
for o in list(bpy.data.objects):
    if o.type != "MESH":
        continue
    bpy.context.view_layer.objects.active = o
    for md in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=md.name)
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = ob
bpy.ops.object.join()
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
