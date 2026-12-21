"""The blacksmith's hammer (Villager: the smith holds it, world/villager.gd BLACKSMITH_LOOK): a
cross-peen forging hammer, a hardwood handle with an iron head, square and flat-faced on one
side, drawn out to a wedge (the peen, its edge across the handle) on the other. Made like the
other one-handed weapons: the grip at the origin, the handle up Blender +Z, real size in metres.

    blender -b -P tools/pipeline/smith_hammer.py -- OUT.glb HEWN.png
"""
import bpy, bmesh, sys, math
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, HEWN = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, rgb, rough, metal=0.0, tex=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if tex:
        im = bpy.data.images.load(tex)
        px = np.array(im.pixels[:], dtype=np.float32).reshape(-1, 4)
        px[:, :3] *= np.array(rgb, dtype=np.float32)
        im.pixels[:] = px.ravel()
        im.update()
        im.pack()
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = im
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


WOOD = mat("handle", (0.5, 0.36, 0.24), 0.8, tex=HEWN)
IRON = mat("iron", (0.2, 0.2, 0.21), 0.45, 0.6)
DARK = mat("iron_dark", (0.09, 0.09, 0.095), 0.6, 0.5)


def obj(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# The handle: an oval section, a little thicker toward its butt, flaring where it meets the head.
bm = bmesh.new()
rings = [(-0.11, 0.019, 0.016), (-0.08, 0.017, 0.014), (0.2, 0.015, 0.012), (0.33, 0.016, 0.013), (0.37, 0.018, 0.015)]
N = 10
vs = []
for z, rx, ry in rings:
    vs.append([bm.verts.new((rx * math.cos(2 * math.pi * k / N), ry * math.sin(2 * math.pi * k / N), z)) for k in range(N)])
for a, b in zip(vs, vs[1:]):
    for k in range(N):
        bm.faces.new((a[k], a[(k + 1) % N], b[(k + 1) % N], b[k]))
bm.faces.new(list(reversed(vs[0])))
uv = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for l in f.loops:
        c = l.vert.co
        l[uv].uv = (math.atan2(c.y, c.x) / math.pi * 0.08, c.z * 1.5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
handle = obj("handle", bm, WOOD)

# The head, across the handle along Y: the face side (-Y) a square block with chamfered edges,
# the peen side (+Y) thinning in Z to a blunt edge that runs along X (across the handle's line).
HZ0, HZ1 = 0.355, 0.445       # its height on the handle
W = 0.052                     # its width (X)
bm = bmesh.new()
def ring(y, hx, z0, z1, ch=0.0):
    """A section at y: a rectangle hx wide (half), z0..z1, its corners chamfered by ch."""
    pts = [(-hx + ch, z0), (hx - ch, z0), (hx, z0 + ch), (hx, z1 - ch), (hx - ch, z1), (-hx + ch, z1), (-hx, z1 - ch), (-hx, z0 + ch)]
    return [bm.verts.new((x, y, z)) for x, z in pts]
zc = (HZ0 + HZ1) / 2
secs = [
    ring(-0.072, W / 2 - 0.004, HZ0 + 0.004, HZ1 - 0.004, 0.008),   # the striking face (a little smaller: dressed)
    ring(-0.066, W / 2, HZ0, HZ1, 0.008),
    ring(-0.02, W / 2, HZ0, HZ1, 0.006),
    ring(0.02, W / 2 - 0.002, HZ0 + 0.004, HZ1 - 0.004, 0.006),    # the eye's cheeks, slightly waisted
    ring(0.05, W / 2, HZ0 + 0.008, HZ1 - 0.008, 0.005),
    ring(0.092, W / 2 + 0.004, zc - 0.007, zc + 0.007, 0.002),       # the peen: wide and thin
]
M = len(secs[0])
for a, b in zip(secs, secs[1:]):
    for k in range(M):
        bm.faces.new((a[k], a[(k + 1) % M], b[(k + 1) % M], b[k]))
bm.faces.new(list(reversed(secs[0])))
bm.faces.new(secs[-1])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
uv = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for l in f.loops:
        c = l.vert.co
        l[uv].uv = (c.x * 4 + c.y * 4, c.z * 4)
head = obj("head", bm, IRON)
# A wedge driven into the top of the handle through the eye, and a band of darker iron
# round the face (where it has been struck).
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    v.co.x *= 0.004
    v.co.y *= 0.026
    v.co.z = HZ1 + 0.002 if v.co.z > 0 else HZ1 - 0.01
bm.loops.layers.uv.new("UVMap")
wedge = obj("wedge", bm, DARK)

for ob in (handle, head, wedge):
    ob.select_set(True)
bpy.context.view_layer.objects.active = handle
bpy.ops.object.join()
handle.name = "SmithHammer"
bpy.ops.object.shade_flat()
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_yup=True,
                          export_image_format="AUTO")
print("HAMMER", OUT)
