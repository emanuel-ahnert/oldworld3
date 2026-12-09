"""A cyclops's one eye on a generated giant (tools/pipeline/biped_prep.py's output): the generator
made the single painted eye into a pair of goggles (two lenses and a strap). What on the front of
the face is not skin-coloured is painted over with the skin round it, and one big eyeball (white,
an amber iris, a black pupil, looking ahead) is set into the middle of the face, part of the mesh
so the rig carries it with the head.

blender -b --python tools/pipeline/one_eye.py -- <in.glb> <out.glb> [eye_r=0.12] [up=0.0] [preview=<png>]

eye_r: the eyeball's radius (m); up: move it up (m) from where the goggles were.
"""

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import common  # noqa: E402

a = common.args()
src, dst = a[0], a[1]
opt = dict(s.split("=", 1) for s in a[2:] if "=" in s)
EYE_R = float(opt.get("eye_r", 0.12))
common.reset()
obj = common.import_glb(src, "Figure")
me = obj.data
V = np.array([v.co[:] for v in me.vertices])
H = V[:, 2].max()

# The base colour texture.
mat = me.materials[0]
img = next(n.image for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image is not None
           and any(l.to_socket.name == "Base Color" for o in n.outputs for l in o.links))
S = img.size[0]
px = np.array(img.pixels[:], dtype=np.float32).reshape(S, S, 4)

# Every texel's place on the body (the head only: the top 14%).
me.calc_loop_triangles()
uvl = me.uv_layers.active.data
P = np.zeros((S, S, 3), dtype=np.float32)
cov = np.zeros((S, S), dtype=bool)
for t in me.loop_triangles:
    if V[list(t.vertices), 2].min() < 0.84 * H:
        continue
    uv = np.array([tuple(uvl[li].uv) for li in t.loops]) * S
    x0, y0 = np.floor(uv.min(0)).astype(int)
    x1, y1 = np.ceil(uv.max(0)).astype(int)
    x0, y0, x1, y1 = max(x0 - 1, 0), max(y0 - 1, 0), min(x1 + 1, S - 1), min(y1 + 1, S - 1)
    if x1 < x0 or y1 < y0:
        continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    p0, p1, p2 = uv
    den = (p1[1] - p2[1]) * (p0[0] - p2[0]) + (p2[0] - p1[0]) * (p0[1] - p2[1])
    if abs(den) < 1e-9:
        continue
    w0 = ((p1[1] - p2[1]) * (gx - p2[0]) + (p2[0] - p1[0]) * (gy - p2[1])) / den
    w1 = ((p2[1] - p0[1]) * (gx - p2[0]) + (p0[0] - p2[0]) * (gy - p2[1])) / den
    w2 = 1 - w0 - w1
    m = (w0 > -0.03) & (w1 > -0.03) & (w2 > -0.03)
    vs = list(t.vertices)
    yy, xx = gy[m].astype(int), gx[m].astype(int)
    P[yy, xx] = w0[m, None] * V[vs[0]] + w1[m, None] * V[vs[1]] + w2[m, None] * V[vs[2]]
    cov[yy, xx] = True

c = px[..., :3]
head_c = np.median(V[V[:, 2] > 0.88 * H], axis=0)
front = cov & (P[..., 1] < head_c[1]) & (np.abs(P[..., 0] - head_c[0]) < 0.6 * (np.ptp(V[V[:, 2] > 0.88 * H][:, 0]) / 2))
skin = np.median(c[cov & (P[..., 2] > 0.9 * H)], axis=0)                    # (mostly the bald scalp)
dev = np.abs(c - skin).max(axis=-1)
lum = c @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
odd = front & (P[..., 2] > 0.91 * H) & ((dev > 0.16) | (lum > np.dot(skin, [0.3, 0.59, 0.11]) * 1.35))     # (the face, not the neck)
# The goggles: the biggest cluster of odd texels by height on the face (the lenses, the strap).
zs = P[odd][:, 2]
hist, edges = np.histogram(zs, bins=40)
zi = int(np.argmax(hist))
gz = (edges[zi] + edges[zi + 1]) / 2
band = odd & (np.abs(P[..., 2] - gz) < 0.06 * H)
gp = P[band]
centre = np.array([head_c[0], gp[:, 1].min(), float(np.median(gp[:, 2]))])
print("ONE_EYE skin", np.round(skin, 3).tolist(), "goggles at z", round(float(centre[2]), 3), "texels", int(band.sum()))

# Over them: the skin, with a little of the texel's own light and shade kept.
paint = band.copy()
for _ in range(2):                                          # (a texel's margin round them)
    paint[1:, :] |= paint[:-1, :]
    paint[:-1, :] |= paint[1:, :]
    paint[:, 1:] |= paint[:, :-1]
    paint[:, :-1] |= paint[:, 1:]
paint &= cov
shade = np.clip(lum[paint] / max(float(np.dot(skin, [0.3, 0.59, 0.11])), 1e-3), 0.75, 1.1)
c[paint] = skin[None, :] * shade[:, None]
px[..., :3] = c
img.pixels.foreach_set(px.ravel())
img.pack()

# The eyeball: a sphere set into the face (a third of it out), squashed a little top to bottom,
# its own small texture (white, the iris and pupil on its front).
up = float(opt.get("up", 0.0))
# The face's front at that height: the eye sits in it.
near = V[(np.abs(V[:, 2] - (centre[2] + up)) < 0.03 * H) & (np.abs(V[:, 0] - head_c[0]) < EYE_R)]
fy = near[:, 1].min() if len(near) else centre[1]
loc = Vector((head_c[0], fy + EYE_R * 0.45, centre[2] + up))
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=EYE_R, calc_uvs=False)
eye_me = bpy.data.meshes.new("Eye")
bm.to_mesh(eye_me)
bm.free()
eye = bpy.data.objects.new("Eye", eye_me)
bpy.context.scene.collection.objects.link(eye)
for v in eye_me.vertices:
    v.co.z *= 0.8
uvl2 = eye_me.uv_layers.new(name="UVMap")
n = 128
eimg = bpy.data.images.new("eye", n, n, alpha=False)
yy, xx = np.mgrid[0:n, 0:n]
r = np.hypot(xx - n / 2 + 0.5, yy - n / 2 + 0.5) / (n / 2)
col = np.ones((n, n, 4), dtype=np.float32)
col[..., :3] = [0.86, 0.82, 0.74]
iris = r < 0.55
ang = np.arctan2(yy - n / 2, xx - n / 2)
streak = 0.85 + 0.15 * np.sin(ang * 23)
col[iris, :3] = np.array([0.55, 0.33, 0.08]) * streak[iris, None] * (0.7 + 0.5 * (r[iris] / 0.55))[:, None]
col[r < 0.24, :3] = [0.03, 0.02, 0.015]
col[(r > 0.52) & (r < 0.58), :3] *= 0.45                     # (a dark ring round the iris)
eimg.pixels.foreach_set(col.ravel())
eimg.pack()
# The UVs: the front (-Y) half projected straight on, the iris in its middle; the back grey-white.
for poly in eye_me.polygons:
    for li in poly.loop_indices:
        co = eye_me.vertices[eye_me.loops[li].vertex_index].co
        u = 0.5 + co.x / EYE_R * 0.5 / 0.9
        v = 0.5 + co.z / (EYE_R * 0.8) * 0.5 / 0.9
        if co.y > 0:
            u, v = 0.02, 0.02
        uvl2.data[li].uv = (min(max(u, 0.0), 1.0), min(max(v, 0.0), 1.0))
em = bpy.data.materials.new("eye")
em.use_nodes = True
bsdf = em.node_tree.nodes["Principled BSDF"]
tx = em.node_tree.nodes.new("ShaderNodeTexImage")
tx.image = eimg
em.node_tree.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.25
eye_me.materials.append(em)
for p in eye_me.polygons:
    p.use_smooth = True
eye.location = loc
# Into the figure's mesh (its UV layer by the same name, so the join keeps both).
uvl2.name = me.uv_layers.active.name
common.select_only([obj, eye])
bpy.context.view_layer.objects.active = obj
bpy.ops.object.join()
print("ONE_EYE eye at", [round(x, 3) for x in loc], "r", EYE_R)

if opt.get("preview"):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x = sc.render.resolution_y = 500
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type, cam.data.ortho_scale = "ORTHO", 1.2
    cam.location = (head_c[0], -10.0, centre[2])
    cam.rotation_euler = (math.pi / 2, 0, 0)
    sc.render.filepath = opt["preview"]
    bpy.ops.render.render(write_still=True)
common.export_glb([obj], dst)
