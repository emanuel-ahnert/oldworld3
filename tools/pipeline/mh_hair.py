"""Hair and beards for the MakeHuman bodies: hair in layers (shells) grown off the skin.

  blender -b --python tools/pipeline/mh_hair.py -- <body.glb> <out_dir> <male|female> [name,name...]

Where hair grows is a smooth density over the head (soft lines: the hairline round the forehead
and over the ears, the cheek line, the lips' own outline), not a piece cut out along planes. The
patch of skin under it is copied in layers, the first on the skin itself, each further out along
the combed hair; shaders/cloth.gdshaderinc draws in each the hairs that reach that far, so the
edge thins out hair by hair and the outline is hairy. (Before, a hairstyle was one sheet pushed
off the scalp with nothing under it: from the front it floated over the head.)

Writes hair.glb, hair_<style>.glb (Player.HAIRSTYLES) and beard_full, _short, _chin.glb, skinned
like the body. For the shader: COLOR.r how dense the hair is, g how open the spot, b the layer (0
the skin, 1 the tips), a how much the outer layers thin out (shaggy 0.8, sleek 0.4); UV2 in units
of TILE m, x across the hairs, y along them.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

import common  # noqa: E402

a = common.args()
GLB, OUT, SEX = Path(a[0]), Path(a[1]), a[2]
ONLY = [n for n in a[3].split(",") if n] if len(a) > 3 else []
OUT.mkdir(parents=True, exist_ok=True)
FLAT = Path(__file__).resolve().parents[2] / f"game_src/mh_skin/{SEX}_flat.png"
TILE = 0.048                       # m: one repeat of hair_layers.png

bpy.ops.wm.read_factory_settings(use_empty=True)
# (BLENDER: the bones as they are in the file, so the beards' bind poses are the body's.)
bpy.ops.import_scene.gltf(filepath=str(GLB), bone_heuristic="BLENDER")
body = bpy.data.objects["Body"]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
me = body.data
V = np.array([body.matrix_world @ v.co for v in me.vertices])
skin = next(i for i, m in enumerate(me.materials) if m.name.startswith("skin"))

# --- landmarks ------------------------------------------------------------------------------------
HEAD = rig.matrix_world @ rig.data.bones["Head"].head_local
flat = bpy.data.images.load(str(FLAT))
S = flat.size[0]
px = np.array(flat.pixels[:], dtype=np.float32).reshape(S, S, 4)
uvl = me.uv_layers.active.data
lips, inside, on_skin = set(), set(), set()
HUE = float(np.median(px[..., 2] / np.maximum(px[..., 0], 1e-3)))


def lip_hue(u, v):
    q = px[int(v * S) % S, int(u * S) % S]
    return q[2] / max(q[0], 1e-3) > HUE + 0.014              # (pinker than the skin)


ca = me.color_attributes[0]
for p in me.polygons:
    if p.material_index != skin:
        continue
    for li in p.loop_indices:
        vi = me.loops[li].vertex_index
        on_skin.add(vi)
        u, v = uvl[li].uv
        if lip_hue(u, v) and abs(V[vi][0]) < 0.04 and V[vi][1] < HEAD.y - 0.09 and HEAD.z - 0.07 < V[vi][2] < HEAD.z - 0.005:
            lips.add(vi)                                  # (the flat texture paints them, mh_body.py)
        c = ca.data[li if ca.domain == "CORNER" else vi].color
        if c[0] > 0.5 and c[1] < 0.5:
            inside.add(vi)                                # the ears and the inside of the mouth
L = V[list(lips)]
LIP_TOP, LIP_BOT, LIP_W = L[:, 2].max(), L[:, 2].min(), L[:, 0].max()
CORNER_Z = L[np.argmax(L[:, 0])][2]
front = [i for i in on_skin if abs(V[i][0]) < 0.004 and V[i][2] > HEAD.z - 0.12]
NOSE = V[min(front, key=lambda i: V[i][1])]
UNDER_NOSE = NOSE[2] - 0.0125
chin = [V[i] for i in front if V[i][2] < LIP_BOT - 0.012]
CHIN_Y = min(p[1] for p in chin)
CHIN_Z = min(p[2] for p in chin if p[1] < CHIN_Y + 0.02)
AXIS_Y = NOSE[1] + 0.101           # the axis the angle round the face is taken about
print("LANDMARKS lips %.4f..%.4f w %.4f corner %.4f nose %s chin y %.4f z %.4f, %d lip verts" % (LIP_BOT, LIP_TOP, LIP_W, CORNER_Z, NOSE, CHIN_Y, CHIN_Z, len(lips)))
kd = KDTree(len(lips))
for k, i in enumerate(lips):
    kd.insert(Vector(V[i]), k)
kd.balance()


def ss(lo, hi, x):
    t = min(max((x - lo) / (hi - lo), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def curve(pts, x):
    """A smooth line through pts [(x, y)...] (monotone cubic)."""
    xs, ys = [q[0] for q in pts], [q[1] for q in pts]
    if x <= xs[0]:
        return ys[0]
    if x >= xs[-1]:
        return ys[-1]
    d = [(ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) for i in range(len(xs) - 1)]
    m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]) for i in range(1, len(d))] + [d[-1]]
    i = max(k for k in range(len(d)) if xs[k] <= x)
    h = xs[i + 1] - xs[i]
    t = (x - xs[i]) / h
    return ((2 * t ** 3 - 3 * t * t + 1) * ys[i] + (t ** 3 - 2 * t * t + t) * h * m[i]
            + (-2 * t ** 3 + 3 * t * t) * ys[i + 1] + (t ** 3 - t * t) * h * m[i + 1])


def wobble(p, size):
    """Smooth noise about -1..1, `size` m across (an uneven line, not the same on both sides)."""
    q = np.array(p) / size
    return (math.sin(q[0] * 2.1 + q[2] * 3.7 + 1.0) + math.sin(q[0] * 4.3 - q[2] * 2.9 + q[1] * 3.1) + math.sin(q[1] * 5.3 + q[2] * 1.7 + 4.0)) / 3


def ang(p):
    return math.degrees(math.atan2(abs(p[0]), -(p[1] - AXIS_Y)))


# The upper edge by the angle round the face (0 the middle, about 100 the ear), m above the
# mouth's corner: under the nose, falling past the mouth's corner, sweeping up the cheek into
# the sideburn.
NB = UNDER_NOSE - CORNER_Z
CHEEKS = {
    "full": [(0, NB - 0.0015), (6, NB), (13, NB - 0.002), (20, 0.0165), (27, 0.0125), (36, 0.0115), (48, 0.0145), (60, 0.021), (72, 0.033), (80, 0.050), (85, 0.075), (88, 0.10)],
    "short": [(0, NB - 0.003), (6, NB - 0.002), (13, NB - 0.005), (20, 0.0125), (27, 0.0065), (36, 0.0045), (48, 0.0075), (60, 0.015), (72, 0.028), (80, 0.046), (85, 0.075), (88, 0.10)],
}
CHEEKS["chin"] = CHEEKS["short"]


def density(style, p, n):
    """0..1: how thick the hair grows at p."""
    an = ang(p)
    up = CORNER_Z + curve(CHEEKS[style], an) + 0.0016 * wobble(p, 0.012)
    slope = (curve(CHEEKS[style], an + 1) - curve(CHEEKS[style], an - 1)) / (2 * math.radians(1) * 0.075)
    d_up = (up - p[2]) / math.sqrt(1 + slope * slope)
    soft = 0.004 + 0.009 * ss(24, 45, an)                    # (crisp under the nose, thinning out up the cheek)
    d = ss(-0.001, soft, d_up)
    # The lips stay clear: a hair's breadth above them, a little more below.
    _, _, dl = kd.find(Vector(p))
    above = p[2] > CORNER_Z
    d *= ss(0.0004, 0.0028, dl) if above else ss(0.0012, 0.0065, dl)
    # Thinner beside the tuft under the lower lip.
    d *= 1 - 0.55 * math.exp(-((abs(p[0]) - 0.017) / 0.006) ** 2 - ((p[2] - (LIP_BOT - 0.004)) / 0.0055) ** 2)
    # The neck line: from under the chin back and up to the jaw's corner.
    low = CHIN_Z - 0.0045 + 0.40 * (p[1] - CHIN_Y - 0.04) - (0.006 if style == "full" else 0.0)
    d *= ss(-0.003, 0.008, p[2] - low + 0.0015 * wobble(p, 0.014))
    # In front of the ear, and the sideburn thinning out into the hair.
    d *= 1 - ss(AXIS_Y + 0.012, AXIS_Y + 0.021, p[1])
    d *= 1 - ss(CORNER_Z + 0.066, CORNER_Z + 0.088, p[2])
    if style == "chin":
        # A moustache and a chin beard joined by the mouth's corners, the cheeks and jaw bare.
        w = LIP_W - 0.002 + 0.0095 * ss(CHIN_Z, CORNER_Z, p[2])
        d *= 1 - ss(w - 0.004, w + 0.0035, abs(p[0]) + 0.001 * wobble(p, 0.01))
        d *= 1 - ss(CHIN_Y + 0.038, CHIN_Y + 0.05, p[1])
    return d


def length(style, p):
    """m: how long the hair is."""
    chin_ = math.exp(-(p[0] / 0.026) ** 2) * (1 - ss(CHIN_Z + 0.004, LIP_BOT - 0.004, p[2]))
    jaw = 1 - ss(CHIN_Z + 0.012, CORNER_Z + 0.012, p[2])
    lip = ss(CORNER_Z, LIP_TOP, p[2]) * (1 - ss(22, 30, ang(p)))
    side = ss(CORNER_Z + 0.015, CORNER_Z + 0.05, p[2])
    if style == "full":
        return (0.008 + 0.008 * jaw + 0.017 * chin_) * (1 - 0.45 * side) * (1 - 0.25 * lip)
    if style == "short":
        return (0.0042 + 0.0018 * jaw + 0.003 * chin_) * (1 - 0.3 * side)
    return 0.0052 + 0.004 * jaw + 0.015 * chin_


def comb(p, n):
    """The way the hair lies: down the face; over the lip out to the sides."""
    lip = ss(CORNER_Z + 0.003, LIP_TOP + 0.002, p[2]) * (1 - ss(20, 32, ang(p)))
    d = Vector((math.tanh(p[0] / 0.004) * (1.1 * lip) - 0.25 * p[0] / 0.05 * (1 - lip), -0.15, -1.0))
    d -= n * d.dot(n)
    under = max(0.0, -n.z)                    # (under the jaw it hangs, and lies forward to the chin)
    if under > 0.0:
        d = d + Vector((0, -0.4, -0.6)) * under
    return d.normalized() if d.length > 1e-6 else Vector((0, 0, -1))


def grow(name, dens_at, place, layers, thin, box, flow=None, uv_at=None, part=None, cell=0.0085):
    """One part: dens_at(p) where hair grows, place(p, n, d, h) -> the point of layer h (0..1) over
    the skin's p; hairs lie along flow(p, n) (their UVs fitted to it) or uv_at(p) gives the UVs;
    part(h) -> (verts, tris, uvs[, weights]) more hair of its own, on the head bone (a bun) or
    with a {bone: weight} a point."""
    if ONLY and name not in ONLY:
        return
    ob = body.copy()
    ob.data = me.copy()
    ob.name = name
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.transform(ob.matrix_world)
    bm.verts.ensure_lookup_table()
    keep = {v for v in bm.verts if v.index in on_skin and v.index not in inside and box(v.co)}
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not all(v in keep for v in f.verts)], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)      # (split along the UV seams in the glb)
    # Fine enough for the edge's curves.
    for _ in range(3):
        es = [e for e in bm.edges if e.calc_length() > cell]
        if not es:
            break
        bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=True, smooth=0.0)
    # (And no finer: the folds round the mouth and nose are a millimetre across, times the layers.)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=cell * 0.4)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()
    dens = {v: dens_at(tuple(v.co), v.normal) for v in bm.verts}
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(dens[v] for v in f.verts) < 0.03], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # (Bits not joined to the rest: the inside of the mouth.)
    seen, parts = set(), []
    for v in bm.verts:
        if v in seen:
            continue
        stack, bit = [v], []
        seen.add(v)
        while stack:
            q = stack.pop()
            bit.append(q)
            for e in q.link_edges:
                o = e.other_vert(q)
                if o not in seen:
                    seen.add(o)
                    stack.append(o)
        parts.append(bit)
    big = max(len(p) for p in parts)
    bmesh.ops.delete(bm, geom=[v for p in parts if len(p) < 0.1 * big for v in p], context="VERTS")
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    base = list(bm.verts)
    dl = bm.verts.layers.deform.verify()
    P = [v.co.copy() for v in base]
    N = [v.normal.copy() for v in base]
    # (The hair stands off along a smoothed normal: along the skin's own it crossed in the folds.)
    for _ in range(6):
        N = [(N[v.index] + sum((N[e.other_vert(v).index] for e in v.link_edges), Vector())).normalized() for v in base]
    D = [dens[v] for v in base]
    W = [dict(v[dl].items()) for v in base]
    tris = [[v.index for v in f.verts] for f in bm.faces]
    edges = [(e.verts[0].index, e.verts[1].index) for e in bm.edges]
    bm.free()
    if flow:
        UV = fit_uv(P, N, edges, [flow(tuple(p), n) for p, n in zip(P, N)])
    else:
        UV = [uv_at(p) for p in P]

    verts, faces, col, uv2, own, own_w = [], [], [], [], [], []
    thick = [(Vector(place(tuple(p), n, d, 1.0)) - p).length for p, n, d in zip(P, N, D)]
    for k in range(layers - 1, -1, -1):                    # (the outermost first: what it covers isn't shaded)
        h = k / (layers - 1)
        o = len(verts)
        for p, n, d in zip(P, N, D):
            verts.append(Vector(place(tuple(p), n, d, h)))
            col.append((d, 0.55 + 0.45 * min(1.0, n.z + 1.0), h, thin))
        uv2 += UV
        # (Shaved nearly bare, the skin needs no stack of layers.)
        faces += [[i + o for i in t] for t in tris if k < 2 or max(thick[i] for i in t) > 0.004]
        if part:
            o = len(verts)
            pv, pt, pu, *pw = part(h)
            own_w += pw[0] if pw else [{"Head": 1.0}] * len(pv)
            own += range(o, o + len(pv))
            verts += [Vector(v) for v in pv]
            col += [(1.0, 1.0, h, thin)] * len(pv)
            uv2 += pu
            faces += [[i + o for i in t] for t in pt]
    m2 = bpy.data.meshes.new(name)
    inv = ob.matrix_world.inverted()
    m2.from_pydata([inv @ v for v in verts], [], faces)
    m2.update()
    l1 = m2.uv_layers.new(name="UVMap")
    l2 = m2.uv_layers.new(name="UV2")
    for lp in m2.loops:
        l1.data[lp.index].uv = uv2[lp.vertex_index]
        l2.data[lp.index].uv = uv2[lp.vertex_index]
    m2.uv_layers.active_index = 0
    at = m2.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(col):
        at.data[i].color = c
    m2.color_attributes.active_color = at
    for poly in m2.polygons:
        poly.use_smooth = True
    m2.materials.append(bpy.data.materials.new(name))
    ob.data = m2
    ob.vertex_groups.clear()
    for vg in body.vertex_groups:
        ob.vertex_groups.new(name=vg.name)
    nb, per = len(P), len(verts) // layers
    for i, w in enumerate(W):
        for g, x in w.items():
            if x > 1e-4:
                ob.vertex_groups[g].add([i + per * k for k in range(layers)], x, "REPLACE")
    for i, w in zip(own, own_w):
        for g, x in w.items():
            if x > 1e-4:
                ob.vertex_groups[g].add([i], x, "REPLACE")
    common.export_glb([rig, ob], OUT / f"{name}.glb", animations=False)
    print("HAIR", name, "%d verts a layer, %d layers, %d tris" % (per, layers, len(faces)))
    bpy.data.objects.remove(ob)


def fit_uv(P, N, edges, C):
    """UVs with v running along the hairs' directions C and u across them, 1 to TILE m: the
    smooth functions whose slopes along every edge come closest (least squares; no seam)."""
    n = len(P)
    A = np.zeros((n, n))
    bu, bv = np.zeros(n), np.zeros(n)
    for i, j in edges:
        e = P[j] - P[i]
        nn = (N[i] + N[j]).normalized()
        c = C[i] + C[j]
        c = (c - nn * c.dot(nn)).normalized()
        w = 1.0 / max(e.length_squared, 1e-8)
        A[i, i] += w
        A[j, j] += w
        A[i, j] -= w
        A[j, i] -= w
        for b, g in ((bu, e.dot(nn.cross(c))), (bv, e.dot(c))):
            b[i] -= w * g
            b[j] += w * g
    A += np.eye(n) * 1e-3 * A.max()  / 1e3
    u, v = np.linalg.solve(A, bu), np.linalg.solve(A, bv)
    # (Head hair is longer than a beard's: its strands stretched along.)
    return [(float(x) / TILE + 8.0, float(y) / (TILE * 2.4) + 8.0) for x, y in zip(u, v)]


# --- beards ---------------------------------------------------------------------------------------
def beard(name, style, layers):
    def dens_at(p, n):
        # (Facing out: not the nostrils' or the mouth's inner walls.)
        out = Vector((p[0], p[1] - AXIS_Y, 0)).normalized()
        return density(style, p, n) if n.dot(out) > -0.35 or p[2] < CHIN_Z + 0.015 else 0.0

    def place(p, n, d, h):
        l_ = length(style, p) * (0.35 + 0.65 * d)
        return Vector(p) + n * (0.0006 + l_ * 0.55 * h ** 0.75) + comb(p, n) * (l_ * 0.75 * h ** 1.5)

    def uv_at(p):
        lipm = ss(CORNER_Z, LIP_TOP, p.z) * (1 - ss(20, 34, ang(p)))
        u = math.atan2(p.x, -(p.y - AXIS_Y)) * 0.08 + math.tanh(p.x / 0.004) * 0.9 * (p.z - CORNER_Z) * lipm
        return (u / TILE + 4.0, (0.7 * p.y - p.z) / TILE + 40.0)

    grow(name, dens_at, place, layers, 0.8,
         lambda c: CHIN_Z - 0.03 < c.z < CORNER_Z + 0.1 and c.y < AXIS_Y + 0.03 and abs(c.x) < 0.1, uv_at=uv_at)


if SEX == "male":
    beard("beard_full", "full", 10)
    beard("beard_short", "short", 7)
    beard("beard_chin", "chin", 10)

# --- hair -----------------------------------------------------------------------------------------
TOP = V[:, 2].max()
UNIT = (TOP - NOSE[2]) / 0.159                      # (the measures below are for the man's head)
skull = V[(V[:, 2] > NOSE[2] + 0.03) & (np.abs(V[:, 0]) < 0.12)]
BACK_Y = skull[:, 1].max()
MID_Y = (skull[:, 1].min() + BACK_Y) / 2
NECK = rig.matrix_world @ rig.data.bones["Neck"].head_local
ears = [V[i] for i in inside if abs(V[i][0]) > 0.055 * min(1.0, UNIT)]
ke = KDTree(len(ears))
for k, q in enumerate(ears):
    ke.insert(Vector(q), k)
ke.balance()
print("HEAD top %.4f back %.4f mid %.4f neck %s, ears %s..%s" % (TOP, BACK_Y, MID_Y, tuple(NECK), np.min(np.abs(ears), 0), np.max(np.abs(ears), 0)))

# The hairline by the angle round the head (0 the face, 180 the nape), m above the nose's tip:
# the forehead, the temples a little higher, down in front of the ears, over them, the nape.
HAIRLINE = [(0, 0.102), (14, 0.103), (28, 0.107), (42, 0.103), (54, 0.086), (66, 0.068), (78, 0.052), (87, 0.036), (95, 0.034), (102, 0.048),
            (112, 0.053), (122, 0.044), (130, 0.008), (140, -0.030), (155, -0.044), (180, -0.047)]


def hair_density(p, n, nape=0.0, down=False):
    """0..1 on the scalp; nape: m lower at the back; down: on down the neck and the back (long)."""
    an = ang(p)
    line = curve(HAIRLINE, an)
    slope = (curve(HAIRLINE, an + 1) - curve(HAIRLINE, an - 1)) / (2 * math.radians(1) * 0.08)
    line = line * UNIT - nape * ss(125, 145, an)
    d = ss(-0.002, 0.007, (p[2] - NOSE[2] - line + 0.0022 * wobble(p, 0.013)) / math.sqrt(1 + slope * slope))
    if down and p[2] < NOSE[2] + 0.03:
        # Behind the ears, on down the neck, ending on the shoulders in uneven tips.
        side = ss(0.004, 0.018, p[1] - (0.030 if p[2] > NOSE[2] - 0.03 else NECK.y - 0.004))
        side *= 1 - ss(0.056, 0.082, abs(p[0]))
        end = NECK.z - LONG + 0.016 * wobble((p[0], 0, 0), 0.012)
        d = max(d, side * ss(-0.004, 0.030, p[2] - end) * (1 if n.y > -0.5 else 0))
    _, _, de = ke.find(Vector(p))
    return d * ss(0.0125, 0.019, de)


def lie(p, n, sides=0.8):
    """The way the hairs lie: from the forehead back over the crown and down the back of the head,
    at the sides back and down (`sides`: how steeply)."""
    f = ss(0.02, 0.085, MID_Y - p[1])
    b = ss(0.0, 0.08, p[1] - MID_Y)
    sd = ss(0.35, 0.9, abs(n.x))
    d = Vector((0.0, 1.0 - 0.6 * b, 1.1 * f * (1 - sd) - (sides * sd + 1.3 * b)))
    d -= n * d.dot(n)
    return d.normalized() if d.length > 1e-4 else Vector((0, 0, -1))


LONG = 0.10
top = lambda p: ss(NOSE[2] + 0.06, TOP - 0.02, p[2])                          # noqa: E731  (1 on top, 0 at the sides)
fore = lambda p: ss(0.02, 0.075, MID_Y - p[1])                               # noqa: E731  (toward the forehead)


def tuft(p, size, seed=0.0):
    return wobble((p[0] + seed, p[1], p[2]), size)


def hair(name, layers, thin, lift, slide=1.0, sides=0.8, nape=0.0, down=False, fall=False, limit=None, part=None, cell=0.0165, way_at=None):
    """lift(p): how far the hair stands off the head (m); slide: how far its tips lie on along the
    hairs (times lift); fall: at the front they lie forward onto the forehead, not back."""
    def dens_at(p, n):
        d = hair_density(p, n, nape, down)
        return limit(p, d) if limit else d

    def place(p, n, d, h):
        l_ = lift(p) * (0.25 + 0.75 * d)
        way = way_at(p, n) if way_at else lie(p, n, sides)
        if fall:
            way = way * (1 - 2 * ss(-0.02, 0.05, MID_Y - 0.01 - p[1]) * (1 - 0.8 * ss(0.5, 0.95, abs(n.x))))
        q = Vector(p) + n * (0.0006 + l_ * h ** 0.8) + way * (l_ * slide * h ** 1.5)
        if down:
            # It hangs from the back of the head, not in along the neck.
            c = Vector((0, NECK.y - 0.005, 0))
            o = Vector((p[0], p[1], 0)) - c
            w = 1 - ss(NOSE[2] - 0.045, NOSE[2] + 0.03, p[2])
            if o.length > 1e-5 and w > 0:
                an = math.atan2(o.x, max(o.y, 0.0))
                reach = 1 / math.sqrt((math.sin(an) / 0.076) ** 2 + (math.cos(an) / (BACK_Y - c.y - 0.006)) ** 2)
                q += o.normalized() * (max(0.0, reach - o.length) * w * h ** 0.6 * (0.3 + 0.7 * d))
            # Over the collar and the back of a shirt or a robe, most of its layers outside them.
            low = 1 - ss(NECK.z - 0.005, NECK.z + 0.055, p[2])
            q += Vector((0.25 * p[0] / 0.08, 0.95, 0.25)) * (0.034 * low * h ** 0.22)
        return q
    grow(name, dens_at, place, layers, thin, lambda c: c.z > (NECK.z - LONG - 0.05 if down else NOSE[2] - 0.09) and abs(c.x) < 0.13 and (c.z > NOSE[2] - 0.07 or c.y > NECK.y - 0.03),
         flow=(lambda p, n: way_at(p, n) * (1 if p[0] >= 0 else -1)) if way_at else (lambda p, n: lie(p, n, sides)), part=part, cell=cell)     # (parted: the line across, one way on both sides)


def bun(h):
    """A knot of hair at the back of the crown, in layers too."""
    c = Vector((0, BACK_Y + 0.006, TOP - 0.052))
    vs, ts, us = [], [], []
    nu, nv = 20, 10
    for j in range(nv + 1):
        for i in range(nu + 1):
            a_, b_ = 2 * math.pi * i / nu, math.pi * (j + 0.02) / (nv + 0.04)
            r = 0.024 + 0.006 * h + 0.0015 * math.sin(3 * a_ + 5 * b_)
            x, z, y = r * math.sin(b_) * math.cos(a_), r * math.sin(b_) * math.sin(a_), r * 0.85 * math.cos(b_)
            t = 0.55                                             # (its axis up and back)
            vs.append(c + Vector((x, y * math.cos(t) - z * math.sin(t), y * math.sin(t) + z * math.cos(t))))
            us.append((b_ * 0.028 / TILE + 2.0, 2.0 + (i / nu) * 1.0 + b_ * 0.35))
    for j in range(nv):
        for i in range(nu):
            q = j * (nu + 1) + i
            ts += [[q, q + nu + 1, q + 1], [q + 1, q + nu + 1, q + nu + 2]]
    return vs, ts, us


if SEX == "female":
    hair("hair", 10, 0.5, lambda p: 0.011 + 0.006 * top(p) + 0.0015 * tuft(p, 0.014), 0.8, down=True)
else:
    # The townsfolk's: short, a little untidy, over the forehead.
    hair("hair", 8, 0.65, lambda p: 0.007 + 0.007 * top(p) + 0.002 * tuft(p, 0.013), 1.0, sides=1.4, fall=True)
    hair("hair_crop", 6, 0.6, lambda p: 0.0035 + 0.0035 * top(p), 0.8, sides=1.4, fall=True)
    hair("hair_slick", 8, 0.35, lambda p: 0.006 + 0.003 * top(p), 1.0, sides=0.5)
    hair("hair_neat", 9, 0.55, lambda p: 0.006 + 0.010 * top(p) + 0.001 * tuft(p, 0.016), 1.0, sides=1.0)
    hair("hair_swept", 11, 0.55, lambda p: 0.006 + 0.012 * top(p) + 0.012 * top(p) * fore(p) + 0.002 * tuft(p, 0.014), 0.9, sides=0.6)
    hair("hair_messy", 11, 0.85, lambda p: 0.009 + 0.012 * top(p) + 0.007 * tuft(p, 0.009), 1.0, sides=1.2, fall=True)
    hair("hair_wild", 13, 0.75, lambda p: 0.014 + 0.012 * top(p) + 0.006 * tuft(p, 0.010), 1.1, sides=1.1, nape=0.022)
    hair("hair_long", 11, 0.5, lambda p: 0.009 + 0.006 * top(p) + 0.0015 * tuft(p, 0.014), 0.9, down=True)
    hair("hair_knot", 8, 0.35, lambda p: 0.006 + 0.003 * top(p), 0.8, sides=-0.1, part=bun)

    # The mohawk: a crest from the forehead to the nape, the sides shaved.
    def crest(p):
        return 1 - ss(0.013, 0.022, abs(p[0]) + 0.0015 * wobble(p, 0.01))
    hair("hair_mohawk", 14, 0.6, lambda p: 0.003 + crest(p) * (0.018 + 0.024 * top(p) + 0.004 * tuft(p, 0.008)), 0.75,
         limit=lambda p, d: d * crest(p), cell=0.012)

    # The shaman's: long, parted in the middle, flat on the head (a band or a feather headdress
    # goes round it) and drawn into two braids that hang from behind the ears down over the chest.
    skin_tree = BVHTree.FromPolygons([Vector(v) for v in V], [tuple(p.vertices) for p in me.polygons])

    def braid_line(sg):
        """The braid's middle, from behind the ear down: in front of the shoulder, off the chest."""
        pts = []
        for k in range(61):
            t = k / 60
            z = NOSE[2] - 0.004 - 0.330 * t
            x = 0.074 + 0.022 * ss(0, 0.45, t) - 0.006 * ss(0.5, 1, t)
            y = 0.034 - 0.10 * ss(0.05, 0.42, t)
            hit = skin_tree.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))[0]
            if hit is not None and z < NOSE[2] - 0.085:
                y = min(y, hit.y - 0.036)                    # (room for a vest or mail)
            pts.append([sg * x, y, z])
        a_ = np.array(pts)
        for _ in range(14):
            a_[1:-1] = (a_[:-2] + 2 * a_[1:-1] + a_[2:]) / 4
        return a_

    def hang(z):
        """A braid's weights at height z: it starts on the head and lies on the chest."""
        up = ss(NOSE[2] - 0.13, NOSE[2] - 0.03, z)
        neck = (1 - up) * ss(NOSE[2] - 0.20, NOSE[2] - 0.11, z)
        return {"Head": up, "Neck": neck, "UpperChest": 1 - up - neck}

    def sweep(line, radius, around, off=lambda t: (0.0, 0.0)):
        """A tube along line, moved off(t) (sideways, forward) from it."""
        vs, ts, us = [], [], []
        m = len(line)
        dl_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        for k in range(m):
            d = Vector(line[min(k + 1, m - 1)] - line[max(k - 1, 0)]).normalized()
            f = Vector((0, -1, 0))
            f = (f - d * f.dot(d)).normalized()
            sd = d.cross(f)
            ox, oy = off(k / (m - 1))
            c = Vector(line[k]) + sd * ox + f * oy
            for j in range(around + 1):
                a_ = 2 * math.pi * j / around
                r = radius(k / (m - 1))
                vs.append(c + (sd * math.cos(a_) + f * math.sin(a_)) * r)
                us.append((j / around * 0.9 + 2.0, dl_[k] / (TILE * 2.4) + 2.0))
        for k in range(m - 1):
            for j in range(around):
                q = k * (around + 1) + j
                ts += [[q, q + 1, q + around + 1], [q + 1, q + around + 2, q + around + 1]]
        return vs, ts, us

    TIE = 0.90                                               # where the braid is bound, the tuft below

    def braids(h):
        vs, ts, us, ws = [], [], [], []
        for sg in (1, -1):
            line = braid_line(sg)
            for s_ in range(3):
                ph = 2 * math.pi * s_ / 3

                def off(t, ph=ph):
                    w = 0.0098 * ss(0.0, 0.07, t) * (1 - 0.25 * t) * (1 - ss(TIE - 0.05, TIE, t) * 0.75)
                    q = t * 2 * math.pi * 5.0 + ph
                    return (w * math.sin(q), 0.62 * w * math.sin(2 * q))
                rad = lambda t: (0.0098 * (1 - 0.22 * t) * (1 - 0.38 * math.exp(-((t - TIE) / 0.02) ** 2)) * (1 - 0.65 * ss(0.94, 1.0, t))     # noqa: E731
                                 + 0.0022 * h)
                v_, t_, u_ = sweep(line, rad, 7, off)
                o = len(vs)
                vs += v_
                us += u_
                ws += [hang(q.z) for q in v_]
                if h in (0.0, 1.0) or abs(h - 0.5) < 0.09:   # (three layers are enough on a braid)
                    ts += [[i + o for i in q] for q in t_]
        return vs, ts, us, ws

    def parted(p, n):
        """From the parting down over the ear to where the braid begins."""
        sg = 1 if p[0] >= 0 else -1
        side = Vector((sg * 0.080, 0.036, NOSE[2] - 0.012)) - Vector(p)
        d = side.normalized() + Vector((sg * 1.2, 0, 0)) * ss(0.045, 0.0, abs(p[0]))
        d -= n * d.dot(n)
        return d.normalized() if d.length > 1e-4 else Vector((0, 0, -1))

    def part_line(p, d):
        return d * (1 - 0.92 * math.exp(-(p[0] / 0.0028) ** 2) * ss(NOSE[2] + 0.02, NOSE[2] + 0.09, p[2]))
    hair("hair_braids", 7, 0.35, lambda p: 0.0062 * (1 - 0.6 * math.exp(-(p[0] / 0.007) ** 2)), 0.7,
         limit=part_line, part=braids, cell=0.0125, way_at=parted)

    def ties():
        """Red cloth wound round the braids' ends: a part of its own (its colour), hidden with the hair."""
        vs, ts, ws = [], [], []
        for sg in (1, -1):
            line = braid_line(sg)
            k0 = int(60 * (TIE - 0.055))
            v_, t_, _ = sweep(line[k0:int(60 * (TIE + 0.03)) + 1], lambda t: 0.0142 + 0.0012 * abs(math.sin(t * math.pi * 4)), 12)
            o = len(vs)
            vs += v_
            ts += [[i + o for i in q] for q in t_]
            ws += [hang(q.z) for q in v_]
        return vs, ts, ws
    if not ONLY or "hair_ties" in ONLY:
        vs, ts, ws = ties()
        m3 = bpy.data.meshes.new("hair_ties")
        m3.from_pydata([body.matrix_world.inverted() @ v for v in vs], [], ts)
        uv = m3.uv_layers.new(name="UVMap")
        for lp in m3.loops:
            q = vs[lp.vertex_index]
            uv.data[lp.index].uv = (q.x * 3, q.z * 3)
        at = m3.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for c in at.data:
            c.color = (1, 1, 0.5, 0.5)
        m3.color_attributes.active_color = at
        for poly in m3.polygons:
            poly.use_smooth = True
        m3.materials.append(bpy.data.materials.new("hair_ties"))
        ob = body.copy()
        ob.data = m3
        ob.name = "hair_ties"
        bpy.context.scene.collection.objects.link(ob)
        ob.vertex_groups.clear()
        for vg in body.vertex_groups:
            ob.vertex_groups.new(name=vg.name)
        for i, w in enumerate(ws):
            for g, x in w.items():
                if x > 1e-4:
                    ob.vertex_groups[g].add([i], x, "REPLACE")
        common.export_glb([rig, ob], OUT / "hair_ties.glb", animations=False)
        print("HAIR hair_ties", len(vs), "verts")
