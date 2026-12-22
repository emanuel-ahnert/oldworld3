"""Shared by the wooden props built in Blender (wagon.py, mine.py): the materials, planks and beams
with snapped ends, lathed parts, spoked wheels, sacks and barrels, the export and previews.
The caller runs as: blender -b -P <script>.py -- OUT.glb TEX_DIR [PREVIEW.png]
"""
import bpy, bmesh, sys, os, math, random
import numpy as np
from mathutils import Matrix, Vector, noise

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, TEX = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
R = random.uniform


def image_mat(name, px, rough=0.9, two=False):
    h, w = px.shape[:2]
    im = bpy.data.images.new(name, w, h)
    full = np.ones((h, w, 4), dtype=np.float32)
    full[..., :3] = np.clip(px, 0, 1)
    im.pixels[:] = full.ravel()
    im.update()
    im.pack()
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = im
    m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    m.use_backface_culling = not two
    return m


def wood(name, file, tint):
    im = bpy.data.images.load(os.path.abspath(os.path.join(TEX, file)))
    w, h = im.size
    px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::w // 512, ::w // 512, :3]
    return image_mat(name, px * np.array(tint, dtype=np.float32))


def cloth(name, base, weave, stain, two=True):
    """Woven stuff, 256 px: threads both ways, blotches of dirt (tiling)."""
    n = 256
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    rng = np.random.default_rng(5)
    v = 1 + weave * (np.sin(x * 64) * 0.5 + np.sin(y * 64) * 0.5) + rng.normal(0, weave * 0.5, (n, n))
    b = np.zeros((n, n))
    for _ in range(14):
        i, j = rng.integers(-4, 5, 2)
        b += np.sin(i * x + j * y + rng.uniform(0, 6.3)) / (1 + abs(i) + abs(j))
    b = np.clip((b - b.min()) / (b.max() - b.min()), 0, 1)[..., None]
    c = np.array(base) * (1 - b * 0.55) + np.array(stain) * b * 0.55
    return image_mat(name, c * v[..., None], 0.95, two)


def plain(name, rgb, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    m.use_backface_culling = True
    return m


MATS = {
    "board": wood("board", "hewn.png", (0.56, 0.45, 0.33)),
    "dark": wood("dark", "hewn.png", (0.36, 0.27, 0.19)),
    "raw": wood("raw", "hewn.png", (0.95, 0.76, 0.52)),       # freshly broken wood
    "canvas": cloth("canvas", (0.78, 0.72, 0.58), 0.05, (0.42, 0.34, 0.23)),
    "sack": cloth("sack", (0.58, 0.44, 0.27), 0.14, (0.36, 0.26, 0.15)),
    "iron": plain("iron", (0.075, 0.07, 0.068), 0.7, 0.1),
    "grain": cloth("grain", (0.8, 0.6, 0.25), 0.3, (0.6, 0.42, 0.16)),
    "fletch": plain("fletch", (0.55, 0.07, 0.05), 0.9),
}
KEYS = list(MATS)


class Mesh:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def add(self, m, verts, faces, uvs, key, smooth=False):
        """uvs: one (u, v) per corner of every face."""
        vs = [self.bm.verts.new(m @ Vector(v)) for v in verts]
        for f, uv in zip(faces, uvs):
            try:
                face = self.bm.faces.new([vs[i] for i in f])
            except ValueError:
                continue
            face.material_index = KEYS.index(key)
            face.smooth = smooth
            for lp, c in zip(face.loops, uv):
                lp[self.uv].uv = c

    def board(self, m, size, key, broken=(), tile=1.1):
        """A plank, its length along local x, centred; edges knocked off; broken: the ends (-1,
        1) that are snapped, in splinters of raw wood."""
        l, w, t = (s / 2 for s in size)
        e = min(w, t) * 0.22
        ou, ov = random.random(), random.random()
        ring = [(-w + e, -t), (w - e, -t), (w, -t + e), (w, t - e), (w - e, t), (-w + e, t), (-w, t - e), (-w, -t + e)]
        run = [0.0]
        for i in range(8):
            a, b = ring[i], ring[(i + 1) % 8]
            run.append(run[-1] + math.dist(a, b))
        vs, fs, us = [], [], []
        for x in (-l, l):
            vs += [(x, y, z) for y, z in ring]
        for i in range(8):
            j = (i + 1) % 8
            fs.append((i, j, 8 + j, 8 + i))
            us.append([(ou + run[i] / tile, ov - l / tile), (ou + run[i + 1] / tile, ov - l / tile),
                       (ou + run[i + 1] / tile, ov + l / tile), (ou + run[i] / tile, ov + l / tile)])
        for s, base in ((-1, 0), (1, 8)):
            if s in broken:
                continue
            f = tuple(range(base, base + 8))
            fs.append(f if s > 0 else f[::-1])
            us.append([(ou + vs[i][1] / tile, ov + vs[i][2] / tile) for i in fs[-1]])
        self.add(m, vs, fs, us, key)
        for s in broken:
            n = max(3, int(size[1] / 0.035))
            for k in range(n):
                y0, y1 = -w + 2 * w * k / n, -w + 2 * w * (k + 1) / n
                tip = (s * (l + R(0.03, 0.2)), R(y0, y1), R(-t, t) * 0.7)
                x = s * l
                v = [(x, y0, -t * 0.96), (x, y1, -t * 0.96), (x, y1, t * 0.96), (x, y0, t * 0.96), tip]
                f = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
                if s < 0:
                    f = [q[::-1] for q in f]
                self.add(m, v, f, [[(R(0, 1), 0), (R(0, 1), 0.02), (R(0, 1), 0.2)]] * 4, "raw")

    def lathe(self, m, prof, key, seg=16, tile=0.8, smooth=True, caps=True):
        """prof: (x, r) along local x."""
        vs, fs, us = [], [], []
        for x, r in prof:
            vs += [(x, r * math.cos(TAU * i / seg), r * math.sin(TAU * i / seg)) for i in range(seg)]
        for k in range(len(prof) - 1):
            for i in range(seg):
                j = (i + 1) % seg
                a, b = k * seg, (k + 1) * seg
                fs.append((a + i, a + j, b + j, b + i))
                rr = max(p[1] for p in prof)
                c = TAU * rr / tile / seg
                us.append([(i * c, prof[k][0] / tile), ((i + 1) * c, prof[k][0] / tile), ((i + 1) * c, prof[k + 1][0] / tile), (i * c, prof[k + 1][0] / tile)])
        self.add(m, vs, fs, us, key, smooth)
        if caps:
            for k, rev in ((0, True), (len(prof) - 1, False)):
                if prof[k][1] <= 0.001:
                    continue
                f = list(range(k * seg, k * seg + seg))
                if rev:
                    f = f[::-1]
                v = [vs[i] for i in f]
                self.add(m, v, [tuple(range(seg))], [[(p[1] / tile + 0.3, p[2] / tile + 0.4) for p in v]], key)

    def done(self):
        bm = self.bm
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for k in KEYS:
            me.materials.append(MATS[k])
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


TAU = math.tau
T = Matrix.Translation


def rot(a, ax):
    return Matrix.Rotation(a, 4, ax)


def along(a, b, up=(0, 0, 1)):
    """A frame at the middle of a..b, its x along it."""
    a, b = Vector(a), Vector(b)
    x = (b - a).normalized()
    y = Vector(up).cross(x)
    y = y.normalized() if y.length > 1e-3 else Vector((0, 1, 0))
    z = x.cross(y)
    m = Matrix((x, y, z)).transposed().to_4x4()
    return T((a + b) / 2) @ m


def beam(me, m, a, b, w, t, key, broken=()):
    me.board(m @ along(a, b), ((Vector(b) - Vector(a)).length, w, t), key, broken)


def wheel(me, m, r, missing=(), spokes=10):
    """Its axle along local y, centred. missing: felloes gone (of `spokes`), their spokes snapped."""
    w, d = 0.075, 0.085                      # the rim's width and depth
    sub = 3
    for f in range(spokes):
        a0 = TAU * f / spokes
        if f not in missing:
            for ring, r0, r1, wd, key in (("rim", r - d, r - 0.012, w, "board"), ("tyre", r - 0.014, r, w * 0.92, "iron")):
                vs, fs, us = [], [], []
                gap = 0.006 / r if ring == "rim" else 0.0
                for k in range(sub + 1):
                    a = a0 + gap + (TAU / spokes - 2 * gap) * k / sub
                    c, s = math.cos(a), math.sin(a)
                    vs += [(c * r0, -wd / 2, s * r0), (c * r1, -wd / 2, s * r1), (c * r1, wd / 2, s * r1), (c * r0, wd / 2, s * r0)]
                for k in range(sub):
                    for i in range(4):
                        j = (i + 1) % 4
                        fs.append((k * 4 + i, k * 4 + j, k * 4 + 4 + j, k * 4 + 4 + i))
                        u = i * 0.08 + f * 0.13
                        us.append([(u, k * 0.12), (u + 0.08, k * 0.12), (u + 0.08, k * 0.12 + 0.12), (u, k * 0.12 + 0.12)])
                fs += [(0, 3, 2, 1), tuple(sub * 4 + i for i in (0, 1, 2, 3))]
                us += [[(0, 0), (0.1, 0), (0.1, 0.1), (0, 0.1)]] * 2
                me.add(m, vs, fs, us, key)
        a = a0 + TAU / spokes / 2
        end = r - d + 0.01
        snapped = f in missing
        if snapped:
            end = R(0.45, 0.75) * r
        beam(me, m, (math.cos(a) * 0.07, 0, math.sin(a) * 0.07), (math.cos(a) * end, 0, math.sin(a) * end), 0.042, 0.05, "board", (1,) if snapped else ())
    hub = m @ rot(math.pi / 2, "Z")
    me.lathe(hub, [(-0.13, 0.055), (-0.12, 0.07), (-0.05, 0.095), (0.05, 0.095), (0.12, 0.07), (0.13, 0.055)], "dark", 14)
    for x in (-0.09, 0.09):
        me.lathe(hub, [(x - 0.014, 0.087), (x + 0.014, 0.087)], "iron", 14)


def sack(me, m, sx, sy, sz, seed, key="sack"):
    """A full sack lying on local z 0: a slumped bag with folds and a tied neck at +x."""
    nu, nv = 18, 12
    vs, fs, us = [], [], []
    for i in range(nu + 1):
        u = i / nu
        x = -1 + 2 * u
        r = max(0.0, 1 - abs(x) ** 3.2) ** 0.45
        if u > 0.8:
            r = max(0.16, r * (1 - (u - 0.8) * 4.4))      # the neck
        if u > 0.95:
            r = 0.22
        for j in range(nv):
            a = TAU * j / nv
            n = 1 + 0.12 * noise.noise(Vector((x * 2 + seed, math.cos(a) * 1.5, math.sin(a) * 1.5))) + (0.07 * math.cos(a * 6) if u > 0.6 else 0)
            y, z = math.cos(a) * r * n, math.sin(a) * r * n
            zz = 1 + z if z > -0.6 else 0.4 + (z + 0.6) * 0.4
            droop = 0.55 * max(0.0, u - 0.7)
            vs.append((x * sx, y * sy, max(0.0, (zz - 0.25 - droop)) * sz * 0.6))
    for i in range(nu):
        for j in range(nv):
            k = (j + 1) % nv
            fs.append((i * nv + j, (i + 1) * nv + j, (i + 1) * nv + k, i * nv + k))
            us.append([(i / nu * 3, j / nv * 3), ((i + 1) / nu * 3, j / nv * 3), ((i + 1) / nu * 3, (j + 1) / nv * 3), (i / nu * 3, (j + 1) / nv * 3)])
    fs += [tuple(range(nv)), tuple(nu * nv + j for j in reversed(range(nv)))]
    us += [[(0, 0)] * nv] * 2
    me.add(m, vs, fs, us, key, True)
    neck = 0.86
    me.lathe(m @ T((sx * (2 * neck - 1), 0, sz * 0.4)), [(-0.015, 0.05), (0.015, 0.05)], "dark", 8)


def barrel(me, m, r, h):
    p = [(-h / 2 + h * i / 8, r * (0.8 + 0.2 * math.cos((i / 8 - 0.5) * math.pi * 0.95))) for i in range(9)]
    seg = 14
    # Staves: each a strip of its own, a hair apart.
    for s in range(seg):
        a0, a1 = TAU * (s + 0.03) / seg, TAU * (s + 0.97) / seg
        vs, fs, us = [], [], []
        o = random.random()
        k = R(0.985, 1.015)
        for x, q in p:
            for a in (a0, a1):
                vs.append((x, q * k * math.cos(a), q * k * math.sin(a)))
        for i in range(8):
            fs.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
            us.append([(o, p[i][0]), (o + 0.12, p[i][0]), (o + 0.12, p[i + 1][0]), (o, p[i + 1][0])])
        me.add(m, vs, fs, us, "board")
    me.lathe(m, [(x, q * 0.96) for x, q in p], "dark", seg)
    for f in (0.07, 0.3, 0.7, 0.93):
        x = -h / 2 + h * f
        q = r * (0.8 + 0.2 * math.cos((f - 0.5) * math.pi * 0.95)) + 0.012
        me.lathe(m, [(x - 0.022, q), (x + 0.022, q)], "iron", 20, caps=False)


def finish(views, look=(0.2, 0.2, 0.7)):
    """Writes the glTF; with a third argument, previews from `views` too."""
    lo = min((o.matrix_world @ v.co).z for o in bpy.data.objects for v in o.data.vertices)
    print("MODEL", OUT, "tris", sum(len(p.vertices) - 2 for o in bpy.data.objects for p in o.data.polygons), "lowest", round(lo, 3))
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_yup=True, export_image_format="AUTO")
    if len(argv) >= 3:
        preview(views, look)


def preview(views, look):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 8
    sc.render.resolution_x, sc.render.resolution_y = 900, 620
    bpy.ops.mesh.primitive_plane_add(size=40)
    g = bpy.data.materials.new("g")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.25, 0.16, 1)
    bpy.context.object.data.materials.append(g)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (0.7, 0.3, 0.6)
    sc.collection.objects.link(sun)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.7, 0.9, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for i, at in enumerate(views):
        cam.location = at
        cam.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = argv[2].replace(".png", "_%d.png" % i)
        bpy.ops.render.render(write_still=True)
