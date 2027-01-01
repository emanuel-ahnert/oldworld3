"""The warlock's demon wings (Demonic Mastery, DemonWings): knobbly dark bones with thorns at the
joints and hooked claws, torn blood-red skin between them. Both wings in one mesh of two materials
(bones, skin) on a skeleton the game turns (DemonWings): L_/R_ base, upper, fore, f0..f3 a/b/c.
Modelled open, in the game's frame: X out to the side, Y up, Z back (the hero faces -Z), the wing's
root at the origin. The skin is painted in the plane of the open wing (one picture for the whole
wing, nothing repeats): mottling, creases running out from the wrist, branching veins, leather
grain, holes and a torn edge (alpha). Everything from noise, nothing taken from elsewhere.

    blender -b -P tools/pipeline/demon_wings.py -- OUT_DIR [mesh]      (mesh: leave the textures)

writes demon_wings.glb, demon_wings_skin.png, _skin_normal.png, _bone.png, _bone_normal.png.
"""
import bpy, sys, math, os
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
TEXTURES = "mesh" not in argv[1:]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng(16)


def pol(deg, l):
    return np.array([math.cos(math.radians(deg)) * l, math.sin(math.radians(deg)) * l, 0.0])


# ---- the joints of the open wing -------------------------------------------------------------
S = np.zeros(3)
E = S + pol(8, 0.33)
W = E + pol(64, 0.44)
ROOT = np.array([0.05, -0.22, 0.0])              # the skin's lower end on the back
# Each finger: its angle at the wrist, its length, how much it bends down at each joint.
FINGERS = [(-4, 0.74, 10), (-34, 0.90, 9), (-62, 0.94, 6), (-90, 0.74, 4)]
CUT = (0.40, 0.33, 0.27)                         # the phalanges' shares
fingers = []
for ang, length, bend in FINGERS:
    p = [W]
    a = ang
    for i, c in enumerate(CUT):
        q = p[-1] + pol(a, length * c)
        a -= bend
        q[2] = -0.10 * (sum(CUT[:i + 1]) ** 2)    # (cupped: the tips reach forward a little)
        p.append(q)
    fingers.append(p)


def along(points, cuts, t):
    """The point at share t of a polyline whose corners lie at `cuts`."""
    for i in range(len(points) - 1):
        if t <= cuts[i + 1] or i == len(points) - 2:
            k = (t - cuts[i]) / (cuts[i + 1] - cuts[i])
            return points[i] + (points[i + 1] - points[i]) * k


def soft(names, cuts, t, w=0.05):
    """Weights of the bones of a polyline at t, blended round its corners."""
    out = {}
    for i, n in enumerate(names):
        lo = 1.0 if i == 0 else min(max((t - cuts[i] + w) / (2 * w), 0), 1)
        hi = 0.0 if i == len(names) - 1 else min(max((t - cuts[i + 1] + w) / (2 * w), 0), 1)
        v = lo * (1 - hi)
        if v > 0:
            out[n] = v
    return out


FC = (0.0, CUT[0], CUT[0] + CUT[1], 1.0)
ARM_CUT = (0.0, 0.50, 0.86, 1.0)
curves = [(f, FC, ["f%da" % i, "f%db" % i, "f%dc" % i]) for i, f in enumerate(fingers)]
curves.append(([W, E, S, ROOT], ARM_CUT, ["fore", "upper", "base"]))

# ---- the skin: a grid in each gap --------------------------------------------------------------
GU, GT = 14, 22
DENT = (0.27, 0.23, 0.22, 0.16)                  # how deep the edge is drawn in between the tips
verts, uvs2, cols, wts, faces = [], [], [], [], []     # (plane positions double as the texture's)


def mix(a, b, u):
    out = {}
    for d, k in ((a, 1 - u), (b, u)):
        for n, v in d.items():
            out[n] = out.get(n, 0) + v * k
    return out


def panel(fn, nu, nt, tag):
    start = len(verts)
    for j in range(nt + 1):
        for i in range(nu + 1):
            p, w, c = fn(i / nu, j / nt)
            verts.append(p); wts.append(w); cols.append(c); uvs2.append(tag)
    for j in range(nt):
        for i in range(nu):
            a = start + j * (nu + 1) + i
            faces.append((a, a + 1, a + nu + 2, a + nu + 1))


for g in range(4):
    ca, cb = curves[g], curves[g + 1]
    def fn(u, s, ca=ca, cb=cb, g=g):
        t = s * (1 - DENT[g] * math.sin(math.pi * u) ** 0.8)
        p = along(ca[0], ca[1], t) * (1 - u) + along(cb[0], cb[1], t) * u
        bell = math.sin(math.pi * u)
        p = p + np.array([0, 0, 0.055 * bell * t])
        return p, mix(soft(ca[2], ca[1], t), soft(cb[2], cb[1], t), u), (bell, t, s, 1)
    panel(fn, GU, GT, g)


def front(u, s):
    """The small skin before the arm, shoulder to wrist across the elbow's bend."""
    arm = along([S, E, W], (0, 0.45, 1), u)
    chord = S + (W - S) * u
    k = s * (1 - 0.55 * math.sin(math.pi * u))
    return arm * (1 - k) + chord * k, mix(soft(["upper", "fore"], (0, 0.45, 1), u), {"upper": 1 - u, "fore": u}, k), (0.3 * s, 0.2, s, 1)


panel(front, 14, 6, 4)
skin_n = len(verts)
P = np.array(verts)

# The texture's window on the plane.
X0, X1, Y0, Y1 = -0.03, 1.27, -0.62, 0.47


def skin_uv(p):
    return ((p[0] - X0) / (X1 - X0), (p[1] - Y0) / (Y1 - Y0))


uv = [skin_uv(p) for p in verts]
skin_faces = len(faces)

# ---- the bones ------------------------------------------------------------------------------------
NR = 10


def tube(points, radii, weights, flat=1.0, lump=0.06, tint=None):
    """A tube through points; flat: its thickness across the wing's plane; lumpy, with a ridge along."""
    global verts
    start = len(verts)
    seed = rng.uniform(0, 50)
    pts = [np.asarray(p, float) for p in points]
    n = len(pts)
    run = 0.0
    for i, p in enumerate(pts):
        d = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        x = np.cross(d, [0, 0, 1.0])
        x /= max(np.linalg.norm(x), 1e-6)
        z = np.cross(x, d)
        if i:
            run += np.linalg.norm(p - pts[i - 1])
        for k in range(NR + 1):
            a = 2 * math.pi * (k % NR) / NR
            l = 1 + lump * (math.sin(3 * a + seed + run * 31) + 0.7 * math.sin(2 * a - run * 53 + seed * 2)) + 0.05 * math.cos(4 * a)
            verts.append(p + (x * math.cos(a) + z * math.sin(a) * flat) * radii[i] * l)
            wts.append(weights(i / (n - 1)) if callable(weights) else weights)
            c = tint[i] if tint is not None else 0.5
            cols.append((c, c, c, 1))
            uv.append((k / NR * 0.5 + seed, run * 2.2))
    for i in range(n - 1):
        for k in range(NR):
            a = start + i * (NR + 1) + k
            faces.append((a, a + NR + 1, a + NR + 2, a + 1))


def bone(a, b, r0, r1, name, knob0=1.5, knob1=1.6, bow=0.012, thorn=None):
    """A long bone: a slim shaft, a knuckle at either end, bowed a little."""
    n = 14
    pts, rad, tint = [], [], []
    d = b - a
    side = np.array([-d[1], d[0], 0]) / np.linalg.norm(d)
    for i in range(n + 1):
        s = i / n
        pts.append(a + d * s + side * bow * math.sin(math.pi * s))
        r = r0 + (r1 - r0) * s
        k0, k1 = math.exp(-(s / 0.09) ** 2), math.exp(-((1 - s) / 0.08) ** 2)
        end = math.sqrt(max(0.0, min(1.0, s / 0.025, (1 - s) / 0.025)))     # (rounded off at the ends)
        rad.append(r * (0.82 + 0.25 * abs(2 * s - 1) + (knob0 - 1) * k0 + (knob1 - 1) * k1) * (0.15 + 0.85 * end))
        tint.append(0.42 + 0.4 * max(k0, k1))
    tube(pts, rad, {name: 1.0}, flat=0.92, tint=tint)


def spike(p, dirn, length, r, name, curl=0.5, toward=None):
    """A horn: thick at its foot, curving `toward` as it thins to a point."""
    dirn = np.asarray(dirn, float); dirn /= np.linalg.norm(dirn)
    toward = np.array([0, -1.0, 0]) if toward is None else np.asarray(toward, float)
    pts, rad, tint = [np.asarray(p, float) - dirn * r * 0.5], [r], [0.5]
    q = pts[0]
    n = 9
    for i in range(1, n + 1):
        s = i / n
        d = dirn + toward * curl * s * 1.6
        q = q + d / np.linalg.norm(d) * (length + r * 0.5) / n
        pts.append(q)
        rad.append(max(r * (1 - s) ** 0.8 * (1 + 0.05 * math.cos(i * 2.6)), 0.0006))
        tint.append(0.5 - 0.35 * s)
    tube(pts, rad, {name: 1.0}, lump=0.03, tint=tint)


bone(S, E, 0.027, 0.022, "upper", 1.45, 1.5)
bone(E, W, 0.023, 0.019, "fore", 1.55, 1.6, bow=0.018)
# Its stalk, out of the back between the shoulder blades (inside the robe) to the shoulder's knob.
st = [np.array([-0.02, -0.075, -0.17]), np.array([-0.014, -0.045, -0.11]), np.array([-0.006, -0.018, -0.05]), np.array([0.0, 0, 0]), np.array([0.012, 0.012, 0.004])]
tube(st, [0.040, 0.037, 0.033, 0.036, 0.012], {"base": 1.0}, lump=0.1, tint=[0.25, 0.3, 0.4, 0.6, 0.5])
for i, f in enumerate(fingers):
    base = (0.0145, 0.0150, 0.0145, 0.0120)[i]
    for j in range(3):
        k = (1.0, 0.78, 0.58)
        r0, r1 = base * k[j], base * (k[j + 1] if j < 2 else 0.42)
        bone(f[j], f[j + 1], r0, r1, "f%d%s" % (i, "abc"[j]), 1.55, 1.7 if j < 2 else 1.3, bow=0.008)
        if j:
            d = (f[j] - f[j - 1]) / np.linalg.norm(f[j] - f[j - 1])
            out = np.array([-d[1], d[0], -0.25])
            spike(f[j] + out * r0 * 0.9, out + d * 0.5, 0.05 - 0.012 * j, r0 * 0.85, "f%d%s" % (i, "ab"[j - 1]), 0.5, d)
    d = f[3] - f[2]
    d /= np.linalg.norm(d)
    spike(f[3], d, (0.13, 0.13, 0.15, 0.11)[i], base * 0.72, "f%dc" % i, 0.45, np.array([d[1], -d[0], -0.3]))
# The wrist: a fistful of knuckles, a great hooked thumb and a crown of thorns round it.
up = (W - E) / np.linalg.norm(W - E)
out = np.array([up[1], -up[0], 0])
for dx, dy, r in ((0.0, 0.0, 0.031), (0.018, 0.006, 0.024), (-0.014, 0.014, 0.022), (0.006, 0.026, 0.02)):
    c = W + out * dx + up * dy
    tube([c - up * r, c - up * r * 0.7, c, c + up * r * 0.7, c + up * r], [r * 0.1, r * 0.72, r, r * 0.72, r * 0.1], {"fore": 1.0}, lump=0.08, tint=[0.6, 0.7, 0.85, 0.7, 0.6])
spike(W + up * 0.02, up * 1.0 - out * 0.35, 0.21, 0.019, "fore", 0.75, out)
for a, l, r in ((-62, 0.055, 0.010), (-30, 0.07, 0.011), (28, 0.085, 0.012), (58, 0.06, 0.010)):
    ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
    spike(W + up * 0.014, up * ca + out * sa + np.array([0, 0, -0.35 if a < 0 else 0.3]), l, r, "fore", 0.5, out)
spike(E - up * 0.012, pol(-70, 1), 0.075, 0.014, "upper", 0.5, np.array([1.0, 0, 0.2]))
bone_n = len(verts) - skin_n

# ---- into Blender: both sides ------------------------------------------------------------------------
JOINTS = {"base": (S + [-0.02, -0.1, -0.05], S, None), "upper": (S, E, "base"), "fore": (E, W, "upper")}
for i, f in enumerate(fingers):
    for j, c in enumerate("abc"):
        JOINTS["f%d%s" % (i, c)] = (f[j], f[j + 1], "fore" if j == 0 else "f%d%s" % (i, "abc"[j - 1]))


def bl(p, sx):
    return Vector((p[0] * sx, -p[2], p[1]))


arm = bpy.data.armatures.new("Wings")
rig = bpy.data.objects.new("Wings", arm)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for side, sx in (("R_", 1), ("L_", -1)):
    for n, (a, b, par) in JOINTS.items():
        eb = arm.edit_bones.new(side + n)
        eb.head, eb.tail = bl(np.asarray(a), sx), bl(np.asarray(b), sx)
        if par:
            eb.parent = arm.edit_bones[side + par]
bpy.ops.object.mode_set(mode="OBJECT")

N = len(verts)
me = bpy.data.meshes.new("DemonWings")
allv = [bl(p, 1) for p in verts] + [bl(p, -1) for p in verts]
# (the skin's faces look back, +Z in the game; the bones' outward)
allf = []
for sx in (1, -1):
    for i, f in enumerate(faces):
        q = tuple(v + (0 if sx == 1 else N) for v in f)
        allf.append(q if sx == 1 else q[::-1])
me.from_pydata(allv, [], allf)
mats = [bpy.data.materials.new("skin"), bpy.data.materials.new("bone")]
for m in mats:
    me.materials.append(m)
F = len(faces)
for i, poly in enumerate(me.polygons):
    poly.material_index = 0 if (i % F) < skin_faces else 1
    poly.use_smooth = True
layer = me.uv_layers.new(name="UVMap")
ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
for i in range(2 * N):
    ca.data[i].color = cols[i % N]
for l in me.loops:
    u, v = uv[l.vertex_index % N]
    layer.data[l.index].uv = (u, v)
ob = bpy.data.objects.new("DemonWings", me)
bpy.context.scene.collection.objects.link(ob)
for si, side in enumerate(("R_", "L_")):
    groups = {n: ob.vertex_groups.new(name=side + n) for n in JOINTS}
    for i, w in enumerate(wts):
        tot = sum(w.values())
        for n, v in w.items():
            if v / tot > 0.004:
                groups[n].add([i + si * N], v / tot, "REPLACE")
# Outward normals: the tubes' closed shape decides (checked by volume), the skin's toward the back.
import bmesh
bm = bmesh.new(); bm.from_mesh(me)
bm.faces.ensure_lookup_table()
for half in (0, 1):
    vol = 0.0
    fs = [f for f in bm.faces if f.index // F == half and f.index % F >= skin_faces]
    for f in fs:
        a, b, c = (v.co for v in f.verts[:3])
        vol += a.dot(b.cross(c))
    if vol < 0:
        bmesh.ops.reverse_faces(bm, faces=fs)
    sk = [f for f in bm.faces if f.index // F == half and f.index % F < skin_faces]
    flip = [f for f in sk if f.normal.y > 0]           # (Blender -Y is the game's +Z, the back)
    bmesh.ops.reverse_faces(bm, faces=flip)
bm.to_mesh(me); bm.free()
mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = rig
ob.parent = rig
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "demon_wings.glb"), export_format="GLB", export_yup=True,
                          export_animations=False, export_vertex_color="ACTIVE", export_all_influences=False)
print("WINGS mesh", len(me.polygons) * 2, "triangles, skin", skin_n, "bones", bone_n)
if not TEXTURES:
    sys.exit()


# ---- the pictures ----------------------------------------------------------------------------------------
def save(name, px, srgb=True):
    h, w = px.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=True)
    if px.shape[2] == 3:
        px = np.dstack([px, np.ones((h, w))])
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(px.astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUT, name + ".png")
    im.file_format = "PNG"
    im.save()


def noise(x, y, seed, period=None):
    """Value noise (smooth), 0..1; period: repeating after that many cells."""
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    def h(a, b):
        if period:
            a, b = a % period[0], b % period[1]
        v = (a * 374761393 + b * 668265263 + seed * 2147483647) & 0xFFFFFFFF
        v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((v ^ (v >> 16)) & 0xFFFF) / 65535.0
    return (h(xi, yi) * (1 - fx) + h(xi + 1, yi) * fx) * (1 - fy) + (h(xi, yi + 1) * (1 - fx) + h(xi + 1, yi + 1) * fx) * fy


def fbm(x, y, seed, octaves=5, period=None):
    v, a, tot = 0, 1.0, 0
    for o in range(octaves):
        per = (period[0] * 2 ** o, period[1] * 2 ** o) if period else None
        v = v + a * noise(x * 2 ** o, y * 2 ** o, seed + o * 17, per)
        tot += a
        a *= 0.5
    return v / tot


def cells(x, y, seed, period=None):
    """Distance to the nearest and second nearest cell point (leather grain)."""
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    d1 = np.full(x.shape, 9.0); d2 = d1.copy()
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            ca, cb = xi + a, yi + b
            ha, hb = (ca % period[0], cb % period[1]) if period else (ca, cb)
            px = ca + noise(ha + 0.0, hb + 0.0, seed); py = cb + noise(ha + 0.0, hb + 0.0, seed + 5)
            d = np.hypot(px - x, py - y)
            d2 = np.where(d < d1, d1, np.minimum(d2, d)); d1 = np.minimum(d1, d)
    return d1, d2


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normal_map(hgt, mx, my, strength=1.0, wrap=False):
    """From a height in metres; mx, my: metres a pixel."""
    if wrap:
        dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) / (2 * mx); dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) / (2 * my)
    else:
        dy, dx = np.gradient(hgt, my, mx)
    n = np.dstack([-dx * strength, -dy * strength, np.ones_like(hgt)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


R = int(os.environ.get("WING_SIZE", "2048"))             # (1024: a quick look)
mx, my = (X1 - X0) / R, (Y1 - Y0) / R
yy, xx = np.mgrid[0:R, 0:R].astype(np.float64)
px, py = X0 + (xx + 0.5) * mx, Y0 + (yy + 0.5) * my

# Which gap a pixel lies in, across (u) and toward the edge (s): the grid's triangles filled in.
U = np.zeros((R, R)); T = np.zeros((R, R)); G = np.full((R, R), -1)
def fill(ia, ib, ic, pa, pb, pc, g):
    q = np.array([[(p[0] - X0) / mx - 0.5, (p[1] - Y0) / my - 0.5] for p in (P[ia], P[ib], P[ic])])
    x0, y0 = np.maximum(np.floor(q.min(0)).astype(int), 0); x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 1, R)
    if x1 <= x0 or y1 <= y0:
        return
    gx, gy = xx[y0:y1, x0:x1], yy[y0:y1, x0:x1]
    (ax, ay), (bx, by), (cx, cy) = q
    den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    if abs(den) < 1e-9:
        return
    a = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
    b = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
    c = 1 - a - b
    m = (a >= -0.02) & (b >= -0.02) & (c >= -0.02)
    for arr, k in ((U, 0), (T, 1)):
        arr[y0:y1, x0:x1][m] = (a * pa[k] + b * pb[k] + c * pc[k])[m]
    G[y0:y1, x0:x1][m] = g
start = 0
for g in range(5):
    nu, nt = (GU, GT) if g < 4 else (14, 6)
    for j in range(nt):
        for i in range(nu):
            v = [start + j * (nu + 1) + i, start + j * (nu + 1) + i + 1, start + (j + 1) * (nu + 1) + i + 1, start + (j + 1) * (nu + 1) + i]
            c = [(i / nu, j / nt), ((i + 1) / nu, j / nt), ((i + 1) / nu, (j + 1) / nt), (i / nu, (j + 1) / nt)]
            fill(v[0], v[1], v[2], c[0], c[1], c[2], g); fill(v[0], v[2], v[3], c[0], c[2], c[3], g)
    start += (nu + 1) * (nt + 1)

# How far each pixel is from the nearest bone.
near = np.full((R, R), 9.0)
segs = [(S, E), (E, W)] + [(f[j], f[j + 1]) for f in fingers for j in range(3)]
for a, b in segs:
    d = b[:2] - a[:2]
    t = np.clip(((px - a[0]) * d[0] + (py - a[1]) * d[1]) / d.dot(d), 0, 1)
    near = np.minimum(near, np.hypot(px - a[0] - t * d[0], py - a[1] - t * d[1]))

# Creases run out from the wrist, bending a little.
wx, wy = px - W[0], py - W[1]
rad = np.hypot(wx, wy); ang = np.arctan2(wy, wx)
bend = 0.5 * (fbm(px * 5, py * 5, 3, 3) - 0.5)
crease = fbm(ang * 26 + bend * 5, rad * 3.2, 11, 4)
fine = fbm(ang * 95 + bend * 12, rad * 7.0, 23, 3)
blotch = fbm(px * 4.2 + bend, py * 4.2, 31, 5)
small = fbm(px * 21, py * 21, 41, 4)
warp = 0.25 * (fbm(px * 40, py * 40, 47, 2) - 0.5)
d1, d2 = cells(px * 150 + warp * 8, py * 150 + warp * 8, 53)
grain = sm(0.02, 0.32, d2 - d1)                       # 0 in the grooves between the grain's little plates
e1, e2 = cells(px * 46 + small * 1.5, py * 46, 61)
scale2 = sm(0.0, 0.22, e2 - e1)

# Veins: they leave the bones slantwise toward the free edge, wander, fork and thin out.
vein = np.zeros((R, R))
def stamp(x, y, r, k):
    cx, cy = (x - X0) / mx, (y - Y0) / my
    rp = max(r / mx, 0.8)
    m = int(rp * 2.5) + 2
    x0, x1, y0, y1 = int(cx) - m, int(cx) + m, int(cy) - m, int(cy) + m
    if x0 < 0 or y0 < 0 or x1 >= R or y1 >= R:
        return
    d = np.hypot(xx[y0:y1, x0:x1] - cx, (yy[y0:y1, x0:x1] - cy) * my / mx)
    vein[y0:y1, x0:x1] = np.maximum(vein[y0:y1, x0:x1], np.exp(-(d / rp) ** 2) * k)
def grow(x, y, a, r, left, k, depth=0):
    while left > 0 and r > 0.0006:
        a += rng.normal(0, 0.10)
        x += math.cos(a) * 0.0022; y += math.sin(a) * 0.0022
        stamp(x, y, r, k)
        r *= 0.9935; left -= 0.0022
        if depth < 3 and rng.random() < 0.022:
            s = rng.choice([-1, 1]) * rng.uniform(0.35, 0.8)
            grow(x, y, a + s, r * 0.72, left * rng.uniform(0.4, 0.8), k * 0.9, depth + 1)
            a -= s * 0.25
for i, f in enumerate(fingers + [[W, E, S]]):
    for j in range(len(f) - 1):
        d = f[j + 1] - f[j]
        base = math.atan2(d[1], d[0])
        for n in range(5 if i < 4 else 4):
            p = f[j] + d * rng.uniform(0.02, 0.95)
            s = rng.choice([-1, 1]) if 0 < i < 4 else (-1 if i == 0 else 1)
            if i == 4:
                base2 = math.atan2(-0.55, 0.1) + rng.uniform(-0.3, 0.3)
                grow(p[0], p[1], base2, 0.0036, rng.uniform(0.2, 0.4), 0.9)
            else:
                grow(p[0], p[1], base + s * rng.uniform(0.3, 0.75), 0.0040 * (1 - 0.2 * j), rng.uniform(0.18, 0.42), 1.0)

# Holes and the torn edge. Holes: slits and drops drawn out along the creases, ragged.
solid = np.ones((R, R))                               # > 0: skin, in metres from a tear's rim
rag = (fbm(px * 60, py * 60, 71, 3) - 0.5) * 0.014 + (fbm(px * 17, py * 17, 73, 2) - 0.5) * 0.016
holes = []
for g, u, s, l, w in [(0, .36, .66, .034, .011), (0, .68, .80, .022, .010), 
                      (1, .30, .74, .040, .013), (1, .74, .84, .026, .012), 
                      (2, .34, .62, .024, .009), (2, .66, .78, .044, .014), 
                      (3, .30, .70, .030, .012), (3, .62, .82, .026, .011)]:
    j, i = round(s * GT), round(u * GU)
    c = P[g * (GU + 1) * (GT + 1) + j * (GU + 1) + i]
    a = math.atan2(c[1] - W[1], c[0] - W[0]) + rng.uniform(-0.15, 0.15)
    dx, dy = px - c[0], py - c[1]
    lx, ly = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
    taper = 1 + 0.5 * np.clip(lx / l, -1, 1)
    solid = np.minimum(solid, (np.hypot(lx / l, ly / (w * taper)) - 1) * w + rag * 0.55)
# The edge: notches of every depth, pointed inward, none near the finger tips.
for g in range(4):
    cut = np.zeros((R, R))
    mask = G == g
    for n in range(9):
        u0 = (n + rng.uniform(0.0, 1.0)) / 9
        deep = rng.choice([0.04, 0.07, 0.11, 0.19, 0.28], p=[.3, .28, .22, .13, .07]) * (0.35 + 0.65 * math.sin(math.pi * u0))
        wide = rng.uniform(0.02, 0.085)
        lean = rng.uniform(-0.12, 0.12)
        off = np.abs(U - u0 - lean * (1 - T)) / wide
        cut = np.maximum(cut, deep * np.clip(1 - off, 0, 1) ** 1.15)
    cut += 0.018 + 0.02 * noise(U * 60, U * 0 + g, 83 + g)
    e = (1 - T - cut) * 0.5 + rag * 0.45 * sm(0.0, 0.12, U) * sm(0.0, 0.12, 1 - U)
    keep = np.maximum(e, (0.012 - near))              # (along the fingers it holds to the bone)
    solid = np.where(mask, np.minimum(solid, keep), solid)
solid = np.where(G == 4, np.minimum(solid, (1 - T) * 0.12 - 0.006 + rag * 0.5), solid)
alpha = np.where(G >= 0, np.clip(solid / (1.5 * mx) + 0.5, 0, 1), 0.0)

# Colour: nearly black along the bones and at the root, blood red where the skin is thin.
depth = sm(0.002, 0.062, near + (blotch - 0.5) * 0.05)
thin = depth * (0.45 + 0.55 * sm(0.28, 0.72, blotch)) * (0.60 + 0.55 * sm(0.3, 0.7, crease))
black = np.array([0.125, 0.050, 0.052]); red = np.array([0.56, 0.105, 0.088]); hot = np.array([0.69, 0.22, 0.14])
c = black + (red - black) * np.clip(thin, 0, 1)[..., None]
c += (hot - red) * (sm(0.62, 0.95, thin) * 0.55 * sm(0.35, 0.65, small))[..., None]
c *= (0.72 + 0.45 * small)[..., None]
c *= (0.82 + 0.34 * fine)[..., None]
c *= (0.66 + 0.34 * grain)[..., None] * (0.86 + 0.14 * scale2)[..., None]
c *= (1 - 0.62 * vein)[..., None]
c += np.array([0.05, 0.0, 0.012]) * (vein * depth)[..., None]
# Scorched round every tear, its very rim a pale dead fringe; darker toward the free edge.
rim = np.exp(-np.clip(solid, 0, 1) / 0.011)
c *= (1 - 0.72 * rim)[..., None]
lip = np.exp(-((solid - 0.0016) / 0.0012) ** 2) * sm(0.35, 0.7, small)
c += np.array([0.20, 0.10, 0.07]) * lip[..., None]
c *= np.where(G == 4, 0.6, 1 - 0.35 * sm(0.78, 1.0, T))[..., None]
save("demon_wings_skin", np.dstack([np.clip(c, 0, 1), alpha]))
hgt = 0.0045 * crease + 0.0014 * fine + 0.00055 * grain + 0.0009 * scale2 + 0.0022 * vein + 0.0010 * small + 0.003 * blotch - 0.0012 * rim
nm = normal_map(hgt, mx, my, 1.0)                     # (half the size: 3 MB instead of 12, not to be seen)
save("demon_wings_skin_normal", (nm[::2, ::2] + nm[1::2, ::2] + nm[::2, 1::2] + nm[1::2, 1::2]) / 4)

# The bones' picture repeats (around: 0..0.5 twice; along): black horn, grooved lengthwise, pitted,
# worn to brown on the ridges.
Q = 512
by, bx = np.mgrid[0:Q, 0:Q] / Q
groove = fbm(bx * 32 + 0.0, by * 4, 91, 4, (32, 4))
mott = fbm(bx * 6, by * 6, 97, 5, (6, 6))
c1, c2 = cells(bx * 26, by * 14, 101, (26, 14))
pit = 1 - sm(0.08, 0.24, c1 + 0.25 * (mott - 0.5) + 0.12 * sm(0.4, 0.6, mott))
crack = 1 - sm(0.0, 0.05, np.abs(fbm(bx * 10, by * 3, 111, 4, (10, 3)) - 0.5))
worn = sm(0.5, 0.75, groove) * sm(0.35, 0.7, mott)
bc = np.array([0.098, 0.074, 0.069]) + np.array([0.18, 0.12, 0.09]) * worn[..., None]
bc = bc * (0.65 + 0.6 * mott)[..., None] * (1 - 0.55 * pit)[..., None] * (1 - 0.5 * crack)[..., None]
save("demon_wings_bone", np.clip(bc, 0, 1))
save("demon_wings_bone_normal", normal_map(0.0016 * groove - 0.0012 * pit - 0.0010 * crack + 0.0012 * mott, 0.11 / Q * 2, 0.45 / Q, 1.0, True))
print("WINGS textures, skin", round(float(alpha[G >= 0].mean()), 3), "solid")
