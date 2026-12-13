"""Checks a rigged, animated model (a creature_rig.py output) for what breaks when it moves:
its skin weights, how far every clip stretches or crushes the mesh, the loops' seams and the
ground, and renders a pose sheet of the worst frames with the damage painted red.

blender -b --python tools/pipeline/rig_check.py -- <rig.glb> <outdir> [size=360] [step=2]

Writes <outdir>/report.json, prints a summary, and renders <outdir>/<clip>_<view>.png: each
clip's worst frame (the most stretched or crushed), from the side and three-quarters front.
tools/rig_check.sh puts them together into one sheet. Exit 1 when a check FAILs.

What is measured:
- weights: vertices bound to no bone, more than 4 bones on a vertex (the glTF limit the game
  gets), weights not summing to 1, groups with no bone; zero-length bones, several roots.
- deformation: every mesh edge's length at each sampled frame against its rest length. The
  0.1% most stretched and most crushed edges (not the single worst: one sliver of a generated
  mesh stretching is invisible) at more than STRETCH_FAIL times their length (or under
  SQUASH_FAIL) mean a tear or a joint collapsing; the bone carrying the worst spot is named.
  Parts a clip shrinks or grows on purpose (a bone scaled: the mouth's inside, shrunk into the
  head while the jaws are closed) are left out of that frame.
- loops (idle, walk, run, hover...): the jump in vertex positions from the last frame to the
  first against the motion of an ordinary frame (a pop at the seam), and the root bone's drift.
- ground: in the standing clips, how far the lowest point sinks below the rest pose's feet.

Weight checks and render setup adapted from blender-game-skills (skills/blender-image-to-3d/
scripts/validate.py and review_render.py), Copyright (c) 2026 Majid Manzarpour, MIT License:
see LICENSE-blender-game-skills.txt beside this file.
"""

import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import common  # noqa: E402

a = common.args()
SRC, OUT = Path(a[0]), Path(a[1])
OPT = dict(s.split("=", 1) for s in a[2:] if "=" in s)
SIZE = int(OPT.get("size", 360))
STEP = int(OPT.get("step", 2))
MAX_INFLUENCES = 4
STRETCH_FAIL, SQUASH_FAIL = 2.0, 0.35         ## an edge this long or short against its rest: broken
STRETCH_WARN, SQUASH_WARN = 1.6, 0.5
LOOPS = ("idle", "walk", "run", "hover", "fly", "swim", "tread")
OUT.mkdir(parents=True, exist_ok=True)

common.reset()
bpy.ops.import_scene.gltf(filepath=str(SRC))
arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
meshes = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
report = {"file": SRC.name, "fail": [], "warn": [], "weights": {}, "clips": {}}
F, W = report["fail"].append, report["warn"].append
if arm is None or not meshes:
    F("no armature or no skinned mesh")
    print(json.dumps(report, indent=1))
    sys.exit(1)

# --- weights and bones (after validate.py) ---------------------------------------------------
bones = arm.data.bones
roots = [b.name for b in bones if b.parent is None]
if len(roots) > 1:
    W("%d root bones: %s" % (len(roots), ", ".join(roots[:6])))
short = [b.name for b in bones if (b.head_local - b.tail_local).length < 1e-5]
if short:
    F("zero-length bones: %s" % ", ".join(short[:6]))
deform = {b.name for b in bones if b.use_deform}
DOM = {}                                       ## mesh name -> per vertex its heaviest bone
for ob in meshes:
    vg = {g.index: g.name for g in ob.vertex_groups}
    orphan = sorted(n for n in vg.values() if n not in bones)
    unweighted = over = unnorm = tiny = 0
    dom = []
    for v in ob.data.vertices:
        ws = [(vg.get(g.group, ""), g.weight) for g in v.groups]
        ws = [(n, w) for n, w in ws if n in deform and w > 0.0]
        total = sum(w for _, w in ws)
        unweighted += total < 1e-6
        over += len(ws) > MAX_INFLUENCES
        unnorm += total > 1e-6 and abs(total - 1.0) > 0.01
        tiny += sum(1 for _, w in ws if w < 0.01)
        dom.append(max(ws, key=lambda x: x[1])[0] if ws else "")
    DOM[ob.name] = dom
    report["weights"][ob.name] = {"vertices": len(ob.data.vertices), "unweighted": unweighted,
        "over_%d_bones" % MAX_INFLUENCES: over, "not_normalised": unnorm, "tiny": tiny, "orphan_groups": orphan[:8]}
    if unweighted:
        F("%s: %d vertices bound to no bone (they stay behind when it moves)" % (ob.name, unweighted))
    if over:
        W("%s: %d vertices with more than %d bones (the game keeps only %d)" % (ob.name, over, MAX_INFLUENCES, MAX_INFLUENCES))
    if unnorm:
        W("%s: %d vertices whose weights don't sum to 1" % (ob.name, unnorm))
    if orphan:
        W("%s: vertex groups with no bone: %s" % (ob.name, ", ".join(orphan[:8])))

# --- rest geometry ---------------------------------------------------------------------------
def coords(ob, evaluated):
    dg = bpy.context.evaluated_depsgraph_get()
    src = ob.evaluated_get(dg) if evaluated else ob
    me = src.to_mesh() if evaluated else src.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    mw = np.array(src.matrix_world)
    co = co @ mw[:3, :3].T + mw[:3, 3]
    if evaluated:
        src.to_mesh_clear()
    return co


# The rest pose as the armature holds it (bind pose, no action): edge lengths, heights, ground.
# Bones at their rest scale, so a part shrunk away in the clips (the mouth) has its true size.
if arm.animation_data:
    for t in arm.animation_data.nla_tracks:
        t.mute = True
    arm.animation_data.action = None
for pb in arm.pose.bones:
    pb.location, pb.scale = (0, 0, 0), (1, 1, 1)
    pb.rotation_quaternion, pb.rotation_euler = (1, 0, 0, 0), (0, 0, 0)
bpy.context.view_layer.update()
EDGES, REST_LEN, BONE_OF = {}, {}, {}
for ob in meshes:
    e = np.empty(len(ob.data.edges) * 2, dtype=np.int64)
    ob.data.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    co = coords(ob, True)
    ln = np.linalg.norm(co[e[:, 0]] - co[e[:, 1]], axis=1)
    keep = ln > 1e-6
    EDGES[ob.name], REST_LEN[ob.name] = e[keep], ln[keep]
    BONE_OF[ob.name] = np.array(DOM[ob.name], dtype=object)
rest_all = np.vstack([coords(ob, True) for ob in meshes])
GROUND = float(rest_all[:, 2].min())
HEIGHT = float(rest_all[:, 2].max() - GROUND)
EXTENT = float(np.ptp(rest_all, axis=0).max())
report["height_m"] = round(HEIGHT, 3)


def set_action(act):
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    if hasattr(ad, "action_slot") and getattr(act, "slots", None) and len(act.slots):
        ad.action_slot = act.slots[0]


def frame_state(f):
    """Positions of every mesh at frame f, and per mesh the edge length ratios (1 on edges of a
    part scaled on purpose this frame)."""
    bpy.context.scene.frame_set(int(f))
    scaled = {pb.name for pb in arm.pose.bones if min(pb.scale) < 0.7 or max(pb.scale) > 1.4}
    out = {}
    for ob in meshes:
        co = coords(ob, True)
        e = EDGES[ob.name]
        r = np.linalg.norm(co[e[:, 0]] - co[e[:, 1]], axis=1) / REST_LEN[ob.name]
        if scaled:
            b = BONE_OF[ob.name]
            skip = np.isin(b[e[:, 0]], list(scaled)) | np.isin(b[e[:, 1]], list(scaled))
            r = np.where(skip, 1.0, r)
        out[ob.name] = (co, r)
    return out


def vertex_badness(ob, r):
    """Per vertex the worst |log ratio| of its edges."""
    bad = np.zeros(len(ob.data.vertices))
    lg = np.abs(np.log(np.clip(r, 1e-4, None)))
    e = EDGES[ob.name]
    np.maximum.at(bad, e[:, 0], lg)
    np.maximum.at(bad, e[:, 1], lg)
    return bad


# --- every clip ------------------------------------------------------------------------------
actions = [act for act in bpy.data.actions if act.users or True]
worst_frames = {}
for act in actions:
    set_action(act)
    f0, f1 = (int(round(x)) for x in act.frame_range)
    frames = list(range(f0, f1 + 1, STEP))
    if frames[-1] != f1:
        frames.append(f1)
    best = (-1.0, f0)
    mx_st, mn_sq, worst_where = 1.0, 1.0, ""
    q_st, q_sq = 1.0, 1.0                       # the 0.1% most stretched / crushed, worst frame
    lowest = 1e9
    prev = None
    moves = []
    first = last = None
    for f in frames:
        st = frame_state(f)
        allr = np.concatenate([st[n][1] for n in st])
        score = float(np.percentile(np.abs(np.log(np.clip(allr, 1e-4, None))), 99.5))
        if score > best[0]:
            best = (score, f)
        q_st = max(q_st, float(np.percentile(allr, 99.9)))
        q_sq = min(q_sq, float(np.percentile(allr, 0.1)))
        for ob in meshes:
            co, r = st[ob.name]
            i_max, i_min = int(r.argmax()), int(r.argmin())
            if r[i_max] > mx_st:
                mx_st = float(r[i_max])
                worst_where = DOM[ob.name][EDGES[ob.name][i_max][0]]
            if r[i_min] < mn_sq:
                mn_sq = float(r[i_min])
                if 1.0 / max(mn_sq, 1e-4) > mx_st:
                    worst_where = DOM[ob.name][EDGES[ob.name][i_min][0]]
            lowest = min(lowest, float(co[:, 2].min()))
        allco = np.vstack([st[n][0] for n in st])
        if prev is not None:
            moves.append(float(np.abs(allco - prev).max()))
        prev = allco
        first = allco if first is None else first
        last = allco
    name = act.name
    clip = {"frames": [f0, f1], "worst_frame": best[1], "score": round(best[0], 3),
        "stretch_p999": round(q_st, 2), "squash_p001": round(q_sq, 2),
        "max_stretch": round(mx_st, 2), "min_squash": round(mn_sq, 2), "worst_near_bone": worst_where,
        "lowest_below_ground_m": round(GROUND - lowest, 3)}
    if q_st > STRETCH_FAIL or q_sq < SQUASH_FAIL:
        F("%s: mesh torn or collapsed (the worst 0.1%% of edges at %.2fx to %.2fx their length), worst near %s, frame %d"
          % (name, q_sq, q_st, worst_where, best[1]))
    elif q_st > STRETCH_WARN or q_sq < SQUASH_WARN:
        W("%s: strong stretching (the worst 0.1%% of edges at %.2fx to %.2fx), worst near %s, frame %d" % (name, q_sq, q_st, worst_where, best[1]))
    if any(name.lower().startswith(k) for k in LOOPS):
        seam = float(np.abs(first - last).max())
        typical = float(np.median(moves)) if moves else 0.0
        clip["loop_seam_m"] = round(seam, 4)
        clip["typical_step_m"] = round(typical, 4)
        if seam > max(3.0 * typical * (1.0 / STEP), 0.02 * HEIGHT):
            W("%s: pops where the loop wraps (%.3f m jump, an ordinary frame moves %.3f m)" % (name, seam, typical / STEP))
        sink = GROUND - lowest
        if sink > 0.04 * HEIGHT:
            W("%s: sinks %.2f m below the ground at its lowest" % (name, sink))
        root = arm.pose.bones.get(roots[0]) if roots else None
        if root:
            bpy.context.scene.frame_set(f0)
            p0 = (arm.matrix_world @ root.head).copy()
            bpy.context.scene.frame_set(f1)
            p1 = arm.matrix_world @ root.head
            clip["root_drift_m"] = round((p1 - p0).length, 4)
            if (p1 - p0).length > 0.02 * HEIGHT:
                W("%s: the root drifts %.2f m over the loop" % (name, (p1 - p0).length))
    report["clips"][name] = clip
    worst_frames[name] = best[1]

# --- the pose sheet: each clip's worst frame, damage painted red ----------------------------
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.render.film_transparent = False
scene.render.image_settings.file_format = "PNG"
scene.view_settings.view_transform = "Standard"
sh = scene.display.shading
sh.light = "STUDIO"
sh.color_type = "VERTEX"
sh.show_shadows = False
sh.show_cavity = True
scene.world = bpy.data.worlds.new("w") if scene.world is None else scene.world
scene.world.color = (0.82, 0.82, 0.8)
for ob in meshes:
    for m in list(ob.data.color_attributes):
        ob.data.color_attributes.remove(m)
    ca = ob.data.color_attributes.new("damage", "FLOAT_COLOR", "POINT")
    ob.data.color_attributes.active_color = ca
cam_data = bpy.data.cameras.new("cam")
cam_data.type = "ORTHO"
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
VIEWS = {"side": (90.0, 8.0), "front34": (-35.0, 18.0)}     ## azimuth from the front (-Y), elevation


def paint(ob, r):
    bad = vertex_badness(ob, r)
    t = np.clip((bad - math.log(1.25)) / (math.log(STRETCH_FAIL) - math.log(1.25)), 0.0, 1.0)
    grey = 0.62
    col = np.stack([grey + (0.85 - grey) * t, grey * (1 - t) + 0.08 * t, grey * (1 - t) + 0.06 * t, np.ones_like(t)], axis=1)
    ob.data.color_attributes["damage"].data.foreach_set("color", col.astype(np.float32).ravel())
    ob.data.update()


for act in actions:
    set_action(act)
    st = frame_state(worst_frames[act.name])
    for ob in meshes:
        paint(ob, st[ob.name][1])
    allco = np.vstack([st[n][0] for n in st])
    lo, hi = allco.min(axis=0), allco.max(axis=0)
    center = Vector(((lo + hi) / 2).tolist())
    for vname, (az, el) in VIEWS.items():
        az_r, el_r = math.radians(az), math.radians(el)
        d = Vector((math.sin(az_r) * math.cos(el_r), -math.cos(az_r) * math.cos(el_r), math.sin(el_r)))
        cam.location = center + d * (EXTENT * 3.0)
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        cam_data.ortho_scale = float(np.ptp(allco, axis=0).max()) * 1.15
        scene.render.filepath = str(OUT / ("%s_%s.png" % (act.name, vname)))
        bpy.ops.render.render(write_still=True)

(OUT / "report.json").write_text(json.dumps(report, indent=1))
print("RIGCHECK %s: %d clips, height %.2f m" % (SRC.name, len(actions), HEIGHT))
for k, w in report["weights"].items():
    print("RIGCHECK weights %s %s" % (k, w))
for n, c in report["clips"].items():
    print("RIGCHECK clip %-8s worst frame %3d  0.1%%: stretch %.2f squash %.2f  (single edge %.2f / %.2f)  near %s%s" % (n, c["worst_frame"],
        c["stretch_p999"], c["squash_p001"], c["max_stretch"], c["min_squash"], c["worst_near_bone"],
        ("  seam %.3f m" % c["loop_seam_m"]) if "loop_seam_m" in c else ""))
for x in report["fail"]:
    print("RIGCHECK FAIL " + x)
for x in report["warn"]:
    print("RIGCHECK WARN " + x)
sys.exit(1 if report["fail"] else 0)
