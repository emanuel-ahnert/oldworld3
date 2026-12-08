"""Life in a MakeHuman body's flat skin (mh_body.py paints one even tone): ambient occlusion
baked in (the creases, armpits, ears, between the fingers), the colour uneven the way skin is
(redder over the knuckles, elbows, knees, nose, ears and cheeks; a faint mottle at a few scales,
a few faint spots), a man's shaved jaw a little darker. Without it the skin looked like plastic.

  blender -b --python tools/pipeline/skin_bake.py -- <body.glb> <flat.png> <male|female>

flat.png: the body's texture as mh_body.py painted it (kept in game_src/mh_skin, so this can be
run again). Writes the result into body.glb (its embedded body_color image) and next to it as
body_body_color.png (the texture Godot extracted from it and uses).
"""

import json
import struct
import sys
from pathlib import Path

import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
GLB, FLAT, SEX = Path(argv[0]), Path(argv[1]), argv[2]
PNG = GLB.parent / "body_body_color.png"
AO_SIZE = 1024

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(GLB))
body = bpy.data.objects["Body"]
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for o in list(bpy.data.objects):
    if o.type == "MESH" and o is not body:
        bpy.data.objects.remove(o)


def bone(name, tail=False):
    b = arm.data.bones[name]
    return np.array(arm.matrix_world @ (b.tail_local if tail else b.head_local))


# --- ambient occlusion, baked in Cycles ---------------------------------------------------------
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 96
if scene.world is None:
    scene.world = bpy.data.worlds.new("w")
scene.world.light_settings.distance = 0.12           # (m: the creases, not the whole body's shade)
ao_img = bpy.data.images.new("ao", AO_SIZE, AO_SIZE, float_buffer=True)
dummy = bpy.data.images.new("dummy", 16, 16)
for mat in body.data.materials:
    nt = mat.node_tree
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = ao_img if mat.name.startswith("skin") else dummy
    nt.nodes.active = n
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.bake(type="AO", margin=24)
ao = np.array(ao_img.pixels[:], dtype=np.float32).reshape(AO_SIZE, AO_SIZE, 4)[..., 0]
print("ao baked", ao.min(), ao.mean())

# --- the flat texture, and every texel's place on the body ----------------------------------------
flat = bpy.data.images.load(str(FLAT))
S = flat.size[0]
base = np.array(flat.pixels[:], dtype=np.float32).reshape(S, S, 4)[..., :3].copy()
ao = np.kron(ao, np.ones((S // AO_SIZE, S // AO_SIZE), dtype=np.float32)) if S != AO_SIZE else ao

me = body.data
me.calc_loop_triangles()
uvl = me.uv_layers.active.data
V = np.array([body.matrix_world @ v.co for v in me.vertices])
N = np.array([(body.matrix_world.to_3x3() @ v.normal).normalized() for v in me.vertices])
skin_idx = next(i for i, m in enumerate(me.materials) if m.name.startswith("skin"))
P = np.zeros((S, S, 3), dtype=np.float32)
NN = np.zeros((S, S, 3), dtype=np.float32)
cov = np.zeros((S, S), dtype=bool)
for t in me.loop_triangles:
    if t.material_index != skin_idx:
        continue
    uv = np.array([tuple(uvl[li].uv) for li in t.loops]) * S
    x0, y0 = np.floor(uv.min(0)).astype(int)
    x1, y1 = np.ceil(uv.max(0)).astype(int)
    x0, y0, x1, y1 = max(x0 - 1, 0), max(y0 - 1, 0), min(x1 + 1, S - 1), min(y1 + 1, S - 1)
    if x1 < x0 or y1 < y0:
        continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    a, b, c = uv
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(den) < 1e-9:
        continue
    w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
    w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
    w2 = 1 - w0 - w1
    m = (w0 > -0.03) & (w1 > -0.03) & (w2 > -0.03)
    if not m.any():
        continue
    vs = list(t.vertices)
    yy, xx = gy[m].astype(int), gx[m].astype(int)
    P[yy, xx] = w0[m, None] * V[vs[0]] + w1[m, None] * V[vs[1]] + w2[m, None] * V[vs[2]]
    NN[yy, xx] = w0[m, None] * N[vs[0]] + w1[m, None] * N[vs[1]] + w2[m, None] * N[vs[2]]
    cov[yy, xx] = True
print("texels on the skin", cov.sum())


def vnoise(p):
    """Value noise in [-1, 1] at points p (..., 3), lattice 1."""
    i = np.floor(p)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                q = i + np.array([dx, dy, dz])
                h = np.sin(q[..., 0] * 127.1 + q[..., 1] * 311.7 + q[..., 2] * 74.7) * 43758.5453
                h = (h - np.floor(h)) * 2 - 1
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + h * w
    return out


def blob(centre, r):
    d = np.linalg.norm(P - centre, axis=-1)
    return np.exp(-(d / r) ** 2)


Pc = P[cov]
c = base[cov]
lum0 = c @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
painted = np.abs(c - np.array(base[cov].mean(0))).max(1)            # (lips, brows, nails, lids: drawn on)

# Redness: knuckles and the backs of the hands, elbows, knees, the nose, the ears, a little the
# cheeks; the face a little redder than the body.
red = np.zeros(len(Pc), dtype=np.float32)
P_ = P
for side in ("Left", "Right"):
    hand, tip = bone(side + "Hand"), bone(side + "Hand", True)
    red = red + 0.8 * blob(hand + (tip - hand) * 0.45, 0.06)[cov]
    red = red + 0.5 * blob(bone(side + "LowerArm") + np.array([0, 0.04, 0]), 0.05)[cov]       # the elbow (behind)
    red = red + 0.6 * blob(bone(side + "LowerLeg") + np.array([0, -0.05, 0]), 0.06)[cov]      # the knee (in front)
    red = red + 0.4 * blob(bone(side + "Foot", True), 0.07)[cov]
head0, head1 = bone("Head"), bone("Head", True)
inhead = (Pc[:, 2] > head0[2] - 0.02)
front = -(Pc[:, 1] - head0[1])                                   # forward of the head's axis (m)
side_d = np.abs(Pc[:, 0] - head0[0])
face_i = np.where(inhead)[0]
nose_i = face_i[np.argmax(front[face_i])]
nose = Pc[nose_i]
eye_z = nose[2] + 0.035
red = red + 0.9 * np.exp(-(np.linalg.norm(Pc - nose, axis=1) / 0.022) ** 2)
ears = inhead & (side_d > 0.062) & (front < 0.03) & (np.abs(Pc[:, 2] - (nose[2] + 0.01)) < 0.04)
red = red + 0.7 * ears
for sx in (-1, 1):
    red = red + 0.35 * np.exp(-(np.linalg.norm(Pc - (nose + np.array([sx * 0.045, 0.03, 0.0])), axis=1) / 0.03) ** 2)
red = red + 0.25 * inhead
red = np.clip(red, 0, 1.2) * (painted < 0.05)
c = c * (1 - 0.16 * red[:, None]) + c * np.array([1.12, 0.86, 0.84], dtype=np.float32) * 0.16 * red[:, None]

# A man's shaved jaw: darker, a little grey-blue (the stubble under the skin), round the mouth and
# over the chin and jaw, fading up the cheeks and down the throat.
if SEX == "male":
    below = np.clip((nose[2] - 0.012 - Pc[:, 2]) / 0.012, 0, 1)                   # under the nose
    above = np.clip((Pc[:, 2] - (head0[2] - 0.035)) / 0.03, 0, 1)               # over the throat
    fwd = np.clip((front + 0.02) / 0.03, 0, 1)                                  # the face and jaw, not the nape
    cheek = np.clip((eye_z - 0.045 - Pc[:, 2]) / 0.02, 0, 1) * np.clip((side_d - 0.02) / 0.02, 0, 1)
    jaw = np.maximum(below, cheek) * above * fwd * (painted < 0.05)
    grain = 0.75 + 0.25 * vnoise(Pc / 0.003)
    s = jaw * grain
    c = c * (1 - 0.28 * s[:, None] * np.array([1.0, 0.94, 0.82], dtype=np.float32))

# The mottle: a few scales of light and dark, and of redder and yellower.
m = 0.5 * vnoise(Pc / 0.018) + 0.35 * vnoise(Pc / 0.055 + 7.1) + 0.3 * vnoise(Pc / 0.16 + 3.3)
h = 0.6 * vnoise(Pc / 0.035 + 11.0) + 0.4 * vnoise(Pc / 0.12 + 5.0)
c = c * (1 + 0.09 * m[:, None])
c = c * (1 + 0.08 * h[:, None] * np.array([1.0, -0.5, -0.9], dtype=np.float32))
# A few faint spots (freckles, small moles), sparse.
sp = vnoise(Pc / 0.006 + 17.0)
spots = np.clip((sp - 0.86) / 0.08, 0, 1) * (painted < 0.05)
c = c * (1 - 0.12 * spots[:, None] * np.array([0.85, 1.0, 1.1], dtype=np.float32))

# The occlusion: the creases darker and redder (light scattered back from the skin).
occ = np.clip(1 - ao[cov], 0, 1)
occ = np.clip(occ * 1.3, 0, 1)
c = c * (1 - 0.55 * occ[:, None] * np.array([0.78, 1.0, 1.08], dtype=np.float32))

# A touch less saturated (the flat tone was orange in the warm sun).
l = c @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
c = c * 0.92 + l[:, None] * 0.08
out = base.copy()
out[cov] = np.clip(c, 0, 1)

# Outside the islands: the occlusion's edge bleed (margin) without the rest (no seams).
img = bpy.data.images.new("body_color", S, S, alpha=False)
px = np.ones((S, S, 4), dtype=np.float32)
px[..., :3] = out
img.pixels.foreach_set(px.ravel())
img.filepath_raw = str(PNG)
img.file_format = "PNG"
img.save()
print("wrote", PNG)

# --- into the glb: its body_color image replaced ---------------------------------------------------
data = GLB.read_bytes()
jl = struct.unpack_from("<I", data, 12)[0]
js = json.loads(data[20:20 + jl])
bin_off = 20 + jl
bl = struct.unpack_from("<I", data, bin_off)[0]
binc = bytearray(data[bin_off + 8:bin_off + 8 + bl])
im = next(i for i in js["images"] if i.get("name") == "body_color")
k = im["bufferView"]
new_png = PNG.read_bytes()
views = js["bufferViews"]
parts = []
for i, v in enumerate(views):
    parts.append(new_png if i == k else bytes(binc[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]))
nb = bytearray()
for i, v in enumerate(views):
    while len(nb) % 4:
        nb.append(0)
    v["byteOffset"] = len(nb)
    v["byteLength"] = len(parts[i])
    nb += parts[i]
while len(nb) % 4:
    nb.append(0)
js["buffers"][0]["byteLength"] = len(nb)
jb = json.dumps(js, separators=(",", ":")).encode()
while len(jb) % 4:
    jb += b" "
glb = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(jb) + 8 + len(nb)) + struct.pack("<II", len(jb), 0x4E4F534A) + jb \
    + struct.pack("<II", len(nb), 0x004E4942) + bytes(nb)
GLB.write_bytes(glb)
print("wrote", GLB)
