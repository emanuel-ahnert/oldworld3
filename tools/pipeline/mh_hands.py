#!/usr/bin/env python3
"""Hands that close: gives the MakeHuman bodies and gloves two blend shapes, "fist_r" and "fist_l"
(the fingers bent round a grip, the thumb over them), and lets the open hands hang a little bent
instead of spread flat. The game's skeleton has no finger bones, so the bend is worked out here
from MakeHuman's own finger joints and weights. Run after mh_body.py wrote a body or gloves:

  blender -b --python tools/pipeline/mh_body.py -- <work> <male|female|boy|girl> hands    (<work>/hands.npz)
  python3 tools/pipeline/mh_hands.py <work>/hands.npz <body.glb> [gear/leather_hands.glb ...]

Prints where the grip's middle is from the wrist (Humanoid.MH_GRIPS). A file done already is refused.
"""
import json
import math
import struct
import sys

import numpy as np

HANDLE, FLESH = 0.0155, 0.0105             # m: a grip's radius, a finger's half thickness (a man's hand)
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

D = np.load(sys.argv[1])
V, W, AT, WRIST = D["V"], D["W"], D["at"], D["wrist"]
SIZE = np.linalg.norm(AT[1, 2, 0, 0] - WRIST[1]) / 0.117         # (this hand to the man's)


def turn(axis, a):
    x, y, z = np.array(axis, dtype=float) / np.linalg.norm(axis)
    c, s = math.cos(a), math.sin(a)
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


def onto(a, b):
    """The shortest turn of direction a to b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    ax = np.cross(a, b)
    if np.linalg.norm(ax) < 1e-9:
        return np.eye(3)
    return turn(ax, math.atan2(np.linalg.norm(ax), a @ b))


def grip_at(s):
    """The handle's middle in hand s (0 left, 1 right); it runs along y."""
    inward = -np.sign(WRIST[s][0])
    return WRIST[s] + np.array((inward * 0.0235, -0.016, -0.121)) * SIZE


def bend(s, how):
    """-> 16 (R, t) for hand s: the hand, then each finger's three bones. how: "fist" or "rest"."""
    inward = -np.sign(WRIST[s][0])
    C, R_ = grip_at(s), (HANDLE + FLESH) * SIZE
    out = [(np.eye(3), np.zeros(3))]
    ring = []
    for f in range(5):
        j = [AT[s, f, k, 0] for k in range(3)] + [AT[s, f, 2, 1]]
        seg = [j[k + 1] - j[k] for k in range(3)]
        ln = [np.linalg.norm(q) for q in seg]
        turns, at = [], [j[0]]
        if f == 0:
            if how == "rest":
                out += [(np.eye(3), np.zeros(3))] * 3
                continue
            # The thumb: reaching across, over the first two fingers (cyclic coordinate descent).
            goal = C + np.array((inward * 0.036, -0.020, 0.010)) * SIZE
            p = [q.copy() for q in j]
            rs = [np.eye(3)] * 3
            for _ in range(30):
                for k in (2, 1, 0):
                    q = onto(p[3] - p[k], goal - p[k])
                    ang = math.acos(np.clip((np.trace(q) - 1) / 2, -1, 1))
                    if ang > 1e-6:
                        ax = np.array((q[2, 1] - q[1, 2], q[0, 2] - q[2, 0], q[1, 0] - q[0, 1]))
                        q = turn(ax, min(ang, 0.10 if k else 0.20))
                    for m in range(k + 1, 4):
                        p[m] = p[k] + q @ (p[m] - p[k])
                    for m in range(k, 3):
                        rs[m] = q @ rs[m]
            turns, at = rs, p[:3]
        else:
            # Less spread, then each bone turned about y till it lies along the handle.
            straight = seg[0].copy()
            straight[1] *= 0.35 if how == "fist" else 0.6
            un = onto(seg[0], straight)
            last = None
            before = ring
            for k in range(3):
                d = un @ seg[k]
                was = math.atan2(d[0] * inward, -d[2])              # 0 straight down, 90 degrees to the palm's side
                if how == "rest":
                    th = was + math.radians((10 + 3 * f, 26 + 5 * f, 38 + 7 * f)[k])
                else:
                    a = at[k]
                    # Closed like a real finger: bent further until the bone meets the handle.
                    c = np.array(((C[0] - a[0]) * inward, C[2] - a[2]))
                    long_ = ln[k] * (1.35 if k < 2 else 1.0)
                    need = min(R_, np.linalg.norm(c) * 0.97) - 1e-4       # (a joint nearer than that already: as it is)

                    def clear(t_):
                        u = np.array((math.sin(t_), -math.cos(t_)))
                        return np.linalg.norm(c - u * np.clip(c @ u, 0, long_)) >= need
                    th = was if last is None else last
                    stop = th + math.radians((70, 100, 75)[k])
                    while not clear(th) and th > stop - math.radians(200):
                        th -= math.radians(1)
                    while th < stop and clear(th + math.radians(1)):
                        th += math.radians(1)
                    if f == 4:
                        th = before[k] - math.radians((10, 4, 0)[k])          # (too short to reach round: with its neighbour)
                    ring = (ring if k else []) + [th]
                    if sys.argv[2:3] == ["-v"]:
                        print("  finger", f, "joint", k + 1, "at", round(math.degrees(th)))
                last = th
                r = turn((0, 1, 0), 0) if abs(th - was) < 1e-9 else turn((0, -inward, 0), th - was)
                if (r @ np.array((0, 0, -1.0)))[0] * inward < 0:
                    r = r.T
                turns.append(r @ un)
                at.append(at[k] + turns[k] @ seg[k])
        for k in range(3):
            out.append((turns[k], at[k] - turns[k] @ j[k]))
    return out


BENDS = {(s, how): bend(s, how) for s in (0, 1) for how in ("rest", "fist")}


def pose(P, N, w, pick):
    """P, N moved by the weights w (n, 32); pick: what each hand does."""
    R = np.zeros((len(P), 3, 3))
    t = np.zeros((len(P), 3))
    for s in (0, 1):
        for b, (r, o) in enumerate(BENDS[(s, pick[s])]):
            R += w[:, s * 16 + b, None, None] * r
            t += w[:, s * 16 + b, None] * o
    n = np.einsum("nij,nj->ni", R, N)
    return np.einsum("nij,nj->ni", R, P) + t, n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)


near = np.linalg.norm(V - WRIST[(V[:, 0] < 0).astype(int)], axis=1) < 0.30 * SIZE
HV, HW = V[near], W[near]
HW = HW / np.maximum(HW.sum(1), 1e-9)[:, None]


def weights(P):
    """The finger weights of any point (a glove's) from the body's nearest few."""
    out = np.zeros((len(P), 32))
    out[np.arange(len(P)), np.where(P[:, 0] > 0, 0, 16)] = 1.0
    side = WRIST[(P[:, 0] < 0).astype(int)]
    for i in np.nonzero(np.linalg.norm(P - side, axis=1) < 0.30 * SIZE)[0]:
        d = np.linalg.norm(HV - P[i], axis=1)
        k = np.argpartition(d, 4)[:4]
        q = 1 / (d[k] + 1e-5) ** 2
        out[i] = (HW[k] * q[:, None]).sum(0) / q.sum()
    return out


for path in [p_ for p_ in sys.argv[2:] if p_ != "-v"]:
    data = open(path, "rb").read()
    n = struct.unpack_from("<I", data, 12)[0]
    js = json.loads(data[20:20 + n])
    blob = bytearray(data[28 + n:])
    assert "EXT_meshopt_compression" not in js.get("extensionsUsed", []), path + ": compressed"

    def view(i):
        a = js["accessors"][i]
        v = js["bufferViews"][a["bufferView"]]
        t, w = np.dtype(TYPES[a["componentType"]]), WIDE[a["type"]]
        return np.ndarray((a["count"], w), t, blob, v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride", t.itemsize * w), t.itemsize))

    new = bytearray()
    start = len(blob) + (-len(blob)) % 4

    def put(arr):
        new.extend(b"\0" * (-len(new) % 4))
        js["bufferViews"].append({"buffer": 0, "byteOffset": start + len(new), "byteLength": arr.nbytes})
        new.extend(arr.tobytes())
        return len(js["bufferViews"]) - 1

    def sparse(d, bounds):
        """A target's accessor: only the points that move."""
        d = d.astype(np.float32)
        ids = np.nonzero(np.abs(d).max(1) > 1e-6)[0].astype(np.uint32)
        if len(ids) == 0:
            ids = np.zeros(1, np.uint32)
        a = {"componentType": 5126, "count": len(d), "type": "VEC3",
             "sparse": {"count": len(ids), "indices": {"bufferView": put(ids), "componentType": 5125}, "values": {"bufferView": put(d[ids])}}}
        if bounds:
            a["min"], a["max"] = np.minimum(d.min(0), 0).tolist(), np.maximum(d.max(0), 0).tolist()
        js["accessors"].append(a)
        return len(js["accessors"]) - 1

    edits = []
    for mesh in js["meshes"]:
        names = mesh.setdefault("extras", {}).setdefault("targetNames", [])
        assert "fist_r" not in names, path + ": done already"
        for pr in mesh["primitives"]:
            at = pr["attributes"]
            gp, gn = view(at["POSITION"]), view(at["NORMAL"])
            P = np.stack([gp[:, 0], -gp[:, 2], gp[:, 1]], 1).astype(float)
            N = np.stack([gn[:, 0], -gn[:, 2], gn[:, 1]], 1).astype(float)
            w = weights(P)
            back = lambda q: np.stack([q[:, 0], q[:, 2], -q[:, 1]], 1)      # noqa: E731
            rest, rest_n = pose(P, N, w, ("rest", "rest"))
            for pick in (("rest", "fist"), ("fist", "rest")):
                p, q = pose(P, N, w, pick)
                pr.setdefault("targets", []).append({"POSITION": sparse(back(p - rest), True), "NORMAL": sparse(back(q - rest_n), False)})
            if "TANGENT" in at:
                gt = view(at["TANGENT"])
                _, t = pose(P, np.stack([gt[:, 0], -gt[:, 2], gt[:, 1]], 1).astype(float), w, ("rest", "rest"))
                moved = np.abs(rest - P).max(1) > 1e-6
                gt[moved, :3] = back(t)[moved]
            gp[:], gn[:] = back(rest), back(rest_n)
            js["accessors"][at["POSITION"]]["min"], js["accessors"][at["POSITION"]]["max"] = gp.min(0).tolist(), gp.max(0).tolist()
        names += ["fist_r", "fist_l"]
        mesh["weights"] = [0.0] * len(names)
    for nd in js["nodes"]:
        nd.pop("weights", None)
    blob.extend(b"\0" * (start - len(blob)))
    blob.extend(new)
    blob.extend(b"\0" * (-len(blob) % 4))
    js["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(js, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print("HANDS", path, "%+d KB" % ((28 + len(text) + len(blob) - len(data)) // 1024))
for s, name in ((1, "right"), (0, "left")):
    g = grip_at(s) - WRIST[s]
    print("GRIP", name, [round(float(c), 3) for c in (g[0], g[2], -g[1])])
