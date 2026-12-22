"""The shaman's own weapons from shapes in Blender, in the style of the Plains nations: a stone
war club, a tomahawk and a painted hide shield with feathers. Club and tomahawk: origin at the
grip, along +Z (glTF +Y), like mace.py and axe.py (the blade toward +Y). The shield: a metre
across, its face toward -Y, like shield.glb.

  blender -b --python tools/pipeline/tribal_weapons.py -- <out_dir>     -> mace_shaman, axe_shaman, shield_shaman .glb
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import common  # noqa: E402

OUT = Path(common.args()[0])
OUT.mkdir(parents=True, exist_ok=True)
Z, Y, X = Vector((0, 0, 1)), Vector((0, 1, 0)), Vector((1, 0, 0))


def material(name, color, rough=0.85, metal=0.0, image=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = 0.5 if metal > 0 else 0.15        # (matte: the sky's blue on the stone)
    if image is not None:
        h, w = image.shape[:2]
        im = bpy.data.images.new(name, w, h)
        im.pixels.foreach_set(np.dstack([np.clip(image, 0, 1), np.ones((h, w))]).astype(np.float32).ravel())
        im.pack()
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = im
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    m.use_backface_culling = False
    return m


def noise(h, w, cell, seed):
    r = np.random.default_rng(seed).random((h // cell + 3, w // cell + 3))
    y, x = np.mgrid[0:h, 0:w] / cell
    i, j = y.astype(int), x.astype(int)
    f, g = y - i, x - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    return (r[i, j] * (1 - g) + r[i, j + 1] * g) * (1 - f) + (r[i + 1, j] * (1 - g) + r[i + 1, j + 1] * g) * f


def feather_image():
    """White with a dark tip, from foot (v 0) to tip."""
    h, w = 256, 64
    v, u = np.mgrid[0:h, 0:w] / np.array([[[h]], [[w]]])
    ax = abs(u * 2 - 1)
    barb = np.random.default_rng(3).random(200)[((v * 60 - ax * 6) % 60 + 20).astype(int)]
    tip = np.clip((v - 0.05 * ax - 0.60) / 0.05, 0, 1)[..., None]
    c = np.array((0.88, 0.86, 0.80)) * (1 - tip) + np.array((0.10, 0.07, 0.05)) * tip
    c = c * (0.86 + 0.16 * barb[..., None]) * (1 - 0.22 * ax[..., None] ** 3)
    return np.where((ax < 0.07)[..., None], c * 0.72, c)


def mesh(name, verts, faces, mat, uvs=None):
    m = bpy.data.meshes.new(name)
    m.from_pydata([tuple(v) for v in verts], [], faces)
    if uvs:
        uv = m.uv_layers.new(name="UVMap")
        for lp in m.loops:
            uv.data[lp.index].uv = uvs[lp.vertex_index]
    for p in m.polygons:
        p.use_smooth = True
    m.materials.append(mat)
    ob = bpy.data.objects.new(name, m)
    bpy.context.collection.objects.link(ob)
    return ob


def lathe(name, prof, mat, n=14, m=None, wob=0.0, seed=1):
    """A turned shape along Z: prof [(z, radius)...]; m: a matrix on it."""
    rng = random.Random(seed)
    vs, fs, us = [], [], []
    for i, (z, r) in enumerate(prof):
        for j in range(n + 1):
            q = 2 * math.pi * (j % n) / n
            k = r * (1 + (wob * math.sin(q * 3 + i * 1.3 + seed) if wob else 0))
            p = Vector((math.cos(q) * k, math.sin(q) * k, z))
            vs.append(m @ p if m else p)
            us.append((j / n, i / (len(prof) - 1)))
    for i in range(len(prof) - 1):
        for j in range(n):
            a = i * (n + 1) + j
            fs.append((a, a + 1, a + n + 2, a + n + 1))
    return mesh(name, vs, fs, mat, us)


def feather(foot, way, side, length, width, mat, bend=0.02):
    way, side = way.normalized(), side.normalized()
    face = way.cross(side)
    vs, fs, us = [], [], []
    for k in range(13):
        t = k / 12
        w = width * (0.12 + 0.88 * min(1, t / 0.3)) * (math.sqrt(max(0, 1 - ((t - 0.78) / 0.225) ** 2)) if t > 0.78 else 1)
        for x in (-1, 0, 1):
            vs.append(foot + way * (length * t) + side * (x * w / 2) + face * (bend * t * t - 0.08 * abs(x) * w))
            us.append((0.5 + 0.47 * x, 0.01 + 0.98 * t))
    for k in range(12):
        for j in (0, 1):
            a = k * 3 + j
            fs.append((a, a + 1, a + 4, a + 3))
    return mesh("feather", vs, fs, mat, us)


def thong(a, b, width, mat, sag=0.0):
    d = (b - a).normalized()
    s = d.cross(Y if abs(d.y) < 0.9 else X).normalized() * width / 2
    vs = []
    for k in range(5):
        c = a.lerp(b, k / 4) + Y * (sag * math.sin(math.pi * k / 4))
        vs += [c - s, c + s]
    return mesh("thong", vs, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(4)], mat)


def finish(parts, name):
    ob = common.join(parts)
    ob.name = name
    common.apply_transforms(ob)
    common.export_glb([ob], OUT / f"{name}.glb")
    print("TRIBAL", name, len(ob.data.vertices), "verts", len(ob.data.polygons), "faces")


def base():
    common.reset()
    return {
        "wood": material("wood", (0.16, 0.075, 0.032), 0.7), "hide": material("hide", (0.36, 0.22, 0.11), 0.95),
        "raw": material("rawhide", (0.50, 0.37, 0.21), 0.8), "red": material("red", (0.30, 0.02, 0.015), 0.6),
        "blue": material("blue", (0.02, 0.08, 0.28), 0.5), "white": material("white", (0.62, 0.58, 0.48), 0.5),
        "yellow": material("yellow", (0.62, 0.32, 0.04), 0.5), "feather": material("feather", (1, 1, 1), 0.85, image=feather_image()),
    }


def haft(m, top, seed):
    """The wooden handle with its hide grip, beaded bands, fringe and a feather or two at the butt."""
    rng = random.Random(seed)
    parts = [lathe("haft", [(z, 0.0145 + 0.003 * (z > top - 0.05) + 0.001 * math.sin(z * 40)) for z in np.linspace(-0.12, top, 16)], m["wood"], wob=0.05)]
    parts.append(lathe("knob", [(-0.135, 0.004), (-0.131, 0.016), (-0.122, 0.0205), (-0.112, 0.016)], m["wood"]))
    parts.append(lathe("grip", [(-0.075 + 0.13 * i / 26, 0.0185 + 0.0014 * (i % 2)) for i in range(27)], m["hide"]))
    for i, c in enumerate(("white", "red", "white", "blue", "blue", "white", "yellow", "white", "red", "white")):
        z = 0.062 + 0.0068 * i
        parts.append(lathe("bead", [(z - 0.0034, 0.0165), (z, 0.0205), (z + 0.0034, 0.0165)], m[c], n=12))
    for k in range(9):
        q = 2 * math.pi * k / 9
        d = Vector((math.cos(q), math.sin(q), 0))
        parts.append(thong(d * 0.014 + Z * -0.112, d * (0.026 + 0.01 * rng.random()) + Z * (-0.20 - 0.05 * rng.random()), 0.009, m["hide"]))
    return parts


# --- the war club: a grooved stone lashed to the haft ---------------------------------------------
m = base()
h, w = 128, 128
g = 0.55 * noise(h, w, 24, 1) + 0.3 * noise(h, w, 8, 2) + 0.15 * noise(h, w, 3, 3)
stone = material("stone", (1, 1, 1), 0.8, image=np.dstack([(0.36 + 0.24 * g) * k for k in (1.0, 0.87, 0.70)]))
parts = haft(m, 0.455, 1)
AT = Matrix.Translation((0, 0, 0.415)) @ Matrix.Rotation(math.radians(-90), 4, "X")
L = 0.088
prof = []
for t in np.linspace(-1, 1, 25):
    r = 0.043 * (1 - abs(t) ** 2.1) ** 0.62
    prof.append((L * t, max(r - 0.006 * math.exp(-(t / 0.16) ** 2), 0.001)))
parts.append(lathe("stone", prof, stone, n=20, m=AT, wob=0.015))
for sg in (1, -1):                                       # rawhide, crossed over the groove
    TILT = AT @ Matrix.Rotation(math.radians(13 * sg), 4, "Y")
    parts.append(lathe("lash", [(-0.011, 0.040), (-0.009, 0.0425), (0.009, 0.0425), (0.011, 0.040)], m["raw"], n=20, m=TILT))
parts.append(lathe("bind", [(0.315 + 0.066 * i / 16, 0.0205 + 0.0016 * (i % 2) + 0.004 * i / 16) for i in range(17)], m["raw"]))
for sg, ln in ((1, 0.17), (-1, 0.145)):
    parts.append(feather(Vector((0.020 * sg, 0, 0.318)), Vector((0.34 * sg, 0.1, -1)), Y, ln, 0.034, m["feather"], 0.012))
finish(parts, "mace_shaman")

# --- the tomahawk ---------------------------------------------------------------------------------
m = base()
iron = material("iron", (0.30, 0.29, 0.28), 0.42, 0.75)
edge = material("edge", (0.62, 0.61, 0.60), 0.28, 0.9)
parts = haft(m, 0.475, 2)
# The blade's outline (y out from the haft, z), thick at the eye, thin at the edge.
top = [(0.016, 0.445), (0.045, 0.441), (0.080, 0.447), (0.115, 0.464), (0.132, 0.474)]
low = [(0.016, 0.402), (0.045, 0.401), (0.080, 0.386), (0.115, 0.352), (0.132, 0.334)]
thick = [0.0125, 0.0075, 0.0050, 0.0030, 0.0006]
for a, b, mat in ((0, 4, iron), (3, 5, edge)):
    vs, fs = [], []
    for sg in (1, -1):
        o = len(vs)
        for k in range(a, b):
            for i in range(7):
                t = i / 6
                y = top[k][0] + (low[k][0] - top[k][0]) * t + (0.014 * math.sin(math.pi * t) if k == 4 else 0.005 * math.sin(math.pi * t) * (k == 3))
                vs.append(Vector((sg * thick[k] * (0.55 + 0.45 * math.sin(math.pi * t)), y, top[k][1] + (low[k][1] - top[k][1]) * t)))
        for k in range(b - a - 1):
            for i in range(6):
                q = o + k * 7 + i
                fs.append((q, q + 1, q + 8, q + 7))
    n = (b - a) * 7
    for k in range(b - a - 1):                           # its back and its beard closed
        for i in (0, 6):
            fs.append((k * 7 + i, (k + 1) * 7 + i, n + (k + 1) * 7 + i, n + k * 7 + i))
    parts.append(mesh("blade", vs, fs, mat))
parts.append(lathe("eye", [(0.395, 0.017), (0.398, 0.0215), (0.449, 0.0215), (0.452, 0.017)], iron, n=16))
POLL = Matrix.Translation((0, -0.018, 0.424)) @ Matrix.Rotation(math.radians(90), 4, "X")
parts.append(lathe("poll", [(0.0, 0.010), (0.018, 0.009), (0.040, 0.0055), (0.062, 0.001)], iron, m=POLL))
for i, c in enumerate(("red", "white", "blue", "white", "red")):
    z = 0.352 + 0.0068 * i
    parts.append(lathe("bead", [(z - 0.0034, 0.0165), (z, 0.0205), (z + 0.0034, 0.0165)], m[c], n=12))
for dx, dy, ln in ((0.35, -0.35, 0.18), (-0.35, -0.3, 0.155)):
    parts.append(feather(Vector((0.02 * np.sign(dx), 0, 0.352)), Vector((dx, dy, -1)), Y, ln, 0.036, m["feather"], 0.012))
finish(parts, "axe_shaman")

# --- the painted shield ---------------------------------------------------------------------------
m = base()
N = 1024
yy, xx = np.mgrid[0:N, 0:N]
px, py = (xx + 0.5) / N * 2 - 1, (yy + 0.5) / N * 2 - 1              # -1..1, y up
wob = 0.010 * (noise(N, N, 60, 5) - 0.5) + 0.006 * (noise(N, N, 14, 6) - 0.5)
r, an = np.hypot(px, py) + wob, np.arctan2(px, py)
ragged = noise(N, N, 5, 7) * 0.6 + noise(N, N, 40, 8) * 0.6           # where the paint has worn


def inside(poly):
    """Which pixels lie in the polygon (even-odd)."""
    hit = np.zeros((N, N), bool)
    qx, qy = px + wob, py + wob
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        c = (y0 > qy) != (y1 > qy)
        hit ^= c & (qx < (x1 - x0) * (qy - y0) / ((y1 - y0) or 1e-9) + x0)
    return hit


img = np.array((0.80, 0.68, 0.48)) * (0.80 + 0.22 * noise(N, N, 150, 1) + 0.12 * noise(N, N, 30, 2) + 0.06 * noise(N, N, 4, 3))[..., None]


def paint(mask, color, wear=0.93):
    global img
    k = (mask & (ragged < wear)).astype(float)
    k = (k + np.roll(k, 1, 0) + np.roll(k, 1, 1) + np.roll(k, (1, 1), (0, 1))) / 4
    img = img * (1 - 0.92 * k[..., None]) + np.array(color) * (0.85 + 0.25 * noise(N, N, 9, 11))[..., None] * 0.92 * k[..., None]


RED, BLACK, BLUE, OCHRE = (0.52, 0.10, 0.06), (0.10, 0.08, 0.07), (0.12, 0.25, 0.42), (0.80, 0.52, 0.14)
paint((r > 0.80) & (r < 0.93), RED)
tri = abs((an / (2 * math.pi) * 24) % 1 - 0.5) * 2                      # points running round inside it
paint((r > 0.66 + 0.13 * tri) & (r < 0.80), BLUE)
paint((r > 0.785) & (r < 0.808), BLACK)
paint((r < 0.60) & (r > 0.565), BLACK)
paint((py > 0) & (np.hypot(px, py - 0.02) < 0.555) & (np.hypot(px, py + 0.02) > 0.0) & (r < 0.55) & (py > 0.30 + 0.0 * px), OCHRE)
half = [(0.0, 0.40), (0.045, 0.385), (0.055, 0.33), (0.115, 0.305), (0.055, 0.29), (0.065, 0.235), (0.20, 0.26), (0.36, 0.225),
        (0.50, 0.11), (0.485, -0.07), (0.44, 0.02), (0.415, -0.12), (0.365, 0.01), (0.335, -0.14), (0.285, 0.005), (0.25, -0.125),
        (0.20, 0.01), (0.115, 0.02), (0.095, -0.13), (0.165, -0.345), (0.105, -0.315), (0.085, -0.40), (0.04, -0.33), (0.0, -0.42)]
beak = {2, 3, 4}                                         # (its head turned to one side)
bird = half + [((-x if i not in beak else -0.05), y) for i, (x, y) in reversed(list(enumerate(half)))][1:-1]
paint(inside(bird), BLACK, 0.97)
paint(np.hypot(px - 0.02, py - 0.33) < 0.013, OCHRE, 2)
paint(inside([(0, 0.17), (0.05, 0.09), (0, 0.01), (-0.05, 0.09)]), RED, 2)
for sg in (1, -1):                                       # lightning from its wings
    z = [(0.30, -0.20), (0.36, -0.20), (0.325, -0.29), (0.375, -0.29), (0.27, -0.43), (0.30, -0.33), (0.25, -0.33)]
    paint(inside([(sg * x, y) for x, y in z]), RED, 2)
img *= (1 - 0.45 * np.clip((r - 0.90) / 0.1, 0, 1))[..., None]
skin = material("shield_paint", (1, 1, 1), 0.85, image=img)
vs, us, fs = [], [], []
RN, AN = 14, 56
rim = [0.5 * (1 + 0.006 * math.sin(3 * a) + 0.005 * math.sin(7 * a + 1)) for a in np.linspace(0, 2 * math.pi, AN + 1)]
rim[-1] = rim[0]
for i in range(RN + 1):
    t = i / RN
    for j in range(AN + 1):
        a = 2 * math.pi * j / AN
        x, z = math.sin(a) * rim[j] * t, math.cos(a) * rim[j] * t
        vs.append(Vector((x, -0.055 * (1 - t ** 2.2) - 0.012 * math.exp(-((t - 0.95) / 0.04) ** 2), z)))
        us.append((0.5 + 0.5 * t * math.sin(a), 0.5 + 0.5 * t * math.cos(a)))
for i in range(RN):
    for j in range(AN):
        q = i * (AN + 1) + j
        fs.append((q, q + AN + 1, q + AN + 2, q + 1))
front = mesh("face", vs, fs, skin, us)
back = mesh("back", [Vector((v.x, v.y + 0.022, v.z)) for v in vs], [tuple(reversed(f)) for f in fs], m["hide"])
parts = [front, back]
# The hoop, bound with thongs all round.
o, hv, hf = 0, [], []
for j in range(AN * 3 + 1):
    a = 2 * math.pi * j / (AN * 3)
    d = Vector((math.sin(a), 0, math.cos(a)))
    R = 0.5 * (1 + 0.006 * math.sin(3 * a) + 0.005 * math.sin(7 * a + 1))
    rr = 0.014 + 0.003 * (j % 2)
    for q in range(7):
        b = 2 * math.pi * q / 6
        hv.append(d * (R + math.cos(b) * rr) + Y * (0.008 + math.sin(b) * rr * 1.2))
for j in range(AN * 3):
    for q in range(6):
        k = j * 7 + q
        hf.append((k, k + 1, k + 8, k + 7))
parts.append(mesh("hoop", hv, hf, m["raw"]))
# Feathers from its lower rim, red cloth and a bead at each foot; two behind the middle ones.
rng = random.Random(8)
for k, deg in enumerate((-50, -30, -10, 10, 30, 50)):
    a = math.radians(180 + deg)
    p = Vector((math.sin(a) * 0.485, -0.022, math.cos(a) * 0.485))
    way = Vector((math.sin(a) * 0.30 + rng.uniform(-0.05, 0.05), -0.06, -1))
    parts.append(feather(p, way, X, 0.33 - 0.0016 * abs(deg) + rng.uniform(-0.015, 0.015), 0.074, m["feather"], 0.03 * (1 if k % 2 else 0.6)))
    M = Matrix.Translation(p + way.normalized() * 0.022) @ Z.rotation_difference(way.normalized()).to_matrix().to_4x4()
    parts.append(lathe("cloth", [(-0.026, 0.006), (-0.022, 0.0115), (0.022, 0.0125), (0.026, 0.007)], m["red"], n=8, m=M))
finish(parts, "shield_shaman")
