"""The long robes' skirts in each clip: Blender's cloth simulation, baked into a texture.

  blender -b --python tools/pipeline/robe_sim.py -- <male dir (body.glb, gear/)> <out_dir> [a clip of CLIPS] [preview.png]

The skirt of gear/cloth_robe as a grid (angle round the body x height), hung from the waist and
simulated over the legs of the body playing the clip, the air of its speed against it, until the
motion repeats; the last stride is kept, closed into a loop. A jump, a blow or a spell let go plays once,
from the cloth hanging still. Written per clip, <out_dir>/robe_<clip>.exr:
for every frame a tile NA wide, NZ high: how far the simulated skirt is from where the bones alone put
it (m, the game's axes); under all those the same number of tiles with its normals. Any robe takes it by
its vertices' own angle and height (COLOR.a, COLOR.b: shaders/cloth, RobeLegs).
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Quaternion, Vector  # noqa: E402
from mathutils.geometry import convex_hull_2d  # noqa: E402

import common  # noqa: E402
from mh_piece import DIR, J, OUT, UP, Surface, body, rig, ss  # noqa: E402

ARGS = common.args()
CLIP = ARGS[2] if len(ARGS) > 2 else "run"
PREVIEW = ARGS[3] if len(ARGS) > 3 else ""
# speed: the air against it (m/s); legs: how much of the knees' and thighs' bend stays under it (RobeLegs.KEEP);
# gait: the left and the right step are each other's mirror; once: no loop; rate: as fast as the game plays it
# (CharAnimator SHOT_RATE, JUMP_RATE); keep: pictures kept; breath: a draught coming and going so often a loop; up: one from below.
CLIPS = {
    "run": dict(speed=7.0, legs=(0.36, 0.78), gait=True),
    "walk": dict(speed=1.6, legs=(0.8, 1.0), gait=True),
    "idle": dict(speed=2.5, breath=2, keep=24, cycles=2, kept=1),
    "ready": dict(speed=2.5, heel=0.08, breath=1, keep=20, cycles=2, kept=1),
    "cast_loop": dict(speed=8.0, breath=1, up=5.0, keep=24),
    "jump": dict(speed=1.0, legs=(0.32, 0.42), once=True, rate=0.8),
    "release": dict(speed=0.3, once=True),
    "cast": dict(speed=0.3, once=True),
    "attack1": dict(speed=0.3, once=True, rate=1.25),
    "attack2": dict(speed=0.3, once=True, rate=1.25),
    "attack3": dict(speed=0.3, once=True, rate=1.1),
    "strike": dict(speed=0.3, once=True, rate=1.5),
}
HOW = CLIPS[CLIP]
SPEED, ONCE, GAIT = HOW["speed"], HOW.get("once", False), HOW.get("gait", False)
KNEE, THIGH = HOW.get("legs", (1.0, 1.0))
JUMP_V, GRAVITY = 7.2, 18.0                                       # (player.gd)
NA, NZ = 64, 28
Z0, Z1 = 1.06, 0.06                                                # the table's heights (game/shaders/cloth ROBE_TOP, ROBE_FOOT)
SUB = 2                                                            # simulated frames for each of the clip's (24 fps)
CYCLES, KEPT = (1, 1) if ONCE else (HOW.get("cycles", 5), HOW.get("kept", 3))      # strides simulated; the last ones averaged
C = Vector((0, J["Chest"].y, 0))

# --- the skirt as a grid over the robe's outer face ------------------------------------------------------
robe = Surface(DIR / "gear" / "cloth_robe.glb")
HEM = min(p.z for p in robe.co)
ZS = np.linspace(Z0, Z1, NZ)


def cast(c, d, reach):
    best, at, w = None, 0.0, {}
    while True:
        p, _, i, r = robe.tree.ray_cast(c + d * at, d, reach - at)
        if p is None:
            return best, w
        at += r + 1e-4
        best, w = at, robe.weights(i, p)


R, W = np.zeros((NZ, NA)), [[None] * NA for _ in range(NZ)]
for i, z in enumerate(ZS):
    for j in range(NA):
        a = 2 * math.pi * (j + 0.5) / NA - math.pi                 # (COLOR.a 0..1: the back round by the front)
        r, w = cast(C + UP * max(z, HEM + 0.004), Vector((math.sin(a), -math.cos(a), 0)), 0.24 if z > 0.95 else 0.5)
        R[i, j], W[i][j] = r or (R[i - 1, j] if i else 0.15), w or (W[i - 1][j] if i else {"Hips": 1.0})
co = [C + UP * z + Vector((math.sin(a), -math.cos(a), 0)) * R[i, j] for i, z in enumerate(ZS) for j in range(NA)
      for a in [2 * math.pi * (j + 0.5) / NA - math.pi]]
faces = [(i * NA + j, (i + 1) * NA + j, (i + 1) * NA + (j + 1) % NA, i * NA + (j + 1) % NA) for i in range(NZ - 1) for j in range(NA)]


def skinned(name):
    me = bpy.data.meshes.new(name)
    me.from_pydata(co, [], faces)
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for i in range(NZ):
        for j in range(NA):
            for n, x in W[i][j].items():
                (ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)).add([i * NA + j], x, "REPLACE")
    m = ob.modifiers.new("arm", "ARMATURE")
    m.object = rig
    return ob


ref, cloth = skinned("ref"), skinned("cloth")
pin = cloth.vertex_groups.new(name="pin")
for i, z in enumerate(ZS):
    pin.add([i * NA + j for j in range(NA)], float(ss(0.84, 0.97, z)), "REPLACE")

# --- the clip, its legs as RobeLegs leaves them, over and over ---------------------------------------------
scene = bpy.context.scene
scene.render.fps = round(24 * SUB * HOW.get("rate", 1.0))
act = bpy.data.actions[CLIP]
ad = rig.animation_data or rig.animation_data_create()
for tr in list(ad.nla_tracks):
    ad.nla_tracks.remove(tr)
ad.action = act
if ad.action_slot is None:
    ad.action_slot = act.slots[0]
F0, LEN = act.frame_range[0], int(round(act.frame_range[1] - act.frame_range[0]))
N = LEN * SUB + (1 if ONCE else 0)                                # (played once: its last picture too)
poses = []
for k in range(N):
    f = F0 + k / SUB
    scene.frame_set(int(f), subframe=f - int(f))
    pose = {}
    for b in rig.pose.bones:
        q = b.matrix_basis.to_quaternion()
        keep = KNEE if b.name.endswith("LowerLeg") else (THIGH if b.name.endswith("UpperLeg") else 1.0)
        pose[b.name] = (Quaternion().slerp(q, keep), b.matrix_basis.to_translation())
    poses.append(pose)
ad.action = bpy.data.actions.new("loop")
LEAD = 16 * SUB                                                   # (from the rest pose into the stride)
HANG = 40 * SUB if ONCE else 0                                    # (and hanging still before what plays once)
LEAD += HANG
END = LEAD + N * CYCLES
for b in rig.pose.bones:
    b.rotation_mode = "QUATERNION"
for f in range(0, END + 1):
    t = ss(0, LEAD - HANG, f)
    p = poses[max(f - LEAD, 0) % N if ONCE else (f - LEAD) % N]
    for b in rig.pose.bones:
        q, v = p[b.name]
        b.rotation_quaternion = Quaternion().slerp(q, t)
        b.location = v * t
        b.keyframe_insert("rotation_quaternion", frame=f)
        b.keyframe_insert("location", frame=f)

# --- what it hangs over: hips, legs and boots, and the simulation ------------------------------------------
legs = body.copy()
legs.data = body.data.copy()
scene.collection.objects.link(legs)
import bmesh  # noqa: E402
bm = bmesh.new()
bm.from_mesh(legs.data)
names = {g.index: g.name for g in legs.vertex_groups}
lay = bm.verts.layers.deform.active


def leg(v):
    d = v[lay]
    n = names[max(d.keys(), key=lambda g: d[g])] if d.keys() else ""
    return n == "Hips" or n.endswith("Leg")          # (not the feet: the hem went round the ankles with them)


bmesh.ops.delete(bm, geom=[v for v in bm.verts if not leg(v)], context="VERTS")
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bm.to_mesh(legs.data)


def tube(v):
    """A sleeve round both legs (TZ high, TA round): over it a skirt goes from leg to leg."""
    out = np.zeros((TZ, TA, 3))
    low = v[:, 2].min() + 0.03
    for i, z in enumerate(np.linspace(0.92, 0.02, TZ)):
        ring = v[np.abs(v[:, 2] - max(z, low)) < 0.05][:, :2]
        hull = ring[convex_hull_2d([Vector(x) for x in ring])]
        c = hull.mean(0)
        e = np.roll(hull, -1, 0) - hull
        n = np.stack([e[:, 1], -e[:, 0]], 1)
        n *= np.sign(((hull - c) * n).sum(1, keepdims=True))
        a = 2 * np.pi * np.arange(TA) / TA
        d = np.stack([np.cos(a), np.sin(a)], 1)
        to = d @ n.T
        edge = np.where(to > 1e-9, ((hull - c) * n).sum(1) / np.maximum(to, 1e-9), 9.0).min(1)
        out[i, :, :2], out[i, :, 2] = c + d * (edge[:, None] + HOW.get("heel", 0.035) * (1 - ss(0.12, 0.3, z))), z      # (the heels)
    return out


hit = legs
if not GAIT:
    TZ, TA = 24, 40
    cloth.hide_viewport = ref.hide_viewport = True
    TUBES = []
    for f in range(0, END + 1):
        if not ONCE and f >= LEAD + N:
            TUBES.append(TUBES[f - N])
            continue
        scene.frame_set(f)
        me = legs.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        v = np.zeros(len(me.vertices) * 3)
        me.vertices.foreach_get("co", v)
        TUBES.append(tube(v.reshape(-1, 3)))
    TUBES = np.array(TUBES)
    for _ in range(2):                                            # (no steps from row to row, nor from picture to picture)
        pad = np.concatenate([TUBES[:, :1], TUBES, TUBES[:, -1:]], axis=1)
        TUBES = TUBES * 0.5 + (pad[:, :-2] + pad[:, 2:]) * 0.25
        pad = np.concatenate([TUBES[:1], TUBES, TUBES[-1:]])
        TUBES = TUBES * 0.5 + (pad[:-2] + pad[2:]) * 0.25
    SLEEVE = bpy.data.meshes.new("sleeve")
    SLEEVE.from_pydata(TUBES[0].reshape(-1, 3).tolist(), [], [(i * TA + j, (i + 1) * TA + j, (i + 1) * TA + (j + 1) % TA, i * TA + (j + 1) % TA) for i in range(TZ - 1) for j in range(TA)])
    hit = bpy.data.objects.new("sleeve", SLEEVE)
    scene.collection.objects.link(hit)

    def put(sc, _dg=None):
        SLEEVE.vertices.foreach_set("co", TUBES[min(max(sc.frame_current, 0), END)].ravel())
        SLEEVE.update()

    bpy.app.handlers.frame_change_pre.append(put)
    scene.frame_set(0)
    cloth.hide_viewport = ref.hide_viewport = False
hit.modifiers.new("hit", "COLLISION")
hit.collision.thickness_outer = 0.032                            # (trousers and boots over the skin)
hit.collision.cloth_friction = 0.5 if GAIT else 0.2
hit.collision.damping = 0.2
cm = cloth.modifiers.new("cloth", "CLOTH")
s, k = cm.settings, cm.collision_settings
s.quality = 8
s.mass = 0.35
s.tension_stiffness = s.compression_stiffness = 18
s.shear_stiffness = 6
s.bending_stiffness = 9.0 if CLIP == "jump" else 4.0      # (weightless it crumpled)
s.tension_damping = s.compression_damping = 6
s.shear_damping = 4
s.bending_damping = 1.0
s.air_damping = 1.2
s.vertex_group_mass = "pin"
s.pin_stiffness = 1.0
s.shrink_min = -0.03                                             # (cloth to spare: folds)
k.collision_quality = 4
k.distance_min = 0.006
k.use_self_collision = False
cm.point_cache.frame_start, cm.point_cache.frame_end = 0, END
bpy.ops.object.effector_add(type="WIND", location=(0, -3, 0.6))
wind = bpy.context.object
wind.rotation_euler = (-math.pi / 2, 0, 0)                       # (blows to +y: he runs toward -y)
wind.field.strength = 22.0 * SPEED
wind.field.flow = 0.6
wind.field.noise = 0.0
if not GAIT:
    bpy.ops.object.effector_add(type="WIND", location=(0, 0, -1))      # (blows up)
    rise = bpy.context.object
    rise.field.flow = 0.6
    for f in range(0, END + 1):
        k = (f - LEAD) / N
        front, up, weight = SPEED, 0.0, 1.0
        if "breath" in HOW:
            wave = 0.5 - 0.5 * math.cos(2 * math.pi * k * HOW["breath"])
            front, up = SPEED * (0.3 + 1.4 * wave), HOW.get("up", 0.0) * (0.55 + 0.45 * math.sin(4 * math.pi * k))
        elif CLIP == "jump":
            # Off the ground the cloth weighs nothing beside the body, the air comes from above, then from below.
            t = (f - LEAD) / scene.render.fps
            if t >= 0:
                up, weight = -(JUMP_V - GRAVITY * t) * (0.25 if JUMP_V > GRAVITY * t else 0.8), 0.35
            else:
                front = SPEED * ss(-0.3, 0, t)
        wind.field.strength, rise.field.strength, s.effector_weights.gravity = 22.0 * front, 22.0 * up, weight
        wind.field.keyframe_insert("strength", frame=f)
        rise.field.keyframe_insert("strength", frame=f)
        cloth.keyframe_insert('modifiers["cloth"].settings.effector_weights.gravity', frame=f)

sim, bone, TREES = [], [], {}


def pos_mid(at, i):
    """The middle the skirt goes round at row i."""
    return at[i].mean(0)


for f in range(0, END + 1):
    scene.frame_set(f)
    if f < END - N * KEPT or f == END and ONCE:
        continue
    dg = bpy.context.evaluated_depsgraph_get()
    for ob, out in ((cloth, sim), (ref, bone)):
        me = ob.evaluated_get(dg).data
        a = np.zeros(len(me.vertices) * 3)
        me.vertices.foreach_get("co", a)
        out.append(a.reshape(NZ, NA, 3))
sim, bone = np.array(sim), np.array(bone)
bone_all = bone
off = (sim - bone)[:N * KEPT].reshape(KEPT, N, NZ, NA, 3)
bone = bone[:N]
print("ROBE", CLIP, N, "frames; off the bones: mean %.3f max %.3f m; the strides differ by %.3f m" % (
    np.linalg.norm(off, axis=-1).mean(), np.linalg.norm(off, axis=-1).max(), np.linalg.norm(off - off.mean(0), axis=-1).mean()))
print("ROBE sway in time: hem %.3f m, knees %.3f m" % tuple(np.ptp(sim[-N:, i], axis=0).max(0).max() for i in (-1, NZ // 2)))
# One stride out of them all: their mean, and that of the left and the right half of it, which are each
# other's mirror half a stride later. It closes by itself, and no crumple of one stride comes back for ever.
drift = (sim - bone_all)[-1] - off[0, 0]
off = off.mean(0)
if GAIT:
    off = (off + np.roll(off[:, :, ::-1] * np.array((-1, 1, 1)), N // 2, axis=0)) / 2
elif not ONCE:
    off -= drift / KEPT * np.arange(N).reshape(N, 1, 1, 1) / N       # (what the cloth is still settling: the end meets the beginning)
# The pictures kept, spread over the loop (standing still it hardly moves).
AT = np.arange(N) if "keep" not in HOW else (np.arange(HOW["keep"]) * N // HOW["keep"])
off, bone = off[AT], bone[AT]
FIRST, N = END - N, len(AT)
off *= np.array([1 - (ss(0.93, 1.02, z) if GAIT else ss(0.85, 0.95, z)) for z in ZS])[None, :, None, None]     # (still under the sash)
# Out of the legs again where the mean went through one; then a little smoother.
from mathutils.bvhtree import BVHTree  # noqa: E402

OVER = 0.036                                                     # (the trousers and boots, and room for the coarse grid between)
for turn in range(3):
    out = 0
    for q in range(N):
        scene.frame_set(FIRST + int(AT[q]))
        dg = bpy.context.evaluated_depsgraph_get()
        tree = TREES.setdefault(q, None) or BVHTree.FromObject(legs, dg)
        TREES[q] = tree
        for i in range(4, NZ):
            mid = pos_mid(bone[q], i)
            for j in range(NA):
                p = Vector(bone[q, i, j] + off[q, i, j])
                d = Vector((p.x - mid[0], p.y - mid[1], 0))
                if d.length < 1e-3:
                    continue
                d.normalize()
                hit = tree.ray_cast(p + d * 0.6, -d, 0.6 + OVER)[0]      # (from outside: is a leg before the cloth?)
                if hit is not None and (hit - p).length < 0.30:
                    off[q, i, j] += np.array(hit + d * OVER - p) * 1.0
                    out += 1
    if turn < 2:
        pad = np.concatenate([off[:, :1], off, off[:, -1:]], axis=1)
        off = off * 0.5 + 0.125 * (np.roll(off, 1, 2) + np.roll(off, -1, 2) + pad[:, :-2] + pad[:, 2:])
        near = [np.concatenate([off[:1], off[:-1]]), np.concatenate([off[1:], off[-1:]])] if ONCE else [np.roll(off, 1, 0), np.roll(off, -1, 0)]
        off = off * 0.6 + 0.2 * (near[0] + near[1])
    print("ROBE push", turn, out, "of", N * NZ * NA)
pos = bone + off
du = np.roll(pos, -1, 2) - np.roll(pos, 1, 2)
dv = np.gradient(pos, axis=1)
n = np.cross(dv, du)
n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
mid = np.array((0, C.y, 0))
if ((pos - mid) * n)[..., :2].sum() < 0:
    n = -n


def game(v):
    return np.stack([v[..., 0], v[..., 2], -v[..., 1]], axis=-1)


tiles = np.concatenate([game(off).reshape(-1, NA, 3), game(n).reshape(-1, NA, 3)])      # row 0 at the top
img = bpy.data.images.new("robe", NA, len(tiles), float_buffer=True, alpha=False)
img.colorspace_settings.name = "Non-Color"
px = np.ones((len(tiles), NA, 4), dtype=np.float32)
px[..., :3] = tiles[::-1]                                        # (Blender's rows from the bottom)
img.pixels.foreach_set(px.ravel())
st = scene.render.image_settings
st.file_format, st.color_depth, st.exr_codec, st.color_mode = "OPEN_EXR", "16", "ZIP", "RGB"
scene.view_settings.view_transform = "Raw"
img.save_render(str(OUT / f"robe_{CLIP}.exr"))

if PREVIEW:
    me = bpy.data.meshes.new("baked")                            # (the baked loop itself: scrubbed back, the simulation stands still)
    me.from_pydata(co, [], faces)
    for p in me.polygons:
        p.use_smooth = True
    cloth = bpy.data.objects.new("baked", me)
    scene.collection.objects.link(cloth)
    for o in bpy.data.objects:
        o.hide_render = o not in (cloth, legs)
    for ob, c in ((cloth, (0.25, 0.3, 0.6, 1)), (legs, (0.7, 0.3, 0.2, 1))):
        ob.color = c
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "OBJECT"
    scene.display.shading.show_cavity = True
    scene.view_settings.view_transform = "Standard"
    st.file_format, st.color_depth, st.color_mode = "PNG", "8", "RGB"
    scene.render.resolution_x = scene.render.resolution_y = 340
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type, cam.data.ortho_scale = "ORTHO", 1.45
    for v, ang in enumerate((90, 0, 180)):
        d = Vector((math.sin(math.radians(ang)), -math.cos(math.radians(ang)), 0))
        cam.location = Vector((0, 0.1, 0.55)) + d * 4
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        for q in range(6):
            scene.frame_set(FIRST + int(AT[q * N // 6]))
            me.vertices.foreach_set("co", pos[q * N // 6].ravel())
            me.update()
            scene.render.filepath = f"{PREVIEW}_{v}{q}.png"
            bpy.ops.render.render(write_still=True)
