"""Rigs and animates a prepared creature (tools/pipeline/creature.py output, static mesh):
finds legs, body, head and tail from the geometry, builds a skeleton, skins the mesh with
distance-based weights (smoothed over the surface) and keys the clips the game plays:
idle, walk, run (loops), attack, hit, death, death2 (one-shots).

blender -b --python tools/pipeline/creature_rig.py -- <in.glb> <out.glb> <family> [key=value ...]

family: quad  (four legs: wolf, boar, bear)     style=bite|swipe|gore|peck|dragon|gryphon, lie=side (dies onto
              its side instead of the belly)
        bug   (many legs radiating from a body: spider, crab, scorpion, scarab)
              limbs=N (legs + claws + tail: how many limbs to find), claws=N (the N biggest
              front limbs are claws), tail=1 (a raised back limb)
        snake (coiled body with a raised neck: the sand snake)
        serpent (stretched out, head to tail: the cobra; the clips coil it up)
        biped (two legs and two arms, standing: the imps)
quad weights: wings=1 (with core: the wings rigid on the chest), limb_r=share (the leg bones
              only that near the leg), soft=share (a bone's region fading out over that much of
              the length, not ending at a hard line), neck2=1 / neck3=1 (the neck in two or
              three bones)
lunge=share: how far the wolves leap at a bite (1).
paws=1: the forepaws on bones of their own, turned at the wrist (the bear's swipe).
hock=1: hind legs with a knee and a hock, walk and run made from the paws' paths (the wolves).
winged ones (style=gryphon|dragon with hock=1: their clips are made in winged.py): tail4=1 (a tail
of four bones), teeth=0 (a beak: no mouth made), wing_root|wing_mid|wing_tip=x,y,z (the left wing's
joints, m, read off the model), wing_z|wing_y|wing_x (what of the mesh is wing: above that share of
the height, behind and beside that share of the length), fore_top|fore_mid, hind_top|hind_mid|
hind_hock=x,y,z (the left legs' joints; with fore_mid the elbow bends back).
straighten=1: a head and tail modelled turned to one side set straight first (the wolf).
options: turn=deg (rotate first: the crab's claws pointed sideways), preview=<dir> (strips of
every clip), blend=<path> (save the .blend).
Writes <out>.json beside the glb: the walk and run speeds (m/s at playback rate 1).
Conventions as everywhere: Blender Z up, front -Y, left +X; a rotation about +X pitches the
front down (and swings a hanging leg backward).
"""

import heapq
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402

import common  # noqa: E402

FPS = 24
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)

a = common.args()
SRC, DST, FAMILY = a[0], a[1], a[2]
OPT = dict(s.split("=", 1) for s in a[3:] if "=" in s)

common.reset()
bpy.context.scene.render.fps = FPS
mesh_obj = common.import_glb(SRC, "Creature")
if float(OPT.get("turn", 0)):
    mesh_obj.data.transform(Matrix.Rotation(math.radians(float(OPT["turn"])), 4, "Z"))
    mesh_obj.data.update()
CO = np.array([v.co[:] for v in mesh_obj.data.vertices])
if CO[:, 2].min() < -1e-3:
    # Centred on its origin (the pig): stood on the ground, where the game puts the origin.
    mesh_obj.data.transform(Matrix.Translation((0, 0, -CO[:, 2].min())))
    mesh_obj.data.update()
    CO = np.array([v.co[:] for v in mesh_obj.data.vertices])
LO, HI = CO.min(axis=0), CO.max(axis=0)
H = HI[2]
BODY_H = H            # (winged quads: the back's height, not the wings': quad)
LEN = HI[1] - LO[1]
WID = HI[0] - LO[0]

# --- welded surface graph (glTF splits vertices at UV seams) ---------------------------------
_keys = np.round(CO / 1e-4).astype(np.int64)
_, WELD, _inv_counts = np.unique(_keys, axis=0, return_inverse=True, return_counts=True)
WELD = WELD.ravel()
NW = WELD.max() + 1
WCO = np.zeros((NW, 3))
WCO[WELD] = CO
_e = np.array([e.vertices[:] for e in mesh_obj.data.edges])
E0, E1 = WELD[_e[:, 0]], WELD[_e[:, 1]]
_m = E0 != E1
E0, E1 = E0[_m], E1[_m]
ADJ = [[] for _ in range(NW)]
for i, j in zip(E0, E1):
    ADJ[i].append(j)
    ADJ[j].append(i)


def components(mask):
    """Connected components of the welded vertices where mask is True."""
    comp = -np.ones(NW, int)
    out = []
    for s in np.nonzero(mask)[0]:
        if comp[s] >= 0:
            continue
        stack, members = [s], []
        comp[s] = len(out)
        while stack:
            v = stack.pop()
            members.append(v)
            for n in ADJ[v]:
                if mask[n] and comp[n] < 0:
                    comp[n] = len(out)
                    stack.append(n)
        out.append(np.array(members))
    return out


def geodesic(members, sources):
    """Dijkstra distances inside `members` from the `sources` (welded ids)."""
    inside = np.zeros(NW, bool)
    inside[members] = True
    dist = np.full(NW, np.inf)
    heap = []
    for s in sources:
        dist[s] = 0.0
        heap.append((0.0, s))
    heapq.heapify(heap)
    while heap:
        d, v = heapq.heappop(heap)
        if d > dist[v]:
            continue
        for n in ADJ[v]:
            if inside[n]:
                nd = d + np.linalg.norm(WCO[n] - WCO[v])
                if nd < dist[n]:
                    dist[n] = nd
                    heapq.heappush(heap, (nd, n))
    return dist[members]


# --- straighten=1: a quad modelled looking to one side ---------------------------------------

def smoothstep(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def turned(P, pivot, axis, ang):
    """P turned about the axis (0 X, 1 Y, 2 Z) through pivot by a per-point angle (radians)."""
    i, j = (axis + 1) % 3, (axis + 2) % 3
    c, s = np.cos(ang), np.sin(ang)
    out, q = P.copy(), P - pivot
    out[:, i] = pivot[i] + c * q[:, i] - s * q[:, j]
    out[:, j] = pivot[j] + s * q[:, i] + c * q[:, j]
    return out


TAIL = None          # welded vertices of the tail, where straighten() told it from the leg
# The wolf's tail lies against its left hind leg, grown together with it here and there. Between
# them, by height: a point (x, y) on the dividing line and its slope (0: straight across).
TAIL_CUT = np.array([[0.17, 0.200, 0.600, 1.7], [0.25, 0.200, 0.580, 1.7], [0.30, 0.162, 0.560, 1.7],
                     [0.35, 0.160, 0.517, 0.0], [0.40, 0.160, 0.490, 0.0], [0.45, 0.160, 0.476, 0.0],
                     [0.50, 0.160, 0.474, 0.0], [0.55, 0.160, 0.470, 0.0], [0.60, 0.160, 0.475, 0.0],
                     [0.65, 0.160, 0.484, 0.0], [0.70, 0.160, 0.486, 0.0],
                     [0.77, 0.160, 0.480, 0.0], [0.83, 0.160, 0.460, 0.0]])


# It begins high on the rump (0.8 m) and hangs down behind it as a tube of its own, joined to it by
# thin webs only. (Bent where it comes clear of the rump, at 0.6 m, its upper part stayed stuck
# to the body as a cord and only the lower part wagged.)
TAIL_ROOT = (0.73, 0.82)         # height in the model as made: all tail below, all rump above
TAIL_Z = None                    # each tail vertex's height in the model as made (99: not tail)
TAIL_UP = (60.0, 28.0)          # degrees it is raised at the root and again halfway


def straighten():
    """The generated wolf looks to its left and its tail hangs to the left, in every clip. The
    head is turned back until it is its own mirror image (yaw and roll, the turn spread along
    the neck), then set on the body's middle; the tail swung in behind the body from its root."""
    global CO, WCO, LO, HI, H, LEN, WID, TAIL, TAIL_Z, E0, E1, WELD, NW
    from mathutils.kdtree import KDTree
    P = WCO.copy()
    y0, L, top = LO[1], LEN, H
    torso = P[(np.abs(P[:, 1] - (y0 + 0.55 * L)) < 0.12 * L) & (P[:, 2] > 0.4 * top)]
    cx = 0.5 * (torso[:, 0].min() + torso[:, 0].max())
    # How far along the neck (shoulders to head, forward and up): 0 at its root, 1 at the head.
    root = np.array([cx, y0 + 0.36 * L, 0.60 * top])
    d = np.array([0.0, -0.79, 0.61])
    along = (P - root) @ d
    front = P[:, 1] < y0 + 0.45 * L
    w = np.where(front, smoothstep(along, 0.08 * L, 0.25 * L), 0.0)
    head = P[w > 0.98]
    pivot = np.array([cx, y0 + 0.20 * L, 0.78 * top])

    def lopsided(yaw, roll):
        q = turned(turned(head, pivot, 2, np.full(len(head), yaw)), pivot, 1, np.full(len(head), roll))
        best = (1e9, 0.0)
        tree = KDTree(len(q))
        for i, v in enumerate(q):
            tree.insert(v, i)
        tree.balance()
        mid = 0.5 * (np.quantile(q[:, 0], 0.02) + np.quantile(q[:, 0], 0.98))
        for m in mid + np.linspace(-0.03, 0.03, 7) * L:
            err = np.mean([min(tree.find((2 * m - v[0], v[1], v[2]))[2], 0.05 * L) for v in q[::3]])
            best = min(best, (err, m))
        return best
    yaw = roll = 0.0
    for step, n in ((8.0, 6), (2.0, 4), (0.5, 4)):
        y_c, r_c = yaw, roll
        tries = [(lopsided(math.radians(y_c + i * step), math.radians(r_c)), y_c + i * step) for i in range(-n, n + 1)]
        yaw = min(tries)[1]
        k = min(step, 2.0)
        tries = [(lopsided(math.radians(yaw), math.radians(r_c + i * k)), r_c + i * k) for i in range(-n, n + 1)]
        roll = min(tries)[1]
    err, mid = lopsided(math.radians(yaw), math.radians(roll))
    print(f"QUAD straighten head: yaw {yaw:.1f} roll {roll:.1f} aside {cx - mid:.3f} "
          f"asymmetry {lopsided(0, 0)[0]:.4f} -> {err:.4f}")
    P = turned(turned(P, pivot, 2, math.radians(yaw) * w), pivot, 1, math.radians(roll) * w)
    P[:, 0] += (cx - mid) * w
    # The tail, behind the cut (TAIL_CUT): it hangs straight to its root and leans from there on.
    z = P[:, 2]
    x0, yc, slope = (np.interp(z, TAIL_CUT[:, 0], TAIL_CUT[:, k]) for k in (1, 2, 3))
    TAIL = (z > TAIL_CUT[0, 0]) & (z < TAIL_CUT[-1, 0]) & ((P[:, 1] - yc) + slope * (P[:, 0] - x0) > 0)
    # From the hocks' height up the haunches stand out on both sides as far back as the tail's near
    # side: the dividing line rises beside it (a V round the tail, its middle by height).
    xc = np.interp(z, [0.53, 0.56, 0.59, 0.62, 0.65, 0.68, 0.77], [0.06, 0.045, 0.035, 0.012, 0.003, -0.005, -0.018])
    half = np.interp(z, [0.52, 0.56, 0.59, 0.65], [0.085, 0.06, 0.045, 0.045])
    off = np.abs(P[:, 0] - xc)
    TAIL &= (z < 0.52) | (P[:, 1] - yc > 1.6 * np.maximum(off - half, 0.0)) & (off < half + 0.045)
    TAIL_Z = np.where(TAIL, z, 99.0)
    wt = np.where(TAIL, 1.0 - smoothstep(z, 0.56, 0.66), 0.0)
    base = np.array([0.0, 0.53, 0.62])          # (its root, in the middle between the hips)
    tip = P[TAIL & (z < 0.32)].mean(axis=0) - base
    lean = math.atan2(tip[0], -tip[2])
    P = turned(P, base, 1, lean * wt)
    # Carried high, as the leader of a pack does: out from the root and on up along its length.
    low_len = np.ptp(P[:, 1])                   # (the length everything is measured by: not the tail's)
    up1, up2 = math.radians(TAIL_UP[0]), math.radians(TAIL_UP[1])
    mid_ = TAIL & (np.abs(z - 0.50) < 0.03)
    root_ = np.array([0.0, 0.515, 0.775])
    joint_ = P[mid_].mean(axis=0)[None, :]
    P = turned(P, root_, 0, np.where(TAIL, up1 * (1.0 - smoothstep(z, *TAIL_ROOT)), 0.0))
    P = turned(P, turned(joint_, root_, 0, up1)[0], 0, np.where(TAIL, up2 * (1.0 - smoothstep(z, 0.36, 0.64)), 0.0))
    # The webs that joined it to the hind leg go: they would be drawn out into sheets.
    lone = TAIL & (WCO[:, 2] < 0.775)
    other = ~TAIL & (WCO[:, 2] < 0.775)
    webs = []
    for poly in mesh_obj.data.polygons:
        v = WELD[list(poly.vertices)]
        if lone[v].any() and other[v].any():
            webs.append(poly.index)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[k] for k in webs], context="FACES_ONLY")
    cut = (lone[E0] & other[E1]) | (lone[E1] & other[E0])
    for a_, b_ in zip(E0[cut], E1[cut]):
        ADJ[a_] = [n for n in ADJ[a_] if n != b_]
        ADJ[b_] = [n for n in ADJ[b_] if n != a_]
    E0, E1 = E0[~cut], E1[~cut]
    # The holes they leave on both sides closed: every open edge there gets a triangle to the
    # middle of the hole at its height (one point per CAP of height, so a long slit isn't
    # spanned by one fan). Open: used by one face only, counted on the welded surface.
    CAP = 0.035
    uses = {}
    for f in bm.faces:
        for lp in f.loops:
            va, vb = lp.vert, lp.link_loop_next.vert
            uses.setdefault(frozenset((WELD[va.index], WELD[vb.index])), []).append((va, vb, f))
    old = {frozenset((WELD[x], WELD[y])) for k in webs
           for x, y in mesh_obj.data.polygons[k].edge_keys}
    rims = {}
    for e in old:
        if len(uses.get(e, [])) == 1:
            va, vb, f = uses[e][0]
            wa, wb = WELD[va.index], WELD[vb.index]
            zm = 0.5 * (WCO[wa, 2] + WCO[wb, 2])
            rims.setdefault((bool(TAIL[wa]), int(zm / CAP)), []).append((va, vb, f, wa, wb))
    uv = bm.loops.layers.uv.active
    nw, nv, more, n_caps = NW, len(bm.verts), [], 0
    new_p, new_weld, new_tail, new_tail_z = [], [], [], []
    for (is_tail, _), rim in rims.items():
        if len(rim) < 3:
            continue
        c = np.mean([P[wa] + P[wb] for *_, wa, wb in rim], axis=0) / 2
        vc = bm.verts.new(c)
        new_p.append(c)
        new_weld.append(nw)
        new_tail.append(is_tail)
        new_tail_z.append(np.mean([WCO[wa, 2] + WCO[wb, 2] for *_, wa, wb in rim]) / 2 if is_tail else 99.0)
        ADJ.append([])
        for va, vb, f, wa, wb in rim:
            try:
                g = bm.faces.new((vb, va, vc))
            except ValueError:
                continue
            n_caps += 1
            g.smooth, g.material_index = True, f.material_index
            uva = next(lp[uv].uv.copy() for lp in f.loops if lp.vert == va)
            uvb = next(lp[uv].uv.copy() for lp in f.loops if lp.vert == vb)
            g.loops[0][uv].uv, g.loops[1][uv].uv, g.loops[2][uv].uv = uvb, uva, (uva + uvb) / 2
            for q in (wa, wb):
                if q not in ADJ[nw]:
                    ADJ[nw].append(q)
                    ADJ[q].append(nw)
                    more.append((q, nw))
        nw += 1
    bm.verts.index_update()
    bm.to_mesh(mesh_obj.data)
    bm.free()
    P = np.vstack([P, new_p])
    WELD = np.concatenate([WELD, np.array(new_weld, int)])
    TAIL = np.concatenate([TAIL, np.array(new_tail, bool)])
    TAIL_Z = np.concatenate([TAIL_Z, np.array(new_tail_z)])
    NW = nw
    more = np.array(more)
    E0, E1 = np.concatenate([E0, more[:, 0]]), np.concatenate([E1, more[:, 1]])
    print(f"QUAD straighten tail: lean {math.degrees(lean):.1f} deg, {int(TAIL.sum())} vertices, {len(webs)} web faces cut, {n_caps} to close the holes")
    # The spine onto the middle (it curved from the right at the chest to the left at the hips),
    # and the feet evenly under it: from behind the wolf stood leaning to its right.
    def middle(y):
        ring = P[(np.abs(P[:, 1] - y) < 0.03 * L) & (P[:, 2] > 0.5 * top) & (np.arange(len(P)) < len(TAIL)) & ~TAIL]
        return 0.5 * (ring[:, 0].min() + ring[:, 0].max())
    ys = y0 + np.linspace(0.2, 0.9, 15) * L
    mids = np.array([middle(y) for y in ys])
    mids = np.convolve(np.pad(mids, 2, mode="edge"), np.ones(5) / 5, "valid")
    P[:, 0] -= np.interp(P[:, 1], ys, mids)
    ground = (P[:, 2] < 0.05 * top) & ~TAIL
    half_y = y0 + 0.45 * L
    for front_ in (True, False):
        g_ = ground & ((P[:, 1] < half_y) == front_)
        split = 0.5 * (P[g_, 0].min() + P[g_, 0].max())
        for side in (1, -1):
            f_ = g_ & ((P[:, 0] - split) * side > 0)
            by = side * 0.105 * L - P[f_, 0].mean()
            # (the dividing line goes over from between the feet to the body's middle, going up)
            up_ = np.clip(P[:, 2] / (0.42 * top), 0, 1)
            leg_ = ~TAIL & ((P[:, 1] < half_y) == front_) & ((P[:, 0] - split * (1 - up_)) * side > 0)
            P[:, 0] += np.where(leg_, by * (1 - smoothstep(P[:, 2], 0.04 * top, 0.42 * top)), 0.0)
            print(f"QUAD straighten foot {'F' if front_ else 'H'}{'L' if side > 0 else 'R'}: {by:+.3f} m")
    print(f"QUAD straighten spine: {np.round(mids, 3).tolist()}")
    WCO = P
    CO = P[WELD]
    mesh_obj.data.vertices.foreach_set("co", CO.ravel())
    mesh_obj.data.update()
    LO, HI = CO.min(axis=0), CO.max(axis=0)
    H, LEN, WID = HI[2], low_len, HI[0] - LO[0]


if OPT.get("straighten") == "1":
    straighten()


# --- skeleton and skin -----------------------------------------------------------------------

def build_armature(bones):
    """bones: [(name, head, tail, parent)] in order (parents first)."""
    arm = bpy.data.armatures.new("Skeleton")
    obj = bpy.data.objects.new("Skeleton", arm)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    for name, h, t, parent in bones:
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail = Vector(h), Vector(t)
        if (eb.tail - eb.head).length < 1e-3:
            eb.tail = eb.head + Vector((0, 0, 0.03))
        d = (eb.tail - eb.head).normalized()
        eb.align_roll(Vector((0, -1, 0)) if abs(d.y) < 0.7 else Vector((0, 0, 1)))
        if parent:
            eb.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def seg_dist(P, h, t):
    h, t = np.asarray(h), np.asarray(t)
    ab = t - h
    s = np.clip(((P - h) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(P - (h + s[:, None] * ab), axis=1)


def skin(rig, bones, allowed, smooth=4, power=4.0, solid=None, soft_bones=None, chain=None):
    """Weights per welded vertex from the distance to each bone segment (only bones the vertex
    is allowed on), the 3 strongest kept, smoothed over the surface, then written as vertex
    groups with an Armature modifier."""
    names = [b[0] for b in bones]
    D = np.stack([seg_dist(WCO, b[1], b[2]) for b in bones], axis=1)
    A = np.stack([allowed.get(n, np.ones(NW, bool)) for n in names], axis=1)
    fade = None
    if soft_bones:
        # (these bones alone fade out over soft_bones[name] meters past their region)
        fade = A.astype(float)
        for bi, n in enumerate(names):
            if n in soft_bones and A[:, bi].any():
                d = geodesic(np.arange(NW), np.nonzero(A[:, bi])[0])
                fade[:, bi] = np.clip(1.0 - d / soft_bones[n], 0.0, 1.0)
        A = fade > 0.0
    if "soft" in OPT:
        # soft=<share of the length>: a bone's region fades out over that far across the surface
        # instead of ending at a hard line (a bone at half weight on one vertex and none on the
        # next tore the mesh there whenever it turned).
        band = float(OPT["soft"]) * LEN
        fade = A.astype(float)
        everyone = np.arange(NW)
        for bi in range(len(names)):
            inside = A[:, bi]
            if inside.all() or not inside.any():
                continue
            d = geodesic(everyone, np.nonzero(inside)[0])
            fade[:, bi] = np.clip(1.0 - d / band, 0.0, 1.0)
        if solid is not None:
            # solid: (mask, bones): a part riding those bones alone (the wings); the other
            # bones fade out before they reach it, not into it.
            mask, owners = solid
            d = geodesic(everyone, np.nonzero(mask)[0])
            near = np.clip(d / band, 0.0, 1.0)
            for bi, n in enumerate(names):
                if n not in owners:
                    fade[:, bi] *= near
        A = fade > 0.0
    W = np.where(A, 1.0 / (D + 0.01 * LEN) ** power, 0.0)
    if fade is not None:
        W *= fade
    for _ in range(smooth):
        S = np.zeros_like(W)
        deg = np.zeros(NW)
        np.add.at(S, E0, W[E1])
        np.add.at(S, E1, W[E0])
        np.add.at(deg, E0, 1)
        np.add.at(deg, E1, 1)
        W = 0.5 * W + 0.5 * S / np.maximum(deg, 1)[:, None]
        W = np.where(A, W, 0.0)
        W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-12)
    if chain is not None:
        # The tail: `ramp` of each vertex goes to Tail1.., shared along its length.
        ramp, along = chain
        W *= (1.0 - ramp)[:, None]
        for i, share in enumerate(along):
            W[:, names.index(f"Tail{i + 1}")] = ramp * share
    order = np.argsort(-W, axis=1)
    W[np.arange(NW)[:, None], order[:, 3:]] = 0.0
    W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-12)
    groups = {n: mesh_obj.vertex_groups.new(name=n) for n in names}
    Wv = W[WELD]
    for bi, n in enumerate(names):
        col = Wv[:, bi]
        for vi in np.nonzero(col > 0.002)[0]:
            groups[n].add([int(vi)], float(col[vi]), "REPLACE")
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    mesh_obj.parent = rig
    return W


# --- posing ----------------------------------------------------------------------------------

def rot(rig, bone, axis, deg):
    """Local quaternion turning `bone` by deg about an axis given in armature space (rest)."""
    b = rig.data.bones[bone]
    ax = (b.matrix_local.to_3x3().inverted() @ Vector(axis)).normalized()
    return Quaternion(ax, math.radians(deg))


def set_pose(rig, pose, loc=(0, 0, 0)):
    """pose: {bone: [(axis, deg), ...]} (others at rest); loc moves the root bone (armature
    space, meters)."""
    if "Tail3" in rig.pose.bones and "Tail1" in pose and "Tail3" not in pose:
        # A pose for two tail bones on the wolf's four: the same bend, spread along it.
        t1, t2 = pose["Tail1"], pose.get("Tail2", [])
        part = lambda l, k: [(ax, k * d) for ax, d in l]
        pose = {**pose, "Tail1": part(t1, 0.8), "Tail2": part(t1, 0.4) + part(t2, 0.3),
                "Tail3": part(t2, 0.4), "Tail4": part(t2, 0.4)}
    mouth = float(pose["_mouth"][-1][1]) if pose.get("_mouth") else MOUTH_SHUT
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        q = Quaternion()
        for axis, deg in pose.get(pb.name, []):
            q = rot(rig, pb.name, axis, deg) @ q
        pb.rotation_quaternion = q
        pb.location = (0, 0, 0)
        if pb.name.startswith("Mouth"):
            pb.scale = (mouth, mouth, mouth)
    root = rig.pose.bones[ROOT]
    root.location = rig.data.bones[ROOT].matrix_local.to_3x3().inverted() @ Vector(loc)
    bpy.context.view_layer.update()


MOUTH_SHUT = 0.01     # the mouth's inside, shrunk into the head while the jaws are closed


def key(rig, frame):
    for pb in rig.pose.bones:
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if pb.name.startswith("Mouth"):
            pb.keyframe_insert("scale", frame=frame)
    rig.pose.bones[ROOT].keyframe_insert("location", frame=frame)


SKIN = None          # (welded weights, bone names): the quads' skin, for lbs()
WING_MASKS = {}      # mesh vertices carried mostly by each wing bone (the dragon's death lays them down)
GROUND_MASK = None   # vertices that rest on the ground when lying (quads: the torso, not the legs)


def mesh_min_z():
    if SKIN is not None:
        # (the quads: skinned here, the mesh's own modifier off: hide_mesh)
        idx = np.arange(NW) if GROUND_MASK is None else np.unique(WELD[GROUND_MASK])
        return float(lbs(bpy.data.objects["Skeleton"], idx)[:, 2].min())
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh_obj.evaluated_get(dg)
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    z = co[2::3]
    if GROUND_MASK is not None:
        z = z[GROUND_MASK]
    ev.to_mesh_clear()
    return float(z.min())


def tails_min_z(rig, bones):
    return min(min(rig.pose.bones[b].tail.z, rig.pose.bones[b].head.z) for b in bones)


def new_action(rig, name):
    rig.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    return act


def clip(rig, name, keys, ground="feet"):
    """keys: [(frame, pose, loc)]. ground "feet": the lowest foot bone end stays where it was
    at rest (legs swinging or bending lower or raise the body); "body": the deformed mesh's
    lowest point goes to the ground (lying); None: loc as given."""
    new_action(rig, name)
    for f, pose, loc in keys:
        loc = Vector(loc)
        set_pose(rig, pose, loc)
        if ground == "feet":
            loc.z -= tails_min_z(rig, FEET) - FEET_Z
        elif ground == "body":
            loc.z -= mesh_min_z() - 0.005
        set_pose(rig, pose, loc)
        key(rig, f)


def grounded(rig, pose, loc):
    """loc with its height changed so the posed mesh's lowest point touches the ground."""
    loc = Vector(loc)
    set_pose(rig, pose, loc)
    loc.z -= mesh_min_z() - 0.005
    return tuple(loc)


def search(rig, pose, loc, bone, axis, lo, hi, measure, target, step=2.0, also=()):
    """The angle (deg) about `axis` for `bone` (added to the pose) that brings measure() closest
    to target; `also`: more bones turned by the same angle (a bend shared along a long neck)."""
    best, best_err = 0.0, 1e9
    deg = lo
    while deg <= hi:
        p = {k: list(v) for k, v in pose.items()}
        for b_ in (bone, *also):
            p.setdefault(b_, []).append((axis, deg))
        set_pose(rig, p, loc)
        err = abs(measure() - target)
        if err < best_err:
            best, best_err = deg, err
        deg += step
    return best


def merge(*poses):
    out = {}
    for p in poses:
        for k, v in p.items():
            out.setdefault(k, []).extend(v)
    return out


# ============================================================================================
# Four-legged animals
# ============================================================================================

MOUTH_OBJS = []      # extra meshes skinned to the rig (the mouth inside), exported with it


def build_mouth(rig, hinge, tip, mouth_z, snout_h):
    """The inside of a biter's mouth (generated heads are closed shells): a dark red palate on the
    head bone and a floor on the jaw bone, and a row of pale teeth along each side of both jaws,
    the canines at the front longest. Closed, it all sits inside the head; the jaw opening
    shows it. Built along the snout's own width at the mouth line."""
    # Along the head's own axis (hinge to snout tip, level): a generated head is often turned a
    # little, and a mouth laid along the world's forward axis stuck out past the nose.
    fwd = np.array([tip[0] - hinge[0], tip[1] - hinge[1], 0.0])
    reach = float(np.linalg.norm(fwd))
    fwd /= max(reach, 1e-6)
    lat = np.array([-fwd[1], fwd[0], 0.0])
    rel = WCO - np.array([hinge[0], hinge[1], 0.0])
    along, side = rel @ fwd, rel @ lat
    ts = np.linspace(0.88, 0.1, 9)                       # from behind the tip back toward the hinge
    half = []
    for t in ts:
        # The snout's width there, just above the mouth line (below it hangs the ruff of fur
        # under a wolf's head), the inner 90%, a little inside the cheeks.
        m = (np.abs(along - t * reach) < 0.01 * LEN) & (WCO[:, 2] > mouth_z) & (WCO[:, 2] < mouth_z + 0.4 * snout_h) \
            & (np.abs(side) < 0.12 * LEN)
        w = float(np.quantile(np.abs(side[m]), 0.9)) if m.sum() > 3 else 0.3 * snout_h
        half.append(0.55 * min(w, 0.05 * LEN))             # (well inside the lips: closed, they hide the teeth)
    half = np.maximum.accumulate(np.array(half))        # (widening toward the back)
    pts = [np.array([hinge[0], hinge[1], 0.0]) + fwd * t * reach for t in ts]
    verts, faces, cols, grp, fmat = [], [], [], [], []
    RED, TOOTH = (0.32, 0.05, 0.05, 1.0), (0.92, 0.88, 0.76, 1.0)

    def quad_strip(z, g):
        base = len(verts)
        for c0, w in zip(pts, half):
            for sx in (-1, 1):
                q = c0 + lat * sx * w
                verts.append((q[0], q[1], z))
                cols.append(RED)
                grp.append(g)
        for i in range(len(pts) - 1):
            a = base + 2 * i
            faces.append((a, a + 1, a + 3, a + 2))
            fmat.append(0)
    # The rows set back from the mouth line (the upper one higher, the lower one lower), so a
    # closed mouth keeps them inside: at rest they stood out along the lips.
    gap = 0.2 * snout_h
    quad_strip(mouth_z + gap, "MouthUp")
    quad_strip(mouth_z - gap, "MouthLow")
    tl = 0.15 * snout_h                                    # (teeth sized by the muzzle; closed, their tips stay above the lips)
    for i, (c0, w) in enumerate(zip(pts, half)):
        if i == len(pts) - 1:
            break
        long_ = tl * (1.3 if i == 1 else 1.0)
        r = 0.07 * snout_h * (1.4 if i == 1 else 1.0)
        for sx in (-1, 1):
            for up, g in ((1, "MouthUp"), (-1, "MouthLow")):
                base = len(verts)
                q = c0 + lat * sx * w * 0.92
                cxz = (q[0], q[1], mouth_z + up * gap)
                for k in range(4):
                    ang = k * math.pi / 2
                    verts.append((cxz[0] + r * math.cos(ang), cxz[1] + r * math.sin(ang), cxz[2]))
                    cols.append(TOOTH)
                    grp.append(g)
                verts.append((cxz[0], cxz[1], cxz[2] - up * long_))
                cols.append(TOOTH)
                grp.append(g)
                for k in range(4):
                    faces.append((base + k, base + (k + 1) % 4, base + 4))
                    fmat.append(1)
    me = bpy.data.meshes.new("Mouth")
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    # Two plain materials (the game's glTF import shows them as they are): the mouth, the teeth.
    for nm, c, rough in (("Mouth", RED, 0.55), ("Teeth", TOOTH, 0.4)):
        mat = bpy.data.materials.new(nm)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = c
        bsdf.inputs["Roughness"].default_value = rough
        mat.diffuse_color = c
        me.materials.append(mat)
    for poly, mi in zip(me.polygons, fmat):
        poly.material_index = mi
    ob = bpy.data.objects.new("Mouth", me)
    bpy.context.scene.collection.objects.link(ob)
    for g in ("MouthUp", "MouthLow"):
        vg = ob.vertex_groups.new(name=g)
        vg.add([i for i, x in enumerate(grp) if x == g], 1.0, "REPLACE")
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    ob.parent = rig
    MOUTH_OBJS.append(ob)
    print(f"MOUTH {len(verts)} verts, half-widths {np.round(half, 3).tolist()}")


def quad():
    global ROOT, FEET, FEET_Z, BODY_H
    cx = float(np.median(CO[:, 0]))
    if OPT.get("hock") == "1" and OPT.get("wings") == "1":
        cx = 0.0                                  # (stood on its middle; one wing meshed finer moved the median)
        # (raised wings make the model far taller than the animal: its back's height, for all the
        # shares of the height below)
        t_ = WCO[(np.abs(WCO[:, 0] - cx) < 0.03 * WID) & (np.abs(WCO[:, 1]) < 0.12 * LEN)]
        BODY_H = float(np.quantile(t_[:, 2], 0.98))
    H = BODY_H
    band = WCO[(WCO[:, 2] > 0.03 * H) & (WCO[:, 2] < 0.14 * H)]
    ym = float(band[:, 1].min() + band[:, 1].max()) / 2
    legs = {}
    for name, sx, front in (("FL", 1, True), ("FR", -1, True), ("HL", 1, False), ("HR", -1, False)):
        m = ((band[:, 0] - cx) * sx > 0) & ((band[:, 1] < ym) == front)
        legs[name] = band[m].mean(axis=0) if m.any() else np.array([cx + sx * 0.15 * WID, ym, 0.05 * H])
    if OPT.get("feet") == "groups":
        # feet=groups: the feet as separate patches on the ground (a long tail lying low threw
        # the front/hind split far back: the dragon's). Patches of the ground band joined cell
        # to cell; beyond four, the rearmost go (a tail's tip on the ground).
        low = WCO[WCO[:, 2] < 0.06 * H]
        cell = 0.03 * LEN
        ij = np.floor(low[:, :2] / cell).astype(np.int64)
        cells = {tuple(c) for c in ij}
        group = {}
        for c in cells:
            if c in group:
                continue
            group[c] = c
            todo = [c]
            while todo:
                a_ = todo.pop()
                for di in (-1, 0, 1):
                    for dj in (-1, 0, 1):
                        n_ = (a_[0] + di, a_[1] + dj)
                        if n_ in cells and n_ not in group:
                            group[n_] = c
                            todo.append(n_)
        gid = np.array([hash(group[tuple(c)]) for c in ij])
        parts = [low[gid == g] for g in np.unique(gid)]
        parts = [q for q in parts if len(q) > 0.02 * len(low)]
        parts.sort(key=lambda q: q[:, 1].mean())
        parts = parts[:4]
        fr, hi_ = parts[:2], parts[2:]
        for (nl, nr), pair in ((("FL", "FR"), fr), (("HL", "HR"), hi_)):
            pair = sorted(pair, key=lambda q: -q[:, 0].mean())          # +X: the left
            legs[nl], legs[nr] = pair[0].mean(axis=0), pair[1].mean(axis=0)
        print("FEET", {k: np.round(v[:2], 2).tolist() for k, v in legs.items()})
    yf = (legs["FL"][1] + legs["FR"][1]) / 2
    yh = (legs["HL"][1] + legs["HR"][1]) / 2
    # Belly: the lowest well-populated height between the front and hind legs. core: the share of
    # the width that is body (spread wings make the model far wider: the dragons 0.1); belly_min:
    # the lowest the belly may be, a share of the height (raised wings make the model far taller).
    core = float(OPT.get("core", 0.3)) * WID
    mid = WCO[(WCO[:, 1] > yf + 0.3 * (yh - yf)) & (WCO[:, 1] < yh - 0.3 * (yh - yf))
              & (np.abs(WCO[:, 0] - cx) < core)]
    hist, edges = np.histogram(mid[:, 2], bins=50, range=(0, H))
    zb = max(edges[np.argmax(hist > hist.max() * 0.15)], float(OPT.get("belly_min", 0.3)) * H)
    print(f"QUAD L={LEN:.2f} H={H:.2f} belly={zb:.2f} yf={yf:.2f} yh={yh:.2f}")

    def back_top(y):
        s = WCO[(np.abs(WCO[:, 1] - y) < 0.05 * LEN) & (np.abs(WCO[:, 0] - cx) < core)]
        return float(np.quantile(s[:, 2], 0.9))

    # Track each leg from the foot up to the belly.
    track = {}
    for name, foot in legs.items():
        sx = 1 if name[1] == "L" else -1
        front = name[0] == "F"
        c = foot[:2].copy()
        pts = []
        for z in np.arange(0.04 * H, zb + 1e-6, 0.03 * H):
            s = WCO[(np.abs(WCO[:, 2] - z) < 0.02 * H) & ((WCO[:, 0] - cx) * sx > -0.02)
                    & ((WCO[:, 1] < (yf + yh) / 2) == front)]
            if len(s):
                d = np.linalg.norm(s[:, :2] - c, axis=1)
                near = s[d < 0.12 * LEN]
                if len(near):
                    c = 0.5 * c + 0.5 * near[:, :2].mean(axis=0)
            pts.append(np.array([c[0], c[1], z]))
        track[name] = np.array(pts)

    def at(name, z):
        t = track[name]
        i = int(np.argmin(np.abs(t[:, 2] - z)))
        return t[i]

    sp_f = np.array([cx, yf, zb + 0.45 * (back_top(yf) - zb)])
    sp_h = np.array([cx, yh, zb + 0.45 * (back_top(yh) - zb)])
    midp = (sp_f + sp_h) / 2
    ymin = WCO[:, 1].min()
    tip_v = WCO[WCO[:, 1] < ymin + 0.03 * LEN]
    snout = tip_v.mean(axis=0)
    hv = WCO[(WCO[:, 1] < ymin + 0.15 * LEN) & (WCO[:, 2] > 0.6 * zb)]
    hc = hv.mean(axis=0) if len(hv) else snout
    hbase = hc + (hc - snout) * 0.6
    # (hock=1: the neck from between the shoulder blades, so it lifts and lowers the head)
    neck0 = sp_f + np.array([0, 0.08 * LEN, 0.25 * (back_top(yf) - sp_f[2])]) if OPT.get("hock") == "1" else sp_f
    bones = [("Hips", sp_h, midp, None), ("Chest", midp, sp_f, "Hips"),
             ("Neck", neck0, hbase, "Chest"), ("Head", hbase, snout, "Neck")]
    if OPT.get("neck2") == "1":
        # A long neck in two (neck2=1, the dragons'): bent in the middle it arcs down to bite in
        # front of its forelegs; one straight bone could only fold the head back under itself.
        # The joint on the neck's own middle (its curve), not on the straight line.
        # (neck3=1: in three, its joints a third and two thirds along: a dying dragon's neck,
        # bent twice in the model, could only be laid straight on the ground so)
        def joint(f):
            ym = sp_f[1] + f * (hbase[1] - sp_f[1])
            band = WCO[(np.abs(WCO[:, 1] - ym) < 0.03 * LEN) & (np.abs(WCO[:, 0] - cx) < 0.15 * WID)
                       & (WCO[:, 2] > sp_f[2] + f * (hbase[2] - sp_f[2]) - 0.25 * H)]
            if len(band) > 10:
                return np.array([cx, ym, 0.5 * (band[:, 2].min() + band[:, 2].max())])
            return sp_f + f * (hbase - sp_f)
        if OPT.get("neck3") == "1":
            j1, j2 = joint(1 / 3), joint(2 / 3)
            bones[2:4] = [("Neck", sp_f, j1, "Chest"), ("Neck2", j1, j2, "Neck"), ("Neck3", j2, hbase, "Neck2"),
                          ("Head", hbase, snout, "Neck3")]
            print(f"NECK3 joints {np.round(j1, 2).tolist()} {np.round(j2, 2).tolist()}")
        else:
            nmid = joint(0.5)
            bones[2:4] = [("Neck", sp_f, nmid, "Chest"), ("Neck2", nmid, hbase, "Neck"), ("Head", hbase, snout, "Neck2")]
            print(f"NECK2 joint {np.round(nmid, 2).tolist()}")
    # The lower jaw (jaw=1: the biters), so the mouth can open: the snout below the mouth line,
    # hinged a little over halfway back to the head's base. The mouth line: a third of the way up
    # the snout's tip (generated heads come with the mouth closed).
    # The tip of the snout, a bone of its own (no skin on it): where the game puts the mouth
    # (a dragon's breath leaves from it).
    bones.append(("Snout", snout, snout + (snout - hbase) * 0.05, "Head"))
    has_jaw = OPT.get("jaw") == "1"
    if has_jaw:
        sn = WCO[(WCO[:, 1] < ymin + 0.06 * LEN) & (np.abs(WCO[:, 0] - cx) < 0.2 * WID)]
        z_lo, z_hi = float(sn[:, 2].min()), float(sn[:, 2].max())
        mouth_z = z_lo + 0.38 * (z_hi - z_lo)
        hinge = np.array([cx, snout[1] + 0.85 * (hbase[1] - snout[1]), mouth_z])
        jaw_tip = np.array([cx, ymin + 0.01 * LEN, z_lo + 0.2 * (z_hi - z_lo)])
        bones.append(("Jaw", hinge, jaw_tip, "Head"))
        # The mouth inside (build_mouth) hangs on two bones of its own, the upper half on the head,
        # the lower on the jaw: shrunk to a point inside the head except while the jaws are open
        # (POSE key "_mouth"), so a closed mouth never shows the teeth.
        mid_in = hinge + (jaw_tip - hinge) * 0.3
        bones.append(("MouthUp", hinge, mid_in, "Head"))
        bones.append(("MouthLow", hinge, mid_in, "Jaw"))
        print(f"JAW hinge {np.round(hinge, 2).tolist()} tip {np.round(jaw_tip, 2).tolist()} mouth_z {mouth_z:.2f}")
    tail_v = WCO[(WCO[:, 1] > yh + 0.12 * LEN) & (WCO[:, 2] > 0.6 * zb)]
    has_tail = len(tail_v) > 30
    if OPT.get("tail4") == "1":
        # tail4=1: four bones down the tail's own middle, slice by slice from the rump to the tip
        # (the gryphon's, hanging low, the dragon's, lying on the ground).
        has_tail = True
        y0, y1 = yh + float(OPT.get("tail_from", 0.1)) * LEN, WCO[:, 1].max()
        joints_ = []
        for i in range(5):
            y_ = y0 + (y1 - y0) * i / 4.0
            sl = WCO[(np.abs(WCO[:, 1] - y_) < 0.02 * LEN) & (np.abs(WCO[:, 0] - cx) < (0.06 if i < 1 else 0.2) * LEN)
                     & (WCO[:, 2] < back_top(yh) + 0.1 * H) & ((WCO[:, 2] > 0.7 * zb) if i == 0 else True)]
            joints_.append(0.5 * (sl.min(axis=0) + sl.max(axis=0)))
        joints_[0][0] = cx
        for i in range(4):
            bones.append((f"Tail{i + 1}", joints_[i], joints_[i + 1], f"Tail{i}" if i else "Hips"))
        print("TAIL4 joints", np.round(joints_, 2).tolist())
    elif has_tail:
        ymax = tail_v[:, 1].max()
        tt = tail_v[tail_v[:, 1] > ymax - 0.04 * LEN].mean(axis=0)
        tb = sp_h + np.array([0, 0.06 * LEN, 0.1 * (back_top(yh) - zb)])
        tm = (tb + tt) / 2
        if TAIL is None:
            bones += [("Tail1", tb, tm, "Hips"), ("Tail2", tm, tt, "Tail1")]
        else:
            # The wolf's: four bones down the middle of the tail itself, from where it leaves the
            # rump. (With two, laid from inside the back to the tip, the first hardly moved the
            # tail's upper half and pulled at the rump instead: only the lower half wagged.)
            cuts = np.linspace(0.5 * sum(TAIL_ROOT), TAIL_Z.min(), 5)
            joints_ = [WCO[np.abs(TAIL_Z - z_) < 0.03].mean(axis=0) for z_ in cuts[:4]] + [tt]
            for q_ in joints_:
                q_[0] = cx
            for i in range(4):
                bones.append((f"Tail{i + 1}", joints_[i], joints_[i + 1], f"Tail{i}" if i else "Hips"))
            print("TAIL joints", np.round(joints_, 3).tolist())
    leg_top = {}
    joints, ankles, elbows = {}, {}, {}
    TAIL_FREE = lambda: ~TAIL if TAIL is not None else np.ones(NW, bool)
    for name in legs:
        top_z = zb + 0.3 * (back_top(yf if name[0] == "F" else yh) - zb)
        top = at(name, zb).copy()
        top[2] = top_z
        knee = at(name, 0.5 * zb)
        foot = at(name, 0.04 * H).copy()
        foot[2] = 0.02 * H
        parent = "Chest" if name[0] == "F" else "Hips"
        # fore_top, fore_mid, hind_top, hind_mid, hind_hock=x,y,z: shoulder, elbow, hip, knee and hock
        # read off the model (the left's).
        read = lambda o: np.array([float(c) for c in OPT[o].split(",")]) * (1 if name[1] == "L" else -1, 1, 1) if o in OPT else None
        if OPT.get("hock") == "1" and name[0] == "H":
            # hock=1: a hind leg of three bones as a dog's: hip to knee (forward, at the belly's
            # height), knee to hock (back), hock to paw. In two (hip to hock) it had no knee, and
            # running it hooked its shins forward under the belly.
            t = track[name]
            low = t[(t[:, 2] > 0.14 * H) & (t[:, 2] < 0.3 * H)]
            hock = low[np.argmax(low[:, 1])].copy()
            sx = 1 if name[1] == "L" else -1
            zk = 0.95 * zb
            th = WCO[(np.abs(WCO[:, 2] - zk) < 0.03 * H) & ((WCO[:, 0] - cx) * sx > 0.03 * LEN)
                     & (WCO[:, 1] > (yf + yh) / 2 + 0.02 * LEN) & (TAIL_FREE())]
            th = th[np.abs(th[:, 1] - at(name, zk)[1]) < 0.16 * LEN]
            stifle = np.array([np.median(th[:, 0]), np.quantile(th[:, 1], 0.1) + 0.04 * LEN, zk])
            top = np.array([0.5 * (top[0] + stifle[0]), stifle[1] + 0.5 * (hock[1] - stifle[1]),
                            zb + 0.5 * (back_top(yh) - zb)])
            if read("hind_top") is not None:
                top, stifle, hock = read("hind_top"), read("hind_mid"), read("hind_hock")
            bones += [(name + "_up", top, stifle, parent), (name + "_sh", stifle, hock, name + "_up"),
                      (name + "_lo", hock, foot, name + "_sh")]
            joints[name] = (stifle, hock)
            print(f"HOCK {name} hip {np.round(top, 2).tolist()} knee {np.round(stifle, 2).tolist()} "
                  f"hock {np.round(hock, 2).tolist()} paw {np.round(foot, 2).tolist()}")
        elif OPT.get("hock") == "1":
            # The forepaw on a bone of its own, so it can stand flat under a leaning leg.
            if read("fore_top") is not None:
                top, knee = read("fore_top"), read("fore_mid")
            elbows[name] = knee[2]
            ankle = at(name, 0.09 * H).copy()
            toes = WCO[(WCO[:, 2] < 0.05 * H) & (np.linalg.norm(WCO[:, :2] - foot[:2], axis=1) < 0.12 * LEN)]
            tip_ = np.array([foot[0], np.quantile(toes[:, 1], 0.1), 0.02 * H])
            ankle[1] = max(ankle[1], tip_[1] + 0.05 * LEN)
            bones += [(name + "_up", top, knee, parent), (name + "_lo", knee, ankle, name + "_up"),
                      (name + "_pw", ankle, tip_, name + "_lo")]
            ankles[name] = ankle
        elif OPT.get("paws") == "1" and name[0] == "F":
            # (its tail where the leg's was: the feet's height is measured there)
            ankle = at(name, 0.11 * H).copy()
            bones += [(name + "_up", top, knee, parent), (name + "_lo", knee, ankle, name + "_up"),
                      (name + "_pw", ankle, foot, name + "_lo")]
            ankles[name] = ankle
        else:
            bones += [(name + "_up", top, knee, parent), (name + "_lo", knee, foot, name + "_up")]
        leg_top[name] = top
    wing = None
    if OPT.get("wings") == "1" and "core" in OPT:
        # wings=1: the wings (beyond the body's width, above the belly), each on two bones of its
        # own (root to the middle, middle to the tip) on the chest, nothing else: shared with the
        # hips, legs and neck their roots tore whenever those turned apart (the death roll).
        wing = (np.abs(WCO[:, 0] - cx) > 1.2 * core) & (WCO[:, 2] > zb + 0.15 * (back_top(yf) - zb))
        # Their roots, on the back above the shoulders, beside where the neck rises (nearer its
        # bone than the chest's): above the back line, wider than the neck.
        nm = bones[[b[0] for b in bones].index("Neck")][2]
        ring = WCO[(np.abs(WCO[:, 1] - nm[1]) < 0.03 * LEN) & (np.abs(WCO[:, 2] - nm[2]) < 0.06 * H)]
        neck_hw = float(np.quantile(np.abs(ring[:, 0] - cx), 0.95)) if len(ring) > 10 else 0.5 * core
        neck_hw = float(OPT.get("wing_x", neck_hw / LEN)) * LEN      # (wing_x: a share of the length)
        back = back_top(midp[1])
        wing |= ((np.abs(WCO[:, 0] - cx) > 1.3 * neck_hw) & (WCO[:, 2] > back)
                 & (WCO[:, 1] > sp_f[1] - 0.04 * LEN))
        if "wing_z" in OPT:
            # wing_z, wing_y: nothing lower than that share of the back's height, nor further
            # forward than that share of the length (the gryphon's ruff stands as wide as its
            # wings' roots), and only what hangs together with the wing tips.
            wing &= (WCO[:, 2] > float(OPT["wing_z"]) * H) & (WCO[:, 1] > float(OPT.get("wing_y", -1)) * LEN)
            keep_ = np.zeros(NW, bool)
            for m_ in components(wing):
                if len(m_) > 0.1 * wing.sum():
                    keep_[m_] = True
            wing = keep_
        print(f"WINGS {int(wing.sum())} of {NW} vertices, core {core:.2f} neck {neck_hw:.2f} back {back:.2f}")
        for side, sx in (("L", 1), ("R", -1)):
            wv = WCO[wing & ((WCO[:, 0] - cx) * sx > 0)]
            ax = np.abs(wv[:, 0] - cx)
            root = wv[ax < np.quantile(ax, 0.03)].mean(axis=0)
            tip = wv[np.argmax(np.linalg.norm(wv - root, axis=1))]
            mid = root + 0.5 * (tip - root)
            # wing_root, wing_mid, wing_tip=x,y,z: its shoulder, elbow and wrist read off the model (the left's).
            given = [np.array([float(c) for c in OPT[o].split(",")]) * (sx, 1, 1) if o in OPT else None for o in ("wing_root", "wing_mid", "wing_tip")]
            root, mid, tip = (a_ if a_ is not None else b_ for a_, b_ in zip(given, (root, mid, tip)))
            bones += [("Wing%s1" % side, root, mid, "Chest"), ("Wing%s2" % side, mid, tip, "Wing%s1" % side)]
            print(f"WING{side} root {np.round(root, 2).tolist()} tip {np.round(tip, 2).tolist()}")
    rig = build_armature(bones)
    ROOT = "Hips"
    FEET = [n + ("_pw" if n in ankles else "_lo") for n in legs]
    FEET_Z = min(b[2][2] for b in bones if b[0] in FEET)

    # Leg bones only on their own quarter of the body, below the leg's top (plus a margin).
    allowed = {}
    for name in legs:
        sx = 1 if name[1] == "L" else -1
        m = (((WCO[:, 0] - cx) * sx > -0.01) & ((WCO[:, 1] < (yf + yh) / 2) == (name[0] == "F"))
             & (WCO[:, 2] < leg_top[name][2] + 0.05 * H))
        if "limb_r" in OPT:
            # limb_r: the leg bones only near the leg itself (within that share of the length,
            # sideways, of where the leg passes at the vertex's height): on a generated mesh the
            # belly and flanks between the legs are fused to them and were dragged along (the
            # dragon's belly tore whenever a foreleg swung).
            t = track[name]
            ti = np.clip(np.rint((WCO[:, 2] - t[0, 2]) / (t[1, 2] - t[0, 2])), 0, len(t) - 1).astype(int)
            near = np.linalg.norm(WCO[:, :2] - t[ti, :2], axis=1) < float(OPT["limb_r"]) * LEN
            m &= near | (WCO[:, 2] < at(name, 0.5 * zb)[2])          # (the toes spread wider)
        allowed[name + "_up"] = m
        allowed[name + "_lo"] = m & (WCO[:, 2] < elbows.get(name, at(name, 0.5 * zb)[2]) + (0.12 if "fore_top" not in OPT else 0.04) * H)
        if name in ankles:
            az = ankles[name][2]
            allowed[name + "_pw"] = m & (WCO[:, 2] < az + 0.03 * H)
            allowed[name + "_lo"] &= WCO[:, 2] > az - 0.03 * H
        if name in joints:
            stifle, hock = joints[name]
            if TAIL is None:
                # Fur or a tail hanging behind the leg, grown together with it, stays on the body.
                rear = np.interp(WCO[:, 2], [hock[2], stifle[2], leg_top[name][2]],
                                 [hock[1] + 0.045 * LEN, 0.5 * (stifle[1] + hock[1]) + 0.10 * LEN, hock[1] + 0.10 * LEN])
                m = m & ((WCO[:, 1] < rear) | (WCO[:, 2] < hock[2]))
            # (the thigh: not the belly in front of it, nor what lies between the legs)
            hipz = leg_top[name][2]
            fwd = stifle[1] - 0.05 * LEN + 0.12 * LEN * np.clip((WCO[:, 2] - stifle[2]) / (hipz - stifle[2]), 0, 1)
            allowed[name + "_up"] = m & (WCO[:, 2] > hock[2] + 0.03 * H) & (WCO[:, 1] > fwd) \
                & (np.abs(WCO[:, 0] - cx) > 0.02 * LEN) & (WCO[:, 2] < hipz)
            allowed[name + "_sh"] = m & (WCO[:, 2] < stifle[2] + 0.06 * H) & (WCO[:, 2] > hock[2] - 0.05 * H)
            allowed[name + "_lo"] = m & (WCO[:, 2] < hock[2] + 0.05 * H)
    allowed["Head"] = WCO[:, 1] < sp_f[1] - 0.02 * LEN
    if has_jaw:
        # The jaw: in front of the hinge and below the mouth line (rising a little toward the
        # hinge), and nothing else; the head keeps the rest of the snout.
        rise = (hinge[1] - WCO[:, 1]) / max(hinge[1] - ymin, 1e-6)
        line = mouth_z + 0.04 * H * np.clip(1.0 - rise, 0.0, 1.0)
        jaw_m = (WCO[:, 1] < hinge[1]) & (WCO[:, 2] < line) & (np.abs(WCO[:, 0] - cx) < 0.25 * WID)
        allowed["Jaw"] = jaw_m
        allowed["MouthUp"] = np.zeros(NW, bool)          # (only the mouth's own mesh)
        allowed["MouthLow"] = np.zeros(NW, bool)
        allowed["Head"] = allowed["Head"] & ~(jaw_m & (WCO[:, 1] < hinge[1] - 0.02 * LEN))
    allowed["Neck"] = WCO[:, 1] < midp[1]
    if "core" in OPT:
        # Neck and head only on the body's own width: the spread wings' front half went with the
        # neck (and bent whenever it lunged to bite).
        body = np.abs(WCO[:, 0] - cx) < 1.2 * core
        allowed["Neck"] &= body
        allowed["Head"] &= body
    for n in ("Neck2", "Neck3"):
        if n in [b[0] for b in bones]:
            allowed[n] = allowed["Neck"]
    allowed["Snout"] = np.zeros(NW, bool)
    if has_tail:
        # Not on the hind feet: toes reaching back toward the tail were nearer its bone than the
        # shin's and dragged along behind the foot like a plank (the dragon's).
        near_foot = np.zeros(NW, bool)
        for name in legs:
            if name[0] == "H":
                f = at(name, 0.04 * H)
                near_foot |= (WCO[:, 2] < 0.12 * H) & (np.linalg.norm(WCO[:, :2] - f[:2], axis=1) < 0.09 * LEN)
        for n in ("Tail1", "Tail2", "Tail3", "Tail4"):
            allowed[n] = (WCO[:, 1] > (sp_h[1] if OPT.get("tail4") != "1" else joints_[0][1] - 0.03 * LEN)) & ~near_foot
            if "core" in OPT:
                # nor on spread wings' clawed tips (reaching back past the hips)
                allowed[n] &= WCO[:, 2] < back_top(yh) + 0.08 * H
    chain = None
    if TAIL is not None:
        for name in legs:
            allowed[name + "_up"] = allowed[name + "_up"] & ~TAIL
            allowed[name + "_lo"] = allowed[name + "_lo"] & ~TAIL
            if name in joints:
                allowed[name + "_sh"] = allowed[name + "_sh"] & ~TAIL
        for i in range(4):
            allowed[f"Tail{i + 1}"] = np.zeros(NW, bool)          # (weighted along its length: chain)
        ramp = np.where(TAIL, 1.0 - smoothstep(TAIL_Z, *TAIL_ROOT), 0.0)
        cuts = np.linspace(0.5 * sum(TAIL_ROOT), TAIL_Z.min(), 5)
        mids = 0.5 * (cuts[:4] + cuts[1:])
        chain = (ramp, [np.interp(-TAIL_Z, -mids, np.eye(4)[i]) for i in range(4)])
    if wing is not None:
        wing_bones = ("Chest", "WingL1", "WingL2", "WingR1", "WingR2")
        for n in [b[0] for b in bones]:
            if n not in wing_bones:
                allowed[n] = allowed.get(n, np.ones(NW, bool)) & ~wing
        for side, sx in (("L", 1), ("R", -1)):
            own = wing & ((WCO[:, 0] - cx) * sx > 0)
            allowed["Wing%s1" % side] = own
            allowed["Wing%s2" % side] = own
        # (the chest keeps only the wings' roots)
        root_d = np.minimum(*[np.linalg.norm(WCO - bones[[b[0] for b in bones].index("Wing%s1" % sd)][1], axis=1)
                              for sd in "LR"])
        allowed["Chest"] = ~wing | (root_d < 0.08 * LEN)
        # and the neck from the shoulders forward: the wing roots sit beside its base, and the
        # head bending down tore them.
        for n in ("Neck", "Neck2", "Neck3"):
            if n in allowed:
                allowed[n] &= WCO[:, 1] < sp_f[1] + 0.03 * LEN
    W = skin(rig, bones, allowed, chain=chain, solid=(wing, wing_bones) if wing is not None else None,
             smooth=10 if joints else 4, soft_bones={n + "_up": 0.09 * LEN for n in joints})
    global SKIN
    SKIN = (W, [b[0] for b in bones])
    if has_jaw and OPT.get("teeth") != "0":          # (teeth=0: a beak)
        build_mouth(rig, hinge, snout, mouth_z, z_hi - z_lo)
    # Lying, the torso rests on the ground; the folded legs (thick on generated meshes) may sink
    # into it a little (the terrain hides them) instead of propping the body up.
    global GROUND_MASK
    leg_cols = [i for i, b in enumerate(bones) if b[0][:2] in legs]
    GROUND_MASK = (W[:, leg_cols].sum(axis=1) < 0.5)[WELD]
    global WING_MASKS
    WING_MASKS = {}
    if wing is not None:
        names_ = [b[0] for b in bones]
        dom = np.array(names_)[np.argmax(W, axis=1)]
        for n in ("WingL1", "WingL2", "WingR1", "WingR2"):
            WING_MASKS[n] = (dom == n)[WELD]
    # The clips are found by trying thousands of poses: with the mesh's armature modifier on,
    # every one of them deformed the whole mesh (the dragon took over 5 minutes, now seconds).
    mods = [m for o in [mesh_obj] + MOUTH_OBJS for m in o.modifiers if m.type == "ARMATURE"]
    for m in mods:
        m.show_viewport = False
    speeds = quad_clips(rig, has_tail, OPT.get("style", "bite"), has_jaw)
    for m in mods:
        m.show_viewport = True
    return rig, speeds


def legs_pose(swing, bend, names=("FL", "FR", "HL", "HR")):
    """swing: per-leg thigh angle (+ backward), bend: per-leg lower-leg bend."""
    p = {}
    for n in names:
        p[n + "_up"] = [(X, swing.get(n, 0.0))]
        sgn = 1.0 if n[0] == "F" else -1.0       # front: the wrist folds back, hind: the hock forward
        p[n + "_lo"] = [(X, sgn * bend.get(n, 0.0) - swing.get(n, 0.0) * 0.3)]
    return p


def quad_gait(rig, name, frames, amp, lift, phases, bob, has_tail, head=3.0, stance=0.62, roll=3.0, sway=3.0,
              flex=0.0, gallop=False):
    """A loop of `frames`. phases: when each leg's cycle starts (0..1). The body is not a plank:
    shoulders (Chest) and hips roll and sway against each other with the steps, the spine bends
    and stretches (flex, a gallop's bound), the head bobs a little behind the body, the tail
    lags. Swing: the foot lifts and folds, eased in and out; stance: it moves back evenly."""
    keys = []
    beats = 1.0 if gallop else 2.0           # body bobs per cycle: a gallop bounds once, a walk twice
    for f in range(frames + 1):
        ph = f / frames
        swing, bend = {}, {}
        for leg, off in phases.items():
            x = (ph + off) % 1.0
            if x < stance:
                swing[leg] = -amp + 2 * amp * (x / stance)
                bend[leg] = lift * 0.08 * math.sin(x / stance * math.pi)      # (a little give as it bears weight)
            else:
                s = (x - stance) / (1 - stance)
                e = 0.5 - 0.5 * math.cos(s * math.pi)
                swing[leg] = amp - 2 * amp * e
                bend[leg] = lift * math.sin(s * math.pi) ** 0.7                # (folds early, opens late: reaching)
        p = legs_pose(swing, bend)
        t = ph * 2 * math.pi
        w = math.sin(ph * beats * 2 * math.pi)
        wl = math.sin(ph * beats * 2 * math.pi - 0.9)           # (the head, a beat behind)
        p["Hips"] = [(Y, roll * math.sin(t)), (Z, sway * math.sin(t)), (X, flex * math.cos(t))]
        p["Chest"] = [(Y, -roll * 1.3 * math.sin(t + 0.5)), (Z, -sway * 1.2 * math.sin(t + 0.4)), (X, -flex * 1.6 * math.cos(t))]
        p["Neck"] = [(X, head * wl), (Z, sway * 0.6 * math.sin(t + 0.9))]
        p["Head"] = [(X, -head * 0.7 * wl)]
        if has_tail:
            p["Tail1"] = [(Z, 12 * math.sin(t - 0.6)), (X, 4 * w)]
            p["Tail2"] = [(Z, 16 * math.sin(t - 1.4))]
            # A tail lying on the ground (the dragon's) is lifted whenever the bounding hips
            # would drive its tip into it.
            rest_z = rig.data.bones["Tail2"].tail_local.z
            if rest_z < 0.1 * H:
                loc = Vector((0, 0, bob * w))
                set_pose(rig, p, loc)
                loc.z -= tails_min_z(rig, FEET) - FEET_Z
                set_pose(rig, p, loc)
                if rig.pose.bones["Tail2"].tail.z < rest_z:
                    up = search(rig, p, loc, "Tail1", X, 0, 30, lambda: rig.pose.bones["Tail2"].tail.z, rest_z, 1.0)
                    p["Tail1"].append((X, up))
        keys.append((f, p, (0, 0, bob * w)))
    clip(rig, name, keys)
    # Speed: how far a planted foot travels back per second.
    set_pose(rig, keys[0][1])
    stride = 2 * LEG_LEN * math.sin(math.radians(amp))
    return stride / (frames / FPS * stance)


def paw_gait(rig, name, frames, phases, stance, fore, hind, lift, push, flex, bob, dip, head, roll, sway, has_tail,
             gather=0.3, beats=1, neck=0.0, face=0.0, tail=8.0, extra=None):
    """A gait made from the paws (hock=1: the wolves). Each paw's path is laid down first: on the
    ground it travels straight back at the running speed, in the air it swings forward in an arc;
    the joints follow from it (knee and wrist by IK, the hock's angle given over the step).
    phases: where in the loop each paw comes down is 1 - phase. fore, hind: (reach ahead, reach
    behind) of the shoulder and hip, shares of LEN. lift: (fore, hind) of the paw, shares of BODY_H.
    push: degrees the hind foot tips up onto its toes as it pushes off. flex: the back rounding
    (hind paws reaching under) and stretching, roundest at `gather`; dip: the body carried that
    much lower than standing (bent legs reach further). neck: degrees the neck is carried below
    its standing slope, face: the head's own tilt (+ nose down). head, tail: degrees the neck
    dips and lifts (the head staying level on it, nodding a little) and the tail swings after
    the back's bending. extra: a function of the loop's phase giving more of the pose (the wings)."""
    b = rig.data.bones
    restq = {n: (Vector(b[n].head_local), Vector(b[n].tail_local)) for n in [x.name for x in b]}
    ang = lambda v: math.atan2(v.z, v.y)
    wrap = lambda a: (a + math.pi) % (2 * math.pi) - math.pi
    toe = 0.07 * LEN

    def two(root, target, l1, l2, back=False):
        """Root, middle joint bent forward (-Y; back: backward, an elbow), target: the middle joint's place."""
        d = target - root
        dist = min(max(d.length, abs(l1 - l2) + 1e-4), 0.999 * (l1 + l2))
        u = d.normalized()
        k = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
        h = math.sqrt(max(l1 * l1 - k * k, 0.0))
        side = Vector((0, u.z, -u.y))                      # across the line, forward for a hanging leg
        if (side.y > 0) != back:
            side = -side
        return root + u * k + side * h, root + u * dist

    def curve(x, pts):
        """Smooth periodic curve through (x, value) points (Catmull-Rom over the loop)."""
        n = len(pts)
        for i in range(n):
            x0, v0 = pts[i]
            x1, v1 = pts[(i + 1) % n]
            if i == n - 1:
                x1 += 1.0
            xx = x if x >= pts[0][0] else x + 1.0
            if x0 <= xx <= x1:
                xm, vm = pts[i - 1]
                xp, vp = pts[(i + 2) % n]
                xm -= 1.0 if i == 0 else 0.0
                xp += 1.0 if i + 2 >= n else 0.0
                xp += 1.0 if xp <= x1 else 0.0
                h = x1 - x0
                m0, m1 = (v1 - vm) / (x1 - xm) * h, (vp - v0) / (xp - x0) * h
                s = (xx - x0) / h
                return ((2 * s**3 - 3 * s**2 + 1) * v0 + (s**3 - 2 * s**2 + s) * m0
                        + (-2 * s**3 + 3 * s**2) * v1 + (s**3 - s**2) * m1)
        return pts[0][1]
    # The hock's tilt over a step (degrees, + the paw behind the hock): set down a little ahead,
    # rolled up onto the toes to push off, the paw trailing as it leaves, tucked, reaching out.
    q = 1.0 - stance
    tilt = [(0.0, -6.0), (0.5 * stance, 6.0), (stance, push), (stance + 0.18 * q, 1.25 * push),
            (stance + 0.5 * q, 0.35 * push), (stance + 0.8 * q, -0.5 * push)]
    keys = []
    for f in range(frames + 1):
        ph = f / frames
        t = ph * 2 * math.pi
        g = math.cos((ph - gather) * beats * 2 * math.pi)
        # The back's wave, so much of a loop later: it runs out through the neck into the head and
        # through the tail to its tip (held still against the back they looked stuck on).
        late = lambda by: math.cos((ph - gather - by) * beats * 2 * math.pi)
        p = {"Hips": [(Y, roll * math.sin(t)), (Z, sway * math.sin(t)), (X, -flex * g)],
             "Chest": [(Y, -roll * 1.3 * math.sin(t + 0.5)), (Z, -sway * 1.2 * math.sin(t + 0.4)), (X, 1.7 * flex * g)],
             "Neck": [(X, neck - 0.3 * flex * g + head * late(0.08)), (Z, sway * 0.6 * math.sin(t + 0.9))],
             "Head": [(X, face - neck - 0.1 * flex * g - head * late(0.08) + 0.3 * head * late(0.22)),
                      (Z, sway * 0.5 * math.sin(t + 1.4))]}
        if has_tail:
            p["Tail1"] = [(Z, 0.5 * tail * math.sin(t - 0.6)), (X, (8 if beats == 1 else 3) - tail * late(0.12))]
            p["Tail2"] = [(Z, 0.9 * tail * math.sin(t - 1.5)), (X, (6 if beats == 1 else 2) - 1.4 * tail * late(0.27))]
            if "Tail3" in b:
                # The wave runs from the root to the tip, the root itself swinging well along.
                up_ = (5, 4, 3, 2) if beats == 1 else (2, 1, 1, 1)
                for i in range(4):
                    p[f"Tail{i + 1}"] = [(Z, tail * (0.7, 0.55, 0.6, 0.65)[i] * math.sin(t - 0.5 - 0.45 * i)),
                                         (X, up_[i] - tail * (1.1, 0.6, 0.7, 0.7)[i] * late(0.08 + 0.07 * i))]
        if extra:
            p = merge(p, extra(ph))
        loc = Vector((0, 0, -dip * BODY_H + bob * BODY_H * g))
        set_pose(rig, p, loc)
        for leg, off in phases.items():
            x = (ph + off) % 1.0
            isf = leg[0] == "F"
            ahead, behind = fore if isf else hind
            up, lo = leg + "_up", leg + "_lo"
            root = rig.pose.bones[up].head.copy()
            # (both of a pair from the same place, however the model stands)
            home = 0.5 * (restq[leg[0] + "L_up"][0] + restq[leg[0] + "R_up"][0])      # (the paws keep to the ground, not to the swaying body)
            z0 = restq[lo][1].z
            rest_met = restq[lo][1] - restq[lo][0]
            if x < stance:
                y = -ahead + (ahead + behind) * (x / stance)
                z = 0.0
            else:
                s = (x - stance) / q
                # Leaving and landing at the ground's own speed (no jerk), in between eased.
                v = (ahead + behind) / stance * q
                h00, h10, h11 = 2 * s**3 - 3 * s**2 + 1, s**3 - 2 * s**2 + s, s**3 - s**2
                y = behind * h00 - ahead * (1 - h00) + 0.55 * v * (h10 + h11)
                z = lift[0 if isf else 1] * BODY_H * math.sin(math.pi * s ** 0.85) ** 1.2
            paw = Vector((root.x, home.y + y * LEN, z0 + z))
            pitch = (p["Hips"][2][1] + (p["Chest"][2][1] if isf else 0.0)) * math.pi / 180
            l1 = (restq[up][1] - restq[up][0]).yz.length
            if isf:
                # The paw flat on the ground, rolling up onto its toes at the end of the step and
                # hanging from the wrist in the air.
                pw = leg + "_pw"
                rest_pw = restq[pw][1] - restq[pw][0]
                e = math.radians(curve(x, [(0.0, -4.0), (0.55 * stance, 0.0), (stance, 0.75 * push), (stance + 0.3 * q, 1.5 * push),
                                           (stance + 0.65 * q, 0.9 * push), (stance + 0.9 * q, -4.0)]))
                paw.y += 0.25 * (restq["FL_pw"][1].y + restq["FR_pw"][1].y) - 0.5 * home.y
                paw.z = restq[pw][1].z + z
                paw = paw - Matrix.Rotation(e, 3, "X") @ Vector((0, rest_pw.y, rest_pw.z))
                paw.x = root.x
                l2 = rest_met.yz.length
                mid, end = two(root, paw, l1, l2, "fore_mid" in OPT)
                p[pw] = [(X, math.degrees(wrap(e - wrap(ang(end - mid) - ang(rest_met)))))]
                a = wrap(ang(mid - root) - ang(restq[up][1] - restq[up][0]))
                c = wrap(ang(end - mid) - ang(rest_met))
                p[up] = [(X, math.degrees(a - pitch))]
                p[lo] = [(X, math.degrees(wrap(c - a)))]
                continue
            sh = leg + "_sh"
            c = math.radians(curve(x, tilt))
            paw.z += toe * max(0.0, math.sin(c))             # (up on its toes: they stay on the ground)
            met = Matrix.Rotation(c, 3, "X") @ Vector((0, rest_met.y, rest_met.z))
            l2 = (restq[sh][1] - restq[sh][0]).yz.length
            mid, end = two(root, paw - met, l1, l2)
            a = wrap(ang(mid - root) - ang(restq[up][1] - restq[up][0]))
            k = wrap(ang(end - mid) - ang(restq[sh][1] - restq[sh][0]))
            p[up] = [(X, math.degrees(a - pitch))]
            p[sh] = [(X, math.degrees(wrap(k - a)))]
            p[lo] = [(X, math.degrees(wrap(c - k)))]
        keys.append((f, p, tuple(loc)))
    clip(rig, name, keys, ground=None)
    return (fore[0] + fore[1] + hind[0] + hind[1]) / 2 * LEN / (frames / FPS * stance)


def on_paws(rig, pose, loc, feet):
    """The pose with its legs set so that each paw is where feet says (hock=1: the wolves): {leg: (dy, dz,
    tilt)}, moved from where it stands at rest (shares of LEN and BODY_H; tilt: degrees up on its toes). A paw
    that stays put while the body moves over it stands on the ground; swung by angles they all slid and hung."""
    b = rig.data.bones
    restq = {x.name: (Vector(x.head_local), Vector(x.tail_local)) for x in b}
    ang = lambda v: math.atan2(v.z, v.y)
    wrap = lambda a: (a + math.pi) % (2 * math.pi) - math.pi
    p = merge(pose, {})
    set_pose(rig, p, loc)
    turn = lambda bone: sum(d for ax, d in pose.get(bone, []) if ax == X)

    def two(root, target, l1, l2, back=False):
        d = target - root
        dist = min(max(d.length, abs(l1 - l2) + 1e-4), 0.999 * (l1 + l2))
        u = d.normalized()
        k = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
        side = Vector((0, u.z, -u.y))
        if (side.y > 0) != back:
            side = -side
        return root + u * k + side * math.sqrt(max(l1 * l1 - k * k, 0.0)), root + u * dist
    for leg in ("FL", "FR", "HL", "HR"):
        dy, dz, tilt = feet.get(leg, (0.0, 0.0, 0.0))
        up, lo = leg + "_up", leg + "_lo"
        root = rig.pose.bones[up].head.copy()
        pitch = turn("Hips") + (turn("Chest") if leg[0] == "F" else 0.0)
        off = Vector((0, dy * LEN, dz * BODY_H))
        rest_up, rest_lo = restq[up][1] - restq[up][0], restq[lo][1] - restq[lo][0]
        c = math.radians(tilt)
        if leg[0] == "F":
            pw = leg + "_pw"
            rest_pw = restq[pw][1] - restq[pw][0]
            wrist = restq[pw][1] + off - Matrix.Rotation(c, 3, "X") @ rest_pw
            wrist.x = root.x
            mid, end = two(root, wrist, rest_up.yz.length, rest_lo.yz.length, "fore_mid" in OPT)
            a_ = wrap(ang(mid - root) - ang(rest_up))
            k = wrap(ang(end - mid) - ang(rest_lo))
            p[up], p[lo] = [(X, math.degrees(a_) - pitch)], [(X, math.degrees(wrap(k - a_)))]
            p[pw] = [(X, math.degrees(wrap(c - k)))]
        else:
            sh = leg + "_sh"
            rest_sh = restq[sh][1] - restq[sh][0]
            off.z += 0.07 * LEN * max(0.0, math.sin(c))          # (up on its toes: they stay on the ground)
            hock = restq[lo][1] + off - Matrix.Rotation(c, 3, "X") @ rest_lo
            hock.x = root.x
            mid, end = two(root, hock, rest_up.yz.length, rest_sh.yz.length)
            a_ = wrap(ang(mid - root) - ang(rest_up))
            k = wrap(ang(end - mid) - ang(rest_sh))
            p[up], p[sh] = [(X, math.degrees(a_) - pitch)], [(X, math.degrees(wrap(k - a_)))]
            p[lo] = [(X, math.degrees(wrap(c - k)))]
    return p


def wolf_bites(rig, tail):
    """The wolves' two attacks, as keys: the spring (it sinks down over its planted paws, head low,
    springs off its hind legs with the forepaws reaching and the jaws wide, bites as it lands and
    wrenches from side to side, then hops back) and the slash (a snap from the side, low to high,
    the head torn away with it)."""
    far = float(OPT.get("lunge", 1.0))

    def key_(f, y, z, hips, chest, neck, head, jaw, mouth, tails, feet, twist=0.0):
        """neck, head: (X, Z) and (X, Z, Y) degrees; twist: the chest's turn."""
        p = {"Hips": [(X, hips), (Z, -0.4 * twist)], "Chest": [(X, chest), (Z, twist)],
             "Neck": [(X, neck[0]), (Z, neck[1])], "Head": [(X, head[0]), (Z, head[1]), (Y, head[2])],
             "Jaw": [(X, jaw)], "_mouth": [(None, 1.0 if mouth else MOUTH_SHUT)]}
        # (lunge=: a small wolf leaps farther for its length, to reach the hero)
        loc = (0, min(y, y * far) * LEN, z * BODY_H)
        feet = {n: (dy * far, dz, tilt) for n, (dy, dz, tilt) in feet.items()}
        return (f, on_paws(rig, merge(p, tail(*tails)), loc, feet), loc)
    paws = lambda fl, fr, hl, hr: {"FL": fl, "FR": fr, "HL": hl, "HR": hr}  # noqa: E731
    flat = (0.0, 0.0, 0.0)
    still = (0, {}, (0, 0, 0))
    spring = [
        still,
        key_(4, 0.05, -0.08, 3, 5, (16, 0), (-16, 0, 0), 6, False, (2, 6), paws(flat, flat, flat, flat)),
        key_(7, 0.10, -0.15, 2, 9, (24, 0), (-28, 0, 0), 14, True, (-4, -8), paws(flat, flat, flat, flat)),
        # Off the hind legs, stretched out, the forepaws reaching.
        key_(10, -0.13, -0.03, -13, -9, (14, 0), (-14, 0, 0), 44, True, (-6, 10),
             paws((-0.26, 0.20, 42), (-0.18, 0.25, 55), (0.0, 0.0, 38), (0.0, 0.0, 30))),
        key_(12, -0.36, 0.01, -9, -6, (14, 0), (-20, 0, 0), 52, True, (4, 14),
             paws((-0.46, 0.09, 10), (-0.38, 0.13, 26), (-0.02, 0.03, 62), (-0.06, 0.05, 56))),
        # The bite, landing on the forepaws; the hind legs come after.
        key_(13, -0.43, -0.01, -6, -3, (12, 0), (-8, 0, 0), 1, True, (8, 10),
             paws((-0.47, 0.0, 0), (-0.39, 0.0, 0), (-0.10, 0.08, 56), (-0.16, 0.09, 48))),
        key_(16, -0.40, -0.06, -3, 1, (10, 17), (-6, 22, 20), 2, True, (-10, -16),
             paws((-0.47, 0.0, 0), (-0.39, 0.0, 0), (-0.24, 0.0, 0), (-0.30, 0.0, 0)), twist=8),
        key_(19, -0.35, -0.08, -2, 2, (10, -18), (-6, -24, -22), 2, True, (12, 18),
             paws((-0.47, 0.0, 0), (-0.39, 0.0, 0), (-0.24, 0.0, 0), (-0.30, 0.0, 0)), twist=-9),
        # Let go, and back in a hop.
        key_(23, -0.19, -0.03, -5, -4, (4, -4), (-10, -4, 0), 18, True, (4, 8),
             paws((-0.24, 0.09, 24), (-0.16, 0.12, 32), (-0.24, 0.0, 10), (-0.30, 0.0, 8))),
        key_(27, -0.04, -0.06, 2, 3, (8, 0), (-8, 0, 0), 5, False, (2, 4),
             paws((-0.02, 0.0, 0), flat, (-0.04, 0.04, 14), (-0.10, 0.06, 18))),
        (31, {}, (0, 0, 0))]
    slash = [
        still,
        key_(4, 0.04, -0.12, 2, 8, (24, 20), (-14, 14, 16), 12, True, (-8, -12), paws(flat, flat, flat, flat), twist=9),
        key_(7, -0.05, -0.12, 1, 6, (26, 26), (-18, 16, 24), 46, True, (-12, -18),
             paws(flat, (-0.16, 0.10, 30), flat, flat), twist=13),
        key_(9, -0.24, -0.08, -3, 0, (24, 12), (-22, 6, 14), 50, True, (0, 0),
             paws((-0.18, 0.09, 24), (-0.36, 0.0, 0), (0.0, 0.0, 34), (0.0, 0.0, 22)), twist=4),
        key_(11, -0.35, -0.06, -4, -2, (12, -8), (-12, -8, -8), 1, True, (10, 16),
             paws((-0.40, 0.0, 0), (-0.36, 0.0, 0), (-0.06, 0.05, 50), (-0.02, 0.0, 44)), twist=-6),
        # Torn away, up and to the other side.
        key_(14, -0.29, -0.07, -5, -5, (-4, -30), (-10, -20, -28), 3, True, (16, 24),
             paws((-0.40, 0.0, 0), (-0.36, 0.0, 0), (-0.22, 0.0, 0), (-0.10, 0.05, 26)), twist=-13),
        key_(18, -0.17, -0.06, 0, 1, (6, -12), (-10, -8, -8), 16, True, (6, 10),
             paws((-0.22, 0.09, 24), (-0.36, 0.0, 6), (-0.22, 0.0, 6), (-0.16, 0.0, 0)), twist=-5),
        key_(22, -0.04, -0.05, 1, 2, (6, 0), (-6, 0, 0), 5, False, (2, 4),
             paws((-0.02, 0.0, 0), (-0.12, 0.07, 20), (-0.10, 0.05, 16), (-0.04, 0.0, 0))),
        (26, {}, (0, 0, 0))]
    return spring, slash


def quad_clips(rig, has_tail, style, has_jaw=False):
    global LEG_LEN
    if OPT.get("hock") == "1" and style in ("gryphon", "dragon"):
        import winged
        return winged.clips(globals(), rig, style)
    b = rig.data.bones
    LEG_LEN = (b["FL_up"].length + b["FL_lo"].length + b["HL_up"].length + b["HL_lo"].length) / 2
    if OPT.get("paws") == "1":
        LEG_LEN += b["FL_pw"].length / 2
    tail = (lambda a1, a2=None: {"Tail1": [(Z, a1)], "Tail2": [(Z, a2 if a2 is not None else a1)]}) if has_tail \
        else (lambda a1, a2=None: {})
    # Idle: breathing, a slow look around, the tail swaying.
    keys = []
    for f in range(0, 73, 4):
        s = math.sin(f / 72 * 2 * math.pi)
        c = math.cos(f / 72 * 2 * math.pi)
        p = merge({"Chest": [(X, 1.2 * s)], "Neck": [(Z, 6 * c), (X, 2 * s)], "Head": [(Z, 4 * c)]},
                  tail(8 * s, 10 * math.sin(f / 72 * 2 * math.pi - 0.7)))
        keys.append((f, p, (0, 0, 0)))
    clip(rig, "idle", keys)
    if OPT.get("onlyidle"):
        return {"walk": 1.0, "run": 1.0}                    # (looking at the weights)
    # Walk: one foot after the other (hind, fore, hind, fore), the body rolling with them.
    walk = quad_gait(rig, "walk", 24, 20, 55, {"HL": 0.0, "FL": 0.25, "HR": 0.5, "FR": 0.75}, 0.012 * H, has_tail,
                     head=4.0, stance=0.64, roll=3.0, sway=3.5)
    # Run: a gallop (the forefeet a fifth of a stride apart, never together; the hind feet half a
    # stride later), the spine bending and stretching, the body bounding once a stride.
    run = quad_gait(rig, "run", 16, 30, 75, {"FL": 0.0, "FR": 0.2, "HL": 0.5, "HR": 0.68}, 0.035 * H, has_tail,
                    head=7.0, stance=0.42, roll=2.0, sway=2.0, flex=7.0, gallop=True)
    if OPT.get("hock") == "1":
        for n in ("walk", "run"):
            bpy.data.actions.remove(bpy.data.actions[n])
        walk = paw_gait(rig, "walk", 24, {"HL": 0.0, "FL": 0.75, "HR": 0.5, "FR": 0.25}, 0.62, (0.17, 0.13), (0.13, 0.17),
                        (0.02, 0.07), 22, 1.0, 0.006, 0.015, 5.0, 2.0, 3.0, has_tail, beats=2, neck=11.0, face=3.0, tail=6.0)
        # A wolf's gallop, not a horse's: the feet come down round in a circle (right hind, left
        # hind, left fore, right fore; a horse crosses over), the back bends and stretches like a
        # spring, twice in the air a stride (stretched out, and gathered with the hind paws
        # landing ahead of where the forepaws stood), the head low, level with the
        # back and nodding after it, the forepaws skimming the ground.
        run = paw_gait(rig, "run", 16, {"FL": 0.17, "FR": 0.05, "HL": 0.52, "HR": 0.60}, 0.22, (0.30, 0.24), (0.30, 0.33),
                       (0.02, 0.07), 50, 9.0, 0.012, 0.045, 13.0, 1.0, 2.0, has_tail, gather=0.28, neck=17.0, face=4.0, tail=11.0)
        # In the air (a jump, a fall): the gallop's stretch held, the forelegs reaching out in
        # front, the hind legs trailing, the tail streaming; only the tail and head stir.
        keys = []
        for f in range(0, 25, 3):
            t = f / 24 * 2 * math.pi
            p = {"Hips": [(X, -4)], "Chest": [(X, -4 + math.sin(t))], "Neck": [(X, 12)], "Head": [(X, -6 + 1.5 * math.sin(t - 0.6))]}
            for i in range(4 if "Tail3" in b else 2):
                p[f"Tail{i + 1}"] = [(X, 5 + 3 * math.sin(t - 0.8 * i)), (Z, 3 * math.sin(t - 0.8 * i))]
            for leg, d in (("FL", 0), ("FR", 7), ("HL", 0), ("HR", -7)):
                if leg[0] == "F":
                    p[leg + "_up"], p[leg + "_lo"], p[leg + "_pw"] = [(X, -50 + d)], [(X, 8 + d)], [(X, 28)]
                else:
                    p[leg + "_up"], p[leg + "_sh"], p[leg + "_lo"] = [(X, 42 + d)], [(X, 12)], [(X, 14)]
            keys.append((f, p, (0, 0, 0)))
        clip(rig, "leap", keys, ground=None)
    L = LEN
    rest = {}
    jaw = (lambda d: {"Jaw": [(X, d)], "_mouth": [(None, 1.0 if d >= 10 else MOUTH_SHUT)]}) if has_jaw else (lambda d: {})

    def bite():
        """A bite with force behind it: a short gather, then the whole body surges forward with
        the jaws thrown wide and the head held level (not dipped: that read as a headbutt), the
        jaws snap shut on impact, a tug to the side, a pull back with a snarl."""
        gather = merge({"Hips": [(X, -5)], "Chest": [(X, -3)], "Neck": [(X, -8)], "Head": [(X, -6)]},
                       legs_pose({"HL": -14, "HR": -11, "FL": 4, "FR": 2}, {"HL": 40, "HR": 34, "FL": 10, "FR": 8}),
                       jaw(6), tail(-6, -14))
        surge = merge({"Hips": [(X, 4)], "Chest": [(X, 3)], "Neck": [(X, 4)], "Head": [(X, -14)]},
                      legs_pose({"HL": 34, "HR": 28, "FL": -12, "FR": -5}, {"FL": 18, "FR": 8}),
                      jaw(55), tail(6, 16))
        snap = merge(surge, {"Head": [(X, 18), (Z, 8)], "Neck": [(Z, 6)]})
        snap["Jaw"] = [(X, 0)] if has_jaw else []
        snap["_mouth"] = [(None, 1.0)]                    # (still there as they close: shrunk after)
        tug = merge(surge, {"Head": [(X, 14), (Z, -14)], "Neck": [(Z, -8)], "Chest": [(Z, -4)]}, tail(-12, -18))
        tug["Jaw"] = [(X, 2)] if has_jaw else []
        tug["_mouth"] = [(None, 1.0)]
        back = merge({"Neck": [(X, -6)], "Head": [(X, -4)]},
                     legs_pose({"HL": 4, "HR": 2, "FL": 0, "FR": 2}, {}), jaw(12), tail(3, 6))
        return [(0, rest, (0, 0, 0)), (6, gather, (0, 0.05 * L, 0)), (10, surge, (0, -0.3 * L, 0)),
                (12, snap, (0, -0.36 * L, 0)), (15, tug, (0, -0.33 * L, 0)), (20, back, (0, -0.08 * L, 0)),
                (28, rest, (0, 0, 0))]

    def lunge_bite():
        """The bear's bite, its whole weight thrown behind it: it crouches back on its haunches, the
        head drawn in low, then springs, the hind legs driving it forward, both forepaws off the
        ground and reaching, neck and head stretched out with the jaws wide; it lands on its
        forepaws as they snap shut on the hero, worries what it holds twice from side to side and
        drops back."""
        def paws(d):
            return {n + "_pw": [(X, d)] for n in ("FL", "FR") if n + "_pw" in rig.pose.bones}
        crouch = merge({"Hips": [(X, 5)], "Chest": [(X, 5)], "Neck": [(X, -4)], "Head": [(X, -8)]},
                       legs_pose({"HL": -34, "HR": -30, "FL": -24, "FR": -20}, {"HL": -58, "HR": -52, "FL": 14, "FR": 12}),
                       jaw(14), tail(-6, -14))
        spring = merge({"Hips": [(X, -9)], "Chest": [(X, -5)], "Neck": [(X, 8)], "Head": [(X, -16)]},
                       legs_pose({"HL": 34, "HR": 26, "FL": -46, "FR": -36}, {"HL": -6, "HR": 0, "FL": 34, "FR": 30}),
                       paws(24), jaw(48), tail(6, 14))
        reach = merge({"Hips": [(X, 2)], "Chest": [(X, 3)], "Neck": [(X, 14)], "Head": [(X, -22)]},
                      legs_pose({"HL": 46, "HR": 38, "FL": -26, "FR": -18}, {"HL": 4, "HR": 8, "FL": 6, "FR": 6}),
                      jaw(58), tail(8, 18))
        hold = merge({"Hips": [(X, 6)], "Chest": [(X, 4)], "Neck": [(X, 15)], "Head": [(X, 0)]},
                     legs_pose({"HL": 40, "HR": 34, "FL": -14, "FR": -7}, {"HL": 8, "HR": 10, "FL": 10, "FR": 10}), tail(4, 8))
        if has_jaw:
            hold.update({"Jaw": [(X, 3)], "_mouth": [(None, 1.0)]})
        tug = lambda k: merge(hold, {"Head": [(Z, 17 * k), (Y, 10 * k)], "Neck": [(Z, 10 * k)], "Chest": [(Z, 5 * k)]})  # noqa: E731
        back = merge({"Hips": [(X, -3)], "Neck": [(X, -6)], "Head": [(X, -5)]},
                     legs_pose({"HL": 6, "HR": 0, "FL": -4, "FR": 6}, {"FL": 14, "FR": 4, "HL": 6}), jaw(14), tail(3, 6))
        return [(0, rest, (0, 0, 0)), (6, crouch, (0, 0.1 * L, 0)), (8, crouch, (0, 0.105 * L, 0)), (11, spring, (0, -0.16 * L, 0)),
                (13, reach, (0, -0.33 * L, 0)), (14, hold, (0, -0.38 * L, 0)), (17, tug(1), (0, -0.36 * L, 0)),
                (20, tug(-1), (0, -0.33 * L, 0)), (26, back, (0, -0.1 * L, 0)), (33, rest, (0, 0, 0))]

    def swipe(s_):
        """The bear's paw (s_ = 1 the left, -1 the right): it shifts its weight to the other side,
        lifts the foreleg up and out with the elbow bent, the paw turned so that its inner side
        faces inward and the claws lead, then rises on its haunches and swings it round in a wide
        arc, through where the hero stands (aimed: up to two metres before its middle, at chest
        height) and on across to the other side, chest and shoulders turning with it."""
        side, other = ("FL", "FR") if s_ > 0 else ("FR", "FL")
        b_ = rig.data.bones[side + "_lo"]
        along = tuple(-(b_.tail_local - b_.head_local).normalized())    # (up the forearm: + turns the left paw inward)

        def wrist(flex, turn):
            return {side + "_lo": [(along, 0.45 * turn * s_)], side + "_pw": [(X, flex), (along, 0.55 * turn * s_)]}

        def body(rise, turn, lean, face):
            return {"Hips": [(X, -rise)], "Chest": [(X, -0.5 * rise), (Z, turn * s_), (Y, -lean * s_)],
                    "Neck": [(Z, -0.5 * turn * s_), (X, 0.45 * rise)], "Head": [(X, 0.7 * rise), (Z, face * s_)]}

        def stand(rise, d):
            # The hind legs stay under it and planted, the other foreleg reaches down.
            # (lunging, the hind foot on the blow's side stays behind, the other takes a step)
            back_ = math.degrees(math.asin(max(-0.3, min(0.6, d / rig.data.bones["HL_up"].head_local.z))))
            behind, step = ("HL", "HR") if s_ > 0 else ("HR", "HL")
            return legs_pose({behind: back_ + rise, step: 0.15 * back_ + rise - 0.3 * max(0.0, back_), other: 0.35 * back_ + rise},
                             {behind: 4, step: -0.4 * max(0.0, back_), other: 6}, names=("HL", "HR", other))

        def paw():
            return rig.matrix_world @ rig.pose.bones[side + "_pw"].tail
        knobs = [(side + "_up", X, -125, 0, 5), (side + "_up", Z, -75, 95, 5), (side + "_lo", X, 0, 80, 5)]

        def at(d):
            return (0, -d * L, 0)

        def key_(f, bodyp, d, flex, turn, roar, target, label, bend):
            base = merge(bodyp, stand(bodyp["Hips"][0][1] * -1, d * L), jaw(roar))
            # (the elbow kept about so far bent: many poses put the paw in the same place)
            c = lambda: 0.004 * abs(ang_(side) - bend)     # noqa: E731
            p = aim(merge(base, {side + "_pw": [(X, flex)]}), knobs, paw, Vector((cx_ + target[0] * s_, target[1], target[2])),
                    f"swipe {side} {label}", at(d), cost=c)
            p[side + "_lo"] = p[side + "_lo"] + wrist(0, turn)[side + "_lo"]
            p[side + "_pw"] = p[side + "_pw"] + [(along, 0.55 * turn * s_)]
            return (f, p, at(d))

        def ang_(n):
            u, l_ = rig.pose.bones[n + "_up"], rig.pose.bones[n + "_lo"]
            return math.degrees((u.tail - u.head).angle(l_.tail - l_.head))
        lift = key_(5, body(6, -8, 6, 6), -0.03, 30, 30, 8, (0.42, -0.45, 0.62), "lift", 60)
        wind = key_(9, body(20, -24, 9, 14), -0.02, 45, 80, 34, (0.72, -0.2, 1.4), "wind", 20)
        hold = (10, merge(wind[1], {"Chest": [(Z, -3 * s_)]}), wind[2])
        come = key_(12, body(23, -2, 6, 6), 0.32, 60, 90, 44, (0.62, -1.05, 1.42), "come", 12)
        blow = key_(14, body(18, 26, 0, 6), 0.52, 60, 90, 44, (0.08, -1.55, 1.15), "blow", 8)
        cross = key_(16, body(9, 36, -5, -2), 0.52, 50, 80, 30, (-0.45, -1.4, 0.75), "cross", 15)
        low_ = key_(20, body(2, 20, -5, -6), 0.42, 25, 45, 14, (-0.3, -0.95, 0.3), "low", 30)
        down = merge({"Chest": [(Z, 6 * s_)], "Neck": [(Z, 2 * s_)]}, stand(0, 0.05 * L), legs_pose({side: -14}, {side: 12}, names=(side,)), jaw(4))
        return [(0, rest, (0, 0, 0)), lift, wind, hold, come, blow, cross, low_, (27, down, at(0.14)), (34, rest, (0, 0, 0))]

    def peck():
        """The gryphon's beak: the head drawn up and back on the neck, the forelegs braced, then
        the whole front thrown straight forward and down, the beak driven in like a spear (half
        open, snapping shut on the blow), and pulled back out."""
        draw = merge({"Hips": [(X, -3)], "Chest": [(X, -6)], "Neck": [(X, -18)], "Head": [(X, -6)]},
                     legs_pose({"HL": -10, "HR": -8, "FL": 10, "FR": 8}, {"HL": 30, "HR": 26, "FL": 6, "FR": 6}),
                     jaw(10), tail(-8, -14))
        thrust = merge({"Hips": [(X, 4)], "Chest": [(X, 4)], "Neck": [(X, 10)], "Head": [(X, -4)]},
                       legs_pose({"HL": 30, "HR": 26, "FL": -18, "FR": -10}, {"FL": 15, "FR": 10}),
                       jaw(28), tail(8, 18))
        strike = merge(thrust, {"Neck": [(X, 14)], "Head": [(X, -2)]})     # (the head kept level: bent further it stabbed the ground under its chest)
        strike["Jaw"] = [(X, 0)] if has_jaw else []
        strike["_mouth"] = [(None, 1.0)]
        pull = merge({"Chest": [(X, -2)], "Neck": [(X, -10)], "Head": [(X, -6)]},
                     legs_pose({"HL": 6, "HR": 4, "FL": 0, "FR": 2}, {}), jaw(4), tail(3, 6))
        return [(0, rest, (0, 0, 0)), (7, draw, (0, 0.06 * L, 0)), (10, thrust, (0, -0.26 * L, 0)),
                (12, strike, (0, -0.32 * L, 0)), (16, strike, (0, -0.3 * L, 0)), (21, pull, (0, -0.06 * L, 0)),
                (28, rest, (0, 0, 0))]

    def breath():
        """A dragon's breath (DragonBreath; CreatureAnim's impact at 0.7 s: the stream starts
        there): rearing back with the chest swelling and the head thrown up (the drawn breath),
        then the neck snaps forward and down, the jaws wide, and holds there for the stream's 2.4
        s, the head sweeping slowly from side to side; the jaws close and it settles."""
        inhale = merge({"Hips": [(X, -4)], "Chest": [(X, -10)], "Neck": [(X, -32)], "Head": [(X, -18)]},
                       legs_pose({"HL": -8, "HR": -8, "FL": 12, "FR": 12}, {"HL": 28, "HR": 28}), jaw(12), tail(-10, -18))
        keys = [(0, rest, (0, 0, 0)), (14, inhale, (0, 0.08 * L, 0))]
        for i, f in enumerate(range(17, 17 + 58, 6)):
            sweep = 10 * math.sin(i / 9 * 2 * math.pi)
            blast = merge({"Hips": [(X, 4)], "Chest": [(X, 5), (Z, 0.4 * sweep)], "Neck": [(X, 20), (Z, sweep)],
                           "Head": [(X, 6), (Z, 0.5 * sweep)]},
                          legs_pose({"HL": 14, "HR": 14, "FL": -12, "FR": -12}, {"FL": 14, "FR": 14}), jaw(48), tail(6, 12))
            keys.append((f, blast, (0, -0.06 * L, 0)))
        close = merge({"Neck": [(X, 6)], "Head": [(X, 2)]}, legs_pose({"FL": -4, "FR": -4}, {}), jaw(4), tail(2, 4))
        keys += [(82, close, (0, -0.03 * L, 0)), (92, rest, (0, 0, 0))]
        return keys

    def aim(base, knobs, measure, target, label, loc=(0, 0, 0), cost=None):
        """The pose (base plus one angle per knob (bone, axis, lo, hi, step)) that brings measure()
        nearest the target point: an attack that lands where the player stands (loc: the body
        shifted so, as the clip will key it). Coordinate descent: each knob scanned over its range
        in turn, the others held, until nothing improves (a grid over all of them took minutes)."""
        def pose_of(vs):
            p = merge(base, {})
            for (bone, axis, *_r), v in zip(knobs, vs):
                p.setdefault(bone, []).append((axis, float(v)))
            return p

        def err_of(vs):
            set_pose(rig, pose_of(vs), loc)
            return (measure() - target).length + (cost() if cost else 0.0)
        def descend(vals):
            best_err = err_of(vals)
            for fine in (1.0, 0.25):
                for _round in range(8):
                    improved = False
                    for i, (_b, _a, lo, hi, st) in enumerate(knobs):
                        span = np.arange(lo, hi + 1e-6, st) if fine == 1.0 else \
                            np.arange(max(lo, vals[i] - st), min(hi, vals[i] + st) + 1e-6, st * fine)
                        for v in span:
                            trial = vals[:i] + [float(v)] + vals[i + 1:]
                            e = err_of(trial)
                            if e < best_err - 1e-4:
                                best_err, vals, improved = e, trial, True
                    if not improved:
                        break
            return best_err, vals
        # From the middle and from a few spread starts (one descent can stall in a fold).
        rng_ = np.random.default_rng(7)
        starts = [[0.0 if lo <= 0 <= hi else 0.5 * (lo + hi) for _b, _a, lo, hi, _s in knobs]]
        starts += [[float(rng_.uniform(lo, hi)) for _b, _a, lo, hi, _s in knobs] for _i in range(8)]
        best_err, vals = min((descend(v) for v in starts), key=lambda r: r[0])
        set_pose(rig, pose_of(vals), loc)
        got = measure()
        print(f"AIM {label}: {[(k[0], k[1], round(v)) for k, v in zip(knobs, vals)]} off by {best_err:.2f} m",
              tuple(round(c, 2) for c in got), "for", tuple(round(c, 2) for c in target))
        return pose_of(vals)

    # Where a player stands to fight it: in front of its forelegs (strike: that far ahead of its
    # middle, a share of the length; the dragons' collision radius keeps players about there).
    ahead = float(OPT.get("strike", 0.34)) * L
    cx_ = rig.data.bones["Hips"].head_local.x

    def snout():
        return rig.matrix_world @ rig.pose.bones["Snout"].head

    def dragon_bite():
        """It stays where it stands: rears, the chest lifting and the long neck drawn up and back,
        then strikes down with the neck, the snout landing on a player's chest in front of its
        forelegs (aimed), a short worrying tug, and it settles."""
        rear = merge({"Chest": [(X, -10)], "Neck": [(X, -14)], "Head": [(X, -12)]},
                     legs_pose({"HL": 4, "HR": 4, "FL": -8, "FR": -8}, {"HL": 10, "HR": 10}), tail(-6, -12))
        lean = merge({"Chest": [(X, 4)]}, legs_pose({"FL": 4, "FR": 4, "HL": -2, "HR": -2}, {"FL": 10, "FR": 10}),
                     tail(6, 12))
        target = Vector((cx_, -ahead, 0.085 * L))
        knobs = [("Chest", X, -20, 8, 4), ("Neck", X, -20, 100, 4), ("Head", X, -30, 100, 5)]
        if "Neck2" in rig.pose.bones:
            knobs.insert(2, ("Neck2", X, -20, 100, 4))
        if "Neck3" in rig.pose.bones:
            knobs.insert(3, ("Neck3", X, -20, 100, 4))

        def snout_dir():
            # (The head pointing down and forward as it lands: not folded back under the neck.)
            h = rig.matrix_world @ rig.pose.bones["Head"].head
            d = (snout() - h).normalized()
            return 0.6 * (1.0 - d.dot(Vector((0, -0.6, -0.8))))
        strike = aim(lean, knobs, snout, target, "bite", cost=snout_dir)
        tug = merge(strike, {"Head": [(Z, 8)], "Neck": [(Z, 5), (X, -4)]})
        half = merge({"Chest": [(X, 1)]}, {k: [(a, d * 0.4) for a, d in strike[k]] for k in ("Neck", "Neck2", "Neck3", "Head") if k in strike})
        return [(0, rest, (0, 0, 0)), (9, rear, (0, 0, 0)), (15, strike, (0, 0, 0)), (18, tug, (0, 0, 0)),
                (26, half, (0, 0, 0)), (36, rest, (0, 0, 0))]

    def dragon_breath_low():
        """The breath on a fighter at its feet (DragonBreath at melee range, Enemy picks it): the
        same drawn breath, then the head held high over the player and pointed down at them
        (aimed: the snout above and before them, looking at their feet), the stream poured down
        on them, the head sweeping a little."""
        keys = [k for k in breath() if k[0] <= 14]
        knobs = [("Chest", X, -20, 8, 4), ("Neck", X, -30, 80, 4), ("Head", X, -20, 110, 5)]
        if "Neck2" in rig.pose.bones:
            knobs.insert(2, ("Neck2", X, -30, 100, 4))
        if "Neck3" in rig.pose.bones:
            knobs.insert(3, ("Neck3", X, -30, 100, 4))
        on = Vector((cx_, -ahead, 0.02 * L))

        def look_down():
            h = rig.matrix_world @ rig.pose.bones["Head"].head
            d = (snout() - h).normalized()
            return 3.0 * (1.0 - d.dot((on - snout()).normalized()))
        base = merge(legs_pose({"HL": 10, "HR": 10, "FL": -6, "FR": -6}, {"FL": 10, "FR": 10}), jaw(48), tail(6, 12))
        pour = aim(base, knobs, snout, Vector((cx_, -0.7 * ahead, 0.2 * L)), "breath low", cost=look_down)
        for i, f in enumerate(range(17, 17 + 58, 6)):
            sweep = 6 * math.sin(i / 9 * 2 * math.pi)
            keys.append((f, merge(pour, {"Neck": [(Z, sweep)], "Head": [(Z, 0.5 * sweep)]}), (0, 0, 0)))
        close = merge({"Neck": [(X, 6)], "Head": [(X, 2)]}, legs_pose({"FL": -4, "FR": -4}, {}), jaw(4), tail(2, 4))
        keys += [(82, close, (0, 0, 0)), (92, rest, (0, 0, 0))]
        return [(f, p_, (0, 0, 0)) for f, p_, _l in keys]

    def dragon_claw(s_):
        """A foreclaw (s_ = 1 the left, -1 the right) in three moves: the foreleg lifted forward and
        up out to its own side, the hand turned sideways (the claws edge on), then swept across to
        the other side through where a player stands (aimed), the chest turning with it; the left
        claw sweeps to the right, the right to the left. Its forelegs are short for its long neck:
        it lunges a little into the sweep, the hind feet and the other forefoot staying planted
        (those legs swung back as far as the body goes forward)."""
        side, other = ("FL", "FR") if s_ > 0 else ("FR", "FL")
        b_ = rig.data.bones[side + "_lo"]
        along = tuple((b_.tail_local - b_.head_local).normalized())   # the forearm's own axis (the twist)
        body = lambda turn, lean: {"Chest": [(X, -6), (Z, turn * s_), (Y, -lean * s_)], "Neck": [(Z, 0.5 * turn * s_)],
                                   "Head": [(X, -6)]}

        def plant(d):
            # The planted legs swung back by as much as the body moved forward (d).
            sw = {n: math.degrees(math.asin(min(0.9, d / max(0.2, rig.data.bones[n + "_up"].head_local.z))))
                  for n in (other, "HL", "HR")}
            return legs_pose({n: a + (4 if n == other else 2) for n, a in sw.items()}, {other: 8, "HL": 10, "HR": 10})
        lunge = 0.06 * L

        def at(f):
            return (0, -lunge * f, -0.02 * L * f)

        def leg(swing, out, bend, twist):
            p = legs_pose({side: swing}, {side: bend})
            p[side + "_up"].append((Z, out * s_))
            if twist:
                p[side + "_lo"].append((along, twist * s_))
            return p
        lift = merge(body(-8, 8), plant(0.2 * lunge), leg(-70, 30, 45, 0), tail(-6 * s_))
        turn = merge(body(-12, 10), plant(0.4 * lunge), leg(-78, 45, 30, 70), tail(-8 * s_))

        def paw():
            return rig.matrix_world @ rig.pose.bones[side + "_lo"].tail
        knobs = [("Chest", X, -6, 24, 3), ("Chest", Z, -30, 30, 3), (side + "_up", X, -120, -20, 5),
                 (side + "_up", Z, -80, 80, 5), (side + "_lo", X, -20, 50, 5)]
        aim_y = -0.9 * ahead      # (the claws reach out past the wrist)
        # The sweep: in front of the player (mid), then on past to the other side (across).
        mid = aim(merge(body(0, 2), plant(lunge), tail(6 * s_)), knobs, paw,
                  Vector((cx_, aim_y, 0.08 * L)), "claw %s" % side, at(1))
        mid[side + "_lo"] = mid[side + "_lo"] + [(along, 70 * s_)]
        across = aim(merge(body(0, -2), plant(lunge), tail(10 * s_)), knobs, paw,
                     Vector((cx_ - s_ * 0.06 * L, aim_y + 0.05 * L, 0.06 * L)), "claw %s across" % side, at(1))
        across[side + "_lo"] = across[side + "_lo"] + [(along, 60 * s_)]
        down = merge(body(6, 0), plant(0.3 * lunge), leg(-20, -15, 20, 20), tail(4 * s_))
        return [(0, rest, (0, 0, 0)), (8, lift, at(0.2)), (12, turn, at(0.4)), (17, mid, at(1)),
                (20, across, at(1)), (30, down, at(0.3)), (40, rest, (0, 0, 0))]

    if style == "swipe":
        # The bear: a swipe with the left paw, one with the right, and a bite (CreatureAnim picks
        # one of attack, attack2, attack3 each time; on the move only the bite, the legs running on).
        clip(rig, "attack2", swipe(-1))
        clip(rig, "attack3", lunge_bite())
        keys = swipe(1)
    elif style == "dragon":
        # A dragon, standing its ground: it bites down with its long neck, or rakes with a
        # foreclaw (left or right); and it breathes (a clip of its own, played by its ability).
        clip(rig, "attack2", dragon_claw(1))
        clip(rig, "attack3", dragon_claw(-1))
        clip(rig, "breath", [(f, p, (0, 0, 0)) for f, p, _l in breath()])
        clip(rig, "breath_low", dragon_breath_low())
        keys = dragon_bite()
    elif style == "peck":
        keys = peck()
    elif style == "gore":
        # Head down, charge a step and toss the tusks up.
        down = merge({"Neck": [(X, 22)], "Head": [(X, 15)]},
                     legs_pose({"HL": -12, "HR": -12, "FL": 8, "FR": 8}, {"HL": 25, "HR": 25}))
        thrust = merge({"Neck": [(X, 18)], "Head": [(X, 10)], "Hips": [(X, 4)]},
                       legs_pose({"HL": 28, "HR": 25, "FL": -22, "FR": -18}, {"FL": 25, "FR": 20}))
        toss = merge({"Neck": [(X, -22)], "Head": [(X, -28)], "Hips": [(X, -4)]},
                     legs_pose({"HL": 15, "HR": 15, "FL": -10, "FR": -12}, {"FL": 10}))
        keys = [(0, rest, (0, 0, 0)), (5, down, (0, 0.05 * L, 0)), (9, thrust, (0, -0.14 * L, 0)),
                (12, toss, (0, -0.16 * L, 0)), (19, rest, (0, 0, 0))]
    elif OPT.get("hock") == "1" and has_jaw:
        keys, slash = wolf_bites(rig, tail)
        clip(rig, "attack2", slash, ground=None)
    else:
        keys = bite()
    clip(rig, "attack", keys, ground=None if OPT.get("hock") == "1" and has_jaw and style == "bite" else "feet")
    hit = merge({"Hips": [(Z, 4)], "Neck": [(X, -10), (Z, -8)], "Head": [(X, -12)]},
                legs_pose({"FL": -6, "FR": -6, "HL": -4, "HR": -4}, {"HL": 15, "HR": 15}), tail(-12))
    clip(rig, "hit", [(0, rest, (0, 0, 0)), (3, hit, (0, 0.05 * L, 0)), (10, rest, (0, 0, 0))])
    for name, side in (("death", 1), ("death2", -1)):
        if "WingL1" in rig.pose.bones:
            dragon_death(rig, name, side, tail)
        elif OPT.get("lie") == "side":
            side_death(rig, name, side, tail)
        else:
            quad_death(rig, name, side, tail)
    return {"walk": walk, "run": run}


def quad_death(rig, name, s, tail):
    """Stagger, the legs give way and fold under, the body collapses onto its belly and slumps
    a little to one side, the head sinks to the ground. (Rolled fully onto the side, the stiff
    legs stuck out like a toy's.) s = +1 slumps to the left (+X), -1 to the right."""
    L = LEN
    stagger = merge({"Neck": [(X, -18)], "Head": [(X, -14)], "Hips": [(Z, 5 * s)]},
                    legs_pose({"FL": -6, "FR": -4, "HL": 8, "HR": 6}, {}), tail(-15))
    # Lying like a dog: forelegs stretched forward flat on the ground, hind legs folded flat
    # (thigh forward, the lower leg back under it); the lower side's legs a little out.
    low = "L" if s > 0 else "R"

    def lying_legs(k):
        p = {}
        for n in ("FL", "FR", "HL", "HR"):
            out = (14 if n[1] == low else -6) * -s
            if n[0] == "F":
                p[n + "_up"] = [(X, -62 * k), (Y, out * k)]
                p[n + "_lo"] = [(X, -22 * k)]
            else:
                p[n + "_up"] = [(X, -68 * k), (Y, out * k)]
                p[n + "_lo"] = [(X, 150 * k)]
        return p
    buckle = merge({"Neck": [(X, 10)], "Head": [(X, 4)], "Hips": [(Y, 8 * s)]}, lying_legs(0.55), tail(0, 10))
    lie_legs = lying_legs(1.0)
    lie = merge({"Hips": [(Y, 26 * s)], "Chest": [(Y, 6 * s)]}, lie_legs, tail(-25 * s, -20 * s))
    # Ground the body first (head at rest), then bend the neck until the head lies on that
    # ground (searching with the head included in the grounding let a long snout prop up the
    # whole body).
    lie["Neck"] = [(Z, 12 * s), (X, 15)]
    loc = grounded(rig, lie, (0, 0.02 * L, 0))
    head_low = lambda: min(rig.pose.bones["Head"].tail.z, rig.pose.bones["Head"].head.z)  # noqa: E731
    # (A two-part neck bends at both joints, half as far: all of it at the base tore the skin
    # there and the wing roots beside it.)
    neck2 = ("Neck2",) if "Neck2" in rig.pose.bones else ()
    ang = search(rig, merge(lie, {"Neck": [(Z, 12 * s)]}), loc, "Neck", X, -10, 45 if neck2 else 80, head_low,
                 0.06 * H, 3.0, also=neck2)
    lie["Neck"] = [(Z, 12 * s), (X, ang)]
    for n in neck2:
        lie[n] = [(X, ang)]
    lie["Head"] = [(X, 10), (Y, 18 * s)]
    loc = grounded(rig, lie, loc)
    settle = merge(lie, {"Hips": [(Y, -5 * s)], "Neck": [(X, -8)]})
    clip(rig, name, [(0, {}, (0, 0, 0)), (4, stagger, grounded(rig, stagger, (0, 0.04 * L, 0))),
                     (12, buckle, grounded(rig, buckle, (0, 0.03 * L, 0))),
                     (19, settle, grounded(rig, settle, loc)), (24, lie, loc), (40, lie, loc)], ground=None)


def side_death(rig, name, s, tail):
    """A heavy, pillar-legged animal's death (the bear): the head thrown up, the forelegs give way
    and it goes down on its wrists, the hindquarters follow, then it rolls over onto its side
    (s = +1 the left, +X, -1 the right), the legs flopping down after the body and the head last.
    Every leg ends lying on the ground, laid there by a search (the lower ones flat, the upper
    ones hanging down over them until the paw touches): held out stiffly, they stuck up in the air."""
    L = LEN
    Wn, names = SKIN
    dom = np.array(names)[np.argmax(Wn, axis=1)]
    sub = np.arange(NW)[:: max(1, NW // 6000)]
    part = lambda *bs: sub[np.isin(dom[sub], bs)]       # noqa: E731
    core = part("Hips", "Chest")
    low = "L" if s > 0 else "R"

    def on_ground(pose, loc, idx, sink=0.0):
        """loc at the height where the lowest of these vertices is `sink` under the ground."""
        loc = Vector(loc)
        set_pose(rig, pose, loc)
        loc.z -= float(lbs(rig, idx)[:, 2].min()) + sink
        return loc

    def lying(idx):
        h = lbs(rig, idx)[:, 2]
        return float(np.maximum(h, 0.0).mean() + 6.0 * max(0.0, -h.min() - 0.02 * H))

    # Lying: rolled fully over (a little more at the shoulders), the back a little bent.
    lie = {"Hips": [(Y, 84 * s)], "Chest": [(Y, 5 * s), (X, 5)]}
    loc = on_ground(lie, (0, 0.02 * L, 0), core, 0.02 * H)
    # The legs loosely bent, the upper ones a little behind the lower so they don't lie in them.
    for n, swing, bend in (("F" + low, -34, 26), ("H" + low, -34, -40),
                           ("F" + ("R" if low == "L" else "L"), -8, 40), ("H" + ("R" if low == "L" else "L"), -8, -26)):
        lie = merge(lie, legs_pose({n: swing}, {n: bend}, names=(n,)))
        if n + "_pw" in names:
            lie[n + "_pw"] = [(X, 40)]                     # (the wrist limp)
        idx = part(n + "_up", n + "_lo", n + "_pw")
        for bone, lo, hi in ((n + "_up", -62, 20), (n + "_lo", -40, 25)):
            ang = search(rig, lie, loc, bone, Y, *sorted((lo * s, hi * s)), lambda: lying(idx), 0.0, 2.0)
            print(f"LIE {name} {bone} {ang:.0f}")
            lie = merge(lie, {bone: [(Y, ang)]})
    # Neck and head: bent sideways (down, now) until they lie on the ground, the nose a little in.
    lie = merge(lie, {"Neck": [(X, 10)], "Head": [(X, 8)]}, tail(-10 * s, -10 * s))
    for bone, idx in (("Neck", part("Neck")), ("Head", part("Head", "Jaw"))):
        ang = search(rig, lie, loc, bone, Z, -45, 45, lambda: lying(idx), 0.0, 1.5)
        print(f"LIE {name} {bone} {ang:.0f}")
        lie = merge(lie, {bone: [(Z, ang)]})
    jaw = (lambda d: {"Jaw": [(X, d)], "_mouth": [(None, 1.0 if d >= 10 else MOUTH_SHUT)]}) if "Jaw" in rig.pose.bones else (lambda d: {})

    fore = ("FL", "FR")
    hurt = merge({"Hips": [(X, -5)], "Chest": [(X, -4), (Y, -4 * s)], "Neck": [(X, -20), (Z, -12 * s)], "Head": [(X, -16)]},
                 legs_pose({"FL": -8, "FR": 2, "HL": -6, "HR": 4}, {"HL": -8, "HR": -4}), jaw(34), tail(-10))
    # Down in front, on the wrists.
    kneel = merge({"Hips": [(X, 17), (Y, 5 * s)], "Chest": [(X, 3)], "Neck": [(X, -4), (Z, 6 * s)], "Head": [(X, 2)]},
                  legs_pose({"F" + low: -64, "F" + ("R" if low == "L" else "L"): -54, "HL": -6, "HR": 2},
                            {"FL": 128, "FR": 118, "HL": -16, "HR": -10}), jaw(20), tail(4))
    # The hindquarters too, and already going over.
    down = merge({"Hips": [(X, 3), (Y, 24 * s)], "Chest": [(X, 3), (Y, 4 * s)], "Neck": [(X, 6), (Z, 4 * s)], "Head": [(X, 6)]},
                 legs_pose({"FL": -68, "FR": -68, "HL": -58, "HR": -58}, {"FL": 128, "FR": 128, "HL": -110, "HR": -110}), jaw(14))

    def between(a, b, k):
        return merge(scaled(a, 1.0 - k), scaled(b, k))
    # Over onto the side: the legs lag behind the body, still in the air as it lands.
    legs = [n for n in names if n[:2] in ("FL", "FR", "HL", "HR")]
    over = between(down, lie, 0.62)
    land = {k: v for k, v in lie.items() if k not in legs}
    land = merge(land, {k: v for k, v in between(down, lie, 0.6).items() if k in legs}, jaw(8))
    land["Neck"] = land["Neck"] + [(Z, -12 * s)]            # (the head comes down last)
    land["Head"] = land["Head"] + [(Z, -8 * s)]
    up_l = [n for n in legs if n[1] != low and n.endswith("_up")]
    bounce = merge(lie, {"Hips": [(Y, -4 * s)]}, {n: [(Y, 9 * s)] for n in up_l}, jaw(5))
    every = sub

    def sunk(pose, loc, k):
        """The height between standing on whatever is lowest (0) and lying on the trunk (1): the legs
        give under it as it goes down (held up by them, it hung in the air as it rolled over)."""
        a_, b_ = on_ground(pose, loc, every), on_ground(pose, loc, core, 0.02 * H)
        return a_.lerp(b_, k)
    keys = [(0, {}, (0, 0, 0)), (5, hurt, on_ground(hurt, (0, 0.05 * L, 0), every)),
            (12, kneel, on_ground(kneel, (0, 0.0, 0), every)),
            (18, down, sunk(down, (0.02 * L * s, 0.0, 0), 0.45)),
            (22, over, sunk(over, (0.06 * L * s, 0.01 * L, 0), 0.9))]
    x = 0.09 * L * s                                       # (it falls to that side)
    rest = Vector((x, loc.y, loc.z))
    keys += [(26, land, on_ground(land, rest, core, 0.03 * H)), (30, bounce, rest + Vector((0, 0, 0.012 * H))),
             (34, merge(lie, jaw(3)), rest), (44, merge(lie, jaw(3)), rest)]
    clip(rig, name, keys, ground=None)


def lbs(rig, idx):
    """The posed positions of welded vertices idx (armature space), skinned here (linear blend,
    as the game does) instead of evaluating the whole mesh: the death's searches pose it
    thousands of times."""
    Wn, names = SKIN
    P = np.zeros((len(idx), 3))
    V = np.c_[WCO[idx], np.ones(len(idx))]
    for bi, n in enumerate(names):
        w = Wn[idx, bi]
        if not w.any():
            continue
        pb = rig.pose.bones[n]
        M = np.array(pb.matrix @ rig.data.bones[n].matrix_local.inverted())
        P += w[:, None] * (V @ M.T)[:, :3]
    return P


def scaled(pose, k):
    """The pose with every angle times k (a share of the way there)."""
    return {b: [(a, d * k) for a, d in v] for b, v in pose.items()}


def dragon_death(rig, name, s, tail):
    """A winged dragon's death: it rears with the wings flung up, then collapses where it
    stands, onto its belly, slumping a little to one side (s = +1 the left, +X, -1 the right),
    and ends with everything flat on the ground: the legs sprawled out, the wings fallen open to
    both sides, the neck and the tail laid out, the head flat. (Toppled onto its side, the wide
    body, the wing roots and the upper legs made a heap.) Each part is laid down by a search
    (lbs): as low as it goes on average without sinking in."""
    L = LEN
    Wn, names = SKIN
    dom = np.array(names)[np.argmax(Wn, axis=1)]
    sub = np.arange(NW)[:: max(1, NW // 5000)]          # (every so many: the searches' sample)
    part = lambda *bs: sub[np.isin(dom[sub], bs)]       # noqa: E731
    core = part("Hips", "Chest")

    def ground_loc(pose, loc, idx):
        loc = Vector(loc)
        set_pose(rig, pose, loc)
        loc.z -= float(lbs(rig, idx)[:, 2].min())
        return loc

    # Collapsed on the belly, slumped a little to one side, the chest sunk lower than the hips.
    body = {"Hips": [(Y, 10 * s)], "Chest": [(Y, 6 * s), (X, 4)]}
    loc = ground_loc(body, (0, 0.03 * L, 0), core)

    def flatness(idx):
        # Lying on the ground: as low as it goes on average (touching at one point, a tail still
        # arched up into the air), none of it under the ground.
        # (A hand's breadth under it is let be: the terrain hides it, and a wing's membrane,
        # hanging below its bones, kept the whole wing off the ground.)
        h = lbs(rig, idx)[:, 2]
        return float(np.maximum(h, 0.0).mean() + 8.0 * max(0.0, -h.min() - 0.01 * H))

    def along(bone):
        b_ = rig.data.bones[bone]
        return tuple((b_.tail_local - b_.head_local).normalized())     # (a turn about its own length)

    def pair(pose, k1, k2, idx, label):
        """Two angles searched together (one at a time, the first laid flat drove the second
        into the ground or up into the air: the neck's S): k = (bone, axis, lo, hi, step)."""
        best = (1e9, 0.0, 0.0)
        for a1 in np.arange(k1[2], k1[3] + 1e-6, k1[4]):
            p1 = merge(pose, {k1[0]: [(k1[1], float(a1))]})
            for a2 in np.arange(k2[2], k2[3] + 1e-6, k2[4]):
                set_pose(rig, merge(p1, {k2[0]: [(k2[1], float(a2))]}), loc)
                c = flatness(idx)
                if c < best[0]:
                    best = (c, float(a1), float(a2))
        print(f"LAY {name} {label} {best[1]} {best[2]}")
        return merge(pose, {k1[0]: [(k1[1], best[1])]}, {k2[0]: [(k2[1], best[2])]})

    def lay(pose, bone, axis, lo, hi, idx, target, also=(), step=3.0):
        """The angle for bone (and `also`) laying the part (idx) flattest on the ground."""
        ang = search(rig, pose, loc, bone, axis, lo, hi, lambda: flatness(idx), 0.0, step, also=also)
        print(f"LAY {name} {bone} {axis} {ang}")
        return merge(pose, {b_: [(axis, ang)] for b_ in (bone, *also)})

    g = 0.0
    # The legs sprawled flat: the forelegs reaching forward, the hind legs out behind, each
    # splayed out to its side and its lower part laid down.
    for n in ("FL", "FR", "HL", "HR"):
        sx = 1 if n[1] == "L" else -1
        idx = part(n + "_up", n + "_lo")
        if n[0] == "F":
            body = lay(body, n + "_up", X, -100, 0, idx, g)
        else:
            body = lay(body, n + "_up", X, 0, 100, idx, g)
        body = lay(body, n + "_up", Y, *sorted((0, sx * 60)), idx, g)
        body = lay(body, n + "_lo", X, -60, 120, idx, g)
    # The wings fallen open to both sides: the inner half down over the flank, the outer half
    # laid out on the ground, swept back a little.
    for side, sx in (("L", 1), ("R", -1)):
        w1, w2 = "Wing%s1" % side, "Wing%s2" % side
        # (both halves together: lowered alone, the inner half drove the tip into the ground),
        # then turned about its length so the membrane lies flat, not on edge
        body = pair(body, (w1, Y, *sorted((0, sx * 150)), 5), (w2, Y, *sorted((-sx * 60, sx * 120)), 5),
                    part(w1, w2), side + " wing")
        body = lay(body, w1, along(w1), -60, 60, part(w1, w2), g)
        body = pair(body, (w1, Y, *sorted((-sx * 30, sx * 30)), 3), (w2, Y, *sorted((-sx * 40, sx * 40)), 3),
                    part(w1, w2), side + " wing again")
        body = lay(body, w1, X, -60, 20, part(w1, w2), g)
    # Neck and head stretched out on the ground (bent at both joints), turned a little to the
    # slumped side, the head laid flat; the tail laid out, curving a little the same way.
    neck2 = tuple(n for n in ("Neck2", "Neck3") if n in rig.pose.bones)
    body = merge(body, {"Neck": [(Z, 12 * s)], "Head": [(Y, 15 * s)]})
    neck = part("Neck", *neck2)                        # (the head laid after: counted in, it
                                                          # kept the whole neck up off the ground)
    if len(neck2) == 2:
        # Down at the base and straightened at the joints, all three searched together: one
        # angle for all bent it into an S, rising off the shoulders and curling down to the
        # head; one joint at a time arched it.
        best = (1e9, 0, 0, 0)
        for a1 in range(0, 91, 6):
            for a2 in range(-60, 61, 10):
                for a3 in range(-60, 61, 10):
                    set_pose(rig, merge(body, {"Neck": [(X, a1)], "Neck2": [(X, a2)], "Neck3": [(X, a3)]}), loc)
                    c = flatness(neck)
                    if c < best[0]:
                        best = (c, a1, a2, a3)
        print(f"LAY {name} neck {best[1:]}")
        body = merge(body, {"Neck": [(X, float(best[1]))]})
        body = pair(body, ("Neck2", X, best[2] - 9, best[2] + 9, 3), ("Neck3", X, best[3] - 9, best[3] + 9, 3),
                    neck, "neck tip")
    elif neck2:
        body = pair(body, ("Neck", X, -10, 90, 4), ("Neck2", X, -70, 70, 4), neck, "neck")
    else:
        body = lay(body, "Neck", X, -20, 80, neck, g)
    body = lay(body, "Head", X, -40, 60, part("Head"), g)
    body = lay(body, "Head", along("Head"), -90, 90, part("Head"), g)      # (on its side: the crest flat)
    if "Tail1" in rig.pose.bones:
        body = merge(body, {"Tail1": [(Z, -10 * s)], "Tail2": [(Z, -16 * s)]})
        body = lay(body, "Tail1", X, -30, 40, part("Tail1", "Tail2"), g, also=("Tail2",))
    lie = body
    loc = ground_loc(lie, loc, core)                      # (the body itself on the ground)
    set_pose(rig, lie, loc)
    print(f"DEATH {name} lowest point {float(lbs(rig, sub)[:, 2].min()):.2f} m")
    print(f"DEATH {name} lies at {tuple(round(c, 2) for c in loc)}")
    for lab, bs in (("body", ("Hips", "Chest")), ("neck", ("Neck", "Neck2", "Neck3")), ("head", ("Head",)),
                    ("wings", ("WingL1", "WingL2", "WingR1", "WingR2")), ("tail", ("Tail1", "Tail2")),
                    ("legs", tuple(n + e for n in ("FL", "FR", "HL", "HR") for e in ("_up", "_lo")))):
        h = lbs(rig, part(*bs))[:, 2]
        print(f"DEATH {name} {lab}: mean {h.mean():.2f} m, top {np.quantile(h, 0.98):.2f} m")
    rear = merge({"Chest": [(X, -8)], "Neck": [(X, -20)], "Head": [(X, -14)], "Hips": [(Z, 4 * s)]},
                 legs_pose({"FL": -10, "FR": -8, "HL": 8, "HR": 6}, {}), tail(-12),
                 {"WingL1": [(Y, -15)], "WingR1": [(Y, 15)]})
    tip = scaled(lie, 0.45)                                # the legs giving way
    hit = scaled(lie, 0.9)
    k0 = Vector((0, 0.04 * L, 0))
    clip(rig, name, [(0, {}, (0, 0, 0)), (5, rear, tuple(ground_loc(rear, k0, sub))),
                     (12, tip, tuple(ground_loc(tip, k0.lerp(loc, 0.4), sub))),
                     (18, hit, tuple(ground_loc(hit, loc, sub))),
                     (24, lie, tuple(loc)), (40, lie, tuple(loc))], ground=None)


# ============================================================================================
# Bugs and crabs: legs radiating from a body
# ============================================================================================

def thickness():
    """Per welded vertex: distance through the mesh along the inward normal (smoothed)."""
    from mathutils.bvhtree import BVHTree
    me = mesh_obj.data
    bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices[:] for p in me.polygons])
    t = np.full(NW, np.nan)
    for v in me.vertices:
        w = WELD[v.index]
        if not np.isnan(t[w]):
            continue
        n = -v.normal
        hit = bvh.ray_cast(v.co + n * 1e-3, n, H)
        t[w] = hit[3] if hit[0] is not None else np.nan
    t = np.where(np.isnan(t), np.nanmedian(t), t)
    for _ in range(4):
        S = np.zeros(NW)
        deg = np.zeros(NW)
        np.add.at(S, E0, t[E1])
        np.add.at(S, E1, t[E0])
        np.add.at(deg, E0, 1)
        np.add.at(deg, E1, 1)
        t = 0.5 * t + 0.5 * S / np.maximum(deg, 1)
    return t


def bug():
    global ROOT, FEET, FEET_Z
    c = np.array([np.median(WCO[:, 0]), np.median(WCO[:, 1])])
    rxy = np.linalg.norm(WCO[:, :2] - c, axis=1)
    # Limbs radiate from the body: seen from above each one keeps its direction. The body ends
    # where the vertices stop covering all directions; the limbs are the peaks of the direction
    # histogram outside it (islands and thickness both failed on the spider: its legs touch).
    az = np.arctan2(WCO[:, 1] - c[1], WCO[:, 0] - c[0])
    rmax = rxy.max()
    core_r = float(OPT["core"]) * rmax if "core" in OPT else 0.5 * rmax
    if "core" not in OPT:
        for r in np.linspace(0.1, 0.8, 36) * rmax:
            ring = (rxy > r) & (rxy < r + 0.04 * rmax)
            if ring.sum() < 10:
                continue
            cover = len(np.unique(((az[ring] + math.pi) / (2 * math.pi / 72)).astype(int))) / 72
            if cover < 0.55:
                core_r = r
                break
    # Above the body's top counts as limb too (claws raised over the shell, spider knees).
    body_top = float(np.quantile(WCO[rxy < 0.5 * core_r, 2], 0.95)) + 0.03 * H
    out = (rxy > core_r) | (WCO[:, 2] > body_top)
    nb = 90
    hist, _ = np.histogram(az[out], bins=nb, range=(-math.pi, math.pi), weights=rxy[out] - core_r)
    h = (np.roll(hist, 1) + 2 * hist + np.roll(hist, -1)) / 4
    want = int(OPT.get("limbs", 8))
    peaks = []
    for i in np.argsort(-h):
        if h[i] < max(np.roll(h, 1)[i], np.roll(h, -1)[i]):
            continue
        if all(min(abs(i - j), nb - abs(i - j)) >= 3 for j in peaks):
            peaks.append(int(i))
        if len(peaks) == want:
            break
    pang = np.array([-math.pi + (i + 0.5) * 2 * math.pi / nb for i in peaks])
    diff = np.abs((az[:, None] - pang[None, :] + math.pi) % (2 * math.pi) - math.pi)
    owner = np.argmin(diff, axis=1)
    owner[~out | (diff.min(axis=1) > math.radians(float(OPT.get("spread", 22))))] = -1
    # A limb that is its own piece outside the body goes wholly to the direction holding most
    # of it (a crab's claw arm passes over a leg's direction); pieces where several limbs touch
    # keep the split by direction.
    for comp in components(out):
        own = owner[comp]
        own = own[own >= 0]
        if len(own) == 0:
            continue
        cnt = np.bincount(own, minlength=len(peaks))
        if cnt.max() > 0.7 * len(own):
            owner[comp] = int(np.argmax(cnt))
    core = owner < 0
    print(f"BUG core radius {core_r:.2f} ({core_r / rmax:.2f}) limbs {len(peaks)} at {np.round(np.degrees(pang)).astype(int).tolist()}")
    zc = float(np.median(WCO[core & (rxy < core_r), 2]))
    body_bottom = float(np.quantile(WCO[core & (rxy < core_r), 2], 0.03))
    limbs = []
    for k in range(len(peaks)):
        isl = np.nonzero(owner == k)[0]
        if len(isl) < 10:
            continue
        r = rxy[isl]
        t = (r - core_r) / max(r.max() - core_r, 1e-6)
        # Along the surface from the body (legs that drop straight down at the end keep their
        # foot as the tip); pieces not connected inside the sector keep the radial measure.
        src = isl[t < 0.06]
        d = geodesic(isl, src if len(src) else isl[[int(np.argmin(t))]])
        ok = np.isfinite(d)
        if ok.sum() > 0.7 * len(isl):
            tg = d / max(d[ok].max(), 1e-6)
            t = np.where(ok, tg, t)
        joints = []
        for lo, hi in ((0.0, 0.08), (0.28, 0.38), (0.62, 0.72), (0.92, 1.01)):
            m = (t >= lo) & (t <= hi)
            joints.append(WCO[isl[m]].mean(axis=0) if m.any() else WCO[isl[np.argmax(t)]])
        limbs.append({"verts": isl, "t": t, "joints": joints, "size": len(isl),
                      "root": joints[0], "tip": joints[-1]})
    n_claws = int(OPT.get("claws", 0))
    for lb in limbs:
        lb["kind"] = "leg"
    if OPT.get("tail"):
        back = [lb for lb in limbs if lb["root"][1] > c[1]]
        if back:
            max(back, key=lambda lb: lb["tip"][2])["kind"] = "tail"
    front = sorted([lb for lb in limbs if lb["kind"] == "leg" and lb["tip"][1] < c[1]], key=lambda lb: -lb["size"])
    for lb in front[:n_claws]:
        lb["kind"] = "claw"
    bones = [("Body", (c[0], c[1] + 0.1 * LEN, zc), (c[0], c[1] - 0.1 * LEN, zc), None)]
    allowed = {}
    count = {"leg": 0, "claw": 0, "tail": 0}
    for lb in limbs:
        side = "L" if lb["root"][0] > c[0] else "R"
        nm = f"{lb['kind'].capitalize()}{count[lb['kind']]}{side}"
        count[lb["kind"]] += 1
        lb["name"] = nm
        lb["bones"] = [f"{nm}_{k}" for k in range(3)]
        mask = np.zeros(NW, bool)
        mask[lb["verts"]] = True
        for k in range(3):
            bones.append((lb["bones"][k], lb["joints"][k], lb["joints"][k + 1], "Body" if k == 0 else lb["bones"][k - 1]))
            allowed[lb["bones"][k]] = mask
        o = np.array([lb["root"][0] - c[0], lb["root"][1] - c[1], 0.0])
        lb["out"] = o / max(np.linalg.norm(o), 1e-6)
        lb["tan"] = np.cross((0, 0, 1), lb["out"])
    rig = build_armature(bones)
    ROOT = "Body"
    legs = [lb for lb in limbs if lb["kind"] == "leg"]
    FEET = [lb["bones"][2] for lb in legs] or ["Body"]
    FEET_Z = 0.0
    skin(rig, bones, allowed, smooth=3)
    for lb in limbs:
        print(f"  {lb['name']}: {lb['size']} verts, joints {[np.round(j, 2).tolist() for j in lb['joints']]}")
    speeds = bug_clips(rig, limbs, c, body_bottom)
    return rig, speeds


def bug_clips(rig, limbs, c, body_bottom):
    legs = [lb for lb in limbs if lb["kind"] == "leg"]
    claws = [lb for lb in limbs if lb["kind"] == "claw"]
    tails = [lb for lb in limbs if lb["kind"] == "tail"]
    # Alternating gait: along each side every other leg, opposite on the other side.
    for side in ("L", "R"):
        row = sorted([lb for lb in legs if lb["name"].endswith(side)], key=lambda lb: lb["root"][1])
        for i, lb in enumerate(row):
            lb["phase"] = ((i + (0 if side == "L" else 1)) % 2) * 0.5

    def limb(lb, swing=0.0, lift=0.0, curl=0.0):
        """swing: forward (deg), lift: up (deg) at the root, curl: the outer segments bend in/down."""
        fwd = -1.0 if lb["out"][0] > 0 else 1.0
        if abs(lb["out"][0]) < 0.3:          # pointing straight forward/back: swing sideways
            fwd = 1.0
        return {lb["bones"][0]: [(Z, fwd * swing), (tuple(lb["tan"]), -lift)],
                lb["bones"][1]: [(tuple(lb["tan"]), curl)],
                lb["bones"][2]: [(tuple(lb["tan"]), curl * 0.7)]}

    def gait(name, frames, amp, lift_deg, bob):
        keys = []
        for f in range(frames + 1):
            ph = f / frames
            p = {}
            for lb in legs:
                x = (ph + lb["phase"]) % 1.0
                if x < 0.5:
                    s = x / 0.5
                    p.update(limb(lb, amp * (1 - 2 * s), 0.0))
                else:
                    s = (x - 0.5) / 0.5
                    p.update(limb(lb, -amp + 2 * amp * (0.5 - 0.5 * math.cos(s * math.pi)), lift_deg * math.sin(s * math.pi)))
            for cl in claws:
                p.update(limb(cl, 0, 8 + 4 * math.sin(ph * 2 * math.pi), 0))
            for tl in tails:
                p.update(limb(tl, 0, 4 * math.sin(ph * 4 * math.pi), 0))
            p.setdefault("Body", []).append((Y, 2.5 * math.sin(ph * 2 * math.pi)))
            keys.append((f, p, (0, 0, bob * abs(math.sin(ph * 2 * math.pi)))))
        clip(rig, name, keys, ground=None)
        reach = np.mean([np.linalg.norm(np.array(lb["tip"][:2]) - np.array(lb["root"][:2])) for lb in legs]) if legs else 0.3
        return 2 * reach * math.sin(math.radians(amp)) / (frames / FPS * 0.5)

    keys = []
    for f in range(0, 61, 5):
        s = math.sin(f / 60 * 2 * math.pi)
        p = {}
        for lb in legs:
            p.update(limb(lb, 1.5 * math.sin(f / 60 * 2 * math.pi + lb["root"][1] * 5), 0, 0))
        for cl in claws:
            p.update(limb(cl, 3 * s, 6 + 4 * s, -6 * s))
        for tl in tails:
            p.update(limb(tl, 4 * s, 3 * s, 2 * s))
        keys.append((f, p, (0, 0, 0.01 * H * s)))
    clip(rig, "idle", keys, ground=None)
    walk = gait("walk", 20, 14, 22, 0.01 * H)
    run = gait("run", 12, 20, 30, 0.02 * H)
    L = LEN

    def all_legs(**kw):
        p = {}
        for lb in legs:
            p.update(limb(lb, **kw))
        return p
    front_legs = sorted(legs, key=lambda lb: lb["root"][1])[:2]
    # Attack: rear up (claws/front legs/tail raised), then lunge forward and strike down.
    rear = merge(all_legs(lift=-6), {"Body": [(X, -14)]})
    strike = merge(all_legs(lift=4), {"Body": [(X, 10)]})
    for cl in claws:
        rear.update(limb(cl, -12, 22, -12))
        strike.update(limb(cl, 18, -12, 12))
    if not claws:
        for lb in front_legs:
            rear.update(limb(lb, 10, 55, -20))
            strike.update(limb(lb, 15, -10, 10))
    for tl in tails:
        rear.update(limb(tl, 0, 25, 25))
        strike.update(limb(tl, 0, 55, 45))
    clip(rig, "attack", [(0, {}, (0, 0, 0)), (7, rear, (0, 0.06 * L, 0.05 * H)), (11, strike, (0, -0.12 * L, -0.02 * H)),
                         (14, strike, (0, -0.12 * L, -0.02 * H)), (21, {}, (0, 0, 0))], ground=None)
    hit = merge(all_legs(lift=10, curl=10), {"Body": [(X, -8), (Y, 5)]})
    for cl in claws:
        hit.update(limb(cl, -10, 15, 15))
    clip(rig, "hit", [(0, {}, (0, 0, 0)), (3, hit, (0, 0.05 * L, 0.03 * H)), (10, {}, (0, 0, 0))], ground=None)
    # Death: a spasm (legs jerk up), then the body drops flat onto the ground, the legs splay
    # out and lie on the ground, slightly curled; the claws and tail flop down too.
    for name, s in (("death", 1), ("death2", -1)):
        spasm = merge(all_legs(lift=25, curl=20), {"Body": [(X, -10)]})
        for cl in claws:
            spasm.update(limb(cl, 0, 12, 8))
        for cl in tails:
            spasm.update(limb(cl, 0, 30, 20))
        drop = (0, 0.02 * L, -(body_bottom - 0.02 * H))
        lie = {"Body": [(Y, 6 * s), (X, 3)]}
        set_pose(rig, lie, drop)
        for cl in claws:
            # Claws are big and stiff: they flop down (the root angle that brings their highest
            # point lowest).
            base = limb(cl, 6, 0, 10)
            top_z = lambda cl=cl: max(max(rig.pose.bones[b].tail.z, rig.pose.bones[b].head.z) for b in cl["bones"])  # noqa: E731
            ang = search(rig, merge(lie, base), drop, cl["bones"][0], tuple(cl["tan"]), -110, 110, top_z, 0.0, 4.0)
            lie.update(base)
            lie[cl["bones"][0]] = base[cl["bones"][0]] + [(tuple(cl["tan"]), ang)]
        for lb in limbs:
            if lb["kind"] == "claw":
                continue
            curl = 25 if lb["kind"] == "leg" else 10
            base = limb(lb, 4 if lb["kind"] == "leg" else 0, 0, curl)
            p = merge(lie, base)
            ang = search(rig, p, drop, lb["bones"][0], tuple(lb["tan"]), -40, 80,
                         lambda lb=lb: tails_min_z(rig, lb["bones"]), 0.015 * H, 2.0)
            lie.update(base)
            lie[lb["bones"][0]] = base[lb["bones"][0]] + [(tuple(lb["tan"]), ang)]
            set_pose(rig, lie, drop)
        bounce = merge(lie, {"Body": [(X, -3)]})
        clip(rig, name, [(0, {}, (0, 0, 0)), (4, spasm, (0, 0.03 * L, 0.06 * H)), (13, lie, drop),
                         (16, bounce, (drop[0], drop[1], drop[2] + 0.02 * H)), (20, lie, drop), (36, lie, drop)], ground=None)
    return {"walk": walk, "run": run}


# ============================================================================================
# Snakes: a coil on the ground and a raised neck
# ============================================================================================

def snake():
    global ROOT, FEET, FEET_Z
    top = int(np.argmax(WCO[:, 2]))
    raised = None
    for thr in (0.38, 0.33, 0.45, 0.28):
        for comp in components(WCO[:, 2] > thr * H):
            if top in set(comp.tolist()):
                raised = comp
                break
        if raised is not None and len(raised) < 0.6 * NW:
            break
    inside = np.zeros(NW, bool)
    inside[raised] = True
    boundary = [v for v in raised if any(not inside[n] for n in ADJ[v])]
    d = geodesic(raised, boundary)
    t = d / d.max()
    joints = [WCO[boundary].mean(axis=0)]
    for k in range(1, 5):
        m = np.abs(t - k / 4) < 0.06
        joints.append(WCO[raised[m]].mean(axis=0) if m.any() else WCO[raised[np.argmax(t)]])
    # The head: extend the last joint to the snout (farthest point from the 3rd joint).
    hv = WCO[raised[t > 0.8]]
    joints[-1] = hv[np.argmax(np.linalg.norm(hv - joints[3], axis=1))]
    coil = WCO[~inside]
    cc = np.array([np.median(coil[:, 0]), np.median(coil[:, 1]), 0.02])
    print(f"SNAKE raised {len(raised)}/{NW} joints {[np.round(j, 2).tolist() for j in joints]}")
    bones = [("Root", cc, joints[0], None)]
    names = ["N1", "N2", "N3", "Head"]
    for k, n in enumerate(names):
        bones.append((n, joints[k], joints[k + 1], "Root" if k == 0 else names[k - 1]))
    rig = build_armature(bones)
    ROOT = "Root"
    FEET = ["Root"]
    FEET_Z = 0.0
    allowed = {n: inside | (WCO[:, 2] > joints[0][2] - 0.08 * H) for n in names}
    allowed["N2"] = inside.copy()
    allowed["N3"] = inside.copy()
    allowed["Head"] = inside.copy()
    allowed["Root"] = ~inside | (WCO[:, 2] < joints[0][2] + 0.08 * H)
    skin(rig, bones, allowed, smooth=5)
    L = LEN
    keys = []
    for f in range(0, 61, 5):
        s = math.sin(f / 60 * 2 * math.pi)
        keys.append((f, {"N1": [(Z, 6 * s)], "N2": [(Z, -3 * s), (X, 2 * s)], "N3": [(Z, -5 * s)], "Head": [(Z, 4 * s)]}, (0, 0, 0)))
    clip(rig, "idle", keys, ground=None)

    def slither(name, frames, amp):
        keys = []
        for f in range(frames + 1):
            s = math.sin(f / frames * 2 * math.pi)
            c2 = math.cos(f / frames * 2 * math.pi)
            keys.append((f, {"Root": [(Z, amp * 0.5 * s)], "N1": [(Z, amp * c2)], "N2": [(Z, -amp * 0.6 * s)],
                             "N3": [(Z, -amp * 0.5 * c2)], "Head": [(Z, amp * 0.3 * s)]}, (0, 0, 0.01 * H * abs(s))))
        clip(rig, name, keys, ground=None)
    slither("walk", 24, 10)
    slither("run", 14, 14)
    back = {"N1": [(X, -16)], "N2": [(X, -10)], "N3": [(X, 6)], "Head": [(X, 8)]}
    strike = {"N1": [(X, 38)], "N2": [(X, 18)], "N3": [(X, 6)], "Head": [(X, -24)]}
    clip(rig, "attack", [(0, {}, (0, 0, 0)), (6, back, (0, 0.05 * L, 0)), (9, strike, (0, -0.1 * L, 0)),
                         (12, strike, (0, -0.1 * L, 0)), (19, {}, (0, 0, 0))], ground=None)
    clip(rig, "hit", [(0, {}, (0, 0, 0)), (3, {"N1": [(X, -12), (Z, 6)], "Head": [(X, -10)]}, (0, 0.03 * L, 0)),
                      (10, {}, (0, 0, 0))], ground=None)
    for name, s in (("death", 1), ("death2", -1)):
        rise = {"N1": [(X, -10), (Z, 8 * s)], "N3": [(X, -10)], "Head": [(X, -15)]}
        lie = {"N1": [(Z, 25 * s)], "N2": [(X, 30), (Z, 15 * s)], "N3": [(X, 25)], "Head": [(X, -10)]}
        head_low = lambda: min(rig.pose.bones["Head"].head.z, rig.pose.bones["Head"].tail.z)  # noqa: E731
        ang = search(rig, lie, (0, 0, 0), "N1", X, 0, 110, head_low, 0.07 * H, 2.0)
        lie["N1"].append((X, ang))
        bounce = merge(lie, {"N1": [(X, -6)]})
        clip(rig, name, [(0, {}, (0, 0, 0)), (5, rise, (0, 0, 0)), (15, lie, (0, 0, 0)), (18, bounce, (0, 0, 0)),
                         (22, lie, (0, 0, 0)), (36, lie, (0, 0, 0))], ground=None)
    return rig, {"walk": 1.2, "run": 2.4}


# ============================================================================================
# Long snakes lying stretched out (the cobra): a spine of bones from the head to the tail
# ============================================================================================

def serpent():
    """Built stretched out (head at -Y, the body along +Y); the clips coil it up. The root
    (Body) sits a third of the way back, where the body meets the ground when it rears up; a
    chain runs forward to the head (F1..F4, Head: rearing, the strike) and one back to the tail
    (T1..T8: the coil, the slither). A wave runs down the whole body when it moves."""
    global ROOT, FEET, FEET_Z
    y0, y1 = LO[1], HI[1]
    L = y1 - y0

    def centre(y):
        m = np.abs(WCO[:, 1] - y) < 0.02 * L
        if not m.any():
            m = np.abs(WCO[:, 1] - y) < 0.05 * L
        sl = WCO[m]
        return np.array([float(np.median(sl[:, 0])), y, float((sl[:, 2].min() + sl[:, 2].max()) / 2)])
    root_t = 0.3
    front = [0.0, 0.05, 0.11, 0.17, 0.235, root_t]       # head tip .. root (Head, F4, F3, F2, F1)
    back = [root_t + (1.0 - root_t) * k / 8 for k in range(9)]
    J = lambda t: centre(y0 + t * L)  # noqa: E731
    jr = J(root_t)
    bones = [("Body", jr, J(root_t + 0.06), None)]
    names_f = ["F1", "F2", "F3", "F4", "Head"]
    for k, n in enumerate(names_f):
        a_t, b_t = front[len(front) - 1 - k], front[len(front) - 2 - k]
        bones.append((n, J(a_t), J(b_t) if n != "Head" else J(0.0) + np.array([0, -0.01 * L, 0]), "Body" if k == 0 else names_f[k - 1]))
    names_t = [f"T{k + 1}" for k in range(8)]
    for k, n in enumerate(names_t):
        bones.append((n, J(back[k]), J(back[k + 1]), "Body" if k == 0 else names_t[k - 1]))
    print(f"SERPENT length {L:.2f} bones {len(bones)}")
    rig = build_armature(bones)
    ROOT = "Body"
    FEET = ["Body"]
    FEET_Z = 0.0
    yv = (WCO[:, 1] - y0) / L
    allowed = {"Body": (yv > root_t - 0.12) & (yv < root_t + 0.2), "Head": yv < 0.09}
    for k, n in enumerate(names_f):
        lo_t, hi_t = front[len(front) - 2 - k], front[len(front) - 1 - k]
        allowed.setdefault(n, (yv > lo_t - 0.07) & (yv < hi_t + 0.07))
    for k, n in enumerate(names_t):
        allowed[n] = (yv > back[k] - 0.08) & (yv < back[k + 1] + 0.08)
    skin(rig, bones, allowed, smooth=6)

    def wave(ph, amp, travel=1.0):
        """Lateral S down the body (head to tail), phase ph: the front chain turns one way, the
        back chain the other (each bends the part beyond it)."""
        pose = {}
        chain = list(reversed(names_f)) + names_t      # head .. tail
        turn = 0.0
        for i, n in enumerate(chain):
            a_deg = amp * math.sin(ph - travel * i * 0.75)
            pose[n] = [(Z, a_deg if n in names_f else -a_deg)]
            if n in names_f and n != "Head":
                turn += a_deg
        pose["Head"] = [(Z, -turn * 0.8)]            # (the head keeps looking ahead)
        return pose

    # Idle: coiled. The tail chain curls round (T bones turned about Z), the neck rears up and the
    # head looks ahead, swaying slowly.
    coil = {n: [(Z, 38.0 + 2.0 * k)] for k, n in enumerate(names_t)}
    rear = {"F1": [(X, -38)], "F2": [(X, -32)], "F3": [(X, 22)], "F4": [(X, 30)], "Head": [(X, 16)]}
    keys = []
    for f in range(0, 73, 6):
        s = math.sin(f / 72 * 2 * math.pi)
        sway = {"F2": [(Z, 7 * s)], "F3": [(Z, -5 * s)], "Head": [(Z, 4 * s), (X, 2 * math.cos(f / 72 * 4 * math.pi))]}
        keys.append((f, merge(coil, rear, sway), (0, 0, 0)))
    clip(rig, "idle", keys, ground=None)

    # Moving: stretched out, the head held a little up, a wave running down the body.
    low = {"F1": [(X, -10)], "F2": [(X, -6)], "F3": [(X, 6)], "F4": [(X, 8)]}

    def slither(name, frames, amp):
        keys = []
        for f in range(0, frames + 1, 2):
            ph = f / frames * 2 * math.pi
            keys.append((f, merge(wave(ph, amp), low), (0, 0, 0)))
        clip(rig, name, keys, ground=None)
    slither("walk", 24, 9)
    slither("run", 14, 12)
    # The strike: reared, drawn back, then the head shoots forward and down; back to rearing.
    draw = merge(coil, {"F1": [(X, -48)], "F2": [(X, -40)], "F3": [(X, 34)], "F4": [(X, 30)], "Head": [(X, 20)]}, )
    strike = merge(coil, {"F1": [(X, -20)], "F2": [(X, 4)], "F3": [(X, 14)], "F4": [(X, 8)], "Head": [(X, -6)]})
    clip(rig, "attack", [(0, merge(coil, rear), (0, 0, 0)), (6, draw, (0, 0.04 * L, 0)), (9, strike, (0, -0.12 * L, 0)),
                         (12, strike, (0, -0.12 * L, 0)), (20, merge(coil, rear), (0, 0, 0))], ground=None)
    clip(rig, "hit", [(0, merge(coil, rear), (0, 0, 0)),
                      (3, merge(coil, rear, {"F1": [(X, -8), (Z, 8)], "Head": [(X, -12)]}), (0, 0.03 * L, 0)),
                      (10, merge(coil, rear), (0, 0, 0))], ground=None)
    # Dying: the neck falls, the body slumps out of the coil into a loose S on its side.
    for name, sgn in (("death", 1), ("death2", -1)):
        rise = merge(coil, {"F1": [(X, -50)], "F2": [(X, -30)], "F3": [(X, 30)], "Head": [(X, 25), (Z, 15 * sgn)]})
        slump = merge(wave(0.8 * sgn, 22), {"Body": [(Y, 70 * sgn)]})
        clip(rig, name, [(0, merge(coil, rear), (0, 0, 0)), (5, rise, (0, 0, 0)), (16, slump, (0, 0, 0.02)),
                         (19, merge(slump, {"F2": [(X, -6)]}), (0, 0, 0.04)), (23, slump, (0, 0, 0.02)), (36, slump, (0, 0, 0.02))], ground=None)
    return rig, {"walk": 2.2, "run": 4.6}


# ============================================================================================
# Two-legged creatures (the warlock's imps)
# ============================================================================================

def biped():
    """Standing on two legs, arms out: the feet from the lowest band left and right, the hands
    the outermost points at arm height; hips, chest and head on the middle line. Bones: Hips
    (root), Spine, Head, arm and leg chains, a Hand bone at each hand (the game hangs the
    flames on them)."""
    global ROOT, FEET, FEET_Z, CO, WCO, LO, HI, H, LEN, WID
    # Feet on the ground, the middle over the origin.
    off = np.array([-(LO[0] + HI[0]) / 2, -(LO[1] + HI[1]) / 2, -LO[2]])
    mesh_obj.data.transform(Matrix.Translation(Vector(off)))
    mesh_obj.data.update()
    CO = CO + off
    WCO = WCO + off
    LO, HI = CO.min(axis=0), CO.max(axis=0)
    H, LEN, WID = HI[2], HI[1] - LO[1], HI[0] - LO[0]
    foot = {}
    low = WCO[WCO[:, 2] < 0.08 * H]
    for sx, n in ((1, "L"), (-1, "R")):
        m = low[:, 0] * sx > 0
        foot[n] = low[m].mean(axis=0) if m.any() else np.array([sx * 0.15 * WID, 0, 0.02 * H])
    cy = float(np.median(WCO[:, 1]))
    front = WCO[:, 1] < cy + 0.08 * LEN          # (a tail curls out behind: not a hand)
    arm = WCO[(WCO[:, 2] > 0.3 * H) & (WCO[:, 2] < 0.75 * H) & front]
    hand = {"L": arm[np.argmax(arm[:, 0])], "R": arm[np.argmin(arm[:, 0])]}
    # (hip, chest, neck: heights as shares of the whole; an imp's, big-headed, by default. A
    # giant's head is small: his neck high, his shoulders (shoulder_z) just under it.)
    hip_z, chest_z, neck_z = (float(OPT.get(k, d)) * H for k, d in (("hip", 0.42), ("chest", 0.6), ("neck", 0.7)))
    print(f"BIPED feet {[np.round(f, 2).tolist() for f in foot.values()]} hands {[np.round(h, 2).tolist() for h in hand.values()]}")
    bones = [("Hips", (0, cy, hip_z), (0, cy, chest_z), None),
             ("Spine", (0, cy, chest_z), (0, cy, neck_z), "Hips"),
             ("Head", (0, cy, neck_z), (0, cy, H), "Spine")]
    for n, sx in (("L", 1), ("R", -1)):
        f, hd = foot[n], hand[n]
        hip = np.array([f[0] * 0.7, cy, hip_z])
        knee = np.array([f[0] * 0.9, f[1] - 0.04 * H, 0.22 * H])
        bones += [(f"Thigh{n}", hip, knee, "Hips"), (f"Shin{n}", knee, (f[0], f[1], 0.03 * H), f"Thigh{n}")]
        # (shoulder_x, shoulder_z: the shoulder joint, out as a share of the hand's reach and up
        # as a share of the height; a broad giant's sat inside his chest at the imps' values.)
        sh = np.array([hd[0] * float(OPT.get("shoulder_x", 0.38)), cy, float(OPT["shoulder_z"]) * H if "shoulder_z" in OPT else chest_z + 0.04 * H])
        el = (sh + hd) / 2 + np.array([0, 0, -0.03 * H])
        tip = hd + (hd - el) / max(np.linalg.norm(hd - el), 1e-6) * 0.05 * H
        bones += [(f"UpperArm{n}", sh, el, "Spine"), (f"Forearm{n}", el, hd, f"UpperArm{n}"),
                  (f"Hand{n}", hd, tip, f"Forearm{n}")]
    rig = build_armature(bones)
    ROOT = "Hips"
    FEET = ["ShinL", "ShinR"]
    FEET_Z = min(foot["L"][2], foot["R"][2], 0.03 * H)
    x, z = WCO[:, 0], WCO[:, 2]
    tail = WCO[:, 1] > cy + 0.15 * LEN               # behind the body: moves with the hips only
    allowed = {}
    for n, sx in (("L", 1), ("R", -1)):
        # (arm_in, arm_lo: where the arms start, out from the middle as a share of the hand's
        # reach and up from the ground as a share of the height; a broad giant's loincloth and
        # thighs went with his arms at the imps' 0.3 and 0.25.)
        sh_x = abs(hand[n][0]) * float(OPT.get("arm_in", 0.3))
        legs = (z < hip_z + 0.05 * H) & (x * sx > -0.02 * WID) & ~tail
        arms = (z > float(OPT.get("arm_lo", 0.25)) * H) & (z < neck_z + 0.1 * H) & (x * sx > sh_x) & front
        allowed[f"Thigh{n}"] = legs
        allowed[f"Shin{n}"] = legs & (z < hip_z * 0.72)
        allowed[f"UpperArm{n}"] = arms
        # (fore_in, hand_in: where the forearm and hand start, out as a share of the hand's reach;
        # a giant's thick fist reached in past the imps' 0.48 and 0.8 and was left flat behind.)
        allowed[f"Forearm{n}"] = arms & (x * sx > abs(hand[n][0]) * float(OPT.get("fore_in", 0.48)))
        allowed[f"Hand{n}"] = arms & (x * sx > abs(hand[n][0]) * float(OPT.get("hand_in", 0.8)))
    allowed["Head"] = z > neck_z - 0.1 * H
    allowed["Hips"] = z < chest_z + 0.02 * H
    if OPT.get("arm_split"):
        # A giant's fists hang against his thighs and the loincloth's side flaps. By distance
        # (and the masks above) the inside of his forearm went with his chest, the fist part with
        # his thigh, and strips of the flaps with the punch: a swung arm drew a web of skin from
        # the chest to the fist. Below the armpit his arm hangs free of the body (the picture he
        # was made from): there the arm is what is joined over the mesh's edges to the forearm's
        # middle, and that goes with the arm's bones only; the rest there (the body's sides, the
        # flaps) never with them.
        armpit = float(OPT.get("armpit", 0.68)) * H
        seg = {b[0]: (b[1], b[2]) for b in bones}
        nbr = [[] for _ in range(NW)]
        for a_, b_ in zip(E0.tolist(), E1.tolist()):
            nbr[a_].append(b_)
            nbr[b_].append(a_)
        arm_bones = ("UpperArm", "Forearm", "Hand")
        for n, sx in (("L", 1), ("R", -1)):
            el_, hd_ = seg[f"Forearm{n}"]
            sh_ = seg[f"UpperArm{n}"][0]
            region = (x * sx > 0.15 * abs(hand[n][0])) & (z < armpit)
            seed = np.nonzero(region & (seg_dist(WCO, el_, (el_ + hd_) / 2) < 0.04 * H))[0]
            arm = np.zeros(NW, bool)
            arm[seed] = True
            todo = list(seed)
            while todo:
                v = todo.pop()
                for u in nbr[v]:
                    if region[u] and not arm[u]:
                        arm[u] = True
                        todo.append(u)
            # Loose bits by the arm (the generator's small separate pieces of its surface, at the
            # back of the elbow): its too, when nearer its bones than the body's middle (they
            # stayed half with the hips and tore away when the elbow bent).
            d_arm = np.minimum.reduce([seg_dist(WCO, *seg[f"{bn}{n}"]) for bn in ("UpperArm", "Forearm", "Hand")])
            d_body = seg_dist(WCO, *seg["Hips"])
            seen = arm.copy()
            for v0 in np.nonzero(region & ~arm)[0]:
                if seen[v0]:
                    continue
                comp, todo = [v0], [v0]
                seen[v0] = True
                while todo:
                    v = todo.pop()
                    for u in nbr[v]:
                        if region[u] and not seen[u]:
                            seen[u] = True
                            comp.append(u)
                            todo.append(u)
                if len(comp) < 300 and d_arm[comp].mean() < d_body[comp].mean():
                    arm[comp] = True
            print("ARM", n, "below the armpit", int(region.sum()), "joined to the forearm", int(arm.sum()),
                  "innermost x %.2f (hand %.2f)" % (float((x[arm] * sx).min()), abs(hand[n][0])))
            for bn in allowed:
                if bn[:-1] not in arm_bones or bn[-1] != n:
                    allowed[bn] = allowed.get(bn, np.ones(NW, bool)) & ~arm
            for bn in ("Thigh", "Shin", "UpperArm", "Forearm", "Hand"):
                allowed.setdefault(f"{bn}{n}", np.ones(NW, bool))
            for bn in arm_bones:
                allowed[f"{bn}{n}"] = (allowed[f"{bn}{n}"] & ~region) | arm
            for bn in ("Spine", "Head"):
                allowed[bn] = allowed.get(bn, np.ones(NW, bool)) & ~arm
            # Above the armpit, the back of the upper arm (the triceps): the arms' mask keeps to
            # the front (an imp's tail curls up behind), and there it went half with the hips
            # and spine and tore when the elbow bent. Out past the shoulder joint it is the arm's.
            outer = (z >= armpit) & (z < sh_[2]) & (x * sx > abs(sh_[0]) * 0.95)
            allowed[f"UpperArm{n}"] = allowed[f"UpperArm{n}"] | outer
            allowed["Hips"] = allowed["Hips"] & ~outer
    if OPT.get("leg_split"):
        # The same with his legs: the loincloth's flaps hang between and beside them down to his
        # boots, and by distance the boots went part with the flaps (the hips) and the other leg:
        # a striding shin bent into a box. Below the crotch (leg_split: its height, a share of
        # his) a leg is what is joined over the mesh's edges to its shin; only that goes with the
        # thigh and shin, and nothing else there with them.
        crotch = float(OPT["leg_split"]) * H
        seg = {b[0]: (b[1], b[2]) for b in bones}
        if "nbr" not in dir():
            nbr = [[] for _ in range(NW)]
            for a_, b_ in zip(E0.tolist(), E1.tolist()):
                nbr[a_].append(b_)
                nbr[b_].append(a_)
        for n, sx in (("L", 1), ("R", -1)):
            kn_, ft_ = seg[f"Shin{n}"]
            region = (x * sx > -0.02 * WID) & (z < crotch)
            ds = np.where(region, seg_dist(WCO, kn_, (kn_ + ft_) / 2), np.inf)
            seed = np.nonzero(ds < ds.min() * 1.3 + 0.01 * H)[0]       # (the shin's own surface)
            leg = np.zeros(NW, bool)
            leg[seed] = True
            todo = list(seed)
            while todo:
                v = todo.pop()
                for u in nbr[v]:
                    if region[u] and not leg[u]:
                        leg[u] = True
                        todo.append(u)
            print("LEG", n, "below the crotch", int(region.sum()), "joined to the shin", int(leg.sum()),
                  "innermost x %.2f, outermost %.2f" % (float((x[leg] * sx).min()), float((x[leg] * sx).max())))
            for bn in list(allowed) + ["Hips", "Spine", "Head"]:
                if bn not in (f"Thigh{n}", f"Shin{n}"):
                    allowed[bn] = allowed.get(bn, np.ones(NW, bool)) & ~leg
            for bn in (f"Thigh{n}", f"Shin{n}"):
                allowed[bn] = (allowed[bn] & ~region) | leg
            allowed[f"Shin{n}"] &= z < seg[f"Thigh{n}"][0][2] * 0.72
    W = skin(rig, bones, allowed, smooth=int(OPT.get("smooth", 4)))      # (smooth: wider blends at the joints)
    if OPT.get("club"):
        # A weapon in his right fist (the cyclops's club): club=<glb>:<length m>:<pitch deg>:<out
        # deg> (out: turned away from his body, the club clear of his legs when he walks). Its
        # model (lying along glTF +Y, the grip at 0) through the middle of the fist (the
        # vertices most the hand's), pointing forward and `pitch` degrees down, all of it on
        # the hand bone: the clips swing it (the game's own weapons hung off the bone sat out on
        # the back of the hand, and nothing showed it here).
        cpath, clen, cpitch, cout = (OPT["club"].split(":") + ["0"])[:4]
        hi = [b[0] for b in bones].index("HandR")
        fist = WCO[W[:, hi] > 0.5].mean(axis=0)
        club = common.import_glb(Path(cpath), "Club")
        club.data.transform(club.matrix_world)
        club.matrix_world = Matrix.Identity(4)
        cv = np.array([v.co[:] for v in club.data.vertices])
        k = float(clen) / (cv[:, 2].max() - cv[:, 2].min())
        p_ = math.radians(float(cpitch))
        o_ = math.radians(float(cout))
        d = Vector((-math.sin(o_) * math.cos(p_), -math.cos(o_) * math.cos(p_), -math.sin(p_)))  # forward (-Y), down, out (-X: right)
        q = Vector((0, 0, 1)).rotation_difference(d)
        club.data.transform(Matrix.Scale(k, 4))
        club.data.transform(q.to_matrix().to_4x4())
        grip = 0.12 * float(clen)                                  # (the grip a little up the shaft)
        club.data.transform(Matrix.Translation(Vector(fist.tolist()) - d * grip))
        g = club.vertex_groups.new(name="HandR")
        g.add(list(range(len(club.data.vertices))), 1.0, "REPLACE")
        common.select_only([mesh_obj, club])
        bpy.context.view_layer.objects.active = mesh_obj
        bpy.ops.object.join()
        print("CLUB in the fist at", np.round(fist, 2).tolist(), "length", clen, "pitch", cpitch)

    def limbs(leg, knee, arm, elbow=0.0):
        """leg swing (deg, + = the left leg forward), knee bend, arm swing (opposite)."""
        return {"ThighL": [(X, -leg)], "ThighR": [(X, leg)],
                "ShinL": [(X, knee * max(0.0, -math.sin(math.radians(leg)) + 0.3))],
                "ShinR": [(X, knee * max(0.0, math.sin(math.radians(leg)) + 0.3))],
                "UpperArmL": [(X, arm)], "UpperArmR": [(X, -arm)],
                "ForearmL": [(X, -elbow)], "ForearmR": [(X, -elbow)]}

    def gait(name, frames, amp, knee, arm, bob, lean):
        """A step loop: the hips roll and turn with the legs, the shoulders against them, the
        head bobbing a beat behind, the forearms trailing the swing of the upper arms."""
        keys = []
        for f in range(0, frames + 1, 2):
            ph = f / frames * 2 * math.pi
            s = math.sin(ph)
            lag = math.sin(ph - 0.7)
            pose = merge(limbs(amp * s, knee, arm * s, 15),
                         {"Spine": [(X, lean + 2 * math.cos(2 * ph)), (Z, 6 * s), (Y, -5 * s)],
                          "Hips": [(Z, -7 * s), (Y, 5 * s)],
                          "Head": [(X, -3 * math.cos(2 * ph - 0.8)), (Z, -3 * s)],
                          "ForearmL": [(X, -8 * lag)], "ForearmR": [(X, 8 * lag)]})
            keys.append((f, pose, (0, 0, bob * H * abs(math.cos(ph)))))
        clip(rig, name, keys)
    keys = []
    for f in range(0, 49, 6):
        s = math.sin(f / 48 * 2 * math.pi)
        keys.append((f, {"Spine": [(X, 3 * s)], "Head": [(X, -2 * s), (Z, 5 * s)],
                         "UpperArmL": [(Y, -4 * s)], "UpperArmR": [(Y, 4 * s)],
                         "ForearmL": [(X, -10 - 5 * s)], "ForearmR": [(X, -10 - 5 * s)]}, (0, 0, 0)))
    clip(rig, "idle", keys)
    gait("walk", 20, 28, 40, 30, 0.03, 6)
    gait("run", 14, 38, 60, 40, 0.06, 14)
    if OPT.get("style") == "smash":
        # A giant's blows (the cyclops), picked at random (CreatureAnim.shot: every "attack*"
        # clip): his club (in his right fist, put there by the game: EnemyData "held") brought
        # down on whoever stands before him, a third his height. A fist swung at his own chest's
        # height went over the hero's head; the club reaches down: drawn back and up beside the
        # shoulder, the wrist cocked, then swung down and forward with the wrist snapping over,
        # his body bending a little at the waist and knees behind it. The other: the club swept
        # low across in front of him from out at his side. The head looks ahead at
        # the hero all along, never leading (a slam with the head going down read as a
        # head-butt, with his one eye); the arm never over the head (a generated mesh tears at
        # the shoulders there). And the stomp, a knee raised high and the foot stamped down (his
        # Thunder Clap, asked for by name). Impact at about 42% of a clip (CreatureAnim.impact).
        for name, arm, sx in (("attack", "R", 1),):
            other = "L" if arm == "R" else "R"
            wind = {"Spine": [(Z, -14 * sx), (X, -6)], "Hips": [(Z, -6 * sx)], "Head": [(X, -4), (Z, 8 * sx)],
                    f"UpperArm{arm}": [(Y, 40 * sx), (X, 8)], f"Forearm{arm}": [(X, -85)], f"Hand{arm}": [(X, -70)],
                    f"UpperArm{other}": [(Y, -10 * sx), (X, -18)], f"Forearm{other}": [(X, -35)]}
            # (Hips pitched forward carries the legs back with it: the thighs turned forward
            # again by as much, and more for the bent knees. The head turned up against the
            # bend, looking ahead at the hero.)
            down = {"Hips": [(X, 14), (Z, 6 * sx)], "Spine": [(X, 12), (Z, 10 * sx)], "Head": [(X, -26), (Z, -6 * sx)],
                    f"UpperArm{arm}": [(Y, 14 * sx), (X, -36)], f"Forearm{arm}": [(X, -34)], f"Hand{arm}": [(X, 40)],
                    f"UpperArm{other}": [(Y, -14 * sx), (X, 10)], f"Forearm{other}": [(X, -30)],
                    "ThighL": [(X, -14 - 12)], "ThighR": [(X, -14 - 12)], "ShinL": [(X, 24)], "ShinR": [(X, 24)]}
            through = {**down, "Hips": [(X, 20), (Z, 6 * sx)], "Spine": [(X, 16), (Z, 12 * sx)], "Head": [(X, -34), (Z, -6 * sx)],
                       f"UpperArm{arm}": [(Y, 10 * sx), (X, -32)], f"Forearm{arm}": [(X, -26)], f"Hand{arm}": [(X, 50)],
                       "ThighL": [(X, -20 - 14)], "ThighR": [(X, -20 - 14)], "ShinL": [(X, 30)], "ShinR": [(X, 30)]}       # (replacing down's, not added)
            clip(rig, name, [(0, {}, (0, 0, 0)), (7, wind, (0, 0, 0)), (10, wind, (0, 0, 0)),
                             (13, down, (0, 0, -0.025 * H)), (16, through, (0, 0, -0.04 * H)), (19, through, (0, 0, -0.04 * H)),
                             (26, merge({"Hips": [(X, 5)], "ThighL": [(X, -5)], "ThighR": [(X, -5)]}), (0, 0, -0.005 * H)), (32, {}, (0, 0, 0))])
        # The sweep (right arm, the club's): out at his side and back, the body turned away;
        # then round and across low in front, bending into it, the wrist turning the club's head
        # down at the hero.
        wind = {"Spine": [(Z, -24), (X, -4)], "Hips": [(Z, -10)], "Head": [(X, -4), (Z, 14)],
                "UpperArmR": [(Y, 55), (X, 16)], "ForearmR": [(X, -40)], "HandR": [(X, -10)],
                "UpperArmL": [(Y, -14), (X, -20)], "ForearmL": [(X, -40)]}
        sweep = {"Hips": [(X, 12), (Z, 10)], "Spine": [(X, 10), (Z, 22)], "Head": [(X, -22), (Z, -16)],
                 "UpperArmR": [(Y, 6), (X, -40)], "ForearmR": [(X, -32)], "HandR": [(X, 50)],
                 "UpperArmL": [(Y, -20), (X, 15)], "ForearmL": [(X, -30)],
                 "ThighL": [(X, -12 - 12)], "ThighR": [(X, -12 - 12)], "ShinL": [(X, 24)], "ShinR": [(X, 24)]}
        past = {**sweep, "Spine": [(X, 10), (Z, 32)], "Hips": [(X, 12), (Z, 14)], "Head": [(X, -22), (Z, -22)],
                "UpperArmR": [(Y, -12), (X, -36)], "HandR": [(X, 45)]}
        clip(rig, "attack2", [(0, {}, (0, 0, 0)), (7, wind, (0, 0, 0)), (10, wind, (0, 0, 0)),
                              (13, sweep, (0, 0, -0.025 * H)), (17, past, (0, 0, -0.03 * H)), (20, past, (0, 0, -0.03 * H)),
                              (27, {"Spine": [(Z, 6)]}, (0, 0, -0.005 * H)), (32, {}, (0, 0, 0))])
        lift = {"ThighR": [(X, -58)], "ShinR": [(X, 75)], "Spine": [(X, -8)], "Head": [(X, -8)], "Hips": [(X, -4)],
                "ThighL": [(X, 4)], "ShinL": [(X, 6)],
                "UpperArmL": [(Y, -28), (X, -10)], "UpperArmR": [(Y, 28), (X, 15)], "ForearmL": [(X, -30)], "ForearmR": [(X, -30)]}
        stamp = {"ThighR": [(X, -14)], "ShinR": [(X, 12)], "Spine": [(X, 10)], "Head": [(X, -12)], "Hips": [(X, 4)],
                 "ThighL": [(X, 6)], "ShinL": [(X, 16)],
                 "UpperArmL": [(Y, -18), (X, -20)], "UpperArmR": [(Y, 18), (X, -20)], "ForearmL": [(X, -40)], "ForearmR": [(X, -40)]}
        clip(rig, "stomp", [(0, {}, (0, 0, 0)), (9, lift, (0, 0, 0.02 * H)), (12, lift, (0, 0, 0.025 * H)), (15, stamp, (0, 0, -0.035 * H)),
                              (21, stamp, (0, 0, -0.035 * H)), (29, {}, (0, 0, 0)), (34, {}, (0, 0, 0))])
    else:
        # The cast: both arms drawn back and up, then thrust forward at the target.
        _biped_imp_attack(rig)
    clip(rig, "hit", [(0, {}, (0, 0, 0)), (3, {"Spine": [(X, -15)], "Head": [(X, -12)]}, (0, 0, 0)), (10, {}, (0, 0, 0))])
    for name, s in (("death", 1), ("death2", -1)):
        fall = {"Hips": [(X, -80 * s)], "ThighL": [(X, -20 * s)], "ThighR": [(X, -10 * s)],
                "UpperArmL": [(Y, -40)], "UpperArmR": [(Y, 40)]}
        clip(rig, name, [(0, {}, (0, 0, 0)), (8, merge({"Hips": [(X, -40 * s)]}), (0, 0, 0)),
                         (16, fall, (0, 0, 0)), (30, fall, (0, 0, 0))], ground="body")
    step = 2 * 0.42 * H * math.sin(math.radians(28))
    return rig, {"walk": round(2 * step / (20 / FPS), 3), "run": round(2 * 2 * 0.42 * H * math.sin(math.radians(38)) / (14 / FPS), 3)}


def _biped_imp_attack(rig):
    draw = {"Spine": [(X, -12)], "UpperArmL": [(X, 60), (Y, 20)], "UpperArmR": [(X, 60), (Y, -20)],
            "ForearmL": [(X, -50)], "ForearmR": [(X, -50)], "Head": [(X, -8)]}
    throw = {"Spine": [(X, 18)], "UpperArmL": [(X, -85)], "UpperArmR": [(X, -85)],
             "ForearmL": [(X, -5)], "ForearmR": [(X, -5)], "Head": [(X, 6)]}
    recoil = {"Spine": [(X, -6)], "UpperArmL": [(X, -40)], "UpperArmR": [(X, -40)],
              "ForearmL": [(X, -25)], "ForearmR": [(X, -25)], "Head": [(X, -4)]}
    settle = {"Spine": [(X, 2)], "ForearmL": [(X, -8)], "ForearmR": [(X, -8)]}
    clip(rig, "attack", [(0, {}, (0, 0, 0)), (6, draw, (0, 0, 0)), (10, throw, (0, 0, 0)),
                         (13, throw, (0, 0, 0)), (17, recoil, (0, 0, 0)), (21, settle, (0, 0, 0)), (25, {}, (0, 0, 0))])


# ============================================================================================

rig, speeds = {"quad": quad, "bug": bug, "snake": snake, "serpent": serpent, "biped": biped}[FAMILY]()
# Preview strips: every clip at a few frames, side view.
if OPT.get("preview"):
    out = Path(OPT["preview"])
    out.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "TEXTURE"
    k = float(OPT.get("res", 1))                          # (res: bigger pictures, clip: that clip only)
    sc.render.resolution_x, sc.render.resolution_y = int(360 * k), int(300 * k)
    sc.render.film_transparent = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type, cam.data.ortho_scale = "ORTHO", max(LEN, H, WID) * float(OPT.get("zoom", 1.5))
    view = {"side": (1, -0.25, 0.35), "front": (0.25, -1, 0.3), "top": (0.3, -0.3, 1),
            "quarter": (-0.8, -1, 0.35), "quarter_l": (0.8, -1, 0.35), "under": (-0.9, -0.5, -0.45), "back": (-0.3, 1, 0.3)}[OPT.get("view", "side")]
    target = Vector((float(np.median(CO[:, 0])), float(np.median(CO[:, 1])), H * 0.35))
    d = Vector(view).normalized()
    cam.location = target + d * 10
    cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    if OPT.get("weights"):
        # Debug: color every vertex by its strongest bone.
        rng = np.random.default_rng(3)
        cols = {g.index: rng.random(3) for g in mesh_obj.vertex_groups}
        attr = mesh_obj.data.color_attributes.new("dbg", "FLOAT_COLOR", "POINT")
        for v in mesh_obj.data.vertices:
            g = max(v.groups, key=lambda g: g.weight, default=None)
            c3 = cols[g.group] if g else (1, 1, 1)
            attr.data[v.index].color = (*c3, 1)
        mesh_obj.data.color_attributes.active_color = attr
        sc.display.shading.color_type = "VERTEX"
    for act in bpy.data.actions:
        if OPT.get("clip") and act.name != OPT["clip"]:
            continue
        rig.animation_data.action = act
        lo_f, hi_f = (int(x) for x in act.frame_range)
        for i, f in enumerate(np.linspace(lo_f, hi_f, int(OPT.get("shots", 6))).round().astype(int)):
            sc.frame_set(int(f))
            sc.render.filepath = str(out / f"{act.name}_{i}.png")
            bpy.ops.render.render(write_still=True)
# Export.
for pb in rig.pose.bones:
    pb.rotation_quaternion = Quaternion()
    pb.location = (0, 0, 0)
rig.animation_data.action = None
if OPT.get("blend"):
    bpy.ops.wm.save_as_mainfile(filepath=OPT["blend"])
common.select_only([rig, mesh_obj] + MOUTH_OBJS)
bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB", use_selection=True, export_animations=True,
                          export_yup=True, export_animation_mode="ACTIONS", export_force_sampling=True,
                          export_def_bones=False, export_tangents=True)
Path(DST).with_suffix(".json").write_text(json.dumps({k: round(v, 3) for k, v in speeds.items()}))
print("SPEEDS", speeds)
