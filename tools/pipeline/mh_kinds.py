"""The creatures on MakeHuman's body (mh_body.py <out> goblin|troll|yeti|corpse|brute): what makes them other
than a man. Each kind: the macro body, face and body targets (weights past 1 go further than
MakeHuman's own sliders), its bones' lengths and girths, its posture (both posed before the body
is baked, so the clips, turns from the rest pose, keep the stoop), a sculpt on top, its own skin.
They always wear their hides or fur (mh_creature_gear.py): no picture is made here.
"""
import math

import numpy as np
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree


def both(d):
    """l- and r- of a target."""
    return {f"{s}-{k}": w for k, w in d.items() for s in ("l", "r")}


KINDS = {
    # Small, wiry and pot-bellied, a big head with a hooked nose and long ears, short bandy legs.
    "goblin": {
        "height": 1.70,
        "macro": {"gender": 1.0, "age": 0.62, "muscle": 0.62, "weight": 0.42, "proportions": 0.25, "height": 0.45,
                  "race": {"asian": 0.2, "caucasian": 0.5, "african": 0.3}},
        "targets": {
            "head-triangular": 0.7, "head-age-incr": 0.6, "forehead-scale-vert-decr": 0.8, "forehead-trans-backward": 0.8,
            "nose-scale-vert-incr": 1.2, "nose-scale-depth-incr": 1.4, "nose-hump-incr": 1.3, "nose-point-down": 1.3, "nose-width1-decr": 0.6,
            "nose-flaring-incr": 0.9, "chin-prominent-incr": 1.3, "chin-width-decr": 0.9, "chin-height-incr": 0.3, "chin-prognathism-incr": 0.5,
            "mouth-scale-horiz-incr": 1.5, "mouth-angles-up": 0.6, "mouth-upperlip-volume-decr": 0.9, "mouth-lowerlip-volume-decr": 0.8,
            "mouth-laugh-lines-in": 0.8, "eyebrows-angle-down": 1.2, "eyebrows-trans-down": 0.5, "stomach-pregnant-incr": 0.42, "stomach-tone-decr": 0.4,
            "torso-scale-horiz-incr": 0.3,
            **both({"eye-scale-incr": 1.3, "eye-corner2-up": 1.0, "eye-bag-incr": 0.8, "cheek-bones-incr": 1.3, "cheek-volume-decr": 0.9, "cheek-inner-decr": 0.6,
                    "ear-shape-pointed": 0.8, "ear-lobe-decr": 0.8, "hand-fingers-length-incr": 0.8, "hand-fingers-diameter-incr": 0.6}),
        },
        "bones": {"head": (1.42, 1.32, 1.42), "neck_01": (1.05, 0.8, 1.05), "thigh": (0.95, 0.72, 0.95), "calf": (1.0, 0.74, 1.0), "foot": (1.25, 1.25, 1.25), "ball": (1.25, 1.25, 1.25),
                  "upperarm": (0.95, 1.0, 0.95), "lowerarm": (1.05, 1.08, 1.05), "hand": (1.28, 1.2, 1.28)},
        "turn": {"spine_01": 7, "spine_02": 9, "spine_03": 11, "neck_01": 10, "head": -34, "thigh": -14, "calf": 26, "foot": -12},
    },
    # Huge and heavy, stooped under its own shoulders, arms to its knees, a long drooping nose
    # and tusks from the lower jaw.
    "troll": {
        "height": 1.86,
        "macro": {"gender": 1.0, "age": 0.65, "muscle": 0.95, "weight": 0.78, "proportions": 0.15, "height": 0.6,
                  "race": {"asian": 0.0, "caucasian": 0.6, "african": 0.4}},
        "targets": {
            "head-square": 0.6, "head-fat-incr": 0.3, "forehead-scale-vert-decr": 1.0, "forehead-trans-backward": 1.2, "head-age-incr": 0.7,
            "nose-scale-vert-incr": 1.5, "nose-scale-depth-incr": 1.6, "nose-scale-horiz-incr": 1.4, "nose-volume-incr": 1.2, "nose-hump-incr": 1.2, "nose-point-down": 1.2,
            "chin-prognathism-incr": 1.6, "chin-prominent-incr": 1.0, "chin-width-incr": 1.4, "chin-bones-incr": 1.0, "chin-height-incr": 0.6,
            "mouth-scale-horiz-incr": 1.7, "mouth-angles-down": 0.8, "mouth-lowerlip-volume-incr": 0.6, "eyebrows-trans-down": 1.2, "eyebrows-angle-down": 0.8,
            "neck-scale-horiz-incr": 1.2, "neck-scale-depth-incr": 1.0, "neck-back-scale-depth-incr": 1.4, "stomach-pregnant-incr": 0.35, "stomach-tone-decr": 0.4,
            "torso-scale-horiz-incr": 1.0, "torso-scale-depth-incr": 0.8, "torso-vshape-incr": 0.6, "torso-muscle-dorsi-incr": 0.8,
            **both({"eye-scale-decr": 0.4, "eye-bag-incr": 1.0, "cheek-bones-incr": 1.0, "ear-shape-pointed": 0.8, "upperarm-shoulder-muscle-incr": 1.0, "lowerarm-muscle-incr": 1.0,
                    "hand-fingers-diameter-incr": 1.2, "hand-fingers-length-decr": 0.3}),
        },
        "bones": {"head": (1.08, 1.05, 1.1), "neck_01": (1.2, 0.8, 1.2), "spine_03": (1.12, 1.0, 1.1), "thigh": (1.12, 0.8, 1.12), "calf": (1.2, 0.8, 1.2), "foot": (1.4, 1.35, 1.4), "ball": (1.4, 1.35, 1.4),
                  "clavicle": (1.1, 1.12, 1.1), "upperarm": (1.12, 1.16, 1.12), "lowerarm": (1.22, 1.2, 1.22), "hand": (1.5, 1.4, 1.5)},
        "turn": {"spine_01": 9, "spine_02": 13, "spine_03": 16, "neck_01": 14, "head": -44, "thigh": -13, "calf": 24, "foot": -11},
    },
    # An ape of the snows: broad, long-armed, a dark bare face with a muzzle in white fur.
    "yeti": {
        "height": 1.84,
        "macro": {"gender": 1.0, "age": 0.5, "muscle": 0.95, "weight": 0.62, "proportions": 0.2, "height": 0.6,
                  "race": {"asian": 0.0, "caucasian": 0.3, "african": 0.7}},
        "targets": {
            "head-square": 0.4, "forehead-scale-vert-decr": 1.3, "forehead-trans-backward": 1.5, "nose-scale-depth-decr": 1.3, "nose-scale-vert-decr": 0.6, "nose-scale-horiz-incr": 1.2,
            "nose-flaring-incr": 1.3, "nose-point-up": 0.7, "chin-prominent-decr": 1.0, "chin-width-incr": 1.2, "chin-prognathism-incr": 0.6, "mouth-scale-horiz-incr": 1.9,
            "mouth-angles-down": 0.5, "mouth-upperlip-height-incr": 0.6, "mouth-philtrum-volume-incr": 1.0, "eyebrows-trans-down": 1.0, "neck-scale-horiz-incr": 1.4, "neck-back-scale-depth-incr": 1.2,
            "torso-scale-horiz-incr": 1.0, "torso-scale-depth-incr": 0.7, "torso-vshape-incr": 0.8,
            **both({"eye-scale-decr": 0.2, "ear-scale-decr": 1.0, "cheek-bones-incr": 0.8, "upperarm-shoulder-muscle-incr": 1.0, "hand-fingers-diameter-incr": 1.2}),
        },
        "bones": {"head": (1.12, 1.08, 1.12), "neck_01": (1.25, 0.75, 1.25), "spine_03": (1.12, 1.0, 1.08), "thigh": (1.1, 0.78, 1.1), "calf": (1.12, 0.8, 1.12), "foot": (1.35, 1.3, 1.35), "ball": (1.35, 1.3, 1.35),
                  "clavicle": (1.1, 1.1, 1.1), "upperarm": (1.1, 1.2, 1.1), "lowerarm": (1.18, 1.25, 1.18), "hand": (1.4, 1.35, 1.4)},
        "turn": {"spine_01": 7, "spine_02": 10, "spine_03": 12, "neck_01": 12, "head": -36, "thigh": -15, "calf": 27, "foot": -12},
    },
    # The walking dead (zombies, ghouls): starved, hollow-cheeked, the head hanging forward.
    "corpse": {
        "height": 1.82,
        "macro": {"gender": 1.0, "age": 0.72, "muscle": 0.34, "weight": 0.10, "proportions": 0.4, "height": 0.6,
                  "race": {"asian": 0.1, "caucasian": 0.8, "african": 0.1}},
        "targets": {
            "head-age-incr": 0.9, "head-fat-decr": 1.0, "nose-volume-decr": 0.9, "nose-scale-vert-decr": 0.4, "nose-width1-decr": 0.8, "nose-flaring-incr": 0.5,
            "mouth-upperlip-volume-decr": 1.2, "mouth-lowerlip-volume-decr": 1.2, "mouth-angles-down": 0.9, "mouth-laugh-lines-in": 1.0, "mouth-scale-horiz-incr": 0.6,
            "chin-bones-incr": 0.6, "eyebrows-trans-down": 0.3, "neck-scale-horiz-decr": 0.7, "neck-scale-depth-decr": 0.5, "stomach-pregnant-decr": 0.8,
            **both({"eye-push1-in": 1.2, "eye-push2-in": 1.0, "eye-bag-incr": 1.2, "cheek-bones-incr": 1.5, "cheek-volume-decr": 1.8, "cheek-inner-decr": 1.3,
                    "hand-fingers-length-incr": 0.8, "hand-fingers-diameter-decr": 0.8}),
        },
        "bones": {"hand": (1.08, 1.14, 1.08), "lowerarm": (0.92, 1.04, 0.92)},
        "turn": {"spine_01": 5, "spine_02": 8, "spine_03": 11, "neck_01": 14, "head": -26, "thigh": -7, "calf": 13, "foot": -6},
    },
    # The abomination: bloated, its parts from several bodies sewn together, the right arm a far bigger man's.
    "brute": {
        "height": 1.84,
        "macro": {"gender": 1.0, "age": 0.62, "muscle": 0.48, "weight": 1.0, "proportions": 0.1, "height": 0.55,
                  "race": {"asian": 0.1, "caucasian": 0.7, "african": 0.2}},
        "targets": {
            "head-fat-incr": 0.9, "head-square": 0.5, "forehead-scale-vert-decr": 0.9, "forehead-trans-backward": 1.0, "head-age-incr": 0.5,
            "nose-volume-decr": 0.5, "nose-point-up": 1.0, "nose-flaring-incr": 1.0, "nose-scale-vert-decr": 0.7, "nose-width1-incr": 0.6,
            "mouth-scale-horiz-incr": 1.5, "mouth-angles-down": 1.2, "mouth-lowerlip-volume-incr": 0.7, "mouth-laugh-lines-in": 1.0,
            "chin-prognathism-incr": 0.9, "chin-width-incr": 1.2, "eyebrows-trans-down": 1.0, "eyebrows-angle-down": 0.5,
            "neck-scale-horiz-incr": 1.5, "neck-scale-depth-incr": 1.2, "neck-back-scale-depth-incr": 1.2,
            "stomach-pregnant-incr": 1.25, "stomach-tone-decr": 1.0, "torso-scale-horiz-incr": 0.9, "torso-scale-depth-incr": 0.8,
            **both({"eye-scale-decr": 0.3, "eye-bag-incr": 1.2, "cheek-volume-incr": 0.9, "ear-scale-decr": 0.5, "hand-fingers-diameter-incr": 1.2, "hand-fingers-length-decr": 0.3}),
            "r-upperarm-shoulder-muscle-incr": 1.3, "r-lowerarm-muscle-incr": 1.3, "r-eye-scale-incr": 0.8,
        },
        "bones": {"head": (1.0, 0.95, 1.02), "neck_01": (1.25, 0.6, 1.25), "thigh": (1.12, 0.82, 1.12), "calf": (1.25, 0.82, 1.25), "foot": (1.35, 1.25, 1.35), "ball": (1.35, 1.25, 1.35),
                  "clavicle": (1.1, 1.15, 1.1), "clavicle_r": (1.2, 1.25, 1.2), "upperarm": (1.08, 1.06, 1.08), "upperarm_r": (1.42, 1.10, 1.42),
                  "lowerarm": (1.15, 1.08, 1.15), "lowerarm_r": (1.62, 1.16, 1.62), "hand": (1.3, 1.25, 1.3), "hand_r": (1.72, 1.55, 1.72)},
        "turn": {"spine_01": 2, "spine_02": 6, "spine_03": 13, "neck_01": 15, "head": -30, "thigh": -9, "calf": 16, "foot": -7},
    },
}
FINGERS = ("thumb", "index", "middle", "ring", "pinky")


def pose(kind, mrig, update):
    """The kind's bones (girth x, length, girth z) and posture on MPFB's rig (pose mode): turns are
    degrees forward (about the world's x), each on top of its parent's."""
    K = KINDS[kind]
    for b in mrig.data.bones:
        b.inherit_scale = "NONE"
    for pb in mrig.pose.bones:
        n = pb.name[:-2] if pb.name[-2:] in ("_l", "_r") else pb.name
        if n.split("_")[0] in FINGERS:
            n = "hand"
        side = n + pb.name[-2:]                    # (one side's own: the abomination's right arm)
        if side in K["bones"] or n in K["bones"]:
            pb.scale = K["bones"].get(side, K["bones"].get(n))
    for n in ("spine_01", "spine_02", "spine_03", "neck_01", "head", "thigh", "calf", "foot"):
        for m in (n, n + "_l", n + "_r"):
            pb = mrig.pose.bones.get(m)
            if pb is None or n not in K["turn"]:
                continue
            update()
            rest = pb.bone.matrix_local.to_quaternion()
            parent = pb.parent.matrix.to_quaternion() @ pb.parent.bone.matrix_local.to_quaternion().inverted() if pb.parent else Quaternion()
            q = Quaternion((1, 0, 0), math.radians(K["turn"][n]))
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = rest.inverted() @ parent.inverted() @ q @ pb.matrix.to_quaternion()
    update()


# Degrees each finger joint bends toward the palm: a fist about a shaft for the hand that holds a
# weapon (the right), the other half open; the yeti's both hooked for its claws.
CURL = {"goblin": {"r": (52, 62, 48), "l": (18, 26, 20)}, "troll": {"r": (50, 60, 46), "l": (18, 26, 20)}, "yeti": {"r": (14, 24, 22), "l": (14, 24, 22)},
        "corpse": {"r": (12, 30, 28), "l": (18, 36, 30)}, "brute": {"r": (52, 62, 48), "l": (20, 32, 26)}}


def curl(kind, mrig, update):
    """Bends the fingers (after the arms are down); -> each side's middle of the fist (rig space)."""
    B = mrig.pose.bones
    grip = {}
    for sd, bend in CURL[kind].items():
        update()
        line = (B["index_01_" + sd].head - B["pinky_01_" + sd].head).normalized()           # along the knuckles, forward
        inward = -1 if B["hand_" + sd].head.x > 0 else 1                                     # (the palms face the thighs)
        for f in FINGERS:
            for j in (1, 2, 3):
                pb = B[f"{f}_0{j}_{sd}"]
                update()
                deg = bend[j - 1] if f != "thumb" else (0, bend[1] * 0.45, bend[2] * 0.8)[j - 1]
                q = Quaternion(line, math.radians(deg))
                if (q @ Vector((0, 0, -1))).x * inward < 0:
                    q = q.inverted()
                rest = pb.bone.matrix_local.to_quaternion()
                parent = pb.parent.matrix.to_quaternion() @ pb.parent.bone.matrix_local.to_quaternion().inverted()
                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = rest.inverted() @ parent.inverted() @ q @ pb.matrix.to_quaternion()
        update()
        pts = [p for f in ("index", "middle", "ring") for p in (B[f"{f}_01_{sd}"].head, B[f"{f}_02_{sd}"].head, B[f"{f}_03_{sd}"].head, B[f"{f}_03_{sd}"].tail)]
        grip[sd] = sum((Vector(p) for p in pts), Vector()) / len(pts)
    return grip


def ss(lo, hi, x):
    t = np.clip((np.asarray(x, dtype=float) - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def parts(verts, edges):
    """The connected pieces of a set of vertices."""
    adj = {v: [] for v in verts}
    for a, b in edges:
        if a in adj and b in adj:
            adj[a].append(b)
            adj[b].append(a)
    seen, out = set(), []
    for v in adj:
        if v in seen:
            continue
        stack, bit = [v], []
        seen.add(v)
        while stack:
            q = stack.pop()
            bit.append(q)
            for o in adj[q]:
                if o not in seen:
                    seen.add(o)
                    stack.append(o)
        out.append(bit)
    return out


def sculpt(kind, V, FLAGS, EYE_SET, J, edges):
    """Moves the baked body's points (V, changed in place); -> landmarks for the gear."""
    skin = np.array([i not in EYE_SET for i in range(len(V))])
    lips = V[list(FLAGS["lips"])]
    mouth = np.array((0.0, lips[:, 1].min(), lips[:, 2].mean()))
    eyes = [V[list(FLAGS[k])].mean(0) for k in ("eye_l", "eye_r")]
    ez = (eyes[0][2] + eyes[1][2]) / 2
    face = [i for i in range(len(V)) if skin[i] and abs(V[i][0]) < 0.006 and mouth[2] + 0.008 < V[i][2] < ez]
    nose = V[min(face, key=lambda i: V[i][1])].copy()

    def push(c, r, d, only=None):
        w = np.exp(-(np.linalg.norm((V - c) / r, axis=1)) ** 2) * skin
        if only is not None:
            w = w * only
        V[:] = V + w[:, None] * np.array(d)

    head = np.array(J["Head"])
    hs = abs(eyes[0][0] - eyes[1][0]) / 0.063          # (how big this head is, a man's 1)
    if kind == "goblin":
        push(nose, np.array((0.016, 0.03, 0.02)) * hs, (0, -0.030 * hs, -0.020 * hs))
        push(nose + np.array((0, 0.012, 0.024)) * hs, 0.016 * hs, (0, -0.010 * hs, 0.004))         # the hook's hump
    elif kind == "troll":
        push(nose, np.array((0.024, 0.035, 0.026)) * hs, (0, -0.036 * hs, -0.036 * hs))
        push(nose + np.array((0, 0.014, 0.03)) * hs, 0.024 * hs, (0, -0.016 * hs, 0))
    elif kind == "yeti":
        push(mouth, np.array((0.045, 0.05, 0.036)) * hs, (0, -0.034 * hs, -0.004))                # the muzzle
        push(np.array((0, nose[1], mouth[2] - 0.035 * hs)), np.array((0.035, 0.05, 0.025)) * hs, (0, -0.014 * hs, 0))
    elif kind == "corpse":
        for e in eyes:                                                                            # deep sockets
            push(np.array((e[0], e[1] - 0.012, e[2] - 0.016 * hs)), np.array((0.020, 0.022, 0.012)) * hs, (0, 0.007 * hs, 0))
            push(np.array((e[0] * 1.45, mouth[1] + 0.030 * hs, mouth[2] + 0.014 * hs)), np.array((0.020, 0.03, 0.024)) * hs, (-0.011 * hs * np.sign(e[0]), 0.008 * hs, 0))     # hollow cheeks
    elif kind == "brute":                                                                         # the belly, hanging over the belt
        S = np.array(J["Spine"])
        front = V[(np.abs(V[:, 0]) < 0.05) & (np.abs(V[:, 2] - S[2]) < 0.04)][:, 1].min()
        arm = np.abs(V[:, 0]) > np.abs(np.array(J["LeftUpperArm"])[0]) - 0.01
        push(np.array((0.0, front + 0.02, S[2] + 0.12)), np.array((0.21, 0.24, 0.15)), (0, -0.12, -0.035), ~arm)
        push(np.array((0.0, front + 0.04, S[2] + 0.04)), np.array((0.22, 0.18, 0.08)), (0, -0.03, -0.03), ~arm)
        for sg in (1, -1):                                                                        # rolls at the sides
            push(np.array((sg * 0.19, front + 0.17, S[2] + 0.06)), np.array((0.09, 0.16, 0.10)), (sg * 0.045, 0, -0.02), ~arm)
        for sg in (1, -1):                                                                        # and a chest that sags
            push(np.array((sg * 0.10, front + 0.03, np.array(J["UpperChest"])[2] - 0.03)), np.array((0.08, 0.12, 0.07)), (0, -0.035, -0.03), ~arm)
    if kind != "goblin":
        for e in eyes:                                                                            # the brow's ridge
            push(np.array((e[0], e[1] - 0.012, e[2] + 0.022 * hs)), np.array((0.026, 0.022, 0.011)) * hs, (0, -0.013 * hs, -0.003))
        push(np.array((0, eyes[0][1] - 0.014, ez + 0.022 * hs)), np.array((0.02, 0.022, 0.012)) * hs, (0, -0.010 * hs, -0.003))
    # The ears drawn out: long and pointed, out, back and up.
    long_, way = {"goblin": (0.135, (0.86, 0.42, 0.34)), "troll": (0.07, (0.8, 0.55, 0.25)), "yeti": (0.0, (1, 0, 0)), "corpse": (0.0, (1, 0, 0)), "brute": (0.0, (1, 0, 0))}[kind]
    if long_:
        for bit in sorted(parts(FLAGS["ears"], edges), key=len)[-2:]:
            sg = 1 if V[bit][:, 0].mean() > 0 else -1
            d = np.array((way[0] * sg, way[1], way[2]))
            d /= np.linalg.norm(d)
            P = V[bit]
            t = (P - P.mean(0)) @ np.array((0.45 * sg, 0.35, 0.82))                               # (its own top goes furthest)
            t = (t - t.min()) / (t.max() - t.min())
            axis = P[np.argsort(t)[len(t) // 4]]
            thin = 1 - 0.55 * t ** 1.5
            rel = P - axis
            along = (rel @ d)[:, None] * d
            root = ss(0.0, 0.3, t)[:, None]
            P = P * (1 - root) + (axis + along + (rel - along) * thin[:, None]) * root
            V[bit] = P + d * (long_ * t ** 1.25)[:, None]
    nails = []
    for key, where in (("fingernails", "Hand"), ("toenails", "Foot")):
        for bit in parts(FLAGS[key], edges):
            P = V[bit]
            if len(bit) < 3:
                continue
            side = "Left" if P[:, 0].mean() > 0 else "Right"
            r = np.linalg.norm(P - np.array(J[side + where]), axis=1)
            d = P[np.argmax(r)] - P[np.argmin(r)]
            nails.append({"at": P.mean(0).tolist(), "way": (d / np.linalg.norm(d)).tolist(), "size": float(np.linalg.norm(d)), "bone": side + ("Hand" if where == "Hand" else "Toes")})
    lips = V[list(FLAGS["lips"])]
    face = [i for i in range(len(V)) if skin[i] and abs(V[i][0]) < 0.008 and lips[:, 2].min() < V[i][2] < ez]
    return {"nails": nails, "nose": V[min(face, key=lambda i: V[i][1])].tolist(), "eyes": [e.tolist() for e in eyes], "scale": hs,
            "lips": {"top": float(lips[:, 2].max()), "bottom": float(lips[:, 2].min()), "corner": lips[np.argmax(lips[:, 0])].tolist(), "front": float(lips[:, 1].min()),
                     "points": lips.tolist()}}


# --- the skin -------------------------------------------------------------------------------------
def vnoise(p):
    """Value noise in [-1, 1] at points p (n, 3), lattice 1."""
    i = np.floor(p)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                q = i + np.array([dx, dy, dz])
                h = np.sin(q[:, 0] * 127.1 + q[:, 1] * 311.7 + q[:, 2] * 74.7) * 43758.5453
                h = (h - np.floor(h)) * 2 - 1
                out = out + h * (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
    return out


def openness(body, V, rays=36, reach=0.16):
    """Per vertex how open it is (1 open, 0 shut in): the creases' shade."""
    tree = BVHTree.FromPolygons([tuple(p) for p in V], [tuple(p.vertices) for p in body.data.polygons])
    rng = np.random.default_rng(5)
    dirs = rng.normal(size=(rays, 3))
    dirs /= np.linalg.norm(dirs, axis=1)[:, None]
    body.data.update()
    out = np.ones(len(V))
    for i, v in enumerate(body.data.vertices):
        n = v.normal
        got = 0.0
        for d in dirs:
            d = Vector(d)
            if d.dot(n) < 0:
                d = -d
            h = tree.ray_cast(Vector(V[i]) + n * 0.002, (d + n * 0.4).normalized(), reach)[3]
            if h is not None:
                got += 1 - h / reach
        out[i] = 1 - got / rays
    return out


def paint(kind, body, V, FLAGS, EYE_SET, size, dominant, marks, J):
    """The kind's skin texture (size x size x 3, sRGB): from every texel's place on the body."""
    me = body.data
    me.calc_loop_triangles()
    uvl = me.uv_layers.active.data
    open_ = openness(body, V)
    dom = [dominant(v) for v in me.vertices]
    chan = np.zeros((len(V), 8))                   # x y z open lips nails head limb-ends
    chan[:, :3], chan[:, 3] = V, open_
    chan[list(FLAGS["lips"]), 4] = 1
    chan[list(FLAGS["fingernails"] | FLAGS["toenails"]), 5] = 1
    chan[[i for i, d in enumerate(dom) if d == "Head"], 6] = 1
    chan[[i for i, d in enumerate(dom) if d.endswith(("Hand", "Foot", "Toes"))], 7] = 1
    chan = np.concatenate([chan, np.array([tuple(v.normal) for v in me.vertices])], axis=1)
    A = np.zeros((size, size, chan.shape[1]), dtype=np.float32)
    cov = np.zeros((size, size), dtype=bool)
    for t in me.loop_triangles:
        if any(vi in EYE_SET for vi in t.vertices):
            continue
        uv = np.array([tuple(uvl[li].uv) for li in t.loops]) * size
        x0, y0 = np.maximum(np.floor(uv.min(0)).astype(int) - 2, 0)
        x1, y1 = np.minimum(np.ceil(uv.max(0)).astype(int) + 2, size - 1)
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
        e = 1.6 / math.sqrt(abs(den))              # (a texel or two over the edge: no seams)
        inside = (w0 > -1e-6) & (w1 > -1e-6) & (w2 > -1e-6)
        m = (w0 > -e) & (w1 > -e) & (w2 > -e)
        yy, xx = gy.astype(int), gx.astype(int)
        m &= inside | ~cov[yy, xx]
        if not m.any():
            continue
        vs = list(t.vertices)
        A[yy[m], xx[m]] = w0[m, None] * chan[vs[0]] + w1[m, None] * chan[vs[1]] + w2[m, None] * chan[vs[2]]
        cov[yy[inside], xx[inside]] = True
    hit = np.abs(A).sum(-1) > 0
    a = A[hit].astype(float)
    P, op, lip, nail, head, ends, N = a[:, :3], np.clip(a[:, 3], 0, 1), a[:, 4], a[:, 5], np.clip(a[:, 6], 0, 1), np.clip(a[:, 7], 0, 1), a[:, 8:11]
    col = SKINS[kind](P, op, lip, nail, head, ends, N, marks, J)
    img = np.zeros((size, size, 3))
    img[:] = np.median(col, axis=0)
    img[hit] = np.clip(col, 0.01, 1)
    return img


def mix(a, b, t):
    return a * (1 - t[:, None]) + np.array(b) * t[:, None]


def near(P, c, r):
    return np.exp(-(np.linalg.norm(P - np.array(c), axis=1) / r) ** 2)


def spots(P, size, cut, seed=0.0):
    """Round-ish spots about size m across, scattered (cut: rarer toward 1)."""
    return ss(cut, cut + 0.12, vnoise(P / size + seed) * 0.8 + 0.2 * vnoise(P / size * 2.7 + seed))


def wrinkles(P, N, size, seed=0.0):
    """Thin creases running across the body, wavering."""
    q = P[:, 2] / size + 1.6 * vnoise(P / (size * 5) + seed) + 0.5 * vnoise(P / (size * 1.7) + seed)
    return (1 - np.abs((q - np.floor(q)) * 2 - 1)) ** 7


def common(c, P, op, nail, ends, N, ao_tint, k_ao=0.75):
    c = c * (1 + 0.10 * vnoise(P / 0.09)[:, None] + 0.08 * vnoise(P / 0.025 + 9)[:, None] + 0.07 * vnoise(P / 0.006 + 3)[:, None])
    c = c * (1 - 0.16 * (wrinkles(P, N, 0.014) * (0.35 + 0.65 * ends) * ss(-0.2, 0.5, vnoise(P / 0.05 + 5)))[:, None])
    shade = (1 - op)[:, None] * k_ao
    return c * (1 - shade * (1 - np.array(ao_tint)))


def eye_ring(P, marks, r):
    return np.clip(sum(near(P, e, r * marks["scale"]) for e in marks["eyes"]), 0, 1)


def goblin_skin(P, op, lip, nail, head, ends, N, marks, J):
    c = np.tile(np.array((0.41, 0.50, 0.22)), (len(P), 1))
    back = ss(-0.2, 0.7, N[:, 1])
    c = mix(c, (0.29, 0.37, 0.15), back * 0.75)                                        # the back darker, the belly paler
    belly = ss(0.1, 0.8, -N[:, 1]) * (1 - head) * (1 - ends) * ss(0.16, 0.05, np.abs(P[:, 0]))
    c = mix(c, (0.60, 0.61, 0.36), belly * 0.65)
    hs = marks["scale"]
    ears = ss(0.075, 0.17, np.abs(P[:, 0])) * head
    c = mix(c, (0.56, 0.36, 0.22), ears * 0.7)                                         # reddish ears, nose and knuckles
    c = mix(c, (0.60, 0.36, 0.22), near(P, marks["nose"], 0.03 * hs) * 0.75)
    c = mix(c, (0.50, 0.42, 0.22), ends * 0.35)
    c = mix(c, (0.20, 0.22, 0.10), eye_ring(P, marks, 0.024) * 0.75)
    c = mix(c, (0.22, 0.28, 0.10), spots(P, 0.030, 0.42) * 0.55)
    c = mix(c, (0.17, 0.17, 0.08), spots(P, 0.009, 0.62, 31.0) * 0.7)
    c = mix(c, (0.64, 0.62, 0.36), spots(P, 0.013, 0.66, 77.0) * 0.5)                  # warts
    c = mix(c, (0.30, 0.20, 0.15), lip * 0.7)
    c = mix(c, (0.22, 0.17, 0.10), nail * 0.9)
    return common(c, P, op, nail, ends, N, (0.35, 0.33, 0.22))


def troll_skin(P, op, lip, nail, head, ends, N, marks, J):
    c = np.tile(np.array((0.40, 0.52, 0.60)), (len(P), 1))
    back = ss(-0.3, 0.7, N[:, 1])
    c = mix(c, (0.25, 0.35, 0.45), back * 0.8)
    belly = ss(0.1, 0.8, -N[:, 1]) * (1 - head) * (1 - ends) * ss(0.24, 0.06, np.abs(P[:, 0]))
    c = mix(c, (0.64, 0.71, 0.73), belly * 0.7)
    hs = marks["scale"]
    c = mix(c, (0.52, 0.42, 0.50), near(P, marks["nose"], 0.04 * hs) * 0.75)           # a frostbitten nose, ears and knuckles
    c = mix(c, (0.44, 0.40, 0.50), ss(0.08, 0.15, np.abs(P[:, 0])) * head * 0.6)
    c = mix(c, (0.30, 0.34, 0.45), ends * 0.55)
    c = mix(c, (0.16, 0.20, 0.28), eye_ring(P, marks, 0.022) * 0.8)
    c = mix(c, (0.22, 0.32, 0.42), spots(P, 0.05, 0.30) * 0.6)
    c = mix(c, (0.16, 0.22, 0.30), spots(P, 0.012, 0.6, 31.0) * 0.6)
    rime = ss(0.15, 0.6, vnoise(P / 0.03 + 50) * 0.6 + 0.4 * vnoise(P / 0.008 + 20)) * ss(0.1, 0.8, N[:, 2])      # rime on what looks up
    c = mix(c, (0.86, 0.92, 0.96), rime * 0.75)
    c = mix(c, (0.26, 0.24, 0.32), lip * 0.7)
    c = mix(c, (0.13, 0.13, 0.15), nail * 0.9)
    return common(c, P, op, nail, ends, N, (0.30, 0.34, 0.42), 0.85)


def yeti_skin(P, op, lip, nail, head, ends, N, marks, J):
    c = np.tile(np.array((0.27, 0.32, 0.38)), (len(P), 1))
    c = mix(c, (0.62, 0.66, 0.70), (1 - head) * (1 - ends) * 0.8)                      # (under the fur: pale, so no dark shows through)
    c = mix(c, (0.36, 0.42, 0.49), near(P, (0, marks["lips"]["front"], marks["lips"]["top"]), 0.06) * 0.6)
    c = mix(c, (0.12, 0.14, 0.18), eye_ring(P, marks, 0.024) * 0.8)
    c = mix(c, (0.15, 0.17, 0.21), near(P, marks["nose"], 0.02 * marks["scale"]) * 0.6)
    c = mix(c, (0.17, 0.20, 0.25), spots(P, 0.02, 0.35) * 0.5)
    c = mix(c, (0.10, 0.11, 0.14), lip * 0.8)
    c = mix(c, (0.08, 0.08, 0.09), nail * 0.9)
    return common(c, P, op, nail, ends, N, (0.35, 0.36, 0.42))


def corpse_skin(P, op, lip, nail, head, ends, N, marks, J):
    c = np.tile(np.array((0.56, 0.56, 0.47)), (len(P), 1))
    c = mix(c, (0.42, 0.47, 0.36), ss(-0.1, 0.5, vnoise(P / 0.11 + 4)) * 0.8)            # greenish, in clouds
    c = mix(c, (0.40, 0.34, 0.40), ss(0.1, 0.55, vnoise(P / 0.07 + 40)) * 0.6)           # livid patches
    vein = (1 - np.abs(vnoise(P / 0.045 + 70) + 0.35 * vnoise(P / 0.015 + 71))) ** 14
    c = mix(c, (0.27, 0.28, 0.32), vein * 0.5)
    c = mix(c, (0.13, 0.10, 0.10), eye_ring(P, marks, 0.023) * 0.9)
    c = mix(c, (0.30, 0.22, 0.20), near(P, marks["nose"], 0.014 * marks["scale"]) * 0.7)
    c = mix(c, (0.28, 0.20, 0.17), ends * 0.55)                                          # earth on the hands and feet
    rot = ss(0.30, 0.42, vnoise(P / 0.05 + 90) * 0.75 + 0.25 * vnoise(P / 0.012 + 91))      # open sores, dark round the edge
    rim = ss(0.20, 0.30, vnoise(P / 0.05 + 90) * 0.75 + 0.25 * vnoise(P / 0.012 + 91))
    c = mix(c, (0.22, 0.17, 0.12), rim * 0.8)
    c = mix(c, (0.30, 0.07, 0.05), rot * 0.85)
    front = near(P, (0, marks["lips"]["front"], marks["lips"]["bottom"] - 0.01), 0.045 * marks["scale"])
    c = mix(c, (0.24, 0.05, 0.035), front * ss(-0.15, 0.25, vnoise(P / 0.012 + 20)) * 0.9)     # old blood round the mouth
    c = mix(c, (0.20, 0.10, 0.09), lip * 0.8)
    c = mix(c, (0.15, 0.12, 0.08), nail * 0.9)
    return common(c, P, op, nail, ends, N, (0.30, 0.28, 0.26), 0.95)


# The abomination's patches: where each lies (a joint, metres off it: left, back, up) and which of the
# skins it is cut from. Every point of the body belongs to the nearest; they are sewn where two meet
# (the threads themselves: mh_creature_gear.py, by the same seams).
PATCHES = [("Head", (0.05, -0.05, 0.05), 0), ("Head", (-0.06, -0.04, 0.10), 3), ("Head", (-0.03, -0.08, -0.03), 4), ("Head", (0.0, 0.10, 0.06), 1),
           ("UpperChest", (0.13, -0.10, 0.02), 1), ("UpperChest", (-0.12, -0.10, 0.06), 2), ("UpperChest", (0.10, 0.14, 0.05), 4), ("UpperChest", (-0.12, 0.14, -0.02), 0),
           ("Spine", (0.12, -0.20, 0.03), 4), ("Spine", (-0.10, -0.22, 0.07), 0), ("Spine", (-0.05, -0.20, -0.14), 1), ("Spine", (0.22, 0.02, 0.0), 2), ("Spine", (-0.23, 0.02, 0.02), 3), ("Spine", (0.02, 0.18, 0.0), 2),
           ("LeftUpperArm", (0.02, 0, -0.09), 3), ("LeftLowerArm", (0.0, 0, -0.03), 0), ("LeftHand", (0, 0, 0.02), 2),
           ("RightUpperArm", (-0.02, 0, -0.05), 1), ("RightLowerArm", (0, 0, 0.06), 4), ("RightLowerArm", (0, 0, -0.15), 2), ("RightHand", (0, 0, -0.08), 1),
           ("LeftUpperLeg", (0, 0, -0.15), 0), ("LeftLowerLeg", (0, 0, -0.10), 4), ("LeftFoot", (0, -0.05, 0), 1),
           ("RightUpperLeg", (0, 0, -0.15), 2), ("RightLowerLeg", (0, 0, -0.16), 3), ("RightFoot", (0, -0.05, 0), 0)]
PATCH_TONES = np.array(((0.55, 0.51, 0.41), (0.45, 0.46, 0.36), (0.54, 0.42, 0.37), (0.43, 0.40, 0.40), (0.60, 0.56, 0.49)))


def patches(P, J):
    """Per point: its patch, the next nearest one, and about how far (m) the seam between them is."""
    S = np.array([np.array(J[j]) + np.array(o) for j, o, _ in PATCHES])
    Q = P + 0.022 * np.stack([vnoise(P / 0.11 + k * 17.0) for k in range(3)], axis=1)
    D = np.stack([np.linalg.norm(Q - s, axis=1) for s in S], axis=1)
    o = np.argsort(D, axis=1)[:, :2]
    i = np.arange(len(P))
    a, b = D[i, o[:, 0]], D[i, o[:, 1]]
    return o[:, 0], o[:, 1], (b * b - a * a) / (2 * np.linalg.norm(S[o[:, 0]] - S[o[:, 1]], axis=1))


def brute_skin(P, op, lip, nail, head, ends, N, marks, J):
    mine, _, gap = patches(P, J)
    c = PATCH_TONES[np.array([p[2] for p in PATCHES])[mine]]
    c = mix(c, (0.37, 0.38, 0.28), ss(0.0, 0.55, vnoise(P / 0.10 + 4)) * 0.4)
    c = mix(c, (0.37, 0.28, 0.32), ss(0.15, 0.6, vnoise(P / 0.07 + 40)) * 0.45)           # bruises
    vein = (1 - np.abs(vnoise(P / 0.05 + 70) + 0.35 * vnoise(P / 0.016 + 71))) ** 16
    c = mix(c, (0.27, 0.25, 0.34), vein * 0.55)
    c = mix(c, (0.20, 0.13, 0.13), eye_ring(P, marks, 0.022) * 0.8)
    c = mix(c, (0.50, 0.19, 0.16), (1 - ss(0.003, 0.022, gap)) * (0.55 + 0.35 * ss(-0.4, 0.4, vnoise(P / 0.02 + 8))))       # inflamed along the seams,
    c = mix(c, (0.13, 0.03, 0.025), 1 - ss(0.0015, 0.0045, gap))                         # the seam itself dark
    c = mix(c, (0.30, 0.13, 0.10), ss(0.42, 0.75, vnoise(P / 0.06 + 90) * 0.6 + vnoise(P / 0.02 + 91) * 0.4 + 0.2 * vnoise(P / 0.007)) * 0.6)
    c = mix(c, (0.26, 0.17, 0.14), ends * 0.35)
    c = mix(c, (0.30, 0.13, 0.12), lip * 0.7)
    c = mix(c, (0.17, 0.13, 0.09), nail * 0.9)
    return common(c, P, op, nail, ends, N, (0.34, 0.26, 0.24), 0.95)


SKINS = {"brute": brute_skin, "corpse": corpse_skin, "goblin": goblin_skin, "troll": troll_skin, "yeti": yeti_skin}
