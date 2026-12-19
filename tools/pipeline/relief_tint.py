# Usage: blender -b --python tools/pipeline/relief_tint.py -- in.glb out.glb [RAISE] [DARK] [BONE]
# Colours a plate with a relief on its face (a shield's skull) apart: the faces standing out of
# the plate's front by more than RAISE (of the model's height; default 0.035) turn pale bone
# (BONE: brightening, default 1.25), the rest blackened (its texture times DARK, default 0.4),
# keeping their light and dark. The front: glTF +z (Blender -y). A few pixels' soft edge.
import bpy, sys
import numpy as np
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
raise_f = float(argv[2]) if len(argv) > 2 else 0.035
dark = float(argv[3]) if len(argv) > 3 else 0.4
bone = float(argv[4]) if len(argv) > 4 else 1.25
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
me = o.data
mw = o.matrix_world
img = None
for m in me.materials:
    for n in m.node_tree.nodes:
        if n.type == 'BSDF_PRINCIPLED' and n.inputs['Base Color'].is_linked:
            src_node = n.inputs['Base Color'].links[0].from_node
            while src_node.type != 'TEX_IMAGE' and src_node.inputs and any(i.is_linked for i in src_node.inputs):
                src_node = [i for i in src_node.inputs if i.is_linked][0].links[0].from_node
            if src_node.type == 'TEX_IMAGE':
                img = src_node.image
print("RELIEF_TINT image", img.name if img else None, [i.name for i in bpy.data.images])
w, h = img.size
px = np.empty(len(img.pixels), dtype=np.float32)
img.pixels.foreach_get(px)
px = px.reshape(h, w, 4)
vs = [mw @ v.co for v in me.vertices]
ys = [v.z for v in vs]
height = max(ys) - min(ys)
front = lambda p: -p.y
# The plate's front: the depth most front-facing faces have.
nrm_m = mw.to_3x3()
depths = []
faces = []
for f in me.polygons:
    n = (nrm_m @ f.normal).normalized()
    c = mw @ f.center
    faces.append((f, n, c))
    if -n.y > 0.7:
        depths.append(front(c))
plate = float(np.percentile(depths, 35))
uv = me.uv_layers.active.data
mask = np.zeros((h, w), dtype=np.float32)
raised = 0
for f, n, c in faces:
    if front(c) - plate < raise_f * height or -n.y < -0.2:
        continue
    raised += 1
    t = [uv[li].uv for li in f.loop_indices]
    for k in range(1, len(t) - 1):
        a, b, d = np.array(t[0]), np.array(t[k]), np.array(t[k + 1])
        lo = np.floor(np.minimum(np.minimum(a, b), d) * [w, h]).astype(int) - 1
        hi = np.ceil(np.maximum(np.maximum(a, b), d) * [w, h]).astype(int) + 1
        lo = np.clip(lo, 0, [w - 1, h - 1])
        hi = np.clip(hi, 0, [w - 1, h - 1])
        X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        P = np.stack([(X + 0.5) / w, (Y + 0.5) / h], -1)
        v0, v1, v2 = b - a, d - a, P - a
        den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-12:
            continue
        s = (v2[..., 0] * v1[1] - v1[0] * v2[..., 1]) / den
        tt = (v0[0] * v2[..., 1] - v2[..., 0] * v0[1]) / den
        inside = (s >= -0.02) & (tt >= -0.02) & (s + tt <= 1.04)
        mask[Y[inside], X[inside]] = 1.0
# A soft edge: a few box blurs.
for _ in range(3):
    m2 = mask.copy()
    m2[1:, :] += mask[:-1, :]; m2[:-1, :] += mask[1:, :]; m2[:, 1:] += mask[:, :-1]; m2[:, :-1] += mask[:, 1:]
    mask = m2 / 5.0
rgb = px[..., :3]
lum = (rgb * [0.3, 0.59, 0.11]).sum(-1, keepdims=True)
steel = rgb * dark * np.array([0.95, 0.97, 1.0])
bonec = np.clip(lum * bone * np.array([1.08, 1.0, 0.82]), 0, 1)
px[..., :3] = steel * (1 - mask[..., None]) + bonec * mask[..., None]
img.pixels.foreach_set(px.ravel())
img.pack()
print("RELIEF_TINT plate %.3f raised faces %d of %d" % (plate, raised, len(faces)))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
