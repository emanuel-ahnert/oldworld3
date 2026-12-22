"""The old mine's mouth (world/side_quests.gd, Mine): an outcrop of rock to stand in the foot of a
mountain, a timbered opening in it nailed shut with boards, and its bits. Real size in metres,
the ground at z 0, the opening at the origin facing Blender -y (glTF +Z), the rock behind it.

    blender -b -P tools/pipeline/mine.py -- OUT.glb TEX_DIR [PREVIEW.png]

Objects: "rock" (the game gives it the land's own cliffs, shaders/outcrop), "portal" (timber,
boards, lantern, tools), "dark" (black, behind the boards), "track" (TRACK m of rails on one
sleeper, along y, repeated by the game over the ground), "cart" (an ore cart on its rails),
"ore" (a heap beside a basket).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from woodwork import *  # noqa: E402,F403

random.seed(4)
W2, H = 1.35, 2.55               # the opening: half its width, its height
GAUGE = 0.36                     # half the rails' distance
TRACK = 0.7

# ---- The rock: blocks on each other, fused, cracked by noise, the opening cut into it.
blocks = [  # x, y, z, sx, sy, sz (sizes), turn, tilt
    (-3.3, 2.6, 1.3, 3.6, 5.0, 5.4, 0.12, 0.05), (3.4, 2.8, 1.0, 3.8, 5.2, 4.8, -0.15, -0.06),
    (0.0, 3.6, 3.7, 6.2, 5.6, 2.3, 0.04, 0.05), (-1.0, 4.8, 5.0, 4.6, 4.6, 2.2, 0.35, -0.08),
    (-5.6, 4.0, 0.6, 3.4, 5.0, 3.6, 0.45, 0.12), (5.9, 4.4, 0.4, 3.6, 5.0, 3.2, -0.5, -0.1),
    (1.9, 5.6, 4.5, 3.8, 4.4, 2.0, -0.25, 0.1), (0.0, 6.5, 1.5, 9.5, 5.0, 5.5, 0.0, 0.0),
    (-2.9, 0.1, -0.2, 1.7, 1.5, 1.5, 0.6, 0.15), (3.1, 0.0, -0.3, 1.9, 1.6, 1.4, -0.4, 0.1),
    (-4.7, 1.0, -0.2, 1.6, 1.8, 1.9, 0.2, 0.2), (4.9, 1.3, 0.0, 1.9, 1.7, 1.7, 0.8, -0.1)]
bm = bmesh.new()
for x, y, z, sx, sy, sz, a, t in blocks:
    m = T((x, y, z)) @ rot(a, "Z") @ rot(t, "Y") @ rot(R(-0.06, 0.06), "X") @ Matrix.Diagonal((sx, sy, sz, 1))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)
me = bpy.data.meshes.new("rock")
bm.to_mesh(me)
bm.free()
rock = bpy.data.objects.new("rock", me)
bpy.context.scene.collection.objects.link(rock)
bpy.context.view_layer.objects.active = rock
rock.select_set(True)


def apply(kind, **kw):
    md = rock.modifiers.new("m", kind)
    for k, v in kw.items():
        setattr(md, k, v)
    bpy.ops.object.modifier_apply(modifier=md.name)


apply("REMESH", mode="VOXEL", voxel_size=0.13)
apply("SMOOTH", factor=0.5, iterations=5)
me = rock.data
nrm = [v.normal.copy() for v in me.vertices]
for v, n in zip(me.vertices, nrm):
    p = v.co
    big = noise.noise(p * 0.55 + Vector((3, 7, 1)))
    # Cracks: along the cells' edges; beds of the stone: ledges a little in and out by height.
    d, _ = noise.voronoi(Vector((p.x * 0.75, p.y * 0.75, p.z * 1.05)) + Vector((noise.noise(p), noise.noise(p + Vector((9, 0, 0))), 0)) * 0.4)
    crack = min(1.0, (d[1] - d[0]) / 0.22)
    bed = math.sin(p.z * 4.2 + noise.noise(p * 0.4) * 3.0)
    fine = noise.fractal(p * 1.7, 0.8, 2.1, 4)
    v.co = p + n * (0.32 * big - 0.2 * (1 - crack) + 0.07 * bed + 0.1 * fine)
# The opening: whatever stone is in it taken out, its ragged edge behind the timber.
bm = bmesh.new()
bm.from_mesh(me)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if abs(v.co.x) < W2 + 0.12 and v.co.y < 2.6 and v.co.z < H + 0.2], context="VERTS")
bm.to_mesh(me)
bm.free()
apply("DECIMATE", ratio=min(1.0, 9000 / max(1, len(rock.data.polygons) * 2)))
# Nothing of it deep under the ground or at the back, inside the mountain.
bm = bmesh.new()
bm.from_mesh(rock.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < -1.6 or f.calc_center_median().y > 8.4], context="FACES")
bm.to_mesh(rock.data)
bm.free()
rock.data.materials.clear()
rock.data.materials.append(plain("rock", (0.34, 0.31, 0.28), 0.95))
for f in rock.data.polygons:
    f.use_smooth = True
bpy.ops.object.shade_smooth_by_angle(angle=0.75)

# ---- The timber frame: two sets, the second in the opening, boards over them, props.
P = Mesh("portal")
I = Matrix()
for y, dz in ((-0.42, 0.0), (0.75, -0.05)):
    for s in (-1, 1):
        beam(P, I, (s * (W2 + 0.12), y, -0.4), (s * (W2 - 0.02), y + 0.05, H - 0.1 + dz), 0.3, 0.28, "dark")
    beam(P, I, (-W2 - 0.55, y - 0.02, H + 0.05 + dz), (W2 + 0.6, y + 0.03, H + 0.01 + dz), 0.32, 0.32, "board")
    for s in (-1, 1):                    # wedges and knee braces
        beam(P, I, (s * (W2 - 0.08), y - 0.02, H - 0.75), (s * (W2 - 0.62), y - 0.02, H - 0.1), 0.13, 0.13, "dark")
for k in range(9):                       # the roof boards, sticking out unevenly
    x = -1.6 + k * 0.4
    P.board(T((x, 0.1 + R(-0.07, 0.07), H + 0.24)) @ rot(math.pi / 2, "Z") @ rot(R(-0.03, 0.03), "X"), (1.75 + R(-0.15, 0.2), 0.36, 0.05), "board", (-1,) if k in (3, 7) else ())
for s in (-1, 1):                        # iron straps at the lintel's ends
    P.board(T((s * (W2 + 0.1), -0.62, H - 0.1)) @ rot(math.pi / 2, "Y"), (0.7, 0.09, 0.02), "iron")

# Nailed shut: boards across, no two alike, gaps between them; one hanging by a nail.
Y = -0.6
rows = [(0.22, 0.03, 0.27, ()), (0.62, -0.05, 0.24, ()), (0.98, 0.07, 0.2, (1,)), (1.38, -0.03, 0.28, ()), (1.82, 0.05, 0.22, (-1,)), (2.2, -0.06, 0.24, ())]
for i, (z, a, w, br) in enumerate(rows):
    x0, x1 = -W2 - R(0.15, 0.4), W2 + R(0.15, 0.4)
    if br == (1,):
        x1 = 0.35
    if br == (-1,):
        x0 = -0.5
    P.board(T(((x0 + x1) / 2, Y - (i % 2) * 0.025, z)) @ rot(a, "Y") @ rot(math.pi / 2, "X"), (x1 - x0, w, 0.045), "board", br)
    for s in (-1, 1):                    # nail heads
        if (s,) == br:
            continue
        for dz in (-0.05, 0.05):
            P.lathe(T((s * (W2 + 0.05), Y - 0.05, z + dz - s * a * W2)) @ rot(math.pi / 2, "Z"), [(-0.01, 0.016), (0.015, 0.016)], "iron", 6)
beam(P, I, (-W2 - 0.2, Y - 0.08, 0.15), (W2 + 0.15, Y - 0.08, 2.3), 0.24, 0.045, "dark")
P.board(T((W2 + 0.02, Y - 0.1, 0.72)) @ rot(1.25, "Y") @ rot(math.pi / 2, "X"), (1.3, 0.19, 0.04), "board", (1,))
# A warning: a board on it crossed out in red.
MATS["paint"] = plain("paint", (0.42, 0.03, 0.02), 0.8)
KEYS.append("paint")
sg = T((0.12, Y - 0.14, 1.52)) @ rot(-0.07, "Y") @ rot(math.pi / 2, "X")
P.board(sg, (0.92, 0.56, 0.04), "raw")
for a in (0.55, -0.5):
    P.board(sg @ T((0, 0, 0.022)) @ rot(a, "Z"), (0.78, 0.085, 0.012 if a > 0 else 0.016), "paint")

# Props leaning beside it: a pickaxe, a shovel; a lantern on a hook, a barrel, spare timber.
def tool(m, head):
    P.lathe(m, [(0, 0.02), (0.5, 0.017), (1.1, 0.02)], "raw", 7)
    if head == "pick":
        n = 8
        for k in range(n):
            u0, u1 = -1 + 2 * k / n, -1 + 2 * (k + 1) / n
            f = lambda u: (1.06 - 0.12 * u * u, u * 0.36, 0)
            w = 0.05 * (1.15 - abs(u0 + u1) / 2)
            beam(P, m, f(u0), f(u1), w, w * 0.8, "iron")
    else:
        P.board(m @ T((1.25, 0, 0.01)) @ rot(0.1, "Y"), (0.34, 0.24, 0.015), "iron")


tool(T((-W2 - 0.75, -1.0, 0.0)) @ rot(-0.28, "X") @ rot(-math.pi / 2 + 0.12, "Y"), "pick")
tool(T((W2 + 0.7, -0.95, 0.0)) @ rot(-0.24, "X") @ rot(-math.pi / 2 - 0.1, "Y"), "shovel")
beam(P, I, (W2 + 0.1, -0.55, 2.2), (W2 + 0.12, -0.92, 2.28), 0.035, 0.035, "iron")
L = T((W2 + 0.12, -0.9, 2.02))
for z, r, h in ((-0.17, 0.085, 0.03), (0.09, 0.085, 0.03), (0.13, 0.05, 0.06)):
    P.lathe(L @ T((0, 0, z)) @ rot(-math.pi / 2, "Y"), [(0, r), (h, r * 0.85)], "iron", 10)
for k in range(4):
    a = TAU * k / 4 + 0.4
    beam(P, L, (0.075 * math.cos(a), 0.075 * math.sin(a), -0.16), (0.075 * math.cos(a), 0.075 * math.sin(a), 0.1), 0.012, 0.012, "iron")
beam(P, L, (0, 0, 0.17), (0, 0, 0.26), 0.01, 0.01, "iron")
barrel(P, T((-W2 - 1.55, -1.35, 0.33)) @ rot(math.pi / 2, "Y"), 0.27, 0.72)
for k, (y, z) in enumerate(((-1.15, 0.1), (-1.42, 0.1), (-1.28, 0.31))):
    beam(P, I, (W2 + 1.05, y, z), (W2 + 3.0, y - 0.25 + 0.05 * k, z), 0.2, 0.2, "dark")
P.done()

# The dark behind: a black box open to the front, wider than the ragged hole.
D = bpy.data.meshes.new("dark")
a, b, h = W2 + 0.5, 2.3, H + 0.2
D.from_pydata([(-a, 0.75, -0.8), (a, 0.75, -0.8), (a, 0.75, h), (-a, 0.75, h), (-a, b, -0.8), (a, b, -0.8), (a, b, h), (-a, b, h)], [],
              [(4, 5, 6, 7), (0, 4, 7, 3), (5, 1, 2, 6), (7, 6, 2, 3)])
D.materials.append(plain("dark_hole", (0.004, 0.004, 0.005), 1.0))
D.materials[0].use_backface_culling = False
bpy.context.scene.collection.objects.link(bpy.data.objects.new("dark", D))

# ---- The track's piece, the cart, the ore.
K = Mesh("track")
beam(K, I, (-0.62, 0, 0.03), (0.62, 0, 0.03), 0.17, 0.1, "dark")
MATS["rust"] = plain("rust", (0.17, 0.08, 0.045), 0.85, 0.05)
KEYS.append("rust")
for s in (-1, 1):
    beam(K, I, (s * GAUGE, -TRACK / 2 - 0.01, 0.115), (s * GAUGE, TRACK / 2 + 0.01, 0.115), 0.035, 0.08, "rust")
    beam(K, I, (s * GAUGE, -TRACK / 2 - 0.01, 0.15), (s * GAUGE, TRACK / 2 + 0.01, 0.15), 0.06, 0.02, "rust")
K.done()


def nuggets(me, m, n, rx, ry, h, r0, r1):
    """Lumps of ore heaped over an ellipse, some veined with metal."""
    for k in range(n):
        a, q = R(0, TAU), math.sqrt(R(0, 1))
        r = R(r0, r1)
        p = (math.cos(a) * q * rx, math.sin(a) * q * ry, h * (1 - q * q) + r * 0.25)
        ico = bmesh.new()
        bmesh.ops.create_icosphere(ico, subdivisions=1, radius=r)
        o = Vector((R(0, 50), R(0, 50), 0))
        vs = [v.co * (1 + 0.45 * noise.noise(v.co / r * 0.9 + o)) for v in ico.verts]
        q_ = m @ T(p) @ rot(R(0, 6), "Z") @ rot(R(0, 6), "X")
        vein = k % 3 == 0
        for f in ico.faces:
            c = f.calc_center_median() / r
            key = "vein" if vein and noise.noise(c * 1.3 + o) > 0.0 else "ore"
            me.add(q_, [vs[v.index] for v in f.verts], [(0, 1, 2)], [[(0, 0), (0.1, 0), (0, 0.1)]], key)
        ico.free()


MATS["ore"] = plain("ore", (0.1, 0.085, 0.08), 0.8)
MATS["vein"] = plain("vein", (0.5, 0.23, 0.1), 0.45, 0.35)
KEYS += ["ore", "vein"]
C = Mesh("cart")
for y in (-0.36, 0.36):
    beam(C, I, (-0.5, y, 0.34), (0.5, y, 0.34), 0.055, 0.055, "iron")
    for s in (-1, 1):
        C.lathe(T((s * GAUGE, y, 0.34)), [(-0.035, 0.18), (0.03, 0.175), (0.035, 0.2), (0.055, 0.2)] if s < 0 else [(-0.055, 0.2), (-0.035, 0.2), (-0.03, 0.175), (0.035, 0.18)], "iron", 16)
for s in (-1, 1):
    beam(C, I, (s * 0.24, -0.75, 0.47), (s * 0.24, 0.75, 0.47), 0.1, 0.12, "dark")
CB, CT = 0.55, 1.12                       # the tub: flaring sides of boards in an iron frame
for k in range(3):
    z = CB + (k + 0.5) * (CT - CB) / 3
    f = 0.42 + 0.14 * (k + 0.5) / 3
    g = 0.62 + 0.12 * (k + 0.5) / 3
    for s in (-1, 1):
        C.board(T((s * f, 0, z)) @ rot(math.pi / 2, "Z") @ rot(math.pi / 2 - 0.24 * s, "X"), (g * 2, 0.185, 0.04), "board")
        C.board(T((0, s * g, z)) @ rot(math.pi / 2 + 0.2 * s, "X"), (f * 2, 0.185, 0.04), "board")
C.board(T((0, 0, CB)), (0.82, 1.22, 0.05), "dark")
for sx in (-1, 1):
    for sy in (-1, 1):
        beam(C, I, (sx * 0.43, sy * 0.63, CB - 0.02), (sx * 0.58, sy * 0.76, CT + 0.02), 0.07, 0.07, "iron")
for s in (-1, 1):
    beam(C, I, (s * 0.585, -0.79, CT + 0.01), (s * 0.585, 0.79, CT + 0.01), 0.05, 0.05, "iron")
    beam(C, I, (-0.61, s * 0.77, CT + 0.01), (0.61, s * 0.77, CT + 0.01), 0.05, 0.05, "iron")
    beam(C, I, (0, s * 0.72, 0.47), (0, s * 0.95, 0.47), 0.07, 0.07, "iron")
C.board(T((0, 0, CT - 0.12)), (1.0, 1.36, 0.04), "ore")
nuggets(C, T((0, 0, CT - 0.1)), 46, 0.46, 0.62, 0.17, 0.08, 0.15)
C.done()

O = Mesh("ore")
nuggets(O, I, 60, 0.95, 0.8, 0.32, 0.09, 0.2)
# A basket of the best of it.
B = T((0.95, -0.75, 0))
O.lathe(B @ rot(-math.pi / 2, "Y"), [(0.0, 0.2), (0.2, 0.25), (0.4, 0.27)], "sack", 14)
for z, r in ((0.05, 0.225), (0.38, 0.28)):
    O.lathe(B @ T((0, 0, z)) @ rot(-math.pi / 2, "Y"), [(-0.02, r), (0.02, r)], "dark", 14, caps=False)
nuggets(O, B @ T((0, 0, 0.38)), 12, 0.17, 0.17, 0.08, 0.06, 0.1)
O.done()

if len(argv) > 2:                        # the preview: set up as the game does
    for o in list(bpy.data.objects):
        if o.name == "track":
            for k in range(1, 9):
                c = o.copy()
                c.location.y = -k * TRACK
                bpy.context.scene.collection.objects.link(c)
        elif o.name == "cart":
            o.location = (0, -4.4, 0.02 - 0.0)
        elif o.name == "ore":
            o.location = (2.6, -3.2, 0)
views = [(1.6, -13.5, 2.6), (-9.5, -9.5, 4.0), (10.0, -9.0, 3.6), (2.2, -6.2, 1.9)]
finish(views, (0, 0.0, 2.0))
