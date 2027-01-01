"""Test: a MakeHuman body (MPFB 2, the Blender extension; its base mesh is CC0) on our skeleton.

blender -b --python tools/pipeline/mh_body.py -- <out_dir> <male|female|boy|girl|goblin|troll|yeti|corpse|brute> [height_m]

MPFB makes the body from its base mesh and macro targets (gender, age, muscle, weight,
proportions); its helper geometry (the joint cubes, the tights and skirt helpers) is cut off. The
mesh keeps MakeHuman's topology and UVs (body.py would voxel-remesh it). Then the same as
body.py: joints found by slicing (skeleton.find_joints), our skeleton, automatic weights, our
clips, previews. Skin: a flat skin tone for now (no MakeHuman skin assets).

boy, girl: the towns' children, about nine: a child's proportions, not a small grown-up's. They are
always dressed, so their body.glb has only the head, the neck and the hands: the rest is cut away
before anything is written. Their skin is the grown woman's texture (the same UVs; no beard shadow).

goblin, troll, yeti: the creatures (mh_kinds.py: their shapes, posture and skins). Only body.glb and
joints.json (with the landmarks their gear needs); what they wear is mh_creature_gear.py's.

Writes <out_dir>/body.glb, joints.json and preview renders like body.py.
"""

import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import common  # noqa: E402
import mh_kinds  # noqa: E402
import skeleton  # noqa: E402

from bl_ext.blender_org.mpfb.services.humanservice import HumanService  # noqa: E402

a = common.args()
OUT = Path(a[0])
SEX = a[1] if len(a) > 1 else "male"
CHILD = SEX in ("boy", "girl")
CREATURE = SEX if SEX in mh_kinds.KINDS else ""
HEIGHT = float(a[2]) if len(a) > 2 and a[2] != "hands" else {"male": 1.85, "female": 1.72, "boy": 1.30, "girl": 1.26, **{k: v["height"] for k, v in mh_kinds.KINDS.items()}}[SEX]
SEX = {"boy": "male", "girl": "female", CREATURE: "male"}.get(SEX, SEX)
OUT.mkdir(parents=True, exist_ok=True)

# A fit adventurer: idealised proportions, some muscle, average weight.
MACRO = {
    "gender": 1.0 if SEX == "male" else 0.0, "age": 0.45, "muscle": 0.68 if SEX == "male" else 0.58,
    "weight": 0.5, "proportions": 0.9, "height": 0.6, "cupsize": 0.5, "firmness": 0.6,
    "race": {"asian": 0.25, "caucasian": 0.75, "african": 0.0},
}
if CHILD:
    MACRO.update({"age": 0.17, "muscle": 0.5, "proportions": 0.5, "height": 0.5})
if CREATURE:
    MACRO.update(mh_kinds.KINDS[CREATURE]["macro"])
SKIN = (0.7, 0.5, 0.38) if SEX == "male" else (0.75, 0.55, 0.43)

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)

human = HumanService.create_human(mask_helpers=False, detailed_helpers=True, macro_detail_dict=MACRO, scale=0.1)
# Thinner lips (the default mouth was full, most of all on the men).
from bl_ext.blender_org.mpfb.services.targetservice import TargetService  # noqa: E402
LIPS_THIN = {"mouth-upperlip-volume-decr": 0.7, "mouth-lowerlip-volume-decr": 0.75, "mouth-upperlip-height-decr": 0.35,
             "mouth-lowerlip-height-decr": 0.3} if SEX == "male" else \
            {"mouth-upperlip-volume-decr": 0.4, "mouth-lowerlip-volume-decr": 0.45, "mouth-upperlip-height-decr": 0.2,
             "mouth-lowerlip-height-decr": 0.15}
for tname, w in ({} if CHILD else mh_kinds.KINDS[CREATURE]["targets"] if CREATURE else LIPS_THIN).items():
    key = TargetService.load_target(human, TargetService.target_full_path(tname), weight=min(w, 1.0))
    if w > 1.0:                      # (further than MakeHuman's slider)
        key = key or human.data.shape_keys.key_blocks[-1]
        key.slider_max = 4.0
        key.value = w
# MPFB's game-engine rig with its hand-painted weights (bone heat tore the skin between the
# thighs); posed with the arms down to our body's rest angle (MakeHuman stands at 44 degrees,
# our clips expect about 16), which becomes the new rest shape.
mrig = HumanService.add_builtin_rig(human, "game_engine")
ARM_DOWN = 16.5                      # degrees from vertical, upper arm (our body's)
bpy.context.view_layer.objects.active = mrig
bpy.ops.object.mode_set(mode="POSE")


def aim(pb, want):
    """Turns pose bone pb (armature space) so it points along `want`."""
    bpy.context.view_layer.update()
    cur = (pb.tail - pb.head).normalized()
    q = cur.rotation_difference(want.normalized())
    rest = pb.bone.matrix_local.to_quaternion()
    pb.rotation_mode = "QUATERNION"
    # (q in armature space applied on top of the current pose)
    posed = pb.matrix.to_quaternion()
    local = rest.inverted() @ (q @ posed)
    parent_q = pb.parent.matrix.to_quaternion() @ pb.parent.bone.matrix_local.to_quaternion().inverted() if pb.parent else None
    if parent_q is not None:
        local = rest.inverted() @ parent_q.inverted() @ (q @ posed)
    pb.rotation_quaternion = local


if CREATURE:
    mh_kinds.pose(CREATURE, mrig, bpy.context.view_layer.update)
for side, sx in (("l", 1), ("r", -1)):
    ua = mrig.pose.bones["upperarm_" + side]
    lo = mrig.pose.bones["lowerarm_" + side]
    sgn = 1 if (ua.tail - ua.head).x > 0 else -1
    a = math.radians(ARM_DOWN)
    fwd = (ua.tail - ua.head).y
    aim(ua, Vector((sgn * math.sin(a), fwd * 0.3, -math.cos(a))))
    aim(lo, Vector((sgn * math.sin(a) * 0.6, -0.08, -1.0)))       # the forearm nearly straight on
bpy.context.view_layer.update()
GRIP = mh_kinds.curl(CREATURE, mrig, bpy.context.view_layer.update) if CREATURE else {}
bpy.ops.object.mode_set(mode="OBJECT")
GRIP = {k: mrig.matrix_world @ v for k, v in GRIP.items()}

# Our joints from MPFB's posed bones (world space; slicing took the hanging hands for legs).
W = mrig.matrix_world
PB = mrig.pose.bones


def jh(n):
    return W @ PB[n].head


def jt(n):
    return W @ PB[n].tail


RAW = {"Hips": jh("pelvis"), "Spine": jh("spine_01"), "Chest": jh("spine_02"), "UpperChest": jh("spine_03"),
       "Neck": jh("neck_01"), "Head": jh("head"), "HeadTop": jt("head")}
groups = [g.name for g in human.vertex_groups]
# Targets and the arms' pose baked in: a plain mesh of the evaluated body, weights kept.
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(human.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
body = bpy.data.objects.new("Body", me)
bpy.context.scene.collection.objects.link(body)
body.matrix_world = human.matrix_world.copy()
for g in groups:
    body.vertex_groups.new(name=g)
# Keep the body and the eyeballs; drop the rest of the helpers.
keep = {groups.index(n) for n in groups if n == "body" or n.startswith("helper-r-eye") or n.startswith("helper-l-eye")}
bm = bmesh.new()
bm.from_mesh(me)
dl = bm.verts.layers.deform.verify()
drop = [v for v in bm.verts if not any(k in v[dl] for k in keep)]
bmesh.ops.delete(bm, geom=drop, context="VERTS")
bm.to_mesh(me)
bm.free()
bones = {b.name for b in mrig.data.bones}
SIDE = {sd: {n: (jh(f"{n}_{sd}"), jt(f"{n}_{sd}")) for n in ("clavicle", "upperarm", "lowerarm", "hand", "middle_03", "thigh", "calf", "foot", "ball")}
        for sd in ("l", "r")}
FINGER_AT = {(f, k, sd): (jh(f"{f}_0{k}_{sd}"), jt(f"{f}_0{k}_{sd}")) for f in mh_kinds.FINGERS for k in (1, 2, 3) for sd in ("l", "r")}
bpy.data.objects.remove(human)
for o in list(bpy.data.objects):
    if o is not body:
        bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
lo, hi = common.bounds(body)
SCALE = HEIGHT / (hi.z - lo.z)
SHIFT = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
common.normalize(body, HEIGHT)
for p in body.data.polygons:
    p.use_smooth = True

# MPFB's bone weights onto our bones (fingers into the hand). Its _l side: whichever has +X.
xs = {}
for v in body.data.vertices:
    for g in v.groups:
        n = groups[g.group]
        if n == "upperarm_l" and g.weight > 0.5:
            xs.setdefault("l", []).append(v.co.x)
left = "l" if sum(xs.get("l", [0])) > 0 else "r"
OURS = {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Chest", "spine_03": "UpperChest",
        "neck_01": "Neck", "head": "Head"}
for mside, ours in ((left, "Left"), ("r" if left == "l" else "l", "Right")):
    OURS.update({f"clavicle_{mside}": ours + "Shoulder", f"upperarm_{mside}": ours + "UpperArm",
                 f"lowerarm_{mside}": ours + "LowerArm", f"hand_{mside}": ours + "Hand",
                 f"thigh_{mside}": ours + "UpperLeg", f"calf_{mside}": ours + "LowerLeg",
                 f"foot_{mside}": ours + "Foot", f"ball_{mside}": ours + "Toes"})
    for f in ("thumb", "index", "middle", "ring", "pinky"):
        for k in ("01", "02", "03"):
            OURS[f"{f}_{k}_{mside}"] = ours + "Hand"
for mside, ours in ((left, "Left"), ("r" if left == "l" else "l", "Right")):
    RAW.update({ours + "Shoulder": SIDE[mside]["clavicle"][0], ours + "UpperArm": SIDE[mside]["upperarm"][0],
                ours + "LowerArm": SIDE[mside]["lowerarm"][0], ours + "Hand": SIDE[mside]["hand"][0],
                ours + "HandTip": SIDE[mside]["middle_03"][1], ours + "UpperLeg": SIDE[mside]["thigh"][0],
                ours + "LowerLeg": SIDE[mside]["calf"][0], ours + "Foot": SIDE[mside]["foot"][0],
                ours + "Toes": SIDE[mside]["ball"][0], ours + "ToesTip": SIDE[mside]["ball"][1]})
JOINTS = {k: (v - SHIFT) * SCALE for k, v in RAW.items()}
if "hands" in common.args()[2:]:
    # Only the finger joints and weights, for mh_hands.py; nothing else is built.
    import numpy as np
    fw = np.zeros((len(body.data.vertices), 32))               # (left then right: the hand, five fingers of three)
    col = {f"{f}_0{k}_{m}": s * 16 + 1 + i * 3 + k - 1 for i, f in enumerate(mh_kinds.FINGERS) for k in (1, 2, 3) for s, m in enumerate((left, "r" if left == "l" else "l"))}
    for v in body.data.vertices:
        for g in v.groups:
            n = groups[g.group]
            if n in col:
                fw[v.index, col[n]] += g.weight
            elif n in bones and g.weight > 0:
                fw[v.index, 0 if v.co.x > 0 else 16] += g.weight     # (whatever isn't a finger stays)
    at = np.zeros((2, 5, 3, 2, 3))
    for (f, k, m), pts in FINGER_AT.items():
        at[0 if m == left else 1, mh_kinds.FINGERS.index(f), k - 1] = [tuple((p - SHIFT) * SCALE) for p in pts]
    np.savez(OUT / "hands.npz", V=np.array([tuple(v.co) for v in body.data.vertices]), W=fw, at=at,
             wrist=np.array([tuple(JOINTS["LeftHand"]), tuple(JOINTS["RightHand"])]))
    sys.exit(0)
acc = {}
FLAG_NAMES = ("lips", "fingernails", "toenails", "scalp", "ears")
FLAGS = {k: set() for k in FLAG_NAMES + ("eye_l", "eye_r")}
for v in body.data.vertices:
    for g in v.groups:
        n = groups[g.group]
        if n in bones and g.weight > 0.0:
            o = OURS.get(n, "Hips")
            acc.setdefault(o, {}).setdefault(v.index, 0.0)
            acc[o][v.index] += g.weight
        elif n in FLAG_NAMES and g.weight > 0.5:
            FLAGS[n].add(v.index)
        elif n.startswith("helper-l-eye") and not "lash" in n and g.weight > 0.5:
            FLAGS["eye_l"].add(v.index)
        elif n.startswith("helper-r-eye") and not "lash" in n and g.weight > 0.5:
            FLAGS["eye_r"].add(v.index)
body.vertex_groups.clear()
for o, ws in acc.items():
    vg = body.vertex_groups.new(name=o)
    for vi, w in ws.items():
        vg.add([vi], min(w, 1.0), "REPLACE")

import numpy as np  # noqa: E402

V = np.array([tuple(v.co) for v in body.data.vertices])
if CREATURE:
    MARKS = mh_kinds.sculpt(CREATURE, V, FLAGS, FLAGS["eye_l"] | FLAGS["eye_r"], {k: tuple(v) for k, v in JOINTS.items()}, [tuple(e.vertices) for e in body.data.edges])
    for g in GRIP.values():                                            # the fist's middle from the wrist, in the game's axes
        g = (g - SHIFT) * SCALE
        side = "Left" if g.x > 0 else "Right"
        d = g - Vector(JOINTS[side + "Hand"])
        MARKS["grip" + side] = [d.x, d.z, -d.y]
        print("CREATURE", CREATURE, "grip", side, [round(c, 3) for c in MARKS["grip" + side]])
    body.data.vertices.foreach_set("co", V.ravel())
    body.data.update()
EYES = [V[list(FLAGS[k])].mean(0) for k in ("eye_l", "eye_r") if FLAGS[k]]
EYE_R = max([np.linalg.norm(V[list(FLAGS[k])] - V[list(FLAGS[k])].mean(0), axis=1).max() for k in ("eye_l", "eye_r") if FLAGS[k]] or [0.012])
EYE_SET = FLAGS["eye_l"] | FLAGS["eye_r"]
print("EYES", [tuple(round(c, 3) for c in e) for e in EYES], "radius", round(EYE_R, 4))


def noise3(p, f):
    """Smooth-ish value noise from a few sines (deterministic)."""
    return (np.sin(p[..., 0] * f * 1.7 + 1.3) * np.sin(p[..., 1] * f * 2.3 + 0.4) * np.sin(p[..., 2] * f * 1.9 + 2.1)
            + 0.5 * np.sin(p[..., 0] * f * 4.1 + p[..., 2] * f * 3.3))


def skin_color(P, F):
    """Skin with the face drawn on, per texel: P positions (n,3), F flags (n,k)."""
    c = np.tile(np.array(SKIN), (len(P), 1)) * (1 + 0.02 * noise3(P, 14)[:, None])
    lips, nails = F[:, 0:1], F[:, 1:2]
    for e in EYES:
        d = P - e
        # Rosy cheeks below and outside the eye; darker lids round it.
        ck = np.exp(-((d[:, 0] * 1.0) ** 2 + (d[:, 2] + 0.035) ** 2) / (2 * 0.016 ** 2)) * (d[:, 1] < 0.03)
        c = c * (1 - 0.12 * ck[:, None]) + np.array([0.85, 0.45, 0.42]) * 0.12 * ck[:, None]
        lid = np.exp(-(d[:, 0] ** 2 + (d[:, 2] * 1.3) ** 2) / (2 * (EYE_R * 1.5) ** 2)) * (d[:, 1] < 0.02)
        c = c * (1 - 0.18 * lid[:, None])
        # The brow: an arch over the eye, on the front of the face.
        u = np.clip(d[:, 0] / 0.03 * np.sign(e[0] if e[0] != 0 else 1), -1.2, 1.2)
        z0 = EYE_R * 1.0 + 0.004 * (1 - u ** 2)
        th = 0.0065 * (1 - 0.45 * np.clip(u, 0, 1))
        brow = np.clip(1.6 * (1 - np.abs(d[:, 2] - z0) / th), 0, 1) * np.clip((1.0 - np.abs(u)) * 4, 0, 1) * (d[:, 1] < 0.0)
        brow *= 0.85
        c = c * (1 - 0.85 * brow[:, None]) + np.array(BROW) * 0.85 * brow[:, None]
    c = c * (1 - 0.45 * lips) + np.array(LIPS) * 0.45 * lips
    c = c * (1 - 0.5 * nails) + np.array([0.93, 0.8, 0.75]) * 0.5 * nails
    return np.clip(c, 0, 1)


BROW = (0.2, 0.14, 0.09)
LIPS = (0.74, 0.5, 0.45) if SEX == "male" else (0.78, 0.5, 0.49)       # pale, close to the skin


def raster(obj, size, color_fn, skip):
    """Paints obj's UV image: every texel the colour of its 3D point (barycentric in UV)."""
    me = obj.data
    me.calc_loop_triangles()
    uvl = me.uv_layers.active.data
    flagv = np.zeros((len(me.vertices), 2))
    for i in FLAGS["lips"]:
        flagv[i, 0] = 1
    for i in FLAGS["fingernails"] | FLAGS["toenails"]:
        flagv[i, 1] = 1
    img = np.zeros((size, size, 3))
    img[:] = SKIN
    for t in me.loop_triangles:
        if t.material_index != 0 or any(vi in skip for vi in t.vertices):
            continue
        uv = np.array([tuple(uvl[li].uv) for li in t.loops]) * size
        x0, y0 = np.floor(uv.min(0)).astype(int)
        x1, y1 = np.ceil(uv.max(0)).astype(int)
        x0, y0 = max(x0 - 1, 0), max(y0 - 1, 0)
        x1, y1 = min(x1 + 1, size - 1), min(y1 + 1, size - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        a, b, c = uv
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            continue
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1 - w0 - w1
        m = (w0 > -0.02) & (w1 > -0.02) & (w2 > -0.02)          # a hair over the edge: no seams
        if not m.any():
            continue
        vs = list(t.vertices)
        P = w0[m, None] * V[vs[0]] + w1[m, None] * V[vs[1]] + w2[m, None] * V[vs[2]]
        Fl = w0[m, None] * flagv[vs[0]] + w1[m, None] * flagv[vs[1]] + w2[m, None] * flagv[vs[2]]
        img[gy[m].astype(int), gx[m].astype(int)] = color_fn(P, Fl)
    return img


def to_image(name, arr):
    h, w = arr.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4))
    px[..., :3] = arr
    im.pixels.foreach_set(px.ravel().astype(np.float32))         # (row 0 = v 0, as the UVs)
    im.file_format = "PNG"
    im.pack()
    return im


def tex_material(name, im, rough=0.75, spec=0.4):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = im
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


# Materials: 0 skin (painted), 1 the eyes (their own little texture, projected from the front).
body.data.materials.clear()
SIZE = 2048
if CHILD:
    skin_img = bpy.data.images.load(str(Path(__file__).resolve().parents[2] / "game/assets/characters/mh/female/body_body_color.png"))
    skin_img.name = "body_color"
    skin_img.pack()
elif CREATURE:
    def _dom(v):
        g = max(v.groups, key=lambda g_: g_.weight, default=None)
        return body.vertex_groups[g.group].name if g else ""
    skin_img = to_image("body_color", mh_kinds.paint(CREATURE, body, V, FLAGS, EYE_SET, SIZE, _dom, MARKS, JOINTS))
else:
    skin_img = to_image("body_color", raster(body, SIZE, skin_color, EYE_SET))
body.data.materials.append(tex_material("skin", skin_img, 0.7))
if EYES:
    n = 256
    yy, xx = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.hypot(xx, yy)
    eye = np.tile(np.array([0.92, 0.9, 0.86]), (n, n, 1))
    iris = np.array([0.3, 0.42, 0.52]) * (0.8 + 0.4 * np.clip(np.sin(np.arctan2(yy, xx) * 18) * 0.5 + 0.5 - r * 2, 0, 1))[..., None]
    eye = np.where((r < 0.2)[..., None], iris, eye)
    eye = np.where((r < 0.085)[..., None], np.array([0.03, 0.03, 0.03]), eye)
    eye = np.where(((r > 0.19) & (r < 0.215))[..., None], eye * 0.6, eye)
    body.data.materials.append(tex_material("eyes", to_image("eye_color", eye), 0.15))
    uvl = body.data.uv_layers.active.data
    for poly in body.data.polygons:
        if all(vi in EYE_SET for vi in poly.vertices):
            poly.material_index = 1
            for li in poly.loop_indices:
                vi = body.data.loops[li].vertex_index
                e = EYES[0] if vi in FLAGS["eye_l"] else EYES[-1]
                d = V[vi] - e
                uvl[li].uv = (0.5 + d[0] / (EYE_R * 2.4), 0.5 + d[2] / (EYE_R * 2.4))

J = JOINTS
info = {"H": HEIGHT, "source": "MPFB game_engine rig"}
rig = skeleton.build_armature(J)
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE")          # the painted weights, as they are
unweighted = sum(1 for v in body.data.vertices if not any(g.weight > 0.01 for g in v.groups))
head = body.vertex_groups.get("Head")
loose = [v.index for v in body.data.vertices if not any(g.weight > 0.01 for g in v.groups)]
if head and loose:
    head.add(loose, 1.0, "REPLACE")

# The game's clips (the hero body's Blender file: same bone names and rolls).
CLIPS = Path(__file__).resolve().parents[2] / "spike/body/body.blend"
with bpy.data.libraries.load(str(CLIPS), link=False) as (src, dst):
    dst.actions = list(src.actions)
for act in bpy.data.actions:
    act.use_fake_user = True


def act_curves(act):
    """An action's F-curves (Blender 5: in the layered action's channel bags)."""
    if hasattr(act, "fcurves") and len(act.fcurves):
        return list(act.fcurves)
    out = []
    for lay in act.layers:
        for st in lay.strips:
            for sl in act.slots:
                cb = st.channelbag(sl)
                if cb:
                    out += list(cb.fcurves)
    return out


def scale_curve(fc, k, around=None):
    """Scale an F-curve's keys by k (about their mean, or about `around`)."""
    vals = [kp.co[1] for kp in fc.keyframe_points]
    m = (sum(vals) / len(vals)) if around is None else around
    for kp in fc.keyframe_points:
        for attr in ("co", "handle_left", "handle_right"):
            v = getattr(kp, attr)
            v[1] = m + (v[1] - m) * k
    fc.update()


# The clips were made for the old body: its hips 0.934 m up (spike/body). The hips' moves (the
# sit's drop, the bob) to this body's size: at the old drop it sat hovering above the ground.
with bpy.data.libraries.load(str(CLIPS), link=False) as (src, dst):
    dst.objects = [n for n in src.objects]
src_rig = next(o for o in bpy.data.objects if o.type == "ARMATURE" and o.name != rig.name)
HIP_K = rig.data.bones["Hips"].head_local.z / src_rig.data.bones["Hips"].head_local.z
for act in bpy.data.actions:
    for fc in act_curves(act):
        if fc.data_path == 'pose.bones["Hips"].location':
            scale_curve(fc, HIP_K, around=0.0)
# The run and the walk calmer: half the hips' and chest's twist each stride, less bob (on this
# broader body they swung from side to side; the walk, the townsfolk's, wobbled like a sailor's).
WALK_TILT = 0.3 if SEX == "male" else 0.12      # (the female body tipped even more: 11 cm)
for run in [bpy.data.actions.get("run"), bpy.data.actions.get("walk")]:
    if run is None:
        continue
    for fc in act_curves(run):
        if fc.data_path in ('pose.bones["Hips"].rotation_quaternion', 'pose.bones["Spine"].rotation_quaternion',
                            'pose.bones["Chest"].rotation_quaternion') and fc.array_index == 2:
            scale_curve(fc, 0.5)
        elif run.name == "walk" and fc.array_index == 3 and fc.data_path in ('pose.bones["Hips"].rotation_quaternion',
                'pose.bones["Spine"].rotation_quaternion', 'pose.bones["Chest"].rotation_quaternion'):
            scale_curve(fc, WALK_TILT)      # (the walk's trunk tipping side to side: the head swung 7 cm)
        elif fc.data_path == 'pose.bones["Hips"].location' and fc.array_index == 1:
            scale_curve(fc, 0.6)
        # The legs under the body (seen from behind the feet flicked out to the sides, the
        # shins angled out: an X): no twist in thigh or shin (with the knee bent it tilted the
        # foot's swing sideways), the thighs' spread (z) at 0.83. Measured (leg_spread): the feet
        # 7-14 cm out instead of 7-21, the shins upright under the knees.
        elif fc.array_index == 2 and (fc.data_path.endswith('UpperLeg"].rotation_quaternion')
                                      or fc.data_path.endswith('LowerLeg"].rotation_quaternion')):
            scale_curve(fc, 0.0, around=0.0)
        elif fc.data_path.endswith('UpperLeg"].rotation_quaternion') and fc.array_index == 3:
            scale_curve(fc, 0.83, around=0.0)
    # Unit quaternions again (a component scaled on its own leaves them a little off).
    by_bone = {}
    for fc in act_curves(run):
        if fc.data_path.endswith("rotation_quaternion"):
            by_bone.setdefault(fc.data_path, {})[fc.array_index] = fc
    for comps in by_bone.values():
        if len(comps) == 4 and len({len(c.keyframe_points) for c in comps.values()}) == 1:
            for k in range(len(comps[0].keyframe_points)):
                q = [comps[i].keyframe_points[k].co[1] for i in range(4)]
                nq = math.sqrt(sum(v * v for v in q)) or 1.0
                for i in range(4):
                    kp = comps[i].keyframe_points[k]
                    d = kp.co[1] / nq - kp.co[1]
                    kp.co[1] += d
                    kp.handle_left[1] += d
                    kp.handle_right[1] += d
            for c in comps.values():
                c.update()
print("HIP_K", HIP_K)


def leg_spread(act):
    """The run's feet and knees sideways over a cycle (for tuning): foot x range and mean |x|."""
    if rig.animation_data is None:
        rig.animation_data_create()
    rig.animation_data.action = act
    if act.slots:
        rig.animation_data.action_slot = act.slots[0]
    f0, f1 = [int(v) for v in act.frame_range]
    fx, kx = [], []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        dg = bpy.context.evaluated_depsgraph_get()
        pb = rig.evaluated_get(dg).pose.bones
        fx.append((rig.matrix_world @ pb["LeftFoot"].head).x)
        kx.append((rig.matrix_world @ pb["LeftLowerLeg"].head).x)
    return min(fx), max(fx), sum(fx) / len(fx), sum(kx) / len(kx)


if run:
    lo, hi, mean, kmean = leg_spread(run)
    print("RUN feet x %.3f..%.3f mean %.3f, knees %.3f (hips %.3f)" % (lo, hi, mean, kmean, rig.data.bones["LeftUpperLeg"].head_local.x))
rig.animation_data_create()
rig.animation_data.action = bpy.data.actions.get("idle")
if rig.animation_data.action and rig.animation_data.action.slots:
    rig.animation_data.action_slot = rig.animation_data.action.slots[0]
def dominant(v):
    best, w = "", 0.0
    for g in v.groups:
        if g.weight > w:
            best, w = body.vertex_groups[g.group].name, g.weight
    return best


# What a see-through hero (stealth: Humanoid.set_fade, shaders/mh_skin_fade) must not show,
# COLOR.r = 1: the ears (MakeHuman's own group) and the inside of the mouth (round the lips,
# behind them: a ray straight forward from there hits the lips; from the face it gets out).
from mathutils.bvhtree import BVHTree  # noqa: E402

_bv = BVHTree.FromPolygons([tuple(c) for c in V], [tuple(p_.vertices) for p_ in body.data.polygons])
_lips = V[list(FLAGS["lips"])] if FLAGS["lips"] else np.zeros((0, 3))
MOUTH = set()
if len(_lips):
    lz0, lz1 = float(_lips[:, 2].min()) - 0.012, float(_lips[:, 2].max()) + 0.012
    ly = float(_lips[:, 1].min())                                 # the lips' front (ahead is -y)
    lx = float(np.abs(_lips[:, 0]).max()) + 0.006
    for i_, c in enumerate(V):
        if abs(c[0]) < lx and lz0 < c[2] < lz1 and ly - 0.002 < c[1] < ly + 0.07:
            hit = _bv.ray_cast(Vector((c[0], c[1] - 0.0015, c[2])), Vector((0, -1, 0)), 0.1)
            if hit[0] is not None:
                MOUTH.add(i_)
# Of the ears only what stands off the skull: the whole group took the skin round their root too,
# and the see-through head showed a hole there (sky through it).
from mathutils.kdtree import KDTree  # noqa: E402

_skull = [v_.index for v_ in body.data.vertices if dominant(v_) == "Head" and v_.index not in FLAGS["ears"]]
_kd = KDTree(len(_skull))
for k_, i_ in enumerate(_skull):
    _kd.insert(Vector(tuple(V[i_])), k_)
_kd.balance()
EARS = {i_ for i_ in FLAGS["ears"] if _kd.find(Vector(tuple(V[i_])))[2] > (0.008 if CHILD else 0.015)}
print("STEALTH MASK ears %d of %d, mouth %d vertices" % (len(EARS), len(FLAGS["ears"]), len(MOUTH)))
# COLOR.b = 1: the torso's skin, always under a top (shirt, robe, armour) when one is worn:
# not drawn then (shaders/mh_skin: covered). It clipped through at the waist, and between a robe
# and its sash it looked like a belt the colour of skin. From over the hem (the shirt ends at
# HEM) to under the collar.
_hem_z, _neck_z = float(J["LeftUpperLeg"].z) + 0.01, float(J["Neck"].z) + 0.01
TORSO_SKIN = {v_.index for v_ in body.data.vertices if dominant(v_) in ("Hips", "Spine", "Chest", "UpperChest")
              and _hem_z + 0.04 < V[v_.index][2] < _neck_z - 0.07}
print("TORSO SKIN %d vertices" % len(TORSO_SKIN))
_mask = body.data.color_attributes.new("Stealth", "FLOAT_COLOR", "POINT")
for i_ in range(len(V)):
    _mask.data[i_].color = (1.0 if (i_ in EARS or i_ in MOUTH) else 0.0, 0.0, 1.0 if i_ in TORSO_SKIN else 0.0, 1.0)
body.data.color_attributes.active_color = _mask
if CHILD:
    # Only what shows out of the clothes: the head, the neck, the hands and a little up the sleeve.
    shown = body.copy()
    shown.data = body.data.copy()
    bpy.context.scene.collection.objects.link(shown)
    keep_ = set()
    for v_ in body.data.vertices:
        d_, c_ = dominant(v_), V[v_.index]
        if d_ in ("Head", "Neck", "LeftHand", "RightHand") or v_.index in EYE_SET or c_[2] > _neck_z - 0.035 and abs(c_[0]) < 0.075:
            keep_.add(v_.index)
        elif d_ in ("LeftLowerArm", "RightLowerArm") and np.linalg.norm(c_ - np.array(J[d_[:-8] + "Hand"])) < 0.055:
            keep_.add(v_.index)
    bm = bmesh.new()
    bm.from_mesh(shown.data)
    bmesh.ops.delete(bm, geom=[v_ for v_ in bm.verts if v_.index not in keep_], context="VERTS")
    bm.to_mesh(shown.data)
    bm.free()
    body.name, shown.name = "Whole", "Body"
    common.export_glb([rig, shown], OUT / "body.glb", animations=True)
    bpy.data.objects.remove(shown)
    body.name = "Body"
else:
    common.export_glb([rig, body], OUT / "body.glb", animations=True)
if CREATURE:
    (OUT / "joints.json").write_text(json.dumps({"height": HEIGHT, "joints": {k: [round(c, 4) for c in v] for k, v in J.items()}, "marks": MARKS}, indent=1))
    print("CREATURE", CREATURE, len(body.data.vertices), "verts,", len(MARKS["nails"]), "nails, head x%.2f" % MARKS["scale"])
    sys.exit(0)
body.data.color_attributes.remove(_mask)            # (the gear copied from the body: their own colours)


# --- gear made from the body itself: shells a little off the skin, the same weights ---------
DOM = [dominant(v) for v in body.data.vertices]
NRM = np.array([tuple(v.normal) for v in body.data.vertices])
WAIST = float(J["Spine"].z) - 0.02
CROTCH = float(J["LeftUpperLeg"].z) - 0.06
ANKLE = float(J["LeftFoot"].z)
TORSO = {"Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm",
         "LeftLowerArm", "RightLowerArm"}
LEGS = {"Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"}
CHEST_SMOOTH = ({"Chest", "UpperChest", "Spine"}, 8)     # tops don't show nipples and abs
WRIST = [J["LeftHand"], J["RightHand"]]


EYE_Z = float(np.mean([e[2] for e in EYES])) if EYES else float(J["Head"].z) + 0.08
EYE_Y = float(np.mean([e[1] for e in EYES])) if EYES else -0.07
NECK_Z = float(J["Neck"].z) + 0.01
HEM = float(J["LeftUpperLeg"].z) + 0.01       # the shirt ends at the hip joints (lower, it made a leotard)
FEET = {"LeftFoot", "RightFoot", "LeftToes", "RightToes"}
ARMS = {"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"}


def V3(v):
    return Vector(tuple(float(c) for c in v))


def plane(point, normal, near=None, radius=0.0, x_out=0.0, x_in=math.inf):
    """A cut: everything on the normal's side of the plane goes (only within `radius` m of
    `near`, when given; only where x_out < |x| < x_in, when given: the beard's cheek lines stop at
    the mouth's corners, the moustache's top edge runs between them)."""
    return (V3(point), V3(normal).normalized(), V3(near) if near is not None else None, radius, x_out, x_in)


def cuffs(back=0.035):
    out = []
    for s in ("Left", "Right"):
        el, wr = np.array(J[s + "LowerArm"]), np.array(J[s + "Hand"])
        ax = (wr - el) / np.linalg.norm(wr - el)
        out.append(plane(wr - ax * back, ax, wr, 0.16))
    return out


HEAD_C = np.array((0.0, EYE_Y + 0.085, EYE_Z + 0.01))      # the skull's middle, roughly


def edge_distance(me, ignore=None):
    """Per vertex: the distance (m, along edges) to the mesh's open border (hems, hairline)."""
    import heapq
    n = len(me.vertices)
    adj = [[] for _ in range(n)]
    count = {}
    for e in me.edges:
        a, b = e.vertices
        w = (me.vertices[a].co - me.vertices[b].co).length
        adj[a].append((b, w))
        adj[b].append((a, w))
    for poly in me.polygons:
        for k in poly.edge_keys:
            count[k] = count.get(k, 0) + 1
    dist = [1e9] * n
    heap = []
    for (a, b), c in count.items():
        if c == 1:
            if ignore and ignore(me.vertices[a].co) and ignore(me.vertices[b].co):
                continue                   # (an inner border: the robe's bodice over its skirt)
            for v in (a, b):
                if dist[v] > 0:
                    dist[v] = 0.0
                    heap.append((0.0, v))
    heapq.heapify(heap)
    while heap:
        d, v = heapq.heappop(heap)
        if d > dist[v]:
            continue
        for u, w in adj[v]:
            if d + w < dist[u]:
                dist[u] = d + w
                heapq.heappush(heap, (d + w, u))
    return dist


def occlusion(me, rays=14, reach=0.12):
    """Per vertex: how open it is (1 open, 0 shut in), rays out over the normal's hemisphere
    against the body (armpits, the inner arms, between the legs)."""
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(body, dg)
    rng_ = np.random.default_rng(5)
    dirs = rng_.normal(size=(rays, 3))
    dirs /= np.linalg.norm(dirs, axis=1)[:, None]
    out = []
    for v in me.vertices:
        nrm = v.normal
        hit = 0
        for d in dirs:
            d = Vector(d)
            if d.dot(nrm) < 0:
                d = -d
            if tree.ray_cast(v.co + nrm * 0.003, d, reach)[0] is not None:
                hit += 1
        out.append(1.0 - hit / rays)
    return out


def detail(ob, hair=False, ignore=None):
    """Vertex colour for the game's cloth shader: R the distance to the border (0..1 over 6 cm),
    G how open the spot is, B the height in the rest pose (m / 2: plate lames), A the angle round
    the torso (0.5 the front middle); hair also gets UV2 = (around the head, down from the crown)."""
    me = ob.data
    ed = edge_distance(me, ignore)
    ao = occlusion(me)
    # (A shell copied from the body brought the body's own colours, its mask: exported first as
    # COLOR_0, the only one Godot reads, these went to COLOR_1, unseen: the beards had no edge.)
    for old in list(me.color_attributes):
        me.color_attributes.remove(old)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    cy = float(J["Chest"].y)
    for i in range(len(me.vertices)):
        co = me.vertices[i].co
        # A: the angle round the torso, 0.5 in the front middle (robe's placket, scale rows).
        around = math.atan2(co.x, -(co.y - cy)) / (2 * math.pi) + 0.5
        ca.data[i].color = (min(ed[i] / 0.06, 1.0), ao[i], co.z / 2.0, around)    # B: height (m / 2)
    me.color_attributes.active_color = ca
    if hair:
        uv2 = me.uv_layers.new(name="UV2")
        for poly in me.polygons:
            for li in poly.loop_indices:
                p = np.array(me.vertices[me.loops[li].vertex_index].co) - HEAD_C
                th = math.atan2(p[0], p[1]) / (2 * math.pi) + 0.5
                ph = math.acos(max(-1.0, min(1.0, p[2] / (np.linalg.norm(p) + 1e-9)))) / math.pi
                uv2.data[li].uv = (th, ph)
        # The body's UVs stay first (TEXCOORD_0); the new layer had become the active one.
        me.uv_layers.active_index = 0
        me.uv_layers[0].active_render = True


def clumps(p, amp):
    """Hair locks: a bumpy offset round the head (periodic around it, no seam)."""
    q = p - HEAD_C
    th = math.atan2(q[0], q[1])
    ph = math.acos(max(-1.0, min(1.0, q[2] / (np.linalg.norm(q) + 1e-9))))
    return amp * (0.5 + 0.25 * math.sin(th * 9 + ph * 7) + 0.25 * math.sin(th * 14 - ph * 11 + 1.3))


def skirt_mesh(top_z, bottom_z, off, flare, n_around=56, follow=0.55, wt=(0.0, 1.0), ramp=None):
    """A skirt round both legs from top_z down to bottom_z: at each height the body's slice (no
    arms) as a radius per angle, never narrower than the ring above (it hangs over the gap
    between the legs instead of hugging each leg), off m out, flaring by `flare` m at the hem.
    Weighted to the hips, more to the nearer thigh further down (it swings with the stride); wt:
    the part of a longer skirt this is (bands), for the weights; ramp: m under its top where it
    follows the thighs all it will (else 40% of its length: down a robe's that was 34 cm, and in
    the run the thigh swinging forward came through its front under the hips, where it followed
    a fifth to a half of it). Returns an object with the body's vertex group names."""
    keep = np.array([DOM[i] not in ARMS | HANDS | UPPER_ARMS for i in range(len(V))])
    P = V[keep]
    cx = float(np.mean(P[np.abs(P[:, 2] - top_z) < 0.03][:, 0]))
    cy = float(np.mean(P[np.abs(P[:, 2] - top_z) < 0.03][:, 1]))
    zs = list(np.arange(top_z, bottom_z - 1e-6, -0.03)) + ([bottom_z] if (top_z - bottom_z) % 0.03 > 1e-3 else [])
    angs = np.linspace(0, 2 * math.pi, n_around, endpoint=False)
    prev = np.zeros(n_around)
    rings = []
    for k, z in enumerate(zs):
        sl = P[np.abs(P[:, 2] - z) < 0.016]
        d = sl[:, :2] - np.array((cx, cy))
        a = np.arctan2(d[:, 1], d[:, 0]) % (2 * math.pi)
        r = np.linalg.norm(d, axis=1)
        rad = np.zeros(n_around)
        for j, an in enumerate(angs):
            dd = np.abs(((a - an + math.pi) % (2 * math.pi)) - math.pi)
            m = dd < (2 * math.pi / n_around) * 1.5
            rad[j] = r[m].max() if m.any() else 0.0
        # Convex-ish: no notch between the legs; a little smoothing round the ring.
        for _ in range(3):
            rad = np.maximum(rad, (np.roll(rad, 1) + np.roll(rad, -1)) / 2)
        rad = np.maximum(rad, prev)
        prev = rad
        t = (top_z - z) / max(top_z - bottom_z, 1e-3)
        rings.append([(cx + math.cos(an) * (rr + off + flare * t * t), cy + math.sin(an) * (rr + off + flare * t * t), z)
                      for an, rr in zip(angs, rad)])
    me = bpy.data.meshes.new("skirt")
    verts = [v for ring in rings for v in ring]
    faces = []
    for k in range(len(rings) - 1):
        for j in range(n_around):
            a0 = k * n_around + j
            a1 = k * n_around + (j + 1) % n_around
            faces.append((a0, a1, a1 + n_around, a0 + n_around))
    me.from_pydata(verts, [], faces)
    uv = me.uv_layers.new(name="UVMap")
    circ = 2 * math.pi * 0.2
    for poly in me.polygons:
        poly.use_smooth = True
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            j, k = vi % n_around, vi // n_around
            uv.data[li].uv = (j / n_around * circ / 1.5, (top_z - zs[k]) / 1.5)
    # Faces outward (the ring order gives them; flip if they point in).
    me.update()
    if me.polygons[0].normal.dot(Vector((me.polygons[0].center.x - cx, me.polygons[0].center.y - cy, 0))) < 0:
        for poly in me.polygons:
            poly.flip()
    ob = bpy.data.objects.new("skirt", me)
    bpy.context.scene.collection.objects.link(ob)
    for vg in body.vertex_groups:
        ob.vertex_groups.new(name=vg.name)
    for vi, v in enumerate(me.vertices):
        k = vi // n_around
        t = (top_z - zs[k]) / max(top_z - bottom_z, 1e-3)
        t = wt[0] + (wt[1] - wt[0]) * t          # (a band of a longer skirt: weighted by its place in the whole)
        side = "Left" if v.co.x > 0 else "Right"
        mid = min(abs(v.co.x) / 0.08, 1.0)          # front and back middle: both thighs a little
        leg = follow * (min(1.0, (top_z - v.co.z) / ramp) if ramp else min(1.0, t * 2.5))   # (the thigh poked through high up when it only grew with t)
        ob.vertex_groups["Hips"].add([vi], 1.0 - leg, "REPLACE")
        ob.vertex_groups[side + "UpperLeg"].add([vi], leg * (0.5 + 0.5 * mid), "REPLACE")
        other = ("Right" if side == "Left" else "Left") + "UpperLeg"
        if mid < 1.0:
            ob.vertex_groups[other].add([vi], leg * 0.5 * (1 - mid), "REPLACE")
    return ob


def shell(name, pick, cuts, off, extra=None, smooth=None, skirt=None, follow=0.55, join=None, walls=False, ramp=None):
    """The body's faces that `pick` (by dominant bone), cut clean along `cuts` (planes), pushed
    out along the normals by off (+ extra(p) m), skinned like the body; skirt = (top_z,
    bottom_z, flare) adds a skirt round both legs (a tunic, a hauberk; follow and ramp: how it
    swings, skirt_mesh); walls: its open edges
    closed down into the body (a shell standing high off it, the mohawk's crest: seen from the
    side there was a gap under it). -> <name>.glb"""
    ob = body.copy()
    ob.data = body.data.copy()
    ob.name = name
    bpy.context.scene.collection.objects.link(ob)
    keep = np.array([pick(i) for i in range(len(V))])
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    gone = [f for f in bm.faces if not all(keep[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    for cut in cuts:
        if cut[0] == "face":
            # A face opening: what is in front of y0, between z_lo and z_hi and (optional) within
            # xw of the middle goes (planar edges).
            _, y0, z_hi, z_lo = cut[:4]
            xw = cut[4] if len(cut) > 4 else 0.12
            planes = [((0, y0, 0), (0, 1, 0)), ((0, 0, z_hi), (0, 0, 1)), ((0, 0, z_lo), (0, 0, 1))]
            if xw < 0.12:
                planes += [((xw, 0, 0), (1, 0, 0)), ((-xw, 0, 0), (1, 0, 0))]
            for co, no in planes:
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
            gone_v = [v for v in bm.verts if v.co.y < y0 - 1e-5 and z_lo + 1e-5 < v.co.z < z_hi - 1e-5 and abs(v.co.x) < xw - 1e-5]
            bmesh.ops.delete(bm, geom=gone_v, context="VERTS")
            continue
        co, no, near, rad, x_out, x_in = cut
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no)
        side = [v for v in bm.verts if (v.co - co).dot(no) > 1e-5 and (near is None or (v.co - near).length < rad) and x_out < abs(v.co.x) < x_in]
        bmesh.ops.delete(bm, geom=side, context="VERTS")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    skin = {v: (v.co.copy(), v.normal.copy()) for v in bm.verts}
    if smooth:
        sel, n = smooth
        dl = bm.verts.layers.deform.verify()
        names = {vg.index: vg.name for vg in ob.vertex_groups}
        vs = [v for v in bm.verts if not v.is_boundary and max(v[dl].items(), key=lambda kv: kv[1], default=(None, 0))[0] in {i for i, nm in names.items() if nm in sel}]
        for _ in range(n):
            bmesh.ops.smooth_vert(bm, verts=vs, factor=0.8, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    base = {v.index: (v.co.copy(), v.normal.copy()) for v in bm.verts}
    for v in bm.verts:
        o = off + (extra(np.array(v.co)) if extra else 0.0)
        v.co = v.co + v.normal * o
        if smooth:
            # Smoothed, it sinks in where the body bulges: the shoulder blades came through the
            # shirt. Never nearer than 4 mm to the skin.
            c0, n0 = skin[v]
            v.co += n0 * max(0.0, 0.004 - (v.co - c0).dot(n0))
        if v.co.z < 0.0:
            v.co.z = 0.0
    if walls:
        # Each open edge down to a little under the body's surface: a wall of hair round the
        # shell's foot (the new points skinned and mapped like the ones above them).
        dl = bm.verts.layers.deform.verify()
        uvl = bm.loops.layers.uv.active
        bnd = [e for e in bm.edges if e.is_boundary]
        low, uv_of = {}, {}
        for e in bnd:
            for v in e.verts:
                if v not in low:
                    co, n_ = base[v.index]
                    nv = bm.verts.new(co - n_ * 0.003)
                    for k, w in v[dl].items():
                        nv[dl][k] = w
                    low[v] = nv
                    if uvl is not None and v.link_loops:
                        uv_of[v] = v.link_loops[0][uvl].uv.copy()
        for e in bnd:
            a_, b_ = e.verts
            # (wound like the face beside it, so the wall faces out)
            lp = e.link_loops[0]
            if lp.vert is not a_:
                a_, b_ = b_, a_
            f = bm.faces.new((b_, a_, low[a_], low[b_]))
            if uvl is not None:
                for l in f.loops:
                    src = l.vert if l.vert in uv_of else next((k for k, nv in low.items() if nv is l.vert), None)
                    if src in uv_of:
                        l[uvl].uv = uv_of[src]
        bm.normal_update()
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.clear()
    m = bpy.data.materials.new(name)
    m.use_backface_culling = False
    ob.data.materials.append(m)
    for p in ob.data.polygons:
        p.material_index = 0
        p.use_smooth = True
    for md in ob.modifiers:
        if md.type == "ARMATURE":
            md.object = rig
    if skirt:
        sk = skirt_mesh(skirt[0], skirt[1], off + 0.008, skirt[2], follow=follow, ramp=ramp)
        sk.data.materials.append(ob.data.materials[0])
        bpy.ops.object.select_all(action="DESELECT")
        sk.select_set(True)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.join()
    if join:
        extra_ob = join()
        extra_ob.data.materials.append(ob.data.materials[0])
        bpy.ops.object.select_all(action="DESELECT")
        extra_ob.select_set(True)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.join()
    detail(ob, hair=(name.split("/")[-1].startswith(("hair", "beard"))), ignore=(lambda co: skirt[0] - 0.06 < co.z < skirt[0] + 0.02) if skirt else None)
    common.export_glb([rig, ob], OUT / f"{name}.glb", animations=False)
    print("SHELL", name, len(ob.data.vertices), "verts")
    return ob


UP = (0, 0, 1)
DOWN = (0, 0, -1)
shell("shirt", lambda i: DOM[i] in TORSO | ARMS | {"Neck", "Hips", "LeftUpperLeg", "RightUpperLeg"},
      [plane((0, 0, HEM), DOWN), plane((0, 0, NECK_Z), UP)] + cuffs(),
      0.011, lambda p: 0.012 * np.clip((WAIST - p[2]) / 0.25, 0, 1), smooth=CHEST_SMOOTH)      # looser over the hips
shell("trousers", lambda i: DOM[i] in LEGS | FEET or (DOM[i] == "Spine" and V[i][2] < WAIST + 0.03),
      [plane((0, 0, WAIST + 0.03), UP), plane((0, 0, ANKLE + 0.07), DOWN)],
      0.006, lambda p: 0.01 * np.clip((float(J["LeftLowerLeg"].z) - p[2]) / 0.4, 0, 1))


def hull(name, specs, inflate=0.007, holes=None):
    """hull_obj, exported as <name>.glb."""
    ob = hull_obj(name, specs, inflate, holes)
    detail(ob)
    common.export_glb([rig, ob], OUT / f"{name}.glb", animations=False)
    print("HULL", name, len(ob.data.vertices), "verts")


def hull_obj(name, specs, inflate=0.007, holes=None):
    """Convex hulls of body parts, one mesh: specs = [(sel(i), top_z, bottom_z or None, per_side
    [, (pick_top, pick_bottom)])] (the last: take the points from that height range, cut at top/bottom).
    Each hull is open where it is cut (faces at its top, and its bottom when given), a little
    inflated; boots (no toes showing, as a shell of the foot had), gauntlets, plate. Each vertex
    is weighted like the nearest vertex of the body. -> <name>.glb"""
    if callable(specs):
        specs = [(specs, inflate, None, True)]
    from mathutils.kdtree import KDTree
    kd = KDTree(len(V))
    for i, p in enumerate(V):
        kd.insert(Vector(tuple(p)), i)
    kd.balance()
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for spec in specs:
        sel, top_z, bot_z, per_side = spec[:4]
        pick_top, pick_bot = spec[4] if len(spec) > 4 else (top_z, bot_z)     # (points from another range than the cut)
        for sgn in ((1, -1) if per_side else (0,)):
            pts = [Vector(tuple(V[i])) for i in range(len(V)) if V[i][2] < pick_top + 0.01 and (pick_bot is None or V[i][2] > pick_bot - 0.01)
                   and (sgn == 0 or V[i][0] * sgn > 0.02) and sel(i)]
            if len(pts) < 4:
                continue
            part = bmesh.new()
            vs = [part.verts.new(p) for p in pts]
            bmesh.ops.convex_hull(part, input=vs)
            bmesh.ops.delete(part, geom=[v for v in part.verts if not v.link_faces], context="VERTS")
            for co, no in [((0, 0, top_z), (0, 0, 1))] + ([((0, 0, bot_z), (0, 0, -1))] if bot_z is not None else []):
                bmesh.ops.bisect_plane(part, geom=part.verts[:] + part.edges[:] + part.faces[:], plane_co=co, plane_no=no)
                bmesh.ops.delete(part, geom=[v for v in part.verts if (v.co - Vector(co)).dot(Vector(no)) > 1e-5], context="VERTS")
            bmesh.ops.delete(part, geom=[v for v in part.verts if not v.link_faces], context="VERTS")
            bmesh.ops.subdivide_edges(part, edges=[e for e in part.edges if e.calc_length() > 0.03], cuts=1, use_grid_fill=True)
            if holes:
                # Openings (a helmet's face): first finer faces, then those whose middle is in a hole.
                for _ in range(2):
                    bmesh.ops.subdivide_edges(part, edges=[e for e in part.edges if e.calc_length() > 0.012], cuts=1, use_grid_fill=True)
                bmesh.ops.delete(part, geom=[f for f in part.faces if holes(np.array(f.calc_center_median()))], context="FACES")
                bmesh.ops.delete(part, geom=[v for v in part.verts if not v.link_faces], context="VERTS")
            part.normal_update()
            for v in part.verts:
                v.co = v.co + v.normal * inflate
                v.co.z = max(v.co.z, 0.0)
            tmp = bpy.data.meshes.new("part")
            part.to_mesh(tmp)
            part.free()
            bm.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for vg in body.vertex_groups:
        ob.vertex_groups.new(name=vg.name)
    for v in me.vertices:
        _, i, _ = kd.find(v.co)
        for g in body.data.vertices[i].groups:
            ob.vertex_groups[g.group].add([v.index], g.weight, "REPLACE")
    huv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:                 # wrapped round (the patterns broke down without UVs)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            huv.data[li].uv = (math.atan2(co.y, co.x - (0.1 if co.x > 0.1 else (-0.1 if co.x < -0.1 else 0.0))) * 0.05, co.z / 1.5)
    m = bpy.data.materials.new(name)
    me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    md = ob.modifiers.new("Armature", "ARMATURE")
    md.object = rig
    ob.parent = rig
    return ob


# --- pieces built from scratch (helmets, boots): rigid or weighted like the nearest body vertex ---
def mesh_obj(name, verts, faces, uv=None, holes=None, rigid=None):
    """An object from verts/faces (holes: faces whose middle passes are left out), skinned
    rigidly to one bone (`rigid`) or like the nearest vertex of the body; uv(vertex) -> (u, v)."""
    bm = bmesh.new()
    bv = [bm.verts.new(v) for v in verts]
    for f in faces:
        try:
            bm.faces.new([bv[i] for i in f])
        except ValueError:
            pass
    bm.verts.index_update()
    uvl = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lo in f.loops:
            lo[uvl].uv = uv(lo.vert.co) if uv else (0.0, 0.0)
    if holes:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if holes(np.array(f.calc_center_median()))], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for vg in body.vertex_groups:
        ob.vertex_groups.new(name=vg.name)
    if rigid:
        ob.vertex_groups[rigid].add(list(range(len(me.vertices))), 1.0, "REPLACE")
    else:
        from mathutils.kdtree import KDTree
        kd = KDTree(len(V))
        for i, p in enumerate(V):
            kd.insert(Vector(tuple(p)), i)
        kd.balance()
        for v in me.vertices:
            _, i, _ = kd.find(v.co)
            for g in body.data.vertices[i].groups:
                ob.vertex_groups[g.group].add([v.index], g.weight, "REPLACE")
    me.materials.append(bpy.data.materials.new(name))
    for poly in me.polygons:
        poly.use_smooth = True
    md = ob.modifiers.new("Armature", "ARMATURE")
    md.object = rig
    ob.parent = rig
    return ob


def loft(rings, cap_top=False, cap_bottom=False):
    """Quads between rings (each a list of N points), optional fans closing the first/last ring.
    Faces turned outward (from the rings' middle line)."""
    n = len(rings[0])
    verts = [tuple(p) for ring in rings for p in ring]
    faces = []
    for k in range(len(rings) - 1):
        for j in range(n):
            a0 = k * n + j
            a1 = k * n + (j + 1) % n
            faces.append((a0, a1, a1 + n, a0 + n))
    mids = [np.mean(np.array(r), axis=0) for r in rings]
    def cap(k, top):
        c = len(verts)
        verts.append(tuple(mids[k]))
        for j in range(n):
            a0, a1 = k * n + j, k * n + (j + 1) % n
            faces.append((a1, a0, c) if top else (a0, a1, c))
    if cap_top:
        cap(len(rings) - 1, True)
    if cap_bottom:
        cap(0, False)
    # Outward: test the first side face against the ring's middle.
    a, b, c2 = (np.array(verts[i]) for i in faces[0][:3])
    nrm = np.cross(b - a, c2 - a)
    if np.dot(nrm, a - mids[0]) < 0:
        faces = [f[::-1] for f in faces]
    return verts, faces


def export_piece(name, ob, ignore=None):
    detail(ob, ignore=ignore)
    common.export_glb([rig, ob], OUT / f"{name}.glb", animations=False)
    print("PIECE", name, len(ob.data.vertices), "verts")


def hull2d(pts):
    """Convex hull of 2D points, counter-clockwise (monotone chain)."""
    pts = sorted(set(map(tuple, np.round(pts, 5))))
    if len(pts) < 3:
        return np.array(pts)
    def half(seq):
        out = []
        for p_ in seq:
            while len(out) >= 2 and ((out[-1][0] - out[-2][0]) * (p_[1] - out[-2][1]) - (out[-1][1] - out[-2][1]) * (p_[0] - out[-2][0])) <= 0:
                out.pop()
            out.append(p_)
        return out
    lo, up = half(pts), half(reversed(pts))
    return np.array(lo[:-1] + up[:-1])


def ray_radius(poly, c, d):
    """How far from c along d the polygon's edge is."""
    best = 0.0
    for k in range(len(poly)):
        p_, q = poly[k], poly[(k + 1) % len(poly)]
        e = q - p_
        den = d[0] * (-e[1]) - d[1] * (-e[0])
        if abs(den) < 1e-12:
            continue
        w = p_ - c
        t = (w[0] * (-e[1]) - w[1] * (-e[0])) / den
        u = (d[0] * w[1] - d[1] * w[0]) / den
        if t > 0 and -1e-6 <= u <= 1 + 1e-6:
            best = max(best, t)
    return best


def boot(name, top_z, off, sole=0.007, n=44, shaft=0.0):
    """Boots shaped from the foot: at each height the foot's (and leg's) outline there, its
    convex outline, off m out; a flat sole a little wider, closed underneath. The toe box follows
    the foot down to the toes, the heel rounds off. Weighted like the nearest body vertex."""
    verts, faces = [], []
    for sgn in (1, -1):
        idx = [i for i in range(len(V)) if V[i][0] * sgn > 0.02 and is_foot(i)]
        P = V[idx]
        levels = [0.0, 0.008, 0.02] + list(np.arange(0.035, top_z + 1e-6, 0.014))
        if levels[-1] < top_z - 1e-3:
            levels.append(top_z)
        rings, prev = [], None
        for z in levels:
            band = P[P[:, 2] < 0.018] if z < 0.01 else P[np.abs(P[:, 2] - z) < 0.011]
            if len(band) < 3:
                band = prev
            prev = band
            poly = hull2d(band[:, :2])
            c = poly.mean(axis=0)
            extra = sole if z < 0.025 else shaft * float(np.clip((z - ANKLE) / 0.05, 0, 1))      # (shaft: over the trousers)
            ring = []
            for j in range(n):
                a = 2 * math.pi * j / n
                d = np.array((math.cos(a), math.sin(a)))
                r = ray_radius(poly, c, d) + off + extra
                ring.append((c[0] + d[0] * r, c[1] + d[1] * r, z))
            rings.append(ring)
        # A little vertical smoothing (no steps between the heights).
        R = np.array(rings)
        for _ in range(2):
            R[2:-1] = (R[1:-2] + 2 * R[2:-1] + R[3:]) / 4
        v_, f_ = loft([list(map(tuple, r)) for r in R], cap_bottom=True)
        base = len(verts)
        verts += v_
        faces += [tuple(i + base for i in f) for f in f_]
    ob = mesh_obj(name, verts, faces, uv=lambda co: (math.atan2(co.y, co.x) * 0.05, co.z / 1.5))
    export_piece(name, ob)



def is_foot(i):
    return DOM[i] in FEET or DOM[i] in ("LeftLowerLeg", "RightLowerLeg")


boot("shoes", ANKLE + 0.07, 0.006)

# --- armour (gear/<type>_<slot>.glb): cloth, leather, mail, plate for chest, legs, hands, feet ---
# The women get only the townsfolk's pieces (env MH_GEAR_ONLY, e.g. "cloth_robe,cloth_head,belt":
# the desert's robes and head cloths); the rest is built but not written.
GEAR_ONLY = [g for g in __import__("os").environ.get("MH_GEAR_ONLY", "").split(",") if g]
if GEAR_ONLY:
    _export = common.export_glb

    def _only(objs, path, **kw):
        if Path(path).parent.name != "gear" or Path(path).stem in GEAR_ONLY:
            _export(objs, path, **kw)
    common.export_glb = _only
if SEX == "male" or GEAR_ONLY:            # armour for the male heroes only (no female heroes for now)
    (OUT / "gear").mkdir(exist_ok=True)
    KNEE = float(J["LeftLowerLeg"].z)
    WRIST_Z = float(np.mean([J["LeftHand"].z, J["RightHand"].z]))
    UPPER_ARMS = {"LeftUpperArm", "RightUpperArm"}
    FORE = {"LeftLowerArm", "RightLowerArm"}
    HANDS = {"LeftHand", "RightHand"}


    def elbows(back=0.02):
        """Sleeves ending just below the elbow."""
        out = []
        for s_ in ("Left", "Right"):
            el, wr = np.array(J[s_ + "LowerArm"]), np.array(J[s_ + "Hand"])
            ax = (wr - el) / np.linalg.norm(wr - el)
            out.append(plane(el + ax * back, ax, el, 0.14))
        return out


    def near_wrist(i, r=0.07):
        return min(np.linalg.norm(V[i] - np.array(J[s_ + "Hand"])) for s_ in ("Left", "Right")) < r


    def gloves_cut(up=0.06):
        """Gloves end a little up the forearm: the arm side of a plane there goes."""
        out = []
        for s_ in ("Left", "Right"):
            el, wr = np.array(J[s_ + "LowerArm"]), np.array(J[s_ + "Hand"])
            ax = (wr - el) / np.linalg.norm(wr - el)
            out.append(plane(wr - ax * up, -ax, wr, 0.25))
        return out


    def loose(amount, below):
        """More room further down (a hem flaring out)."""
        return lambda p: amount * np.clip((below - p[2]) / 0.3, 0, 1)

    def plus(*fs):
        return lambda p: sum(f(p) for f in fs)

    def taper(amount, below):
        """Less room at the sides further down (the hips: a straight flare looked square)."""
        return lambda p: -amount * np.clip((below + 0.04 - p[2]) / 0.14, 0, 1) * np.clip((abs(p[0]) - 0.06) / 0.07, 0, 1)


    TORSO_ONLY = {"Spine", "Chest", "UpperChest", "Hips"}
    G = "gear/"
    # Cloth: the shirt, trousers and shoes above (copied as cloth_* in the game); a long tunic here.
    # Leather: a jerkin with elbow sleeves over the hips, trousers, gloves, calf boots.
    shell(G + "leather_chest", lambda i: DOM[i] in TORSO | {"Neck", "Hips", "LeftUpperLeg", "RightUpperLeg"},
          [plane((0, 0, HEM), DOWN), plane((0, 0, NECK_Z - 0.01), UP)] + elbows(), 0.016, loose(0.012, WAIST), smooth=CHEST_SMOOTH)
    shell(G + "leather_legs", lambda i: DOM[i] in LEGS | FEET or (DOM[i] == "Spine" and V[i][2] < WAIST + 0.03),
          [plane((0, 0, WAIST + 0.02), UP), plane((0, 0, ANKLE + 0.07), DOWN)], 0.008,
          lambda p: -0.0075 * np.clip((ANKLE + 0.19 - p[2]) / 0.12, 0, 1))     # (tucked in at the ankle: they came out over the sabatons)
    shell(G + "leather_hands", lambda i: DOM[i] in HANDS or (DOM[i] in FORE and near_wrist(i, 0.1)), gloves_cut(0.07), 0.004)
    # Cloth handwraps: a thin layer over the hands and wrists (the wrapped strips are the shader's).
    shell(G + "cloth_hands", lambda i: DOM[i] in HANDS or (DOM[i] in FORE and near_wrist(i, 0.12)), gloves_cut(0.09), 0.0025)
    boot(G + "leather_feet", ANKLE + 0.24, 0.008, shaft=0.018)
    # A leather coat with full sleeves to the wrists (the brigandine: studs on it are the shader's).
    shell(G + "leather_coat", lambda i: DOM[i] in TORSO | ARMS | {"Neck", "Hips", "LeftUpperLeg", "RightUpperLeg"},
          [plane((0, 0, HEM), DOWN), plane((0, 0, NECK_Z - 0.01), UP)] + cuffs(), 0.017, loose(0.014, WAIST), smooth=CHEST_SMOOTH)
    # Mail: a hauberk to mid-thigh with full sleeves, chausses, mittens, boots.
    shell(G + "mail_chest", lambda i: DOM[i] in TORSO | ARMS | {"Neck", "Hips", "LeftUpperLeg", "RightUpperLeg"},
          [plane((0, 0, HEM - 0.01), DOWN), plane((0, 0, NECK_Z + 0.02), UP)] + cuffs(0.02), 0.02, plus(loose(0.015, WAIST), taper(0.012, WAIST)), smooth=CHEST_SMOOTH)
    # Scale armour over the mail shirt's torso (the arms stay mail): rows of scales (the shader's,
    # from the height and the angle round the torso).
    scales = shell(G + "scale_chest", lambda i: DOM[i] in {"Spine", "Chest", "UpperChest", "Hips", "LeftShoulder", "RightShoulder", "Neck"},
          [plane((0, 0, HEM - 0.02), DOWN), plane((0, 0, NECK_Z - 0.01), UP)], 0.042, plus(loose(0.022, WAIST), taper(0.026, WAIST)),
          smooth=({"Chest", "UpperChest", "Spine", "LeftShoulder", "RightShoulder"}, 6))     # (over the mail: smoothed, it shrank inside)
    shell(G + "mail_legs", lambda i: DOM[i] in LEGS | FEET or (DOM[i] == "Spine" and V[i][2] < WAIST + 0.03),
          [plane((0, 0, WAIST + 0.02), UP), plane((0, 0, ANKLE + 0.05), DOWN)], 0.011)
    shell(G + "mail_hands", lambda i: DOM[i] in HANDS or (DOM[i] in FORE and near_wrist(i, 0.12)), gloves_cut(0.09), 0.006)
    boot(G + "mail_feet", ANKLE + 0.2, 0.009, shaft=0.02)
    # Plate: a cuirass smoothed of the body's anatomy, pauldrons, arm plates (over the mail
    # sleeves, worn with it), leg plates, gauntlets, sabatons.
    SHO = [np.array(J["LeftUpperArm"]), np.array(J["RightUpperArm"])]
    ELB_Z = float(np.mean([J["LeftLowerArm"].z, J["RightLowerArm"].z]))
    SHO_Z = float(np.mean([s_[2] for s_ in SHO]))
    # The cuirass (after the title paintings): the torso's own shape, smoothed of its anatomy,
    # rounded over the chest and in at the waist, a ridge down the middle of the front. (A
    # convex hull of the torso was a box: as wide as the chest all the way down.)
    def ridge(amount):
        return lambda p: amount * max(0.0, 1 - abs(p[0]) / 0.045) ** 2 * (p[1] < EYE_Y + 0.12) \
            * np.clip((p[2] - WAIST - 0.035) / 0.08, 0, 1) * np.clip((NECK_Z - 0.06 - p[2]) / 0.08, 0, 1)
    def trim(amount):
        """In above the waist (the lower ribs and belly): the cuirass close there."""
        return lambda p: -amount * max(0.0, 1 - abs(p[2] - WAIST - 0.08) / 0.11)

    def breastplate(off):
        """The cuirass lofted from the torso's slices: at each height the convex outline of the
        torso (no arms), its radius per angle smoothed up and down (no chest muscles: smoothing
        the body's surface left them showing), never closer than 1.2 cm to the body (the mail
        stays under it), off m out, with the ridge, the trim above the waist, the taper over the
        hips."""
        T = V[[i for i in range(len(V)) if DOM[i] in TORSO_ONLY]]
        zs_ = np.arange(HEM - 0.02, NECK_Z - 0.03 + 1e-6, 0.01)
        na = 72
        angs = np.linspace(0, 2 * math.pi, na, endpoint=False)
        cy_ = float(T[np.abs(T[:, 2] - WAIST) < 0.02][:, 1].mean())
        raw = np.zeros((len(zs_), na))
        for k, z in enumerate(zs_):
            sl = T[np.abs(T[:, 2] - z) < 0.008]
            poly = hull2d(sl[:, :2])
            for j, an in enumerate(angs):
                raw[k, j] = ray_radius(poly, np.array((0.0, cy_)), np.array((math.cos(an), math.sin(an))))
        R = raw.copy()
        for _ in range(6):                    # up and down, and a little round
            R[1:-1] = (R[:-2] + 2 * R[1:-1] + R[2:]) / 4
            R = (np.roll(R, 1, axis=1) + 2 * R + np.roll(R, -1, axis=1)) / 4
        R = np.maximum(R, raw + 0.012)
        ex = plus(loose(0.012, WAIST), taper(0.012, WAIST), ridge(0.014), trim(0.012))
        rings = []
        for k, z in enumerate(zs_):
            ring_ = []
            for j, an in enumerate(angs):
                d = np.array((math.cos(an), math.sin(an)))
                p0 = np.array((d[0] * R[k, j], cy_ + d[1] * R[k, j], z))
                r = R[k, j] + off + ex(p0)
                ring_.append((d[0] * r, cy_ + d[1] * r, z))
            rings.append(ring_)
        v_, f_ = loft(rings)
        return mesh_obj(G + "plate_chest", v_, f_, lambda co: (math.atan2(co.y - cy_, co.x) * 0.06, co.z / 1.5))

    cuirass = breastplate(0.03)
    export_piece(G + "plate_chest", cuirass)
    hull(G + "plate_shoulders", [(lambda i: min(np.linalg.norm(V[i] - s_) for s_ in SHO) < 0.12, SHO_Z + 0.2, SHO_Z - 0.07, True)], 0.03)
    hull(G + "plate_arms", [(lambda i: DOM[i] in UPPER_ARMS, SHO_Z - 0.06, ELB_Z + 0.03, True),
                            (lambda i: DOM[i] in FORE and not near_wrist(i, 0.03), ELB_Z - 0.02, WRIST_Z + 0.04, True)], 0.032)   # (over the mail sleeves)
    # Legs: greaves from the ankle up over the knee, a rounded knee cop on each (the thighs show
    # the mail chausses under them); a skirt of plate bands from under the cuirass to mid-thigh.
    # (Plates the whole length, banded, looked like a starship's rings.)
    def knee_cops():
        """A cop on each knee: an open dome (its rim the shader's rolled edge) over the greave."""
        v_, f_ = [], []
        na, nt = 20, 12
        for sg in (1, -1):
            band = V[[i for i in range(len(V)) if DOM[i] in LEGS and V[i][0] * sg > 0.02 and abs(V[i][2] - KNEE) < 0.02]]
            cx_, fy = float(band[:, 0].mean()), float(band[:, 1].min())
            o = len(v_)
            for t in np.linspace(-1.0, 1.0, nt):
                k = math.sqrt(max(0.0, 1 - t * t)) ** 0.8
                for a in np.linspace(math.pi - 0.35, 2 * math.pi + 0.35, na):       # the front, round to the sides
                    v_.append((cx_ + 0.068 * k * math.cos(a), fy + 0.03 + 0.05 * k * math.sin(a), KNEE + 0.015 + 0.07 * t))
            for i in range(nt - 1):
                for j in range(na - 1):
                    a0 = o + i * na + j
                    f_.append((a0, a0 + 1, a0 + na + 1, a0 + na))
        ob_ = mesh_obj("cops", v_, f_, lambda co: (co.x * 3, co.z * 3))
        me_ = ob_.data
        me_.update()
        mid_poly = me_.polygons[(nt // 2) * (na - 1) + na // 2]     # (the dome's front middle: the rows at its tips collapse to a point)
        if mid_poly.normal.y > 0:                     # (outward: toward the front, -y)
            for poly in me_.polygons:
                poly.flip()
        return ob_

    greaves = hull_obj(G + "plate_legs", [(lambda i: DOM[i] in {"LeftLowerLeg", "RightLowerLeg"} or (DOM[i] in {"LeftUpperLeg", "RightUpperLeg"} and V[i][2] < KNEE + 0.12),
                                           KNEE + 0.1, ANKLE + 0.07, True)], 0.022)
    cops = knee_cops()
    cops.data.materials.clear()
    cops.data.materials.append(greaves.data.materials[0])
    bpy.ops.object.select_all(action="DESELECT")
    cops.select_set(True)
    greaves.select_set(True)
    bpy.context.view_layer.objects.active = greaves
    bpy.ops.object.join()
    export_piece(G + "plate_legs", greaves)
    # The skirt: four overlapping steel bands (lames), each flaring a little and hanging over
    # the top of the one below (one surface with grooves drawn on: the sun seemed to shine
    # through the grooves).
    top_, bot_ = HEM + 0.03, HEM - 0.17
    nb = 4
    bh = (top_ - bot_) / nb
    bands = []
    for b_ in range(nb):
        z0 = top_ - b_ * bh + (0.012 if b_ else 0.0)            # (each tucked up under the one above)
        z1 = top_ - (b_ + 1) * bh
        bands.append(skirt_mesh(z0, z1, 0.034 + 0.011 * b_, 0.022, follow=0.85,
                                wt=((top_ - z0) / (top_ - bot_), (top_ - z1) / (top_ - bot_))))
    bpy.ops.object.select_all(action="DESELECT")
    for o_ in bands:
        o_.select_set(True)
    bpy.context.view_layer.objects.active = bands[0]
    bpy.ops.object.join()
    skirt_ob = bands[0]
    skirt_ob.data.materials.append(bpy.data.materials.new("plate_skirt"))
    md = skirt_ob.modifiers.new("Armature", "ARMATURE")
    md.object = rig
    skirt_ob.parent = rig
    export_piece(G + "plate_skirt", skirt_ob)
    # Without the skirt (plate_legs' other cut, the legs' "cuisses" style): a plate round each
    # thigh from over the knee cop up to the hip, one piece (no bands), the mail showing only at
    # the crotch between them.
    hull(G + "plate_thighs", [(lambda i: DOM[i] in {"LeftUpperLeg", "RightUpperLeg"}, HEM - 0.03, KNEE + 0.07, True)], 0.021)
    def gauntlet_cuff():
        return hull_obj("cuff", [(lambda i: DOM[i] in FORE and near_wrist(i, 0.16), WRIST_Z + 0.1, WRIST_Z - 0.01, True)], 0.024)

    shell(G + "plate_hands", lambda i: DOM[i] in HANDS or (DOM[i] in FORE and near_wrist(i, 0.1)), gloves_cut(0.05), 0.008,
          join=gauntlet_cuff)       # (the fingers, a flared cuff)
    boot(G + "plate_feet", ANKLE + 0.17, 0.016, sole=0.004)
    # Cloth: a shirt to the hips (the townsfolk's shirt is the same); a robe to the ankles.
    shell(G + "cloth_chest", lambda i: DOM[i] in TORSO | ARMS | {"Neck", "Hips", "LeftUpperLeg", "RightUpperLeg"},
          [plane((0, 0, HEM), DOWN), plane((0, 0, NECK_Z), UP)] + cuffs(), 0.012, loose(0.012, WAIST), smooth=CHEST_SMOOTH)
    def collar(z0, height, off, flare, n=48):
        """A standing collar round the neck from z0 up by `height`: the neck's outline there,
        off m out, flaring by `flare` at the top. Weighted like the nearest body vertex."""
        sel = V[[i for i in range(len(V)) if DOM[i] in {"Neck", "UpperChest", "LeftShoulder", "RightShoulder"}]]
        rings = []
        for k, z in enumerate(np.linspace(z0, z0 + height, 6)):
            band = sel[np.abs(sel[:, 2] - min(z, NECK_Z + 0.01)) < 0.012]
            poly = hull2d(band[:, :2])
            c = poly.mean(axis=0)
            t = k / 5
            ring_ = []
            for j in range(n):
                a = 2 * math.pi * j / n
                d = np.array((math.cos(a), math.sin(a)))
                r = ray_radius(poly, c, d) + off + flare * t
                ring_.append((c[0] + d[0] * r, c[1] + d[1] * r, z))
            rings.append(ring_)
        v_, f_ = loft(rings)
        return mesh_obj("collar", v_, f_, uv=lambda co: (math.atan2(co.y, co.x) * 0.05, co.z / 1.5))

    # The robe: a standing collar; the placket down the front and the trims are the shader's
    # (front_seam), from the angle round the torso.
    shell(G + "cloth_robe", lambda i: DOM[i] in TORSO | ARMS | {"Neck", "Hips", "LeftUpperLeg", "RightUpperLeg"},
          [plane((0, 0, HEM + 0.02), DOWN), plane((0, 0, NECK_Z), UP)] + cuffs(), 0.014, loose(0.02, WAIST),
          skirt=(HEM + 0.05, ANKLE + 0.03, 0.17), follow=0.8, smooth=CHEST_SMOOTH,         # (the hem keeps up with the stride)
          ramp=0.16,                     # (with the thighs all it will 10 cm under the hip joints)
          join=lambda: collar(NECK_Z - 0.025, 0.05, 0.018, 0.012))


    def belt(name, z0, z1, inflate):
        """A belt: the hull of the waist between z0 and z1, open top and bottom."""
        hull(name, [(lambda i: DOM[i] in {"Hips", "Spine"}, z1, z0, False)], inflate)


    belt(G + "belt", WAIST - 0.035, WAIST + 0.01, 0.026)
    belt(G + "sash", WAIST - 0.075, WAIST + 0.03, 0.03)          # a wide cloth sash (a robe's)
    def belt_from(piece, name, push=0.009):
        """A belt cut from a chest piece itself at the waist, a little further out (a hull round
        the waist poked in and out of the cuirass and the scales)."""
        bo = piece.copy()
        bo.data = piece.data.copy()
        bo.name = name
        bpy.context.scene.collection.objects.link(bo)
        bm_ = bmesh.new()
        bm_.from_mesh(bo.data)
        for co, no in (((0, 0, WAIST + 0.01), (0, 0, 1)), ((0, 0, WAIST - 0.035), (0, 0, -1))):
            bmesh.ops.bisect_plane(bm_, geom=bm_.verts[:] + bm_.edges[:] + bm_.faces[:], plane_co=co, plane_no=no)
            bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if (v.co - Vector(co)).dot(Vector(no)) > 1e-5], context="VERTS")
        bm_.normal_update()
        for v in bm_.verts:
            v.co += v.normal * push
        bm_.to_mesh(bo.data)
        bm_.free()
        export_piece(name, bo)

    belt_from(cuirass, G + "belt_plate")
    belt_from(scales, G + "belt_outer")

    # --- headgear (gear/<type>_head.glb, cloth_cap.glb): hood, mask, coif, helmet, a jelly bag cap.
    HEADISH = {"Head", "Neck"}
    face_c = np.array((0.0, EYE_Y, EYE_Z - 0.03))
    CHIN_Z = float(min(V[i][2] for i in range(len(V)) if DOM[i] == "Head" and V[i][1] < EYE_Y + 0.03 and abs(V[i][0]) < 0.03))
    TOP_Z = float(V[:, 2].max())

    def face_open(depth=0.045, r=0.13):
        """The face opening: everything in front of a plane depth m behind the eyes goes, near the face."""
        return [plane((0.0, EYE_Y + depth, 0.0), (0, -1, 0), face_c, r)]

    def mantle(i, drop):
        """Head, neck, and the shoulders down to NECK_Z - drop (a hood's or coif's collar)."""
        return (DOM[i] in HEADISH or (DOM[i] in {"UpperChest", "Chest", "LeftShoulder", "RightShoulder", "Spine"}
                and V[i][2] > NECK_Z - drop)) and i not in EYE_SET

    def volume(top, back):
        """More room up top and at the back of the head."""
        return lambda p: top * np.clip((p[2] - EYE_Z) / (TOP_Z - EYE_Z), 0, 1) ** 1.5 \
            + back * np.clip((p[1] - EYE_Y - 0.08) / 0.1, 0, 1) * (p[2] > CHIN_Z)

    # Cloth hood: roomy, a peak at the crown, an oval face opening, a short mantle.
    def brim(amount):
        """The front edge stands forward (the hood's and coif's rim round the face)."""
        return lambda p: amount * np.clip((EYE_Y + 0.06 - p[1]) / 0.05, 0, 1) * (p[2] > CHIN_Z - 0.02)


    # (The opening: in front of the cheeks, from the brow down past the chin; the forehead and the
    # sides of the face stay covered.)
    shell(G + "cloth_head", lambda i: mantle(i, 0.13), [("face", EYE_Y + 0.03, EYE_Z + 0.03, CHIN_Z + 0.008, 0.058), plane((0, 0, NECK_Z - 0.13), DOWN)],
          0.014, plus(volume(0.018, 0.015), brim(0.015), lambda p: 0.03 * np.clip((NECK_Z + 0.055 - p[2]) / 0.025, 0, 1)))
    # (Close round the head: 2.2 cm off and more room at the crown, it stood round it like a
    # balloon. Round the neck it stands 4.4 cm out, over a robe's standing collar: that reaches
    # 2.5 cm over NECK_Z, above the chin, and 3 cm out at its top.)
    # Leather mask: a close leather hood over head, face and neck in one piece (a balaclava): the
    # hull of the head and neck without the ears (hidden under headgear), so it lies smooth over the
    # skull and jaw, the nose and lips not showing through, a slit for the eyes. (It was a shell of
    # the head with a separate panel over the face: the panel stood off like a box, the ears made
    # lumps and the brow a ridge.)
    def leather_mask():
        # (The ears' roots in it, up to 8 mm off the skull, its 9 mm cover the rest: without them they
        # poked through at its sides, with all that the game leaves drawn it stuck out at the temples.)
        ear_out = {i_ for i_ in FLAGS["ears"] if _kd.find(Vector(tuple(V[i_])))[2] > 0.008}
        head = lambda i: DOM[i] == "Head" and i not in EYE_SET and i not in ear_out
        neck = lambda i: DOM[i] in HEADISH and abs(V[i][0]) < 0.062 and i not in ear_out
        ob = hull_obj(G + "leather_head", [(head, TOP_Z + 0.05, CHIN_Z - 0.03, False),
                                           (neck, CHIN_Z + 0.01, NECK_Z - 0.045, False)], 0.009)
        bm_ = bmesh.new()
        bm_.from_mesh(ob.data)
        z0, z1, xw, y0 = EYE_Z - 0.013, EYE_Z + 0.017, 0.066, EYE_Y + 0.03
        for co, no in (((0, 0, z0), (0, 0, 1)), ((0, 0, z1), (0, 0, 1)), ((xw, 0, 0), (1, 0, 0)), ((-xw, 0, 0), (1, 0, 0))):
            bmesh.ops.bisect_plane(bm_, geom=bm_.verts[:] + bm_.edges[:] + bm_.faces[:], plane_co=co, plane_no=no)
        bmesh.ops.delete(bm_, geom=[f for f in bm_.faces if (lambda c: c.y < y0 and z0 < c.z < z1 and abs(c.x) < xw)(f.calc_center_median())], context="FACES")
        bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if not v.link_faces], context="VERTS")
        bm_.to_mesh(ob.data)
        bm_.free()
        detail(ob)
        common.export_glb([rig, ob], OUT / f"{G}leather_head.glb", animations=False)

    leather_mask()
    # Mail coif: close round the head, the face open, a collar of mail onto the shoulders.
    shell(G + "mail_head", lambda i: mantle(i, 0.11), [("face", EYE_Y + 0.025, EYE_Z + 0.025, CHIN_Z - 0.02), plane((0, 0, NECK_Z - 0.11), DOWN)],
          0.013, plus(volume(0.016, 0.006), brim(0.012)))
    # Plate helmets, built round the head (its hull was a plain dome): a flat-topped great helm
    # (eye slits, breathing holes), a barbute (a T in front), a kettle hat (a brim all round), a
    # conical helm with a nasal, a visored helm with a point, a winged helm (further down). Rigid on the head bone.
    HD = V[[i for i in range(len(V)) if DOM[i] == "Head"]]
    CR = HD[HD[:, 2] > EYE_Z + 0.02]                        # the skull above the brows
    HCY = float((CR[:, 1].min() + CR[:, 1].max()) / 2)
    HRX = float(np.abs(CR[:, 0]).max())
    HRF = float(HCY - CR[:, 1].min())
    HRB = float(CR[:, 1].max() - HCY)
    FACE_F = float(HCY - HD[:, 1].min())                     # to the nose's tip

    def ring(z, rx, rf, rb, ex=2.0, n=128, dip=0.0, cy=None):
        """A ring round the head; dip: how far it sinks towards the back (a rim down to the nape)."""
        out = []
        for j in range(n):
            a = 2 * math.pi * j / n
            c, s_ = math.cos(a), math.sin(a)
            x = rx * math.copysign(abs(c) ** (2 / ex), c)
            y = (rf if s_ < 0 else rb) * math.copysign(abs(s_) ** (2 / ex), s_)
            out.append((x, (HCY if cy is None else cy) + y, z - dip * (0.5 + 0.5 * s_) ** 1.5))
        return out

    def helm_uv(co):
        return (math.atan2(co.y - HCY, co.x) * 0.06, co.z / 1.5)

    def front(c, depth=0.5):
        return c[1] < HCY - FACE_F * depth + 0.01

    # The closed helms sit close round the head: at every height its own outline (the convex hull,
    # ears and nose in it, the neck too, with room to turn) SNUG out, evened out up and down and
    # round. (As straight barrels, wide enough for the nose all round, they stood far off the temples
    # and the jaw.)
    SNUG = 0.007
    ZC = TOP_Z - 0.075                                      # from here the skull's dome
    ANGS = [2 * math.pi * j / 128 for j in range(128)]

    def snug_rings(z_lo, least=0.0, z_hi=None, out=0.0):
        """Rings from z_lo up to z_hi (ZC); least: nowhere narrower than this share of the widest
        ring (a helm that keeps straighter sides); out: m further out."""
        gc = np.array((0.0, HCY - (FACE_F - HRB) / 2))
        zs_ = np.arange(z_lo, z_hi or ZC, 0.005)
        NK = V[[i for i in range(len(V)) if DOM[i] in HEADISH]]
        prof = []
        for z in zs_:
            sl = HD[np.abs(HD[:, 2] - max(z, CHIN_Z + 0.012)) < 0.009]
            nk = (NK[np.abs(NK[:, 2] - z) < 0.009][:, :2] - gc) * 1.05 + gc
            poly = hull2d(np.vstack([sl[:, :2], nk]))
            prof.append([ray_radius(poly, gc, np.array((math.cos(t_), math.sin(t_)))) for t_ in ANGS])
        prof = np.array(prof)
        prof = np.maximum(prof, prof[:, [(64 - j) % 128 for j in range(128)]])      # (the same left and right)
        wide = np.array([prof[max(0, i - 2):i + 3].max(axis=0) for i in range(len(prof))])
        wide = np.maximum(wide, wide.max(axis=0) * least)
        for _ in range(14):
            pad = np.vstack([wide[:1], wide, wide[-1:]])
            wide = np.maximum((pad[:-2] + 2 * wide + pad[2:]) / 4, prof)
            wide = np.maximum((np.roll(wide, 1, 1) + 2 * wide + np.roll(wide, -1, 1)) / 4, prof)
        print("SNUG side/front/back cm", [tuple(round((float(w_[j]) + SNUG + out) * 100, 1) for j in (0, 96, 32)) for w_ in wide[::6]])
        return [[(math.cos(t_) * (r_ + SNUG + out), gc[1] + math.sin(t_) * (r_ + SNUG + out), z) for t_, r_ in zip(ANGS, w_)]
                for z, w_ in zip(zs_, wide)]

    def dome(last, top, shape=lambda t: (max(0.03, math.cos(t * math.pi / 2) ** 0.82), math.sin(t * math.pi / 2)), n=18):
        """Rings closing in over the skull from the ring `last` to the height `top`; shape(t): the
        share of the ring's width and of the height left."""
        cy_, z_ = HCY - (FACE_F - HRB) / 2, last[0][2]
        return [[(x * shape(t)[0], cy_ + (y - cy_) * shape(t)[0], z_ + (top - z_) * shape(t)[1]) for x, y, _z in last]
                for t in np.linspace(0, 1, n)[1:]]

    # Great helm: rather straight sides from below the chin to a flat top.
    # (rx, rf, rb: the old barrel's, round, centred a little forward so it cleared the nose; the kettle
    # hat and the class hats go by them.)
    z0, zt = CHIN_Z - 0.03, TOP_Z + 0.018
    GCY = HCY - (FACE_F - HRB) / 2
    R = (FACE_F + HRB) / 2 + 0.014
    rx = max(HRX + 0.018, R * 0.86)                         # (+3 cm and R * 0.94: a bucket over the head)
    rf = rb = R
    rings = snug_rings(z0, 0.86, TOP_Z - 0.03)
    # (Its flat top: closing in a little, wide enough for the crown under its edge.)
    rings += dome(rings[-1], TOP_Z + 0.012, lambda t: (1 - 0.1 * t ** 2 - 0.12 * max(0.0, t - 0.8) / 0.2, t), 9)

    def great_holes(c):
        if not front(c):
            return False
        if abs(c[2] - EYE_Z - 0.004) < 0.0065 and 0.008 < abs(c[0]) < 0.068:
            return True                                    # the eye slits
        if 0.018 < c[0] < 0.062 and CHIN_Z < c[2] < EYE_Z - 0.035:
            # Breathing holes: counted in whole faces (snug_rings: 128 round, 5 mm high), in even rows.
            row = int((c[2] - z0) / 0.005)
            col = int(math.atan2(c[0], GCY - c[1]) / (2 * math.pi / 128))
            return row % 4 < 2 and col % 3 == 0
        return False

    v_, f_ = loft(rings, cap_top=True)
    export_piece(G + "plate_head", mesh_obj(G + "plate_head", v_, f_, helm_uv, great_holes, rigid="Head"))

    # Barbute: narrower at the jaw, the top rounded over, a T-shaped opening.
    rings = snug_rings(z0, 0.8)
    rings += dome(rings[-1], TOP_Z + SNUG + 0.004)

    def barbute_holes(c):
        if not front(c):
            return False
        return (abs(c[0]) < 0.022 and z0 - 0.01 < c[2] < EYE_Z) or (abs(c[2] - EYE_Z - 0.002) < 0.016 and abs(c[0]) < 0.06)

    v_, f_ = loft(rings, cap_top=True)
    export_piece(G + "plate_head_barbute", mesh_obj(G + "plate_head_barbute", v_, f_, helm_uv, barbute_holes, rigid="Head"))

    # Kettle hat: a low crown with a flattened top on a wide brim that dips at its edge.
    zb = EYE_Z + 0.026
    DIP = 0.07                                              # the crown reaches down the back of the head
    rx2, rf2, rb2 = HRX + 0.02, HRF + 0.024, HRB + 0.022
    rings = [ring(zb - 0.028, rx2 + 0.085, rf2 + 0.085, rb2 + 0.085, dip=DIP), ring(zb - 0.012, rx2 + 0.055, rf2 + 0.055, rb2 + 0.055, dip=DIP),
             ring(zb, rx2 + 0.004, rf2 + 0.004, rb2 + 0.004, dip=DIP)]
    H = zt + 0.0 - zb
    for t in np.linspace(0.05, 1.0, 22):
        k = (1 - t ** 4) ** 0.25 if t < 1 else 0.0
        rings.append(ring(zb + t * H, rx2 * max(k, 0.02), rf2 * max(k, 0.02), rb2 * max(k, 0.02), dip=DIP * (1 - t)))
    v_, f_ = loft(rings, cap_top=True)
    export_piece(G + "plate_head_kettle", mesh_obj(G + "plate_head_kettle", v_, f_, helm_uv, rigid="Head"))

    # Conical helm with a nasal: a cone from the brow to a point, a bar down over the nose.
    zc = EYE_Z + 0.03
    rings = []
    for t in np.linspace(0.0, 1.0, 44):
        k = max((1 - t) ** 0.55, 0.02)          # (fuller: with ** 0.8 the skull came through near the top)
        rings.append(ring(zc + t * (TOP_Z + 0.065 - zc), (HRX + 0.02) * k, (HRF + 0.022) * k, (HRB + 0.02) * k,
                          dip=0.075 * max(0.0, 1 - t / 0.45)))       # (the dip spread out: it folded over; the point lower)
    v_, f_ = loft(rings, cap_top=True)
    # The nasal: a solid bar riveted to the rim's front, straight down and standing clear of the
    # nose (it followed the nose's surface: it looked stuck on the nose, not part of the helm).
    def nose_y(z):
        band = HD[(np.abs(HD[:, 2] - z) < 0.006) & (np.abs(HD[:, 0]) < 0.015)]
        return float(band[:, 1].min()) if len(band) else HCY - FACE_F
    z_top, z_bot = zc + 0.016, EYE_Z - 0.05
    y_top = HCY - (HRF + 0.022) + 0.003                           # (just inside the rim's front)
    y_bot = min(nose_y(z) for z in np.arange(z_bot, zc, 0.004)) - 0.014
    rows = []
    for z in np.linspace(z_top, z_bot, 14):
        t = (z_top - z) / (z_top - z_bot)
        yf = min(y_top + (y_bot - y_top) * t, nose_y(z) - 0.012)
        w = 0.012 - 0.003 * t
        rows.append([(-w, yf, z), (w, yf, z), (w, yf + 0.007, z), (-w, yf + 0.007, z)])
    o = len(v_)
    for r_ in rows:
        v_ += r_
    for k in range(len(rows) - 1):
        a0, a1 = o + 4 * k, o + 4 * (k + 1)
        for j in range(4):
            f_.append((a0 + j, a1 + j, a1 + (j + 1) % 4, a0 + (j + 1) % 4))
    e = o + 4 * (len(rows) - 1)
    f_.append((e, e + 1, e + 2, e + 3))                          # (the bar's lower end)
    export_piece(G + "plate_head_nasal", mesh_obj(G + "plate_head_nasal", v_, f_, helm_uv, rigid="Head"))
    # Visored helm (after the North warrior's painting): the barbute's round body rising to a
    # low point, a ridge down the middle front and back, one wide eye slit right across and a
    # narrow breathing slit below it (a cross with the ridge above), a little flare at the neck.
    shape_ = snug_rings(z0 - 0.01, 0.8)
    for k_, r_ in enumerate(shape_):                          # (the flare at the neck)
        fl = 1.0 + 0.05 * max(0.0, 1 - k_ / 6)
        shape_[k_] = [(x * fl, GCY + (y - GCY) * fl, z) for x, y, z in r_]
    # (rounded, then drawn to a point: an ogive)
    shape_ += dome(shape_[-1], TOP_Z + 0.075, lambda t: (max(0.02, (1 - t ** 1.7) ** 0.72), t), 30)
    rings = []
    for r_ in shape_:
        half = max(abs(p_[0]) for p_ in r_) / HRX
        ridge = []
        for (x, y, zz) in r_:
            w = max(0.0, 1 - abs(x) / 0.014)                # the ridge: the middle pushed out, front and back
            ridge.append((x, GCY + (y - GCY) * (1 + 0.1 * w * w * min(1.0, half)), zz))
        rings.append(ridge)

    def visor_holes(c):
        if not front(c):
            return False
        if abs(c[2] - EYE_Z - 0.003) < 0.012 and 0.005 < abs(c[0]) < 0.072:
            return True                                     # the eye slit (the ridge keeps a thin bar)
        return abs(c[0]) < 0.0075 and CHIN_Z + 0.005 < c[2] < EYE_Z - 0.018     # the breathing slit

    v_, f_ = loft(rings, cap_top=True)
    export_piece(G + "plate_head_visor", mesh_obj(G + "plate_head_visor", v_, f_, helm_uv, visor_holes, rigid="Head"))
    # --- Class headgear (Items.CLASS_HEADS, Player.CLASS_HEAD_LOOKS), after the title paintings:
    # gear/<class>_head.glb and a second piece where the look has one (horns, a veil, leaves, a
    # trim, a capelet). The warrior's is the visored helm above.
    def tube(P, r0, r1, segs=20, around=12):
        """A tapering tube along a cubic Bezier P[0..3] from radius r0 to r1, closed at the tip."""
        P = [np.array(p_, dtype=float) for p_ in P]
        rings = []
        for k in range(segs + 1):
            t = k / segs
            c = (1 - t) ** 3 * P[0] + 3 * (1 - t) ** 2 * t * P[1] + 3 * (1 - t) * t * t * P[2] + t ** 3 * P[3]
            d = -3 * (1 - t) ** 2 * P[0] + 3 * (1 - 4 * t + 3 * t * t) * P[1] + 3 * (2 * t - 3 * t * t) * P[2] + 3 * t * t * P[3]
            d = d / np.linalg.norm(d)
            a = np.cross(d, (1.0, 0.0, 0.0)) if abs(d[0]) < 0.9 else np.cross(d, (0.0, 1.0, 0.0))
            a /= np.linalg.norm(a)
            b = np.cross(d, a)
            r = r0 + (r1 - r0) * t
            rings.append([tuple(c + (a * math.cos(2 * math.pi * j / around) + b * math.sin(2 * math.pi * j / around)) * r) for j in range(around)])
        return loft(rings, cap_top=True)

    def merge(parts):
        v_, f_ = [], []
        for pv, pf in parts:
            o = len(v_)
            v_ += list(pv)
            f_ += [tuple(i + o for i in fc) for fc in pf]
        return v_, f_

    def peak(amount, back=0.03):
        """A hood's point: the crown drawn up (and back) near the middle line."""
        return lambda p: amount * np.clip((p[2] - (TOP_Z - 0.07)) / 0.07, 0, 1) ** 2 * max(0.0, 1 - abs(p[0]) / 0.06) \
            + back * np.clip((p[2] - (TOP_Z - 0.09)) / 0.09, 0, 1) * np.clip((p[1] - HCY) / 0.08, 0, 1)

    def hood(name, drop, face, off, extra):
        shell(G + name, lambda i: mantle(i, drop), [face, plane((0, 0, NECK_Z - drop), DOWN)], off, extra)

    WIDE_FACE = ("face", EYE_Y + 0.03, EYE_Z + 0.03, CHIN_Z + 0.008, 0.058)
    # Mage: a pointed hat, a wide brim, the cone leaning back and bent at the tip.
    zb = EYE_Z + 0.04
    rx3, rf3, rb3 = HRX + 0.026, HRF + 0.03, HRB + 0.028
    rings = [ring(zb - 0.012, rx3 + 0.004, rf3 + 0.004, rb3 + 0.004, dip=0.05),
             ring(zb - 0.03, rx3 + 0.13, rf3 + 0.13, rb3 + 0.13, dip=0.05),
             ring(zb - 0.022, rx3 + 0.135, rf3 + 0.135, rb3 + 0.135, dip=0.05),
             ring(zb - 0.002, rx3 + 0.01, rf3 + 0.01, rb3 + 0.01, dip=0.05)]
    HAT = 0.33
    for t in np.linspace(0.04, 1.0, 30):
        k = max((1 - t) ** 0.85, 0.015)
        lean = 0.07 * t ** 1.6 + 0.08 * max(0.0, t - 0.75) ** 1.5 * 8     # back, and the tip bent over
        r_ = ring(zb + t * HAT - 0.05 * max(0.0, t - 0.8) ** 1.2 * 5, rx3 * k, rf3 * k, rb3 * k, dip=0.05 * (1 - t))
        rings.append([(x, y + lean, z) for (x, y, z) in r_])
    v_, f_ = loft(rings, cap_top=True)
    export_piece(G + "mage_head", mesh_obj(G + "mage_head", v_, f_, helm_uv, rigid="Head"))

    # Warlock: a deep hood with a point, and two curved horns rising out of it.
    hood("warlock_head", 0.13, WIDE_FACE, 0.026, plus(volume(0.045, 0.045), brim(0.034), peak(0.04)))
    horns = []
    for sg in (1, -1):
        P = [(sg * (HRX + 0.01), HCY - 0.01, TOP_Z - 0.065), (sg * (HRX + 0.14), HCY - 0.005, TOP_Z - 0.03),
             (sg * (HRX + 0.16), HCY + 0.03, TOP_Z + 0.15), (sg * (HRX + 0.06), HCY + 0.04, TOP_Z + 0.26)]
        horns.append(tube(P, 0.038, 0.003, segs=28, around=16))
    v_, f_ = merge(horns)
    export_piece(G + "warlock_horns", mesh_obj(G + "warlock_horns", v_, f_, lambda co: (co.x * 2, co.z * 2), rigid="Head"))

    # Winged helm: a smooth round skull close to the head, almond eye openings, long cheek pieces with
    # a gap for the mouth, its edge rising to the back; bronze rims and a feathered wing at each
    # temple (plate_wings: a piece of its own, for its own colour).
    NW = 256
    snug_ = np.array(snug_rings(z0 - 0.01, 0.0))
    SZ = snug_[:, 0, 2]
    SR = np.hypot(snug_[:, :, 0], snug_[:, :, 1] - GCY)

    def on_helm(a, z, out=0.0):
        """The point on the winged helm's side at the angle a round the head, the height z."""
        j = (a / (2 * math.pi) * 128) % 128
        j0, fj = int(j) % 128, j - int(j)
        k = min(max((z - SZ[0]) / 0.005, 0.0), len(SZ) - 1.001)
        k0, fk = int(k), k - int(k)
        at = lambda kk: SR[kk, j0] * (1 - fj) + SR[kk, (j0 + 1) % 128] * fj
        r = at(k0) * (1 - fk) + at(k0 + 1) * fk + out
        return (math.cos(a) * r, GCY + math.sin(a) * r, z)

    def on_front(x, z, out=0.0):
        lo, hi = math.pi, 2 * math.pi                       # (x grows with the angle on the front half)
        for _ in range(30):
            m = (lo + hi) / 2
            lo, hi = (m, hi) if on_helm(m, z, out)[0] < x else (lo, m)
        return on_helm(lo, z, out)

    # The lower edge by the angle from the front (degrees): nasal, mouth, cheek point, ear, nape.
    LOW = [(0, EYE_Z - 0.07), (3, EYE_Z - 0.066), (7, EYE_Z - 0.036), (10, EYE_Z - 0.038), (15, EYE_Z - 0.062), (22, CHIN_Z + 0.002),
           (27, CHIN_Z - 0.02), (31, CHIN_Z - 0.018), (48, EYE_Z - 0.085), (70, EYE_Z - 0.072), (110, EYE_Z - 0.066), (180, EYE_Z - 0.066)]

    def low_z(a):
        off_ = abs((math.degrees(a) - 270 + 180) % 360 - 180)
        return float(np.interp(off_, [l_[0] for l_ in LOW], [l_[1] for l_ in LOW]))

    # The eyes: narrow slits, pointed at both corners, the upper edge flatter than the lower, slanting up
    # to the outside. (Round almonds first: they stared.)
    EYES = (0.0345, EYE_Z + 0.0005, 0.0285, 0.0118, 0.3)     # middle, half width and height, tilt (outer corner up)

    def eye_k(u, w):
        """How far out (u, w) lies: 1 on the slit's edge, less inside."""
        w = abs(w) / (0.68 if w > 0 else 1.0)
        lo, hi = 0.0, 60.0
        for _ in range(34):
            m = (lo + hi) / 2
            lo, hi = (lo, m) if m > 1e-9 and (abs(u) / m) ** 1.35 + w / m <= 1 else (m, hi)
        return hi

    def eye_at(sg, t):
        ex, ez, ew, eh, tl = EYES
        k = 1.0 / eye_k(math.cos(t), math.sin(t))
        u, w = ew * k * math.cos(t), eh * k * math.sin(t)
        return sg * (ex + u * math.cos(tl) - w * math.sin(tl)), ez + u * math.sin(tl) + w * math.cos(tl)

    def eye_d(x, z):
        ex, ez, ew, eh, tl = EYES
        dx, dz = abs(x) - ex, z - ez
        return (dx * math.cos(tl) + dz * math.sin(tl)) / ew, (dz * math.cos(tl) - dx * math.sin(tl)) / eh

    rings = []
    for k in range(49):
        r_ = []
        for j in range(NW):
            a = 2 * math.pi * j / NW
            zl = low_z(a)
            p_ = on_helm(a, zl + (ZC - zl) * k / 48)
            if p_[1] < GCY:
                du, dw = eye_d(p_[0], p_[2])
                d_ = eye_k(du, dw) if max(abs(du), abs(dw)) < 2 else 9.0
                if 0.78 < d_ < 1.22:                       # (the eye's border: onto the line itself, no steps)
                    p_ = on_front(*eye_at(math.copysign(1, p_[0]), math.atan2(dw, du)))
            r_.append(p_)
        rings.append(r_)
    rings += dome(rings[-1], TOP_Z + SNUG + 0.004)

    def off_front(p_):
        """Degrees round the head from the front."""
        return abs((math.degrees(math.atan2(p_[1] - GCY, p_[0])) - 270 + 180) % 360 - 180)

    def ease(a, b, x):
        t = min(max((x - a) / (b - a), 0.0), 1.0)
        return t * t * (3 - 2 * t)

    def worked(p_):
        """The skull hammered into shape: fluted from the brow band up to the crown, the edge at the
        nape flared out."""
        x, y, z = p_
        d = np.array((x, y - GCY))
        r = float(np.linalg.norm(d))
        if r < 1e-6:
            return p_
        a = math.atan2(d[1], d[0])
        o = 0.0055 * (abs(math.sin(7 * a)) ** 0.7 - 0.6) * ease(EYE_Z + 0.046, EYE_Z + 0.066, z) * ease(0.012, 0.05, r)
        o += 0.013 * ease(75, 125, off_front(p_)) * (1 - ease(0.0, 0.032, z - low_z(a))) ** 1.5
        return (x + d[0] / r * o, y + d[1] / r * o, z)

    rings = [[worked(p_) for p_ in r_] for r_ in rings]

    def winged_holes(c):
        return c[1] < GCY and eye_k(*eye_d(c[0], c[2])) < 0.97

    v_, f_ = loft(rings, cap_top=True)
    export_piece(G + "plate_head_winged", mesh_obj(G + "plate_head_winged", v_, f_, helm_uv, winged_holes, rigid="Head"), lambda co: True)     # (no worn edges: under the rims)

    def pipe(pts, r, around=8):
        """A closed ring of wire along pts."""
        P = [np.array(p_, dtype=float) for p_ in pts]
        out = []
        for k in range(len(P) + 1):
            c = P[k % len(P)]
            d = P[(k + 1) % len(P)] - P[k - 1 if k < len(P) else len(P) - 1]
            d /= np.linalg.norm(d)
            o = c - np.array((0.0, GCY, c[2]))
            o /= np.linalg.norm(o)
            o -= d * np.dot(o, d)
            o /= np.linalg.norm(o)
            b = np.cross(d, o)
            out.append([tuple(c + (o * math.cos(2 * math.pi * j / around) + b * math.sin(2 * math.pi * j / around)) * r) for j in range(around)])
        return loft(out)

    print("WINGED heights", [round(float(q_), 3) for q_ in (CHIN_Z, EYE_Z, ZC, TOP_Z)])

    def feather(o, d, up, nrm, length, width):
        """A feather of metal from o along d, bent towards `up`, thick along its shaft, its end round."""
        out, SEG = [], 16
        for k in range(SEG + 1):
            t = k / SEG
            c = o + d * length * t + up * 0.16 * length * t * t
            dd = d + up * 0.32 * t
            dd = dd / np.linalg.norm(dd)
            side = np.cross(nrm, dd)
            w = width * min(1.0, 0.6 + 1.2 * t) * math.sqrt(max(0.0, 1 - max(0.0, (t - 0.72) / 0.28) ** 2)) + 0.0006
            th = 0.0055 * (1 - 0.6 * t)
            out.append([tuple(c + side * w * math.cos(q) + nrm * th * math.copysign(abs(math.sin(q)) ** 1.6, math.sin(q)))
                        for q in [2 * math.pi * j / 12 for j in range(12)]])
        return loft(out, cap_top=True, cap_bottom=True)

    parts = [pipe([on_front(*eye_at(sg, 2 * math.pi * (j + 14.5) / 56), out=0.001) for j in range(56)], 0.0018) for sg in (1, -1)]
    parts.append(pipe([worked(on_helm(2 * math.pi * j / NW, low_z(2 * math.pi * j / NW), 0.0005)) for j in range(NW)], 0.0028))

    # The brow band: low between the eyes, arched over each, level round the head; riveted.
    BROW = [(0, 0.021), (7, 0.024), (14, 0.031), (22, 0.0355), (34, 0.0345), (50, 0.031), (80, 0.033), (180, 0.033)]

    def brow_z(a):
        off_ = abs((math.degrees(a) - 270 + 180) % 360 - 180)
        return EYE_Z + float(np.mean([np.interp(abs(off_ + d_), [b_[0] for b_ in BROW], [b_[1] for b_ in BROW]) for d_ in (-4, -2, 0, 2, 4)]))

    def on_skull(a, z, out=0.0):
        return on_helm(a, min(z, float(SZ[-1])), out) if z <= SZ[-1] else (lambda q_: (q_[0], q_[1], z))(on_helm(a, float(SZ[-1]), out - 0.25 * (z - float(SZ[-1]))))

    band = []
    for j in range(NW + 1):
        a = 2 * math.pi * j / NW
        z = brow_z(a)
        band.append([on_skull(a, z + dz, o_) for dz, o_ in ((0.0, -0.002), (0.0, 0.0028), (0.0025, 0.0045), (0.0065, 0.0035), (0.0105, 0.0045), (0.013, 0.0028), (0.013, -0.002))])
    parts.append(loft(band))

    def rivet(c, r, n_):
        """A round head at c, facing along n_."""
        c, n_ = np.array(c), np.array(n_, dtype=float)
        n_ /= np.linalg.norm(n_)
        u_ = np.cross(n_, (0.0, 0.0, 1.0))
        u_ /= np.linalg.norm(u_)
        w_ = np.cross(n_, u_)
        return loft([[tuple(c + (u_ * math.cos(q) + w_ * math.sin(q)) * r * math.cos(h) + n_ * r * 0.75 * math.sin(h)) for q in [2 * math.pi * j / 10 for j in range(10)]]
                     for h in (0.0, 0.5, 1.0, 1.4)], cap_top=True)

    for deg in list(range(12, 66, 13)) + list(range(100, 180, 13)):
        for sg in (1, -1):
            a = math.radians(270 + sg * deg)
            parts.append(rivet(on_skull(a, brow_z(a) + 0.0065, 0.003), 0.0032, (math.cos(a), math.sin(a), 0.0)))
    # The nose guard: a ridged bar from the band down over the nose, spread at its tip.
    guard = []
    for z in np.linspace(EYE_Z + 0.03, EYE_Z - 0.069, 26):
        t = (EYE_Z + 0.03 - z) / 0.099
        w = 0.0062 + 0.004 * ease(0.55, 0.9, t) - 0.0085 * ease(0.9, 1.0, t) + 0.004 * (1 - ease(0.0, 0.14, t))
        guard.append([on_front(x_ * w, z, o_) for x_, o_ in ((-1, -0.002), (-1, 0.0018), (-0.55, 0.003), (0, 0.0072), (0.55, 0.003), (1, 0.0018), (1, -0.002))])
    parts.append(loft(guard, cap_top=True, cap_bottom=True))
    # The comb: a low keel over the skull from the band to the nape, with a flat strip to each side.
    mid = [r_[NW * 3 // 4] for r_ in rings] + [r_[NW // 4] for r_ in reversed(rings)]          # front up, back down
    mid = [np.array((0.0, p_[1], p_[2])) for p_ in mid if p_[2] > EYE_Z + 0.036]
    mid = [m_ for k, m_ in enumerate(mid) if k == 0 or np.linalg.norm(m_ - mid[k - 1]) > 0.0008]
    keel = []
    for k, m_ in enumerate(mid):
        d_ = mid[min(k + 1, len(mid) - 1)] - mid[max(k - 1, 0)]
        n_ = np.array((0.0, -d_[2], d_[1]))
        n_ /= np.linalg.norm(n_)
        if np.dot(n_, m_ - np.array((0.0, GCY, EYE_Z))) < 0:
            n_ = -n_
        t = k / (len(mid) - 1)
        tall = 0.006 + 0.012 * math.sin(math.pi * min(1.0, t * 1.15 + 0.02)) ** 0.7 if t * 1.15 + 0.02 < 1 else 0.006
        keel.append([tuple(m_ + np.array((x_, 0.0, 0.0)) + n_ * h_) for x_, h_ in ((-0.0125, -0.004), (-0.0125, 0.0022), (-0.0085, 0.0036), (-0.0042, 0.0036), (-0.0018, tall),
                                                                                  (0.0018, tall), (0.0042, 0.0036), (0.0085, 0.0036), (0.0125, 0.0022), (0.0125, -0.004))])
    parts.append(loft(keel, cap_top=True, cap_bottom=True))
    # A small boss where band and comb meet (mostly sunk in them).
    c_ = np.array(on_skull(math.radians(270), EYE_Z + 0.041, 0.004))
    parts.append(loft([[(c_[0] + 0.0125 * q_ * math.copysign(abs(math.cos(h)) ** 1.5, math.cos(h)), c_[1] - 0.011 * (1 - q_) + 0.004, c_[2] + 0.021 * q_ * math.copysign(abs(math.sin(h)) ** 1.5, math.sin(h)))
                        for h in [2 * math.pi * j / 24 for j in range(24)]] for q_ in (1.0, 0.93, 0.5, 0.06)], cap_top=True))

    def strand(pts, r):
        """A line of inlay along pts, thinning out to both ends."""
        P = [np.array(p_, dtype=float) for p_ in pts]
        out = []
        for k, c in enumerate(P):
            d = P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]
            d /= np.linalg.norm(d)
            o = np.array((c[0], c[1] - GCY, 0.0))
            o -= d * np.dot(o, d)
            o /= np.linalg.norm(o)
            b = np.cross(d, o)
            rr = r * (0.15 + 0.85 * math.sin(math.pi * min(0.98, max(0.02, k / (len(P) - 1)))) ** 0.6)
            out.append([tuple(c + (o * math.cos(2 * math.pi * j / 8) + b * math.sin(2 * math.pi * j / 8)) * rr) for j in range(8)])
        return loft(out, cap_top=True, cap_bottom=True)

    # The cheeks: three quills sweeping up and back from the point, as the wings do above them.
    for sg in (1, -1):
        for (d0, h0), (d1, h1), (d2, h2) in (((29, CHIN_Z + 0.002), (33, EYE_Z - 0.062), (72, EYE_Z - 0.05)),
                                             ((27, CHIN_Z + 0.014), (31, EYE_Z - 0.045), (68, EYE_Z - 0.03)),
                                             ((26, CHIN_Z + 0.028), (31, EYE_Z - 0.03), (60, EYE_Z - 0.008))):
            pts = []
            for t in np.linspace(0, 1, 22):
                dg = (1 - t) ** 2 * d0 + 2 * (1 - t) * t * d1 + t * t * d2
                h_ = (1 - t) ** 2 * h0 + 2 * (1 - t) * t * h1 + t * t * h2
                pts.append(on_helm(math.radians(270 + sg * dg), h_, 0.0006))
            parts.append(strand(pts, 0.0026))
        for dg in (100, 118, 136, 154, 172):
            a = math.radians(270 + sg * dg)
            parts.append(rivet(worked(on_helm(a, low_z(a) + 0.011, 0.0)), 0.003, (math.cos(a), math.sin(a), 0.2)))
    for sg in (1, -1):
        a0 = math.radians(12) if sg > 0 else math.radians(168)
        root = np.array(on_helm(a0, EYE_Z + 0.03))
        out_ = np.array((sg * 1.0, 0.0, 0.0))
        # The boss the wing grows from.
        parts.append(loft([[(root[0] + sg * (0.016 * math.sin(q) - 0.004), root[1] + 0.025 * math.cos(q) * math.cos(w_), root[2] + 0.025 * math.cos(q) * math.sin(w_))
                            for w_ in [2 * math.pi * j / 24 for j in range(24)]] for q in np.linspace(0, math.pi / 2 - 0.05, 8)], cap_top=True))
        lean = 0.30                                          # the wings open outwards as they rise
        up_ = np.array((sg * math.sin(lean), 0.0, math.cos(lean)))
        back = np.array((sg * 0.20, 0.98, 0.0))
        nrm = np.cross(back, up_)
        nrm = nrm / np.linalg.norm(nrm) * (1 if np.cross(back, up_)[0] * sg > 0 else -1)
        base = root + out_ * 0.009
        for layer, (n_, share, wd) in enumerate(((7, 1.0, 0.0125), (6, 0.5, 0.0115))):
            for i in range(n_):
                q = i / (n_ - 1)
                ang = math.radians(-38 + 112 * q)
                d_ = back * math.cos(ang) + up_ * math.sin(ang)
                o_ = base + up_ * (0.075 * q - 0.006) + back * (0.004 - 0.012 * q) + nrm * (0.0055 * layer + 0.0012 * i)
                parts.append(feather(o_, d_, up_, nrm, share * (0.075 + 0.125 * q ** 1.2), wd))
        # The wing's front edge, from the boss up into the longest feather.
        E0 = base - back * 0.006
        parts.append(tube([E0 - up_ * 0.008, E0 + up_ * 0.035 - back * 0.006, E0 + up_ * 0.075 - back * 0.008, E0 + up_ * 0.12 + back * 0.006], 0.0095, 0.003, segs=16, around=12))
    v_, f_ = merge(parts)
    export_piece(G + "plate_wings", mesh_obj(G + "plate_wings", v_, f_, helm_uv, rigid="Head"))

    # (Rogue: the Shadow Cowl and its veil, tools/pipeline/mh_cowl.py.)

    # Priest: a white cowl with a long mantle over the shoulders, a gold band along its hem.
    hood("priest_head", 0.17, WIDE_FACE, 0.022, plus(volume(0.036, 0.035), brim(0.024)))
    shell(G + "priest_trim", lambda i: mantle(i, 0.17) and V[i][2] < NECK_Z - 0.135,
          [plane((0, 0, NECK_Z - 0.17), DOWN)], 0.025, plus(volume(0.036, 0.035), brim(0.024)))     # (the mantle's hem: round the face it read as goggles)

    # Hunter: a hood with a short point and a mantle to the shoulders.
    hood("hunter_head", 0.16, WIDE_FACE, 0.024, plus(volume(0.04, 0.04), brim(0.03), peak(0.03, 0.05)))

    # (Druid: the antlered wreath, tools/pipeline/mh_antlers.py. Shaman: mh_headdress.py.)

    # Paladin: a round helm with a crest from brow to nape and a T-shaped visor; a white capelet
    # over the shoulders (outside the pauldrons).
    rings = snug_rings(z0 + 0.008)
    rings += dome(rings[-1], TOP_Z + SNUG + 0.003)
    v_, f_ = loft(rings, cap_top=True)
    mid = [r_[96] for r_ in rings] + [r_[32] for r_ in reversed(rings)]          # front (3/4 round) up, back (1/4) down
    mid = [np.array(p_) for p_ in mid if p_[2] > EYE_Z + 0.02]
    crest_o = len(v_)
    for p_ in mid:
        nrm = p_ - np.array((0.0, GCY, EYE_Z - 0.02))
        nrm /= np.linalg.norm(nrm)
        h_ = 0.028 * min(1.0, (p_[2] - EYE_Z - 0.02) / 0.06)
        for dx in (-0.0045, 0.0045):
            v_ += [(dx, p_[1] - nrm[1] * 0.004, p_[2] - nrm[2] * 0.004), (dx * 0.6, p_[1] + nrm[1] * h_, p_[2] + nrm[2] * h_)]
    for k in range(len(mid) - 1):
        a0, a1 = crest_o + 4 * k, crest_o + 4 * (k + 1)
        f_ += [(a0, a1, a1 + 1, a0 + 1), (a0 + 2, a0 + 3, a1 + 3, a1 + 2), (a0 + 1, a1 + 1, a1 + 3, a0 + 3)]

    def paladin_holes(c):
        if not front(c):
            return False
        return (abs(c[2] - EYE_Z - 0.003) < 0.011 and 0.005 < abs(c[0]) < 0.06) or (abs(c[0]) < 0.007 and CHIN_Z < c[2] < EYE_Z - 0.016)

    export_piece(G + "paladin_head", mesh_obj(G + "paladin_head", v_, f_, helm_uv, paladin_holes, rigid="Head"))
    hull(G + "paladin_mantle", [(lambda i: DOM[i] in {"Neck", "UpperChest", "Chest", "LeftShoulder", "RightShoulder", "Spine"}
                                 or min(np.linalg.norm(V[i] - s_) for s_ in SHO) < 0.12, NECK_Z + 0.01, NECK_Z - 0.2, False)], 0.05)
    # A short shoulder cape over a robe or a jerkin (cloth and leather: the same, the shader's kind
    # by the name), closer than the paladin's.
    for nm_, inf_ in (("cloth_mantle", 0.034), ("leather_mantle", 0.03)):
        hull(G + nm_, [(lambda i: DOM[i] in {"Neck", "UpperChest", "Chest", "LeftShoulder", "RightShoulder", "Spine"}
                        or min(np.linalg.norm(V[i] - s_) for s_ in SHO) < 0.11, NECK_Z + 0.005, NECK_Z - 0.17, False)], inf_)

    # Shaman: a headband with bone beads hanging by the ears (the hair stays).
    band = V[[i for i in range(len(V)) if DOM[i] == "Head"]]
    rings = []
    for z in (EYE_Z + 0.028, EYE_Z + 0.036, EYE_Z + 0.05, EYE_Z + 0.058):
        sl = band[np.abs(band[:, 2] - z) < 0.006]
        poly = hull2d(sl[:, :2])
        c2 = poly.mean(axis=0)
        off_ = 0.016 if EYE_Z + 0.03 < z < EYE_Z + 0.056 else 0.01
        r_ = []
        for j in range(64):
            a = 2 * math.pi * j / 64
            d2 = np.array((math.cos(a), math.sin(a)))
            rr = ray_radius(poly, c2, d2) + off_
            r_.append((c2[0] + d2[0] * rr, c2[1] + d2[1] * rr, z))
        rings.append(r_)
    parts = [loft(rings)]
    for sg in (1, -1):
        for k, dy in enumerate((-0.012, 0.012)):
            x0 = sg * (HRX + 0.012)
            parts.append(tube([(x0, HCY + dy, EYE_Z + 0.03), (x0 + sg * 0.004, HCY + dy, EYE_Z - 0.01),
                               (x0 + sg * 0.006, HCY + dy, EYE_Z - 0.05), (x0 + sg * 0.006, HCY + dy, EYE_Z - 0.085 - 0.015 * k)], 0.006, 0.004, segs=8, around=8))
    v_, f_ = merge(parts)
    export_piece(G + "shaman_band", mesh_obj(G + "shaman_band", v_, f_, lambda co: (math.atan2(co.y - HCY, co.x) * 0.3, co.z * 4)))

    # Cloth cap: the crown, and the bag drooping back over one side.
    def cap_bag():
        """The jelly bag: a tube from the crown, back and over to one side, drooping to ear height."""
        # (Over to the side, not straight back: from the front it read as a beanie.)
        P = [np.array(p_) for p_ in ((0.0, EYE_Y + 0.08, TOP_Z - 0.01), (0.05, EYE_Y + 0.12, TOP_Z + 0.06),
                                     (0.14, EYE_Y + 0.13, TOP_Z - 0.02), (0.15, EYE_Y + 0.1, EYE_Z - 0.01))]
        segs, around = 16, 12
        verts, faces = [], []
        prev_t = None
        for k in range(segs + 1):
            t = k / segs
            c = (1 - t) ** 3 * P[0] + 3 * (1 - t) ** 2 * t * P[1] + 3 * (1 - t) * t * t * P[2] + t ** 3 * P[3]
            d = -3 * (1 - t) ** 2 * P[0] + 3 * (1 - 4 * t + 3 * t * t) * P[1] + 3 * (2 * t - 3 * t * t) * P[2] + 3 * t * t * P[3]
            d = d / np.linalg.norm(d)
            a = np.cross(d, (1.0, 0.0, 0.0)) if abs(d[0]) < 0.9 else np.cross(d, (0.0, 1.0, 0.0))
            a /= np.linalg.norm(a)
            b = np.cross(d, a)
            r = 0.075 * (1 - t) ** 0.8 + 0.018 * t
            for j in range(around):
                an = 2 * math.pi * j / around
                verts.append(tuple(c + (a * math.cos(an) + b * math.sin(an)) * r))
        for k in range(segs):
            for j in range(around):
                a0 = k * around + j
                a1 = k * around + (j + 1) % around
                faces.append((a0, a1, a1 + around, a0 + around))
        tip = len(verts)
        verts.append(tuple(P[3] + (P[3] - P[2]) / np.linalg.norm(P[3] - P[2]) * 0.012))
        for j in range(around):
            a0 = segs * around + j
            faces.append((a0, segs * around + (j + 1) % around, tip))
        me_ = bpy.data.meshes.new("bag")
        me_.from_pydata(verts, [], faces)
        uvb = me_.uv_layers.new(name="UVMap")
        for poly in me_.polygons:
            poly.use_smooth = True
            for li in poly.loop_indices:
                vi = me_.loops[li].vertex_index
                uvb.data[li].uv = ((vi % around) / around * 0.3, (vi // around) / segs * 0.2)
        me_.update()
        if me_.polygons[0].normal.dot(Vector(verts[0]) - Vector(tuple(P[0]))) < 0:
            for poly in me_.polygons:
                poly.flip()
        ob_ = bpy.data.objects.new("bag", me_)
        bpy.context.scene.collection.objects.link(ob_)
        for vg in body.vertex_groups:
            ob_.vertex_groups.new(name=vg.name)
        ob_.vertex_groups["Head"].add(list(range(len(verts))), 1.0, "REPLACE")
        return ob_

    shell(G + "cloth_cap", lambda i: DOM[i] in HEADISH and i not in FLAGS["ears"] and i not in EYE_SET,
          [plane((0.0, EYE_Y, EYE_Z + 0.055), (0, -0.35, -1.0))], 0.02, volume(0.02, 0.0), join=cap_bag)

# (Hair and beards: mh_hair.py, from the finished body.glb.)
if not CHILD:
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "body.blend"))
tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
report = {"sex": SEX, "height": HEIGHT, "tris": tris, "verts": len(body.data.vertices), "unweighted_verts": unweighted,
          "info": info, "joints": {k: [round(c, 4) for c in v] for k, v in J.items()}}
(OUT / "joints.json").write_text(json.dumps(report, indent=1))
print("REPORT", json.dumps({k: report[k] for k in ("sex", "tris", "verts", "unweighted_verts", "info")}))
