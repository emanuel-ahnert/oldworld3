"""Walls carried down to the ground. A generated house's walls often stop short of the model's
lowest point (rubble or a doorstep at one end, a base that slopes), and set with that point on
the ground the rest of the house floated, the eye going in under its walls (house1: 0.7 m along
its sides and back). Every lower rim of a wall near the foot (an edge with a wall face above it
and none below, up to RIM over the foot) gets the wall carried on straight down to the model's
lowest level; a rim broken off (an open doorway with no sill, a post going lower than the wall
beside it) is joined to the nearest loose end along the same wall, within GAP. It follows the
walls exactly (corners, recesses), so nothing stands free; the model's lowest point and size
stay the same, so it is placed as before. Its texture is baked: each texel is the colour of the
real wall as far above the rim as the texel is below it (a stone wall goes on as stone), cast
for from outside onto the wall (the generated atlases are in small pieces: UVs mirrored straight
from the wall jumped between them). Models whose walls already reach the bottom (foot under
FOOT_MIN) are left alone. Run house_holes.py after it: an open doorway now goes down to the
ground and wants its panel.

(This replaced Placement's plinth: a prism under the convex hull of the walls' foot in a tinted
rock texture, which cut across the corners, stood free in the open beside narrower parts and
looked like a band of curved wood.)

    blender -b -P tools/pipeline/house_foot.py -- MODEL.glb [...]           (writes each back)
    blender -b -P tools/pipeline/house_foot.py -- --dry MODEL.glb [...]     (only reports)
    ... -- --debug MODEL.glb       (the added walls in plain cyan, to see where they went)
"""
import bpy, bmesh, sys, math, os, tempfile
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

FOOT_MIN = 0.012     # of the height: a foot this low needs nothing (Placement's old FOOT_MIN)
FOOT_MAX = 0.14      # of the height: the foot looked for up to here
COVER = 0.88         # the foot: the lowest level whose geometry spans this much of the footprint
RIM = 0.06           # of the height: wall rims up to this far over the foot are carried down
WALL = 0.75          # |normal z| under this: a wall face
GAP = 0.12           # of the size: loose rim ends this close are joined (an open doorway's width)
MIRROR_MAX = 0.12    # of the height: the mirror reaches no further up the wall than this
OUT = 0.02           # of the size: the texels' rays start this far outside the wall
TEX = 512            # the baked texture's size (px)
PAD = 2              # px round each strip in it


def hull_area(p):
    """Area of the 2D convex hull of points p (N x 2), monotone chain."""
    if len(p) < 3:
        return 0.0
    pts = sorted(set(map(tuple, np.round(p, 6))))
    if len(pts) < 3:
        return 0.0

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for q in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], q) <= 0:
            lower.pop()
        lower.append(q)
    for q in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], q) <= 0:
            upper.pop()
        upper.append(q)
    hull = lower[:-1] + upper[:-1]
    return abs(sum(hull[i][0] * hull[(i + 1) % len(hull)][1] - hull[(i + 1) % len(hull)][0] * hull[i][1]
                   for i in range(len(hull)))) / 2


def foot_level(P, lo, h):
    """The walls' foot, of the height over the lowest point (as Placement found it)."""
    below = lambda y: P[P[:, 2] < lo + y * h][:, :2]
    full = hull_area(below(FOOT_MAX))
    fr = 0.005
    while fr < FOOT_MAX:
        if hull_area(below(fr)) >= COVER * full:
            return fr
        fr += 0.005
    return FOOT_MAX


def level(f):
    """A face's normal made level, or None (a floor or a ceiling)."""
    n = Vector((f.normal.x, f.normal.y, 0))
    return n.normalized() if n.length >= 0.2 else None


def find_rims(bm, top, bot, h):
    """[(edge, wall face above it)]: the walls' lower rims between bot and top."""
    eps = h * 1e-3
    rims = []
    for e in bm.edges:
        a, b = e.verts
        zmin, zmax = min(a.co.z, b.co.z), max(a.co.z, b.co.z)
        if zmax > top or zmax - bot < h * 0.002:
            continue
        above, below = None, False
        for f in e.link_faces:
            if abs(f.normal.z) >= WALL:
                continue
            oz = [v.co.z for v in f.verts if v not in (a, b)]
            oz = sum(oz) / len(oz)
            if oz > zmax + eps:
                above = above or f
            elif oz < zmin - eps:
                below = True
        if above is not None and not below and level(above) is not None:
            rims.append((e, above))
    return rims


def bridges(rims, size, h):
    """[(p, q, facing)]: loose rim ends joined to the nearest one they face along the wall."""
    ends_of = {}
    for e, f in rims:
        for v in e.verts:
            ends_of.setdefault(v.index, []).append((f, v))
    parent = {i: i for i in ends_of}

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    for e, f in rims:
        i, j = find(e.verts[0].index), find(e.verts[1].index)
        if i != j:
            parent[i] = j
    clen = {}
    for e, f in rims:
        r = find(e.verts[0].index)
        clen[r] = clen.get(r, 0.0) + e.calc_length()
    ends = [ends_of[i][0] for i in ends_of if len(ends_of[i]) == 1]
    pairs = []
    for x in range(len(ends)):
        for y in range(x + 1, len(ends)):
            (f1, p), (f2, q) = ends[x], ends[y]
            d = (p.co.xy - q.co.xy).length
            if d < 1e-6 or d > GAP * size or abs(p.co.z - q.co.z) > 0.08 * h:
                continue
            n1, n2 = level(f1), level(f2)
            if n1.dot(n2) < 0.0:
                continue
            nav = n1 + n2
            if nav.length < 1e-3:
                continue
            nav.normalize()
            along = (q.co - p.co).to_2d().normalized().to_3d()
            if abs(along.dot(nav)) > 0.6:
                continue               # (across the house, not along its wall)
            if find(p.index) == find(q.index) and clen[find(p.index)] < 2.5 * d:
                continue               # (the two ends of one short bit)
            pairs.append((d, x, y, nav))
    pairs.sort(key=lambda t: t[0])
    used, out = set(), []
    for d, x, y, nav in pairs:
        if x in used or y in used:
            continue
        used.update((x, y))
        out.append((ends[x][1], ends[y][1], nav))
    return out


def colour_node(mat):
    """The image node feeding a material's base colour, or None."""
    if mat is None or not mat.use_nodes:
        return None
    for ln in mat.node_tree.links:
        if ln.to_socket.name == "Base Color" and ln.from_node.type == "TEX_IMAGE" and ln.from_node.image is not None:
            return ln.from_node
    return None


def image_of(mat):
    """The base colour image of a material, as a float array (H, W, 4), or None."""
    n = colour_node(mat)
    if n is None:
        return None
    w, hh = n.image.size
    buf = np.empty(w * hh * 4, dtype=np.float32)
    n.image.pixels.foreach_get(buf)
    return buf.reshape(hh, w, 4)


def fix(path, dry, debug):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    me = ob.data
    P = np.array([tuple(v.co) for v in me.vertices])
    lo, hi = P.min(0), P.max(0)
    h = hi[2] - lo[2]
    size = max(hi[0] - lo[0], hi[1] - lo[1])
    foot = foot_level(P, lo[2], h)
    name = path.split("/")[-1]
    if foot < FOOT_MIN or foot >= FOOT_MAX:
        print("FOOT %s: foot %.1f%%, left as it is" % (name, foot * 100))
        return
    bot = lo[2]
    # The walls' topology on a welded copy (the import splits vertices along UV seams).
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=size * 1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    bm.verts.index_update()
    uvl = bm.loops.layers.uv.active
    rims = find_rims(bm, lo[2] + (foot + RIM) * h, bot, h)
    joins = bridges(rims, size, h)
    print("FOOT %s: foot %.1f%% (%.3f of %.3f), %d wall rims, %d gaps joined" % (name, foot * 100, foot * h, h, len(rims), len(joins)))
    if dry or not rims:
        bm.free()
        return
    # The strips: [top a, top b, facing, material], each carried down to bot.
    strips = [(e.verts[0].co.copy(), e.verts[1].co.copy(), level(f), f.material_index) for e, f in rims]
    strips += [(p.co.copy(), q.co.copy(), nav, 0) for p, q, nav in joins]
    strips = [s for s in strips if max(s[0].z, s[1].z) - bot > h * 0.002 and (s[0].xy - s[1].xy).length > 1e-6]
    # Their place in the baked texture: a rectangle each (along the rim x up from bot), packed
    # in shelves; the texel size the finest that fits.
    dims = [((s[0].xy - s[1].xy).length, max(s[0].z, s[1].z) - bot) for s in strips]
    area = sum(w * hh for w, hh in dims)
    t = math.sqrt(area / (0.55 * TEX * TEX))
    while True:
        x = y = shelf = 0
        ok = True
        order = sorted(range(len(dims)), key=lambda i: -dims[i][1])
        place = [None] * len(dims)
        for i in order:
            pw = int(math.ceil(dims[i][0] / t)) + 2 * PAD
            ph = int(math.ceil(dims[i][1] / t)) + 2 * PAD
            if x + pw > TEX:
                x, y, shelf = 0, y + shelf, 0
            if y + ph > TEX or pw > TEX:
                ok = False
                break
            place[i] = (x, y)
            x += pw
            shelf = max(shelf, ph)
        if ok:
            break
        t *= 1.1
    # The wall's colours: the source images by material, and rays onto the walls.
    bvh = BVHTree.FromBMesh(bm)
    imgs = {i: image_of(m) for i, m in enumerate(me.materials)}
    avg = np.array([0.4, 0.38, 0.35, 1.0], dtype=np.float32)
    for im in imgs.values():
        if im is not None:
            avg = im.reshape(-1, 4).mean(0)
            break

    def sample(img, uv):
        hh, w = img.shape[:2]
        fx, fy = (uv.x % 1.0) * w - 0.5, (uv.y % 1.0) * hh - 0.5
        x0, y0 = int(math.floor(fx)), int(math.floor(fy))
        ax, ay = fx - x0, fy - y0
        x0, x1 = x0 % w, (x0 + 1) % w
        y0, y1 = y0 % hh, (y0 + 1) % hh
        return (img[y0, x0] * (1 - ax) * (1 - ay) + img[y0, x1] * ax * (1 - ay) +
                img[y1, x0] * (1 - ax) * ay + img[y1, x1] * ax * ay)

    def wall_colour(x, y, z, nh):
        o = Vector((x, y, z)) + nh * OUT * size
        loc, nrm, fi, dist = bvh.ray_cast(o, -nh, OUT * size * 3)
        if loc is None:
            return None
        f = bm.faces[fi]
        img = imgs.get(f.material_index)
        if img is None:
            return None
        wts = poly_3d_calc([lp.vert.co for lp in f.loops], loc)
        uv = sum((lp[uvl].uv * wi for lp, wi in zip(f.loops, wts)), Vector((0, 0)))
        return sample(img, uv)

    tex = np.zeros((TEX, TEX, 4), dtype=np.float32)
    tex[:, :] = avg
    tex[:, :, 3] = 1.0
    misses = done = 0
    for i, (a, b, nh, mat) in enumerate(strips):
        px, py = place[i]
        w, hh = dims[i]
        pw = int(math.ceil(w / t)) + 2 * PAD
        ph = int(math.ceil(hh / t)) + 2 * PAD
        last = None
        for ix in range(pw):
            k = min(max((ix - PAD + 0.5) * t / w, 0.0), 1.0)
            xy = a.xy.lerp(b.xy, k)
            rim = a.z + (b.z - a.z) * k
            for iy in range(ph):
                z = bot + (iy - PAD + 0.5) * t
                d = rim - z
                zs = rim + min(abs(d), MIRROR_MAX * h) if d > 0 else z     # (over the rim: the wall itself)
                c = wall_colour(xy.x, xy.y, zs, nh)
                if c is None:
                    c = wall_colour(xy.x, xy.y, rim + h * 0.01, nh)
                if c is None:
                    misses += 1
                    c = last if last is not None else avg
                last = c
                tex[py + iy, px + ix] = c
                done += 1
    tex[:, :, 3] = 1.0
    # The geometry: a quad per strip (two triangles), UVs into its rectangle.
    new = bmesh.new()
    nuv = new.loops.layers.uv.new("UVMap")
    for i, (a, b, nh, mat) in enumerate(strips):
        px, py = place[i]
        w, hh = dims[i]
        u0 = (px + PAD) / TEX
        u1 = (px + PAD + w / t) / TEX
        v0 = (py + PAD) / TEX
        va = (py + PAD + (a.z - bot) / t) / TEX
        vb = (py + PAD + (b.z - bot) / t) / TEX
        A = new.verts.new(a)
        B = new.verts.new(b)
        A2 = new.verts.new((a.x, a.y, bot))
        B2 = new.verts.new((b.x, b.y, bot))
        uv = {A: (u0, va), B: (u1, vb), A2: (u0, v0), B2: (u1, v0)}
        for tri in ((A, B, B2), (A, B2, A2)):
            if len({v.co.to_tuple(7) for v in tri}) < 3:
                continue
            try:
                nf = new.faces.new(tri)
            except ValueError:
                continue
            nf.normal_update()
            if nf.normal.dot(nh) < 0:
                nf.normal_flip()
            nf.smooth = False
            for lp in nf.loops:
                lp[nuv].uv = uv[lp.vert]
    bm.free()
    # Its material: the house's first one with the baked image in place of its texture.
    base = me.materials[0] if len(me.materials) else None
    img = bpy.data.images.new(name.replace(".glb", "") + "_foot", TEX, TEX, alpha=False)
    img.pixels.foreach_set(tex.reshape(-1))
    # (saved as a PNG and packed: an image only in memory the glTF exporter leaves out)
    img.filepath_raw = os.path.join(tempfile.gettempdir(), name.replace(".glb", "") + "_foot.png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    fm = base.copy() if base is not None else bpy.data.materials.new("foot")
    fm.name = "foot"
    if debug:
        fm = bpy.data.materials.new("foot_debug")
        fm.diffuse_color = (0, 1, 1, 1)
    elif fm.use_nodes:
        # The baked colours for the base colour; the house's other maps (roughness, normals)
        # don't fit the strips' UVs: off.
        cn = colour_node(fm)
        for ln in list(fm.node_tree.links):
            # (by name: bpy hands out a new wrapper each time, so "is" never matches)
            if ln.from_node.type == "TEX_IMAGE" and (cn is None or ln.from_node.name != cn.name):
                fm.node_tree.links.remove(ln)
        if cn is not None:
            cn.image = img
    cm = bpy.data.meshes.new("foot")
    new.to_mesh(cm)
    new.free()
    cm.materials.append(fm)
    co = bpy.data.objects.new("foot", cm)
    bpy.context.scene.collection.objects.link(co)
    bpy.ops.object.select_all(action="DESELECT")
    co.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False)
    print("FOOT %s: %d strips, %d texels (%d without a wall behind), texel %.4f, written" % (name, len(strips), done, misses, t))


argv = sys.argv[sys.argv.index("--") + 1:]
for p in [a for a in argv if not a.startswith("--")]:
    fix(p, "--dry" in argv, "--debug" in argv)
