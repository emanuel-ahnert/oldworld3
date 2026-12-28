"""Prepares a generated four-legged creature (static mesh) for the game: body axis along the
forward direction (Blender -Y = glTF +Z, the game's model front), real length, feet on the
ground, centered. The game animates it procedurally (bob, lunge, fall).

blender -b --python tools/pipeline/creature.py -- <in.glb> <out.glb> <length_m> [flip] [preview.png] [axis=x|y] [widen=k] [widen_neck=k] [drop=x,y,z] [cut=sx,sy,sz,px,py,pz,nx,ny,nz,zmax] [center=y:x,...] [mirror_mid=y0,y1] [keep=share]

The head end is guessed as the end whose top is higher (heads are carried higher than tails);
`flip` reverses it. The preview (side view) shows the result for a check.

widen=k: a fuller body from the front. Generated from a side view, a body can come out flat (the
dragons: a torso 0.57 m across and 2.6 m deep). Everything near the middle (torso, neck, head,
legs: within 7% of the length of it) is stretched sideways by k, easing to a plain shift beyond
14% (spread wings keep their size and stay on).

Order: drop, cut, center and mirror_mid (their coordinates in the model before widening), then widen.

yaw=deg: turned that much more (the gryphon -43.5: its raised wings threw the axis off, and it stood
askew on it, its legs bound to the wrong bones; measured as the turn that lays its mirror plane on x = 0).
keep=share: loose parts smaller than this share of the mesh go (0.02; the gryphon 0.05: a second
tail its picture showed behind the wing floated over its rump).

drop=x,y,z: a limb too many cut off (generated from a picture with five feet: the dragon): the part
below height z joined to the foot at (x, y) (metres, the finished model's own frame) removed and
the opening capped.

cut=sx,sy,sz,px,py,pz,nx,ny,nz,zmax: what a drop leaves standing out (the dragon's extra upper
arm): cut off from the seed out through the plane (point p, normal n toward the stump), below zmax,
and the cap smoothed in.
"""

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import common  # noqa: E402

a = common.args()
opts = dict(x.split("=", 1) for x in a if "=" in x)
a = [x for x in a if "=" not in x]
src, dst, length = a[0], a[1], float(a[2])
flip = len(a) > 3 and a[3] == "flip"
preview = a[4] if len(a) > 4 else (a[3] if len(a) > 3 and a[3] != "flip" else None)
common.reset()
obj = common.import_glb(src, "Creature")
common.largest_part(obj, float(opts.get("keep", 0.02)))

co = np.array([v.co[:] for v in obj.data.vertices])
xy = co[:, :2] - co[:, :2].mean(axis=0)
_, _, vt = np.linalg.svd(xy, full_matrices=False)
axis = vt[0]                                    # long horizontal axis
if "axis" in opts:
    # axis=x|y: the body's axis given (a dragon's spread wings were wider than it is long).
    axis = np.array([1.0, 0.0]) if opts["axis"] == "x" else np.array([0.0, 1.0])
t = xy @ axis
lo_end = co[t < np.quantile(t, 0.2)]
hi_end = co[t > np.quantile(t, 0.8)]
head_is_hi = np.quantile(hi_end[:, 2], 0.95) > np.quantile(lo_end[:, 2], 0.95)
if flip:
    head_is_hi = not head_is_hi
fwd = axis if head_is_hi else -axis
# Rotate so the head points to -Y (Blender front, exports as glTF +Z).
ang = math.atan2(fwd[0], -fwd[1]) + math.radians(float(opts.get("yaw", 0)))
obj.data.transform(Matrix.Rotation(ang, 4, "Z"))
lo, hi = common.bounds(obj)
s = length / (hi.y - lo.y)
obj.data.transform(Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
obj.data.transform(Matrix.Scale(s, 4))
obj.data.update()
if "drop" in opts:
    import bmesh
    fx, fy, fz = (float(v) for v in opts["drop"].split(","))
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    # Welded positions (the glTF splits vertices at UV seams): flood from the foot through the
    # edges below the cut, across seams by position.
    key = lambda v: tuple(round(c, 4) for c in v.co)
    by_pos = {}
    for v in bm.verts:
        by_pos.setdefault(key(v), []).append(v)
    seen = set()
    todo = [v for v in bm.verts if v.co.z < 0.4 and math.hypot(v.co.x - fx, v.co.y - fy) < 0.5]
    while todo:
        v = todo.pop()
        if v.index in seen or v.co.z >= fz:
            continue
        seen.add(v.index)
        todo.extend(by_pos[key(v)])
        for e in v.link_edges:
            todo.append(e.other_vert(v))
    gone = [bm.verts[i] for i in seen]
    near = {key(e.other_vert(v)) for v in gone for e in v.link_edges if e.other_vert(v).index not in seen}
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    rim = [e for e in bm.edges if e.is_boundary and all(key(v) in near for v in e.verts)]
    bmesh.ops.holes_fill(bm, edges=rim, sides=0)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    print(f"DROP the limb at ({fx}, {fy}) below {fz} m: {len(gone)} vertices, the opening capped ({len(rim)} edges)")
if "cut" in opts:
    # What a drop leaves (the dragon's: the extra leg's upper arm standing out of its chest): the
    # part flooded from the seed (sx, sy, sz) through vertices on the normal's side of the plane
    # through (px, py, pz) and below zmax, cut off; the opening capped and the cap smoothed into
    # the skin round it.
    import bmesh
    c = [float(v) for v in opts["cut"].split(",")]
    seed, P, N, zmax = Vector(c[0:3]), Vector(c[3:6]), Vector(c[6:9]).normalized(), c[9]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    key = lambda v: tuple(round(x, 4) for x in v.co)
    by_pos = {}
    for v in bm.verts:
        by_pos.setdefault(key(v), []).append(v)
    seen = set()
    todo = [v for v in bm.verts if (v.co - seed).length < 0.25]
    while todo:
        v = todo.pop()
        if v.index in seen or (v.co - P).dot(N) <= 0 or v.co.z > zmax:
            continue
        seen.add(v.index)
        todo.extend(by_pos[key(v)])
        todo.extend(e.other_vert(v) for e in v.link_edges)
    gone = [bm.verts[i] for i in seen]
    near = {key(e.other_vert(v)) for v in gone for e in v.link_edges if e.other_vert(v).index not in seen}
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    rim = [e for e in bm.edges if e.is_boundary and all(key(v) in near for v in e.verts)]
    cap = bmesh.ops.holes_fill(bm, edges=rim, sides=0)["faces"]
    bmesh.ops.triangulate(bm, faces=cap)
    ring = {v for e in rim if e.is_valid for v in e.verts}
    ring |= {e.other_vert(v) for v in list(ring) for e in v.link_edges}
    for _i in range(6):
        bmesh.ops.smooth_vert(bm, verts=list(ring), factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    print(f"CUT {len(gone)} vertices from {tuple(c[0:3])}, the opening capped ({len(rim)} edges)")
if "center" in opts:
    # center=y:x,y:x,...: the spine's sideways place along the body (measured), moved onto x = 0;
    # past the last point the rest (the tail) moved over as far as there, its own curve kept.
    # Before mirror_mid: mirrored about a spine off the middle, the dragon's rump forked in two
    # where its tail leaves the body to one side.
    pts = sorted(tuple(float(v) for v in p.split(":")) for p in opts["center"].split(","))
    co = np.array([v.co[:] for v in obj.data.vertices])
    co[:, 0] -= np.interp(co[:, 1], [p[0] for p in pts], [p[1] for p in pts])
    obj.data.vertices.foreach_set("co", co.ravel())
    obj.data.update()
    print(f"CENTER the spine on x = 0 ({len(pts)} points)")
if "mirror_mid" in opts:
    # mirror_mid=y0,y1: the middle of the body (all of it from the neck's base at y0 to the
    # tail's at y1: chest, legs, wings) made symmetric, its left side (+X) mirrored onto the
    # right; the head and neck before y0 and the tail past y1 kept as they are (they curve off to
    # a side: mirrored too, the head came loose and the tail forked). The dragon's right legs were
    # set on wrong: the foreleg's upper arm ran back along the flank to the hind leg's hip.
    # The two cut faces: the copy's edge bent over its last metre onto the old skin, welded.
    import bmesh
    from mathutils.kdtree import KDTree
    y0, y1 = (float(v) for v in opts["mirror_mid"].split(","))
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)     # (the glTF's seams welded: the cuts' edges are real)
    for co, no in (((0, 0, 0), (1, 0, 0)), ((0, y0, 0), (0, 1, 0)), ((0, y1, 0), (0, 1, 0))):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=co, plane_no=no)
    cen = {f: f.calc_center_median() for f in bm.faces}

    def flood(seeds, ok):
        seen, todo = set(seeds), list(seeds)
        while todo:
            f = todo.pop()
            for e in f.edges:
                for g in e.link_faces:
                    if g not in seen and ok(cen[g]):
                        seen.add(g)
                        todo.append(g)
        return seen
    head = flood([min(bm.faces, key=lambda f: cen[f].y)], lambda c: c.y < y0)
    # The tail: from all of it low behind y1 (its curled tip lying by the left hind foot is a part
    # of its own), with that tip; not the old right hind leg's back reaching past y1.
    tail = flood([f for f in bm.faces if cen[f].y > y1 + 0.3 and cen[f].z < 2.2],
                 lambda c: (c.y > y1 and not (c.y < y1 + 1.2 and ((c.x < -0.7 and c.z < 1.6) or (c.x < -0.25 and c.z < 0.95))))
                 or (c.z < 1.0 and c.x > 1.0 and c.y > y1 - 1.0))
    keep = head | tail
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep and cen[f].x < 0], context="FACES")
    left = [f for f in bm.faces if f not in keep and cen[f].x > 0]
    dup = bmesh.ops.duplicate(bm, geom=left)
    nv = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMVert)]
    for v in nv:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=[g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)])
    bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if abs(v.co.x) < 1e-4], dist=1e-4)
    nvs = set(nv)
    onplane = lambda v: abs(v.co.y - y0) < 1e-3 or abs(v.co.y - y1) < 1e-3
    old_edge = [v for v in bm.verts if v.is_valid and v.is_boundary and v not in nvs and v.co.x < 0 and onplane(v)]
    new_edge = [v for v in nv if v.is_valid and v.is_boundary and v.co.x < -1e-4 and onplane(v)]
    kd = KDTree(len(old_edge))
    for i, v in enumerate(old_edge):
        kd.insert(v.co, i)
    kd.balance()
    offs = []
    for v in new_edge:
        co, _i, d = kd.find(v.co)
        offs.append(co - v.co if d < 0.8 else Vector())
    kb = KDTree(len(new_edge))
    for i, v in enumerate(new_edge):
        kb.insert(v.co, i)
    kb.balance()
    moves = []
    for v in nv:
        if v.is_valid and abs(v.co.x) > 1e-4:
            _co, i, d = kb.find(v.co)
            if d < 1.0:
                t = 1.0 - d
                moves.append((v, offs[i] * (t * t * (3 - 2 * t))))
    for v, m in moves:
        v.co += m
    bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if v.is_valid and v.is_boundary and abs(v.co.x) < 2.0
                                        and (abs(v.co.y - y0) < 1.2 or abs(v.co.y - y1) < 1.2)], dist=0.06)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    # Scraps cut loose (bits of the old right side left standing): pieces under 1% of the faces.
    rest, scraps = set(bm.faces), []
    while rest:
        f = rest.pop()
        part, todo = [f], [f]
        while todo:
            g = todo.pop()
            for e in g.edges:
                for h in e.link_faces:
                    if h in rest:
                        rest.discard(h)
                        part.append(h)
                        todo.append(h)
        if len(part) < 0.01 * len(bm.faces):
            scraps += part
    bmesh.ops.delete(bm, geom=scraps, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    print(f"MIRROR_MID ({len(scraps)} faces of loose scraps removed)")
    print(f"MIRROR_MID y {y0}..{y1}: head {len(head)} and tail {len(tail)} faces kept, {len(left)} mirrored")
if float(opts.get("widen", 1.0)) != 1.0:
    # k near the middle, easing to a plain shift further out; widen_neck=k2: the neck from its
    # base on (ahead of the forelegs, 12-20% of the length ahead of the middle) eased to k2, so
    # a fuller body does not come with a thick neck; the tail likewise eased back to 1.
    k = float(opts["widen"])
    kn = float(opts.get("widen_neck", k))
    co = np.array([v.co[:] for v in obj.data.vertices])
    w0, w1 = 0.07 * length, 0.14 * length
    u = np.linspace(0.0, float(np.abs(co[:, 0]).max()) + 1e-6, 4000)
    t = np.clip((u - w0) / (w1 - w0), 0.0, 1.0)
    sm = t * t * (3 - 2 * t)
    # slope = k + (1 - k) sm = sm + k (1 - sm): its integral is linear in k, S + k (u - S).
    S = np.concatenate([[0.0], np.cumsum(0.5 * (sm[1:] + sm[:-1]) * np.diff(u))])
    smooth = lambda a, b, y: np.clip((y - a) / (b - a), 0.0, 1.0) ** 2 * (3 - 2 * np.clip((y - a) / (b - a), 0.0, 1.0))
    y = co[:, 1]
    neck = smooth(-0.12 * length, -0.2 * length, y)        # 0 at the shoulders, 1 out on the neck
    tail = smooth(0.15 * length, 0.3 * length, y)
    kv = k + (kn - k) * neck + (1.0 - k) * tail
    ax = np.abs(co[:, 0])
    Sx = np.interp(ax, u, S)
    co[:, 0] = np.sign(co[:, 0]) * (Sx + kv * (ax - Sx))
    obj.data.vertices.foreach_set("co", co.ravel())
    obj.data.update()
    print(f"WIDEN x{k} (neck x{kn}) within {w0:.2f} m of the middle")
common.export_glb([obj], dst)
if preview:
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = 600, 400
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", length * 1.4
    cam.location = Vector((6, 0, length * 0.35))
    cam.rotation_euler = (math.radians(90), 0, math.radians(90))
    sc.camera = cam
    sc.render.filepath = preview
    bpy.ops.render.render(write_still=True)
lo, hi = common.bounds(obj)
print("REPORT", dst, "size", [round(v, 2) for v in (hi - lo)], "head_was_hi_end", bool(head_is_hi))
