"""What some enemies fight with: the hoplite's spear, the nomad's scimitar, the abomination's cleaver.

  blender -b --python tools/pipeline/foe_arms.py

Each with its origin at the grip, along +Z (glTF +Y) like sword.py's, its edge toward -Y (glTF +Z),
into game/assets/weapons. "steel" is turned into worn steel by the game (Humanoid._worn_steel).
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import common  # noqa: E402

OUT = Path(__file__).parents[2] / "game/assets/weapons"
TAU = math.tau


def material(name, color, metallic, roughness):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    m.use_backface_culling = True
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


def rod(name, prof, mat, seg=10, y=lambda z: 0.0, flat=1.0, smooth=True):
    """A turned piece along Z: prof [(z, radius)]; y(z) bends it, flat < 1 thins it across."""
    vs, fs = [], []
    for z, r in prof:
        vs += [(math.cos(TAU * k / seg) * r * flat, y(z) + math.sin(TAU * k / seg) * r, z) for k in range(seg)]
    for i in range(len(prof) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
    fs += [tuple(reversed(range(seg))), tuple((len(prof) - 1) * seg + k for k in range(seg))]
    return mesh(name, vs, fs, mat, smooth)


def blade(name, rows, mat, thick=0.55, edge=None):
    """rows: (z, edge y, back y, half thickness): a wedge, `thick` of the way to its back the thickest;
    `edge`: the ground bevel's own material."""
    vs, fs = [], []
    for z, e, s, th in rows:
        mid = e + (s - e) * thick
        vs += [(0, e, z), (th, mid, z), (th * 0.9, s, z), (-th * 0.9, s, z), (-th, mid, z)]
    for i in range(len(rows) - 1):
        for k in range(5):
            j = (k + 1) % 5
            fs.append((i * 5 + k, i * 5 + j, i * 5 + 5 + j, i * 5 + 5 + k))
    fs += [(4, 3, 2, 1, 0), tuple((len(rows) - 1) * 5 + k for k in range(5))]
    ob = mesh(name, vs, fs, mat, False)
    if edge:
        ob.data.materials.append(edge)
        for p in ob.data.polygons:
            if len(p.vertices) == 4 and any(v % 5 == 0 for v in p.vertices):
                p.material_index = 1
    return ob


def save(parts, name):
    ob = common.join(parts)
    ob.name = name.capitalize()
    common.apply_transforms(ob)
    common.export_glb([ob], OUT / f"{name}.glb")
    print("REPORT", name, "tris", sum(len(p.vertices) - 2 for p in ob.data.polygons))


# ---- The spear: an ash shaft, its grip where the hand is in a fight (Humanoid.SPEAR_CHOKE), a leaf-shaped head, a bronze butt spike.
common.reset()
steel = material("steel", (0.6, 0.6, 0.58), 1.0, 0.4)
bronze = material("bronze", (0.5, 0.34, 0.15), 1.0, 0.45)
ash = material("ash", (0.2, 0.12, 0.06), 0.0, 0.8)
wrap = material("wrap", (0.1, 0.05, 0.035), 0.0, 0.85)
parts = [rod("shaft", [(-0.78, 0.0125), (-0.3, 0.0145), (0.3, 0.0145), (1.06, 0.0115)], ash, 10)]
parts.append(rod("grip", [(0.29 + 0.022 * k, 0.0175 if k % 2 else 0.0162) for k in range(11)], wrap, 10))
parts.append(rod("butt", [(-0.95, 0.001), (-0.9, 0.007), (-0.82, 0.0105), (-0.815, 0.018), (-0.795, 0.018), (-0.785, 0.0155), (-0.74, 0.015)], bronze, 8))
parts.append(rod("socket", [(1.0, 0.0145), (1.015, 0.019), (1.03, 0.0155), (1.12, 0.0105), (1.15, 0.007)], bronze, 10))
# The leaf: a diamond section, its midrib running to the point.
vs, fs = [], []
n, ln = 14, 0.27
for i in range(n + 1):
    t = i / n
    w = 0.034 * math.sin(math.pi * min(1.0, 0.1 + 0.9 * t) ** 0.62) ** 0.9 if i < n else 0.0006
    th = 0.0075 * (1 - t) ** 0.7 + 0.0006
    z = 1.10 + ln * t
    vs += [(0, -w, z), (th, 0, z), (0, w, z), (-th, 0, z)]
for i in range(n):
    for k in range(4):
        j = (k + 1) % 4
        fs.append((i * 4 + k, i * 4 + j, i * 4 + 4 + j, i * 4 + 4 + k))
fs += [(3, 2, 1, 0), tuple(n * 4 + k for k in range(4))]
parts.append(mesh("leaf", vs, fs, steel, False))
save(parts, "spear")

# ---- The scimitar: a long slender curve widening toward a raked point, a brass cross-guard, a hooked pommel.
common.reset()
steel = material("steel", (0.64, 0.64, 0.62), 1.0, 0.36)
brass = material("brass", (0.6, 0.42, 0.16), 1.0, 0.42)
horn = material("horn", (0.09, 0.055, 0.035), 0.0, 0.55)
rows = []
for i in range(25):
    t = i / 24
    bend = 0.16 * t ** 2.1 - 0.018 * math.sin(math.pi * t)
    w = 0.0165 + 0.011 * math.exp(-((t - 0.74) / 0.17) ** 2)
    e, s = bend - w, bend + w
    if t > 0.78:                                  # the back falls to the point
        k = (t - 0.78) / 0.22
        s = s + (e + 0.0015 - s) * k ** 1.5
    rows.append((0.07 + 0.72 * t, e, s, 0.0042 * (1 - 0.5 * t)))
parts = [blade("blade", rows, steel)]
bend = lambda z: 0.016 * (min(0.0, z + 0.03) / 0.07) ** 2 * -1                          # noqa: E731
parts.append(rod("grip", [(-0.085, 0.0135), (-0.06, 0.0165), (-0.03, 0.0158), (0.0, 0.0165), (0.03, 0.0155), (0.058, 0.014)], horn, 10, bend))
parts.append(rod("pommel", [(-0.118, 0.008), (-0.112, 0.016), (-0.096, 0.019), (-0.08, 0.0145)], brass, 10, bend))
parts.append(rod("collar", [(0.05, 0.0165), (0.056, 0.0205), (0.07, 0.0205), (0.078, 0.012)], brass, 12))
cross = rod("cross", [(-0.066, 0.005), (-0.062, 0.0095), (-0.05, 0.007), (-0.015, 0.0085), (0.015, 0.0085), (0.05, 0.007), (0.062, 0.0095), (0.066, 0.005)], brass, 8)
cross.rotation_euler = (math.pi / 2, 0, 0)
cross.location = (0, 0, 0.062)
parts.append(cross)
save(parts, "scimitar")

# ---- The cleaver: a slab of rusty iron as long as a forearm, nicked along its edge, a hole at the far corner.
common.reset()
iron = material("iron", (0.075, 0.062, 0.055), 0.55, 0.62)
ground = material("ground", (0.42, 0.40, 0.37), 0.9, 0.42)
wood = material("wood", (0.13, 0.075, 0.04), 0.0, 0.85)
rivet = material("rivet", (0.22, 0.19, 0.17), 1.0, 0.5)
NICKS = {6: 0.012, 11: 0.02, 12: 0.009, 17: 0.014}
rows = [(0.085, -0.02, 0.022, 0.006), (0.115, -0.026, 0.026, 0.006)]
for i in range(22):
    t = i / 21
    e = -0.135 - 0.02 * math.sin(math.pi * t * 0.9) + NICKS.get(i, 0.0)
    rows.append((0.125 + 0.36 * t, e, 0.030 + 0.006 * t, 0.0065))
rows.append((0.497, -0.105, 0.026, 0.005))
parts = [blade("blade", rows, iron, 0.16, ground)]
parts.append(rod("grip", [(-0.12, 0.016), (-0.112, 0.022), (-0.08, 0.019), (-0.02, 0.0175), (0.05, 0.019), (0.09, 0.021), (0.096, 0.017)], wood, 10, flat=0.75))
for z in (-0.07, 0.0, 0.065):
    r = rod("rivet", [(-0.0165, 0.004), (-0.0155, 0.006), (0.0155, 0.006), (0.0165, 0.004)], rivet, 8)
    r.rotation_euler = (0, math.pi / 2, 0)
    r.location = (0, 0, z)
    parts.append(r)
hole = rod("hole", [(-0.0068, 0.014), (0.0068, 0.014)], material("hole", (0.01, 0.008, 0.007), 0.0, 1.0), 14)
hole.rotation_euler = (0, math.pi / 2, 0)
hole.location = (0, -0.002, 0.45)
parts.append(hole)
save(parts, "cleaver")
