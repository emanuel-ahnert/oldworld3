"""The blacksmith's open smithy (world/workshop.gd): a workshop open to the front, to walk in,
with a fieldstone wall to the back, low ones to the sides (open above them, no wood by the fire;
stone to the eave behind the forge), a gabled shingle roof on an open oak frame (posts on stone
feet, knee braces, tie beams, king posts, rafters), a stone chimney at
the back left, and under it the forge: a stone hearth against the back wall with a pit of coals,
a hood tapering up into the chimney on a timber lintel, and a pair of bellows beside it blowing
into the fire through its side; and a flagstone floor. Real size in metres (the game
places it unscaled); front toward glTF +Z.

    blender -b -P tools/pipeline/smithy.py -- OUT.glb TEX_DIR

TEX_DIR: stonewall.png, shingles.png, flagstones.png (game_src/batch31.sh), oak.png
(game/assets/wood). The roof is its own object ("roof"), and so is everything else by material ("walls", "timber", "floor", "chimney", "forge",
"coals": the game gives the coals their glow, shaders/coals).
Dimensions shared with the game: W, D, EAVE (Workshop.SMITHY).
"""
import bpy, bmesh, sys, os
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, TEX = argv[0], argv[1]

W = 7.0            # x: -W/2 .. W/2
D = 5.0            # front (Blender -y) .. back (+y): -D/2 .. D/2
EAVE = 2.9         # the walls' top, the roof's foot
RIDGE = 4.5
WALL = 0.4         # wall thickness
STONE_SIDE = 1.1   # the side walls' stone, the timber frame above it
FLOOR = 0.12       # the floor's top over the ground at the origin
OVER = 0.45        # roof overhang

bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, tex, tint=None, rough=0.95):
    """tint: the image's colours multiplied by it (the wood textures are pale, made for shaders
    that darken them; here they are what shows)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    img = nt.nodes.new("ShaderNodeTexImage")
    im = bpy.data.images.load(os.path.join(TEX, tex))
    if tint:
        px = np.array(im.pixels[:], dtype=np.float32).reshape(-1, 4)
        px[:, :3] *= np.array(tint, dtype=np.float32)
        im.pixels[:] = px.ravel()
        im.update()
        im.pack()
    img.image = im
    nt.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


MATS = {
    "stone": material("stone", "stonewall.png", (0.74, 0.7, 0.64)),
    "shingles": material("shingles", "shingles.png"),
    "floor": material("floor", "flagstones.png"),
    "beam": material("beam", "oak.png", (0.88, 0.74, 0.58)),
}
MATS["soot"] = material("soot", "stonewall.png", (0.36, 0.33, 0.31))
MATS["hood"] = material("hood", "stonewall.png", (0.6, 0.56, 0.52))
MATS["hearth"] = material("hearth", "flagstones.png", (0.62, 0.58, 0.54))


def plain(name, rgb, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


MATS["leather"] = plain("leather", (0.16, 0.09, 0.05), 0.75)
MATS["iron"] = plain("iron", (0.08, 0.08, 0.085), 0.55)
MATS["coals"] = plain("coals", (0.05, 0.04, 0.035))
TILE = {"stone": 1.6, "shingles": 1.6, "floor": 2.0, "beam": 1.2, "soot": 1.6, "hearth": 1.4,
        "hood": 1.6, "leather": 1.0, "iron": 1.0, "coals": 1.0}


class Part:
    """One object: boxes and prisms added to a bmesh, each face UV'd by box projection."""
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.tile = self.bm.faces.layers.int.new("tile")
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []

    def _mat(self, key):
        if key not in self.mats:
            self.mats.append(key)
        return self.mats.index(key)

    def poly(self, verts, faces, key):
        vs = [self.bm.verts.new(v) for v in verts]
        mi = self._mat(key)
        for f in faces:
            face = self.bm.faces.new([vs[i] for i in f])
            face.material_index = mi
            face[self.tile] = int(TILE[key] * 100)

    def box(self, lo, hi, key):
        x0, y0, z0 = lo
        x1, y1, z1 = hi
        v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        self.poly(v, f, key)

    def beam(self, a, b, w, h, key="beam"):
        """A timber from a to b, w wide and h high, its edges knocked off, the grain along it."""
        a, b = Vector(a), Vector(b)
        ax = (b - a).normalized()
        side = Vector((0, 0, 1)).cross(ax)
        side = side.normalized() if side.length > 0.01 else Vector((1, 0, 0))
        up = ax.cross(side)
        e = min(w, h) * 0.12
        p = [(-w / 2 + e, -h / 2), (w / 2 - e, -h / 2), (w / 2, -h / 2 + e), (w / 2, h / 2 - e), (w / 2 - e, h / 2), (-w / 2 + e, h / 2), (-w / 2, h / 2 - e), (-w / 2, -h / 2 + e)]
        run = [0.0]
        for i in range(8):
            run.append(run[-1] + (Vector(p[(i + 1) % 8]) - Vector(p[i])).length)
        ends = [[self.bm.verts.new(q + side * x + up * y) for x, y in p] for q in (a, b)]
        mi, t, n = self._mat(key), TILE[key], len(self.bm.faces)
        ou, ov, ln = n * 0.37 % 1, n * 0.61 % 1, (b - a).length
        for i in range(8):
            j = (i + 1) % 8
            f = self.bm.faces.new([ends[0][i], ends[0][j], ends[1][j], ends[1][i]])
            for lp, c in zip(f.loops, ((run[i], 0), (run[i + 1], 0), (run[i + 1], ln), (run[i], ln))):
                lp[self.uv].uv = (ou + c[0] / t, ov + c[1] / t)
            f.material_index = mi
            f[self.tile] = -1
        for e_ in ends:
            f = self.bm.faces.new(e_)
            for lp, c in zip(f.loops, p):
                lp[self.uv].uv = (ou + c[0] / t, ov + c[1] / t * 0.3)
            f.material_index = mi
            f[self.tile] = -1

    def done(self):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        uv = self.uv
        tl = self.tile
        for face in bm.faces:
            n = face.normal
            if face[tl] < 0:
                continue                        # (a beam: its own)
            t = face[tl] / 100.0
            ax = max(range(3), key=lambda i: abs(n[i]))
            for loop in face.loops:
                c = loop.vert.co
                if ax == 0:
                    u, w = c.y, c.z
                elif ax == 1:
                    u, w = c.x, c.z
                else:
                    u, w = c.x, c.y
                loop[uv].uv = (u / t, w / t)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for k in self.mats:
            me.materials.append(MATS[k])
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


hw, hd = W / 2, D / 2
# The floor: a flagstone slab, deep enough to meet the ground on a slope.
floor = Part("floor")
floor.box((-hw, -hd - 0.2, -0.5), (hw, hd, FLOOR), "floor")
floor.done()

# Walls: the back of stone to the eave, the sides' low.
walls = Part("walls")
walls.box((-hw, hd - WALL, 0), (hw, hd, EAVE), "stone")
for sx in (-1, 1):
    x0, x1 = (-hw, -hw + WALL) if sx < 0 else (hw - WALL, hw)
    walls.box((x0, -hd + 0.36, 0), (x1, hd - WALL, STONE_SIDE), "stone")
    walls.box((x0 - 0.04, -hd + 0.36, STONE_SIDE), (x1 + 0.04, hd - WALL, STONE_SIDE + 0.09), "hearth")     # the coping
walls.box((-hw, 0.62, STONE_SIDE), (-hw + WALL, hd - WALL, EAVE - 0.04), "stone")       # behind the forge: stone to the eave
POSTS = (-hw + 0.2, -1.35, 1.35, hw - 0.2)
for x in POSTS:
    walls.box((x - 0.2, -hd - 0.04, 0), (x + 0.2, -hd + 0.36, FLOOR + (0.34 if abs(x) < 2 else 0.5)), "stone")      # the posts' stone feet
walls.done()

# The frame: posts, beams, knee braces, tie beams with king posts, rafters: all open.
timber = Part("timber")
TOP = EAVE - 0.02                          # the beams' top, under the shingles
yf, yb = -hd + 0.16, hd - WALL / 2
for x in POSTS:
    timber.beam((x, yf, FLOOR + 0.3), (x, yf, TOP - 0.2), 0.25, 0.25)
    for s in (-1, 1):
        if abs(x + s * 0.5) < hw - 0.2:
            timber.beam((x, yf, TOP - 0.78), (x + s * 0.52, yf, TOP - 0.2), 0.12, 0.13)
timber.beam((-hw - 0.2, yf, TOP - 0.12), (hw + 0.2, yf, TOP - 0.12), 0.24, 0.24)
for sx in (-1, 1):
    x = sx * (hw - 0.2)
    timber.beam((x, yf, TOP - 0.121), (x, hd - 0.05, TOP - 0.121), 0.22, 0.2)              # the plate over the open side
    timber.beam((x, -0.05, STONE_SIDE + 0.05), (x, -0.05, TOP - 0.2), 0.2, 0.2)
    timber.beam((x, yb - 0.3, STONE_SIDE + 0.05), (x, yb - 0.3, TOP - 0.2), 0.2, 0.2)
    for y, s in ((yf, 1), (-0.05, -1), (-0.05, 1)):
        if sx > 0 or s < 0 or y == yf:
            timber.beam((x, y, TOP - 0.7), (x, y + s * 0.46, TOP - 0.2), 0.11, 0.11)
for x in (-hw + 0.2, -1.35, 1.35, hw - 0.2):
    timber.beam((x, yf, TOP - 0.1), (x, hd - 0.05, TOP - 0.1), 0.18, 0.18)
    timber.beam((x, 0, TOP - 0.05), (x, 0, RIDGE - 0.2), 0.16, 0.16)                      # the king post
    for s in (-1, 1):
        timber.beam((x, 0, TOP + 0.12), (x, s * 1.05, EAVE + (RIDGE - EAVE) * (1 - 1.05 / hd) - 0.1), 0.1, 0.1)
timber.beam((-hw - OVER + 0.1, 0, RIDGE - 0.15), (hw + OVER - 0.1, 0, RIDGE - 0.15), 0.14, 0.18)      # the ridge beam, inside under the shingles
SL = (RIDGE - EAVE) / hd
for k in range(9):
    x = -hw - OVER + 0.12 + (W + 2 * OVER - 0.24) * k / 8
    for s in (-1, 1):
        ye = hd + OVER - 0.06
        timber.beam((x, 0, RIDGE - 0.075), (x, s * ye, RIDGE - 0.075 - ye * SL), 0.1, 0.12)
timber.done()

chimney = Part("chimney")
chimney.box((-2.75, hd - WALL - 0.5, EAVE - 0.6), (-1.35, hd + 0.05, RIDGE + 1.2), "stone")
chimney.done()

# The forge, under the chimney against the back wall (glTF: game x the same, game z = -y).
FX0, FX1 = -hw + WALL, -1.3                # the hearth's sides: on the left wall to the chimney's right
FY0, FY1 = 0.85, hd - WALL                 # its front .. the back wall
H = FLOOR + 0.82                           # the hearth's top
RIM = 0.2
PIT = H - 0.16                             # the coal pit's floor
forge = Part("forge")
forge.box((FX0, FY0, FLOOR), (FX1, FY1, PIT), "stone")
forge.box((FX0, FY0 - 0.04, PIT), (FX1 + 0.04, FY0 + RIM, H), "hearth")       # the rim, a little over
forge.box((FX0, FY1 - RIM, PIT), (FX1 + 0.04, FY1, H), "hearth")
forge.box((FX0, FY0 + RIM, PIT), (FX0 + RIM, FY1 - RIM, H), "hearth")
forge.box((FX1 - RIM, FY0 + RIM, PIT), (FX1 + 0.04, FY1 - RIM, H), "hearth")
# The hood: a hollow stone shell from a lintel over the hearth's front up into the chimney's foot.
HB, HT = 1.72, EAVE - 0.6                  # its foot, its top (the chimney's foot)
CX0, CX1, CY0 = -2.75, -1.35, hd - WALL - 0.5
bot = [(FX0, FY0 - 0.12, HB), (FX1 + 0.12, FY0 - 0.12, HB), (FX1 + 0.12, FY1, HB), (FX0, FY1, HB)]
top = [(CX0, CY0, HT + 0.05), (CX1, CY0, HT + 0.05), (CX1, FY1, HT + 0.05), (CX0, FY1, HT + 0.05)]
TH = 0.12
ibot = [(FX0 + 0.01, FY0 - 0.12 + TH, HB), (FX1 + 0.12 - TH, FY0 - 0.12 + TH, HB), (FX1 + 0.12 - TH, FY1 - 0.01, HB), (FX0 + 0.01, FY1 - 0.01, HB)]
itop = [(CX0 + TH, CY0 + TH, HT + 0.05), (CX1 - TH, CY0 + TH, HT + 0.05), (CX1 - TH, FY1 - 0.01, HT + 0.05), (CX0 + TH, FY1 - 0.01, HT + 0.05)]
v = bot + top + ibot + itop
# outer sides (front 0-1, right 1-2, left 3-0), inner sides, the rim at the foot
faces = [(0, 1, 5, 4), (1, 2, 6, 5), (3, 0, 4, 7),
         (8, 12, 13, 9), (9, 13, 14, 10), (11, 15, 12, 8),
         (0, 8, 9, 1), (1, 9, 10, 2), (3, 11, 8, 0)]
forge.poly(v[:8], faces[:3], "hood")
forge.poly(v[8:], [tuple(i - 8 for i in f) for f in faces[3:6]], "soot")
forge.poly(v, faces[6:], "soot")
# the lintel it stands on, and a stone pier under its free corner
forge.box((FX0, FY0 - 0.2, HB - 0.18), (FX1 + 0.2, FY0 + 0.02, HB + 0.02), "beam")
forge.box((FX1 + 0.2 - 0.2, FY0 - 0.2, HB - 0.18), (FX1 + 0.2, FY1, HB + 0.02), "beam")
forge.box((FX1 - 0.02, FY0 - 0.04, H), (FX1 + 0.2, FY0 + 0.18, HB - 0.18), "stone")
# The bellows on a trestle by the hearth's right side, along the back wall, its nozzle into the fire.
BX0, BX1 = FX1 + 0.12, FX1 + 1.15
BY0, BY1 = FY1 - 0.62, FY1 - 0.08
BZ = FLOOR + 0.66
for x in (BX0 + 0.12, BX1 - 0.12):
    for y in (BY0 + 0.06, BY1 - 0.06):
        forge.box((x - 0.05, y - 0.05, FLOOR), (x + 0.05, y + 0.05, BZ), "beam")
forge.box((BX0 + 0.05, BY0, BZ - 0.08), (BX1 - 0.05, BY1, BZ), "beam")
forge.box((BX0 + 0.08, BY0 + 0.02, BZ), (BX1, BY1 - 0.02, BZ + 0.05), "beam")            # the bottom board
lw = [(BX0 + 0.22, BY0 + 0.1, BZ + 0.05), (BX1 - 0.02, BY0 + 0.04, BZ + 0.05), (BX1 - 0.02, BY0 + 0.04, BZ + 0.36), (BX0 + 0.22, BY0 + 0.1, BZ + 0.1),
      (BX0 + 0.22, BY1 - 0.1, BZ + 0.05), (BX1 - 0.02, BY1 - 0.04, BZ + 0.05), (BX1 - 0.02, BY1 - 0.04, BZ + 0.36), (BX0 + 0.22, BY1 - 0.1, BZ + 0.1)]
forge.poly(lw, [(0, 1, 2, 3), (5, 4, 7, 6), (1, 5, 6, 2), (3, 2, 6, 7), (0, 3, 7, 4)], "leather")   # the leather
tb = [(BX0 + 0.2, BY0 + 0.06, BZ + 0.1), (BX1 + 0.05, BY0 + 0.02, BZ + 0.38), (BX1 + 0.05, BY1 - 0.02, BZ + 0.38), (BX0 + 0.2, BY1 - 0.06, BZ + 0.1)]
forge.poly(tb + [(x, y, z + 0.05) for (x, y, z) in tb], [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], "beam")   # the top board
forge.box((BX1 - 0.02, (BY0 + BY1) / 2 - 0.03, BZ + 0.43), (BX1 + 0.55, (BY0 + BY1) / 2 + 0.03, BZ + 0.49), "beam")  # its handle
forge.box((FX1 - 0.05, (BY0 + BY1) / 2 - 0.045, BZ + 0.03), (BX0 + 0.24, (BY0 + BY1) / 2 + 0.045, BZ + 0.12), "iron")  # the nozzle
forge.done()

# The coals: lumps over the pit's floor, heaped in the middle.
import random
random.seed(7)
coals = Part("coals")
px0, px1, py0, py1 = FX0 + RIM, FX1 - RIM, FY0 + RIM, FY1 - RIM
cx, cy = (px0 + px1) / 2, (py0 + py1) / 2
for k in range(70):
    x = random.uniform(px0 + 0.03, px1 - 0.03)
    y = random.uniform(py0 + 0.03, py1 - 0.03)
    r = random.uniform(0.04, 0.08)
    heap = 0.09 * max(0.0, 1.0 - ((x - cx) / (px1 - cx)) ** 2 - ((y - cy) / (py1 - cy)) ** 2)
    z0 = PIT + heap * 0.5
    coals.box((x - r, y - r * random.uniform(0.7, 1.2), z0), (x + r, y + r, z0 + r * 1.2 + heap * 0.5), "coals")
coals.box((px0, py0, PIT), (px1, py1, PIT + 0.05), "coals")
ob = coals.done()
for p in ob.data.polygons:
    p.use_smooth = False

# The roof: two shingled planes from the ridge down past the eaves, a little thick.
roof = Part("roof")
T = 0.14
for s in (-1, 1):
    ye = s * (hd + OVER)
    ze = EAVE - OVER * (RIDGE - EAVE) / hd
    a = [(-hw - OVER, 0, RIDGE), (hw + OVER, 0, RIDGE), (hw + OVER, ye, ze), (-hw - OVER, ye, ze)]
    b = [(x, y, z + T) for (x, y, z) in a]
    roof.poly(a + b, [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], "shingles")
roof.done()

# The hood's shell (open at its foot and top) and the bellows' leather seen from both sides.
for k in ("hood", "soot", "leather"):
    MATS[k].use_backface_culling = False

# glTF: Blender -Y is glTF +Z (the front).
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_yup=True,
                          export_image_format="AUTO")
print("SMITHY", OUT)
