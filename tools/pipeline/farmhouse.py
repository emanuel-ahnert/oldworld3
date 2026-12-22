"""The farmhouses (world/farmhouse.gd): one for every land with farms, in real size, with a doorway
the farmers run in through when raiders come, a door on its hinge, and a room behind it: a floor of
boards, a board ceiling, a hearth, a table, a bed.

    blender -b -P tools/pipeline/farmhouse.py -- OUT.glb KIND        (KIND: a key of KINDS)

The origin is the floor's top in the middle of the house; the front toward glTF +Z (Blender -y);
the foundation and the steps reach down DEEP m, for a house on a slope. The materials are names
only: the game gives them their textures (Farmhouse.MATS), shared by all the houses.
Objects: "house" and "door" (its origin on the hinge, at the closed position).
Dimensions shared with the game (Farmhouse): W, D, WALL, EAVE, RIDGE, DOOR_X, DOOR_W, DOOR_H, STEP_*.
"""
import bpy, bmesh, sys, math, random
from mathutils import Vector, noise

OUT, KIND = sys.argv[sys.argv.index("--") + 1:][:2]
random.seed(KIND)
R = random.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)

W, D, WALL = 9.0, 6.2, 0.34
EAVE = 2.85
DOOR_X, DOOR_W, DOOR_H = 0.4, 1.3, 2.25
STEP_W, STEP_TOP, STEP_RUN, STEP_RISE, STEPS = 2.1, 0.6, 0.32, 0.18, 7
DEEP = 1.7

KINDS = {
    "grassland": {"ridge": 5.6, "over": 0.55, "thick": 0.32, "sag": 0.10, "base": 0.75, "frame": True, "box": True, "hood": True},
    "north": {"ridge": 5.9, "over": 0.7, "thick": 0.2, "sag": 0.06, "base": 0.0, "logs": True, "horns": True, "hood": True},
    "mediterranean": {"ridge": 4.35, "over": 0.35, "thick": 0.16, "sag": 0.02, "base": 0.35, "box": True},
    "unholy": {"ridge": 6.7, "over": 0.4, "thick": 0.14, "sag": 0.22, "base": 1.0, "frame": True, "hood": True},
    "undead": {"ridge": 5.5, "over": 0.4, "thick": 0.14, "sag": 0.3, "base": 0.6, "frame": True, "boarded": True},
}
K = KINDS[KIND]
RIDGE = K["ridge"]
TILE = {"wall": 2.6, "stone": 1.6, "roof": 1.9, "timber": 1.1, "floor": 1.3, "log": 1.3, "paint": 1.1,
        "glass": 1.0, "iron": 1.0, "cloth": 0.8, "coals": 0.6, "soot": 1.6, "leaf": 0.5, "flower": 0.5, "clay": 1.0}
MATS = {}
hw, hd = W / 2, D / 2


def mat(key):
    if key not in MATS:
        MATS[key] = bpy.data.materials.new(key)
        MATS[key].use_backface_culling = True
    return MATS[key]


class Part:
    def __init__(self, name):
        self.name, self.bm, self.keys = name, bmesh.new(), []
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.own = self.bm.faces.layers.int.new("own")       # 1: brings its own UVs

    def _m(self, key):
        if key not in self.keys:
            self.keys.append(key)
        return self.keys.index(key)

    def poly(self, verts, faces, key, uvs=None):
        vs = [self.bm.verts.new(v) for v in verts]
        for i, f in enumerate(faces):
            face = self.bm.faces.new([vs[j] for j in f])
            face.material_index = self._m(key)
            if uvs:
                face[self.own] = 1
                for lp, c in zip(face.loops, uvs[i]):
                    lp[self.uv].uv = c

    def box(self, lo, hi, key):
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        if min(x1 - x0, y1 - y0, z1 - z0) < 1e-4:
            return
        self.poly([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
                  [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], key)

    def beam(self, a, b, w, h, key="timber", n=0):
        """A timber a..b, w wide (level) and h high, edges knocked off, the grain (the texture's v)
        along it; n: a round one of n sides, w across."""
        a, b = Vector(a), Vector(b)
        ax = (b - a).normalized()
        side = Vector((0, 0, 1)).cross(ax)
        side = side.normalized() if side.length > 0.01 else Vector((1, 0, 0))
        up = ax.cross(side)
        if n:
            p = [(math.cos(math.tau * (i + 0.5) / n) * w / 2, math.sin(math.tau * (i + 0.5) / n) * h / 2) for i in range(n)]
        else:
            e = min(w, h) * 0.12
            p = [(-w / 2 + e, -h / 2), (w / 2 - e, -h / 2), (w / 2, -h / 2 + e), (w / 2, h / 2 - e), (w / 2 - e, h / 2), (-w / 2 + e, h / 2), (-w / 2, h / 2 - e), (-w / 2, -h / 2 + e)]
        c = len(p)
        run = [0.0]
        for i in range(c):
            run.append(run[-1] + math.dist(p[i], p[(i + 1) % c]))
        t, ln, ou, ov = TILE[key], (b - a).length, random.random(), random.random()
        vs = [q + side * x + up * y for q in (a, b) for x, y in p]
        fs = [(i, (i + 1) % c, c + (i + 1) % c, c + i) for i in range(c)] + [tuple(range(c))[::-1], tuple(range(c, 2 * c))]
        us = [[(ou + run[i] / t, ov), (ou + run[i + 1] / t, ov), (ou + run[i + 1] / t, ov + ln / t), (ou + run[i] / t, ov + ln / t)] for i in range(c)]
        us += [[(ou + p[i % c][0] / t, ov + p[i % c][1] / t) for i in f] for f in fs[-2:]]
        self.poly(vs, fs, key, us)

    def done(self, origin=(0, 0, 0)):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for face in bm.faces:
            if face[self.own]:
                continue
            t = TILE[self.keys[face.material_index]]
            ax = max(range(3), key=lambda i: abs(face.normal[i]))
            for lp in face.loops:
                c = lp.vert.co
                lp[self.uv].uv = [(c.y / t, c.z / t), (c.x / t, c.z / t), (c.x / t, c.y / t)][ax]
        bmesh.ops.translate(bm, verts=bm.verts, vec=-Vector(origin))
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        for k in self.keys:
            me.materials.append(mat(k))
        ob = bpy.data.objects.new(self.name, me)
        ob.location = origin
        bpy.context.scene.collection.objects.link(ob)
        return ob


h = Part("house")

# --- the walls ------------------------------------------------------------------------------
# Each: its outer face's frame: at(u, out, z), u along the wall (0 its middle), out from its face.
SIDES = {
    "front": (lambda u, o, z: (u, -hd - o, z), hw),
    "back": (lambda u, o, z: (-u, hd + o, z), hw),
    "left": (lambda u, o, z: (-hw - o, -u, z), hd),
    "right": (lambda u, o, z: (hw + o, u, z), hd),
}
WIN_W, WIN_Z0, WIN_Z1 = 0.95, 1.05, 2.05
OPEN = {
    "front": [(DOOR_X - DOOR_W / 2, DOOR_X + DOOR_W / 2, 0.0, DOOR_H), (-3.1 - WIN_W / 2, -3.1 + WIN_W / 2, WIN_Z0, WIN_Z1), (2.95 - WIN_W / 2, 2.95 + WIN_W / 2, WIN_Z0, WIN_Z1)],
    "back": [(-2.6 - WIN_W / 2, -2.6 + WIN_W / 2, WIN_Z0, WIN_Z1)],
    "left": [(-0.2 - WIN_W / 2, -0.2 + WIN_W / 2, WIN_Z0, WIN_Z1)],
    "right": [(-WIN_W / 2, WIN_W / 2, WIN_Z0, WIN_Z1)],
}


def sbox(at, u0, u1, o0, o1, z0, z1, key):
    a, b = at(u0, o0, z0), at(u1, o1, z1)
    h.box([min(p, q) for p, q in zip(a, b)], [max(p, q) for p, q in zip(a, b)], key)


def pierced(at, u0, u1, o0, o1, z0, z1, holes, key):
    """A slab along a wall with its openings left out."""
    cuts = sorted({u0, u1, *[min(max(c, u0), u1) for a, b, _, _ in holes for c in (a, b)]})
    for a, b in zip(cuts, cuts[1:]):
        z = z0
        for _, _, l, t in sorted((q for q in holes if q[0] < (a + b) / 2 < q[1]), key=lambda q: q[2]):
            if l > z:
                sbox(at, a, b, o0, o1, z, min(l, z1), key)
            z = max(z, t)
        if z < z1:
            sbox(at, a, b, o0, o1, z, z1, key)


def spans(half, holes, z):
    """The stretches of a wall at height z between its openings."""
    out, u = [], -half
    for a, b, l, t in sorted(holes):
        if l - 0.04 < z < t + 0.04:
            out.append((u, a))
            u = b
    return out + [(u, half)]


SL = (RIDGE - EAVE) / hd                   # the roof's slope
for name, (at, half) in SIDES.items():
    inner = half if name in ("front", "back") else half - WALL       # (the corners once)
    holes = OPEN[name]
    # The foundation, a little out from the wall.
    pierced(at, -half - 0.08 if inner == half else -inner, half + 0.08 if inner == half else inner, -WALL, 0.08, -DEEP, K["base"], [(a, b, 0.0, t) for a, b, l, t in holes if l == 0.0], "stone")
    if K.get("logs"):
        dia = 0.3
        n = int(EAVE / dia) + 1
        for i in range(n):
            z = (i + 0.5) * EAVE / n + (0 if inner == half else 0.0)
            ext = 0.28 if (i % 2 == 0) == (inner == half) else -0.02
            for a, b in spans(half, holes, z):
                a2, b2 = a - (ext if a == -half else 0), b + (ext if b == half else 0)
                h.beam(at(a2, -WALL / 2, z), at(b2, -WALL / 2, z), dia * 1.13, EAVE / n * 1.12, "log", 8)
        pierced(at, -inner, inner, -WALL / 2 - 0.09, -WALL / 2 + 0.09, 0, EAVE, holes, "timber")
    else:
        pierced(at, -inner, inner, -WALL, 0, K["base"], EAVE, holes, "wall")
        if K["base"] > 0:
            pierced(at, -inner, inner, -WALL - 0.01, -WALL + 0.02, 0, K["base"], holes, "wall")       # (plastered inside)
    # The windows: a frame, leaded panes, shutters or boards.
    for a, b, z0, z1 in holes:
        if z0 == 0.0:
            continue
        sbox(at, a, b, -0.2, -0.16, z0, z1, "glass")
        for u in (a, b):
            h.beam(at(u, -WALL / 2 + 0.03, z0 - 0.05), at(u, -WALL / 2 + 0.03, z1 + 0.05), 0.12 if name in ("front", "back") else WALL + 0.1, WALL + 0.1 if name in ("front", "back") else 0.12, "timber")
        for z in (z0, z1):
            h.beam(at(a - 0.1, -WALL / 2 + 0.05, z), at(b + 0.1, -WALL / 2 + 0.05, z), WALL + 0.16, 0.12, "timber")
        m = (a + b) / 2
        h.beam(at(m, -0.17, z0), at(m, -0.17, z1), 0.05, 0.09, "timber")
        h.beam(at(a, -0.17, (z0 + z1) / 2), at(b, -0.17, (z0 + z1) / 2), 0.09, 0.05, "timber")
        if K.get("boarded"):
            for k in range(3):
                z = z0 + (z1 - z0) * (0.2 + 0.3 * k)
                t = R(-0.12, 0.12)
                h.beam(at(a - R(0.1, 0.25), 0.06, z - t), at(b + R(0.1, 0.25), 0.06, z + t), 0.035, 0.17, "timber")
        else:
            sw = (b - a) / 2
            for u0 in (a - sw - 0.05, b + 0.05):
                for k in range(3):
                    u = u0 + sw * (k + 0.5) / 3
                    h.beam(at(u, 0.05, z0 - 0.03), at(u, 0.05, z1 + 0.03), *((sw / 3 - 0.008, 0.035) if name in ("front", "back") else (0.035, sw / 3 - 0.008)), "paint")
                for z in (z0 + 0.18, z1 - 0.18):
                    h.beam(at(u0 + 0.02, 0.08, z), at(u0 + sw - 0.02, 0.08, z), 0.03, 0.08, "paint")
        if K.get("box") and name == "front":
            h.beam(at(a, 0.2, z0 - 0.12), at(b, 0.2, z0 - 0.12), 0.24, 0.2, "timber")
            for k in range(26):
                u, o, z, s = R(a + 0.06, b - 0.06), R(0.11, 0.3), z0 + R(-0.02, 0.14), R(0.03, 0.06)
                c = at(u, o, z)
                h.poly([(c[0] + s, c[1], c[2]), (c[0] - s, c[1], c[2]), (c[0], c[1] + s, c[2]), (c[0], c[1] - s, c[2]), (c[0], c[1], c[2] + s), (c[0], c[1], c[2] - s)],
                       [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5)], "leaf" if k % 5 < 3 else "flower")
    # The oak frame on the wall's face.
    if K.get("frame"):
        fb = name in ("front", "back")

        def post(u, z0, z1, w=0.2):
            h.beam(at(u, 0.0, z0), at(u, 0.0, z1), *((w, 0.12) if fb else (0.12, w)))

        for u in (-half + 0.08, half - 0.08):
            post(u, K["base"], EAVE, 0.24)
        for a, b, z0, z1 in holes:
            for u, s in ((a, -1), (b, 1)):
                if z0 > 0 and not K.get("boarded"):
                    continue                       # (the shutters hang there)
                post(u + s * 0.12, max(z0 - 0.3, K["base"]) if z0 == 0 else K["base"], EAVE)
        h.beam(at(-half, 0.0, EAVE - 0.1), at(half, 0.0, EAVE - 0.1), 0.13, 0.2)
        for a, b in spans(half, [q for q in holes if q[2] == 0.0], K["base"] + 0.09):
            h.beam(at(a, 0.0, K["base"] + 0.09), at(b, 0.0, K["base"] + 0.09), 0.13, 0.18)
        for s in (-1, 1):                          # braces at the corners
            h.beam(at(s * (half - 0.12), 0.0, EAVE - 0.95), at(s * (half - 0.85), 0.0, EAVE - 0.15), 0.11, 0.14)
        for u in ((-1.35, 1.9) if name == "front" else (-0.6, 1.0, 2.6) if name == "back" else ()):
            post(u, K["base"], EAVE, 0.18)

# The gables.
for sx in (-1, 1):
    x0, x1 = (-hw, -hw + WALL) if sx < 0 else (hw - WALL, hw)
    if K.get("logs"):
        n = int((RIDGE - EAVE) / 0.28)
        for i in range(n):
            z = EAVE + (i + 0.5) * (RIDGE - EAVE) / n
            y = (RIDGE - z) / SL - 0.05
            if y > 0.1:
                h.beam((sx * (hw - WALL / 2), -y, z), (sx * (hw - WALL / 2), y, z), 0.34, (RIDGE - EAVE) / n * 1.12, "log", 8)
        x0, x1 = sx * (hw - WALL / 2) - 0.06, sx * (hw - WALL / 2) + 0.06
    key = "timber" if K.get("logs") else "wall"
    h.poly([(x0, -hd, EAVE), (x0, hd, EAVE), (x0, 0, RIDGE), (x1, -hd, EAVE), (x1, hd, EAVE), (x1, 0, RIDGE)],
           [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], key)
    x = sx * hw
    if K.get("frame"):
        h.beam((x, 0, EAVE), (x, 0, RIDGE - 0.1), 0.12, 0.2)
        zc = EAVE + (RIDGE - EAVE) * 0.45
        yc = (RIDGE - zc) / SL
        h.beam((x, -yc, zc), (x, yc, zc), 0.12, 0.18)
        for s in (-1, 1):
            h.beam((x, s * 0.1, EAVE + 0.15), (x, s * yc * 0.8, zc - 0.05), 0.11, 0.14)
    # A little window up in the gable.
    zw = EAVE + (RIDGE - EAVE) * (0.2 if K.get("frame") else 0.32)
    if not K.get("frame"):
        h.box((min(x, x + sx * 0.03), -0.25, zw - 0.25), (max(x, x + sx * 0.03), 0.25, zw + 0.25), "glass")
        for s in (-1, 1):
            h.beam((x + sx * 0.03, s * 0.28, zw - 0.32), (x + sx * 0.03, s * 0.28, zw + 0.32), 0.1, 0.1)
            h.beam((x + sx * 0.03, -0.36, zw + s * 0.28), (x + sx * 0.03, 0.36, zw + s * 0.28), 0.1, 0.1)
        h.beam((x + sx * 0.03, 0, zw - 0.25), (x + sx * 0.03, 0, zw + 0.25), 0.05, 0.05)

# --- the roof: two planes that sag a little, uneven, thick at the eaves ----------------------
OV, TH = K["over"], K["thick"]
XR = hw + OV * 0.8
NX, NY = 18, 7


def sag(x, f):
    return -K["sag"] * (1 - (x / XR) ** 2) * (1 - 0.6 * f)


for s in (-1, 1):
    ye = hd + OV
    vs, fs, us = [], [], []
    ln = math.hypot(ye, ye * SL)
    for i in range(NX + 1):
        x = -XR + 2 * XR * i / NX
        for j in range(NY + 1):
            f = j / NY
            n = noise.noise(Vector((x * 0.9, s * f * 4 + 7, 3.1))) * (0.035 if TH < 0.25 else 0.06)
            curl = 0.05 * max(0.0, f - 0.8) * 5 if KIND == "unholy" else 0.0
            vs.append((x, s * ye * f, RIDGE + TH - ye * f * SL + sag(x, f) * (1 if f < 1 else 0.3) + n + curl))
    top = len(vs)
    for i in range(NX + 1):
        x = -XR + 2 * XR * i / NX
        for j in range(NY + 1):
            f = j / NY
            vs.append((x, s * ye * f, RIDGE - 0.02 - ye * f * SL + min(0, sag(x, f)) * 0.0))
    g = lambda i, j: i * (NY + 1) + j
    t = TILE["roof"]
    for i in range(NX):
        for j in range(NY):
            q = [g(i, j), g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)]
            c = [(vs[k][0] / t + s * 0.37, 1 - ln * (j + d) / NY / t) for k, d in zip(q, (0, 0, 1, 1))]
            fs.append(tuple(q)); us.append(c)
            fs.append(tuple(top + k for k in q[::-1])); us.append(c[::-1])
    edge = lambda a, b, u0, u1: (fs.append((a, b, top + b, top + a)), us.append([(u0 / t, 0), (u1 / t, 0), (u1 / t, TH / t), (u0 / t, TH / t)]))
    for i in range(NX):
        edge(g(i, NY), g(i + 1, NY), vs[g(i, NY)][0], vs[g(i + 1, NY)][0])
        edge(g(i, 0), g(i + 1, 0), vs[g(i, 0)][0], vs[g(i + 1, 0)][0])
    for i in (0, NX):
        for j in range(NY):
            edge(g(i, j), g(i, j + 1), ln * j / NY, ln * (j + 1) / NY)
    h.poly(vs, fs, "roof", us)
    # The barge boards and the rafters' ends.
    for sx in (-1, 1):
        x = sx * (XR - 0.02)
        a, b = Vector((x, 0, RIDGE - 0.05)), Vector((x, s * (ye - 0.02), RIDGE - 0.05 - ye * SL))
        if K.get("horns"):
            a = a - (b - a).normalized() * 0.75                # crossed over the ridge
            x2 = 0.05 * s
            a.x += x2
            b.x += x2
        h.beam(a, b, 0.07, 0.24)
    for k in range(10):
        x = -hw + 0.1 + (W - 0.2) * k / 9
        h.beam((x, s * (hd - 0.1), RIDGE - 0.09 - (hd - 0.1) * SL), (x, s * (ye - 0.07), RIDGE - 0.09 - (ye - 0.07) * SL), 0.1, 0.13)
# The ridge.
for i in range(NX):
    xa, xb = -XR + 2 * XR * i / NX, -XR + 2 * XR * (i + 1) / NX
    za, zb = (RIDGE + TH + sag(x, 0) + 0.02 for x in (xa, xb))
    r = 0.42 if KIND == "grassland" else 0.26
    h.beam((xa, 0, za - r * 0.18), (xb + 0.02, 0, zb - r * 0.18), r, r * 0.6, "roof" if KIND in ("grassland", "mediterranean") else "timber", 8)

# --- the chimney and the hearth under it ----------------------------------------------------
CX = -2.6
cw = "wall" if KIND == "mediterranean" else "stone"
top = RIDGE + 0.75
h.box((CX - 0.5, hd - 1.1, EAVE), (CX + 0.5, hd - 0.2, top), cw)
h.box((CX - 0.58, hd - 1.18, top), (CX + 0.58, hd - 0.12, top + 0.14), "stone")
for s in (-1, 1):
    h.beam((CX + s * 0.22, hd - 0.65, top + 0.1), (CX + s * 0.22, hd - 0.65, top + 0.45), 0.26, 0.26, "clay", 8)
yb = hd - WALL
h.box((CX - 0.85, yb - 0.75, 0.0), (CX - 0.55, yb, 1.35), "stone")
h.box((CX + 0.55, yb - 0.75, 0.0), (CX + 0.85, yb, 1.35), "stone")
h.box((CX - 0.55, yb - 0.1, 0.0), (CX + 0.55, yb, 1.35), "soot")
h.box((CX - 0.85, yb - 1.0, 0.0), (CX + 0.85, yb - 0.75, 0.1), "stone")
h.box((CX - 0.55, yb - 0.75, 0.0), (CX + 0.55, yb - 0.1, 0.06), "soot")
h.beam((CX - 1.0, yb - 0.45, 1.44), (CX + 1.0, yb - 0.45, 1.44), 0.85, 0.2)
h.box((CX - 0.7, yb - 0.6, 1.54), (CX + 0.7, yb, EAVE), cw)
for k in range(5):
    a = R(0, 3.14)
    c = Vector((CX + R(-0.15, 0.15), yb - 0.42 + R(-0.08, 0.08), 0.13 + 0.05 * k))
    d = Vector((math.cos(a), math.sin(a) * 0.5, R(-0.1, 0.1))) * 0.3
    h.beam(c - d, c + d, 0.1, 0.1, "coals", 6)

# --- inside ---------------------------------------------------------------------------------
# The floor: boards side by side toward the back, each cut from its own wood, on a dark bed.
h.box((-hw + 0.05, -hd + 0.05, -0.3), (hw - 0.05, hd - 0.05, -0.035), "soot")
x = -hw + WALL - 0.02
while x < hw - WALL:
    w = min(R(0.2, 0.28), hw - WALL + 0.02 - x)
    y0 = -hd + WALL - 0.02
    door = DOOR_X - DOOR_W / 2 - 0.3 < x + w / 2 < DOOR_X + DOOR_W / 2 + 0.3
    joint = R(-1.6, 1.8)
    for a, b in ((y0, joint), (joint + 0.006, hd - WALL + 0.02)):
        if w > 0.03:
            h.beam((x + w / 2, a, -0.02 + R(-0.003, 0.003)), (x + w / 2, b, -0.02 + R(-0.003, 0.003)), w - 0.007, 0.04, "floor")
    x += w
h.beam((DOOR_X - DOOR_W / 2 - 0.02, -hd + WALL / 2 - 0.03, -0.01), (DOOR_X + DOOR_W / 2 + 0.02, -hd + WALL / 2 - 0.03, -0.01), WALL + 0.14, 0.07)   # the threshold
# The ceiling and its beams.
h.box((-hw + 0.1, -hd + 0.1, EAVE - 0.06), (hw - 0.1, hd - 0.1, EAVE), "floor")
for x in (-3.0, -1.3, 0.4, 2.1, 3.6):
    h.beam((x, -hd + 0.2, EAVE - 0.15), (x, hd - 0.2, EAVE - 0.15), 0.18, 0.2)


def table(cx, cy, w, d, z, leg=0.08):
    for k in range(4):
        h.beam((cx - w / 2, cy - d / 2 + d * (k + 0.5) / 4, z), (cx + w / 2, cy - d / 2 + d * (k + 0.5) / 4, z), d / 4 - 0.006, 0.05)
    for sx in (-1, 1):
        for sy in (-1, 1):
            h.beam((cx + sx * (w / 2 - 0.1), cy + sy * (d / 2 - 0.08), 0), (cx + sx * (w / 2 - 0.1), cy + sy * (d / 2 - 0.08), z - 0.02), leg, leg)


table(0.3, 1.75, 1.6, 0.85, 0.78)
for sx, sy in ((-0.45, 0.95), (0.95, 0.95), (1.5, 1.8)):
    table(sx, sy, 0.38, 0.38, 0.46, 0.05)


def pot(cx, cy, z, r, hh, key="clay"):
    p = [(0.55, 0), (1, 0.35), (0.95, 0.6), (0.5, 0.85), (0.62, 1.0)]
    n = 10
    vs = [(cx + r * q * math.cos(math.tau * i / n), cy + r * q * math.sin(math.tau * i / n), z + hh * zz) for q, zz in p for i in range(n)]
    fs = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(len(p) - 1) for i in range(n)]
    h.poly(vs, fs + [tuple(range(n))[::-1], tuple(range((len(p) - 1) * n, len(p) * n))], key)


pot(0.0, 1.8, 0.8, 0.11, 0.26)
pot(0.65, 1.65, 0.8, 0.07, 0.12)
for z in (1.35, 1.8):                              # shelves on the back wall
    h.beam((-0.6, yb - 0.13, z), (1.7, yb - 0.13, z), 0.26, 0.04)
    for k in range(6):
        pot(-0.4 + k * 0.38 + R(-0.05, 0.05), yb - 0.14, z + 0.02, R(0.06, 0.09), R(0.14, 0.26))
# The bed in the right corner, a chest at its foot.
bx, by = hw - WALL - 0.6, yb - 1.1
h.box((bx - 0.5, by - 0.95, 0.2), (bx + 0.5, by + 0.95, 0.42), "timber")
h.box((bx - 0.47, by - 0.92, 0.42), (bx + 0.47, by + 0.92, 0.6), "cloth")
h.box((bx - 0.36, by + 0.5, 0.6), (bx + 0.36, by + 0.88, 0.72), "glass" if False else "cloth")
for y in (by - 1.0, by + 1.0):
    h.box((bx - 0.54, y - 0.05, 0), (bx + 0.54, y + 0.05, 0.75 if y < by else 1.1), "timber")
h.box((bx - 0.45, by - 1.75, 0), (bx + 0.45, by - 1.2, 0.5), "paint")

# --- the doorway, the steps -----------------------------------------------------------------
a, b = DOOR_X - DOOR_W / 2, DOOR_X + DOOR_W / 2
for x in (a - 0.07, b + 0.07):
    h.beam((x, -hd + WALL / 2 - 0.04, -0.02), (x, -hd + WALL / 2 - 0.04, DOOR_H + 0.05), 0.16, WALL + 0.16)
h.beam((a - 0.22, -hd + WALL / 2 - 0.05, DOOR_H + 0.08), (b + 0.22, -hd + WALL / 2 - 0.05, DOOR_H + 0.08), WALL + 0.2, 0.2)
if K.get("hood"):
    y0, y1, z0, z1 = -hd + 0.05, -hd - 0.95, EAVE - 0.06, DOOR_H + 0.22
    x0, x1 = a - 0.4, b + 0.4
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)]
    v += [(p[0], p[1], p[2] + 0.12) for p in v]
    f = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    t = TILE["roof"]
    h.poly(v, f, "roof", [[(v[k][0] / t, (v[k][1] - y1) / t + (0.06 if k > 3 else 0)) for k in q] for q in f])
    for x in (x0 + 0.12, x1 - 0.12):
        h.beam((x, -hd, DOOR_H - 0.45), (x, y1 + 0.12, z1 - 0.06), 0.1, 0.1)
        h.beam((x, -hd, z1 - 0.02), (x, y1 + 0.05, z1 - 0.05), 0.1, 0.1)
for k in range(STEPS):
    y = -hd - STEP_TOP - k * STEP_RUN
    z = -0.05 - k * STEP_RISE
    w = STEP_W / 2 + 0.06 * k
    h.box((DOOR_X - w, y, -DEEP), (DOOR_X + w, -hd - 0.05, z), "stone")
h.done()

# --- the door, closed in its frame; it swings into the room on its left side ------------------
d = Part("door")
HY = -hd + 0.2                             # the hinge line, in from the wall's face
n = 5
for k in range(n):
    x = a + 0.015 + (DOOR_W - 0.03) * (k + 0.5) / n
    d.beam((x, HY, 0.035), (x, HY, DOOR_H - 0.02), (DOOR_W - 0.03) / n - 0.006, 0.055, "paint")
for z in (0.4, DOOR_H - 0.45):
    d.beam((a + 0.06, HY + 0.05, z), (b - 0.06, HY + 0.05, z), 0.045, 0.16, "paint")
    d.beam((a + 0.02, HY - 0.036, z), (a + DOOR_W * 0.72, HY - 0.036, z), 0.016, 0.07, "iron")
d.beam((a + 0.12, HY + 0.05, 0.5), (b - 0.12, HY + 0.05, DOOR_H - 0.55), 0.04, 0.14, "paint")
for y in (HY - 0.05, HY + 0.05):
    d.beam((b - 0.16, y, 0.98), (b - 0.16, y, 1.2), 0.035, 0.05, "iron")
d.done((a, HY, 0))

print("FARMHOUSE", KIND, "tris", sum(len(p.vertices) - 2 for o in bpy.data.objects for p in o.data.polygons))
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_yup=True)
