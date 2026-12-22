"""Another face for a MakeHuman body: a blend shape written into its body.glb.

  blender -b --python tools/pipeline/mh_face.py -- <male/body.glb> <male>

mh_body.py makes one body for each sex. A hero with a face of his own (Player.FACES) gets it here:
MPFB's face targets applied to the same base mesh, the difference mapped onto the finished body
(only the face: it fades out toward the hairline and the neck, so hair and headgear still fit) and
added to the glb as a morph target, bones and clips left as they are. Run it after mh_body.py and
skin_bake.py (a freshly built body.glb has none).

native: the shaman's; high broad cheekbones, a strong nose with a high bridge, a wide jaw, fuller lips.
"""
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

import common  # noqa: E402
from bl_ext.blender_org.mpfb.services.humanservice import HumanService  # noqa: E402
from bl_ext.blender_org.mpfb.services.targetservice import TargetService  # noqa: E402

a = common.args()
GLB, SEX = Path(a[0]), a[1]
FACES = {"male": {"native": {
    "l-cheek-bones-incr": 0.8, "r-cheek-bones-incr": 0.8, "l-cheek-volume-decr": 0.25, "r-cheek-volume-decr": 0.25,
    "nose-hump-incr": 0.55, "nose-scale-vert-incr": 0.25, "nose-width2-incr": 0.4, "nose-width3-incr": 0.35,
    "nose-point-down": 0.25, "chin-width-incr": 0.45, "chin-prominent-incr": 0.25, "head-square": 0.3,
    "mouth-scale-horiz-incr": 0.35, "mouth-upperlip-volume-incr": 0.3, "mouth-lowerlip-volume-incr": 0.4,
    "l-eye-eyefold-down": 0.35, "r-eye-eyefold-down": 0.35, "forehead-trans-backward": 0.2,
}}}
# (As in mh_body.py: the body these faces are the difference to.)
src = (Path(__file__).parent / "mh_body.py").read_text()
env = {"SEX": SEX}
exec(src[src.index("MACRO = {"):src.index("SKIN = ")], env)
exec(src[src.index("LIPS_THIN = {"):src.index("for tname, w in LIPS_THIN")], env)


def human(extra):
    """The base mesh's points with these face targets on."""
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    h = HumanService.create_human(mask_helpers=False, detailed_helpers=True, macro_detail_dict=env["MACRO"], scale=0.1)
    for n, w in {**env["LIPS_THIN"], **{}}.items():
        TargetService.load_target(h, TargetService.target_full_path(n), weight=w)
    for n, w in extra.items():
        TargetService.load_target(h, TargetService.target_full_path(n), weight=w)
    ev = h.evaluated_get(bpy.context.evaluated_depsgraph_get())
    m = ev.to_mesh()
    return np.array([h.matrix_world @ v.co for v in m.vertices])


base = human({})
shapes = {n: human(t) - base for n, t in FACES[SEX].items()}

data = GLB.read_bytes()
jl = struct.unpack_from("<I", data, 12)[0]
js = json.loads(data[20:20 + jl])
binc = bytearray(data[20 + jl + 8:])
prims = js["meshes"][0]["primitives"]
if prims[0].get("targets"):
    raise SystemExit("this body.glb has its faces already")


def read(acc, n):
    ac = js["accessors"][acc]
    bv = js["bufferViews"][ac["bufferView"]]
    return np.frombuffer(bytes(binc), np.float32, ac["count"] * n, bv.get("byteOffset", 0) + ac.get("byteOffset", 0)).reshape(-1, n)


# The base mesh on the finished body: same shape, scaled and moved (the head isn't posed).
P = [read(p["attributes"]["POSITION"], 3) for p in prims]
P = [np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1) for q in P]                      # (glTF is Y up)
top = P[0][:, 2].max()
head = P[0][P[0][:, 2] > top - 0.17]
s = 1.0
off = np.array([0, 0, 0], dtype=float)
cand = base[base[:, 2] > base[:, 2].max() * 0.88]
s = 1.0
best = None
for s0 in np.linspace(0.85, 1.25, 41):                                           # (a rough fit, then the exact one)
    q = cand * s0
    q = q + np.array([0, 0, top - q[:, 2].max()])
    q[:, 1] += head[:, 1].min() - q[q[:, 2] > top - 0.17][:, 1].min()
    kd = KDTree(len(q))
    for i, v in enumerate(q):
        kd.insert(v, i)
    kd.balance()
    pick = head[::17]
    hits = [kd.find(v) for v in pick]
    e = float(np.median([h[2] for h in hits]))
    if best is None or e < best[0]:
        best = (e, pick, [h[1] for h in hits])
for _ in range(30):
    _, pick, idx = best
    A, B = cand[idx], np.asarray(pick)
    d = np.linalg.norm((A - A.mean(0)) * (s if _ else 1) - (B - B.mean(0)), axis=1)
    ok = d <= np.quantile(d, 0.8)
    A, B = A[ok], B[ok]
    s = float(((A - A.mean(0)) * (B - B.mean(0))).sum() / ((A - A.mean(0)) ** 2).sum())
    off = B.mean(0) - s * A.mean(0)
    q = cand * s + off
    kd = KDTree(len(q))
    for i, v in enumerate(q):
        kd.insert(v, i)
    kd.balance()
    pick = head[::17]
    hits = [kd.find(v) for v in pick]
    best = (float(np.median([h[2] for h in hits])), pick, [h[1] for h in hits])
print("FIT scale %.4f, median error %.5f m, worst %.5f" % (s, best[0], max(h[2] for h in hits)))
assert best[0] < 2e-4, "the base mesh doesn't fit this body"

full = base * s + off
kd = KDTree(len(full))
for i, v in enumerate(full):
    kd.insert(v, i)
kd.balance()


def ss(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


nose = P[0][np.argmin(np.where(P[0][:, 2] > top - 0.2, P[0][:, 1], 9))]


def add(arr):
    while len(binc) % 4:
        binc.append(0)
    js["bufferViews"].append({"buffer": 0, "byteOffset": len(binc), "byteLength": arr.nbytes, "target": 34962})
    binc.extend(arr.astype(np.float32).tobytes())
    js["accessors"].append({"bufferView": len(js["bufferViews"]) - 1, "componentType": 5126, "count": len(arr), "type": "VEC3",
                            "min": [float(x) for x in arr.min(0)], "max": [float(x) for x in arr.max(0)]})
    return len(js["accessors"]) - 1


def normals(pos, tri):
    n = np.zeros_like(pos)
    f = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    for k in range(3):
        np.add.at(n, tri[:, k], f)
    # (Points split along the UV seams share their normal.)
    _, inv = np.unique(np.round(pos, 5), axis=0, return_inverse=True)
    inv = inv.ravel()
    m = np.zeros((inv.max() + 1, 3))
    np.add.at(m, inv, n)
    n = m[inv]
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]


for name, delta in shapes.items():
    for p, q in zip(prims, P):
        d = np.zeros_like(q)
        near = np.where(q[:, 2] > top - 0.32)[0]
        if p is prims[0]:                                                       # (the eyeballs stay where they are)
            for i in near:
                _, k, dist = kd.find(q[i])
                if dist < 1e-3:
                    d[i] = delta[k] * s
            w = ss(nose[2] + 0.100, nose[2] + 0.070, q[:, 2]) * ss(nose[2] - 0.115, nose[2] - 0.085, q[:, 2]) * ss(nose[1] + 0.125, nose[1] + 0.085, q[:, 1])
            d *= w[:, None]
        ac = js["accessors"][p["indices"]]
        bv = js["bufferViews"][ac["bufferView"]]
        tri = np.frombuffer(bytes(binc), {5123: np.uint16, 5125: np.uint32}[ac["componentType"]], ac["count"], bv.get("byteOffset", 0) + ac.get("byteOffset", 0)).reshape(-1, 3).astype(int)
        dn = normals(q + d, tri) - normals(q, tri)
        dn[np.linalg.norm(d, axis=1) < 1e-6] *= 0.5
        p.setdefault("targets", []).append({"POSITION": add(np.stack([d[:, 0], d[:, 2], -d[:, 1]], 1)), "NORMAL": add(np.stack([dn[:, 0], dn[:, 2], -dn[:, 1]], 1))})
        print("FACE", name, "moves %d points, at most %.1f mm" % ((np.linalg.norm(d, axis=1) > 1e-4).sum(), np.linalg.norm(d, axis=1).max() * 1000))
js["meshes"][0]["weights"] = [0.0] * len(shapes)
js["meshes"][0].setdefault("extras", {})["targetNames"] = list(shapes)
js["buffers"][0]["byteLength"] = len(binc)
while len(binc) % 4:
    binc.append(0)
jb = json.dumps(js, separators=(",", ":")).encode()
jb += b" " * (-len(jb) % 4)
GLB.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(jb) + len(binc)) + struct.pack("<II", len(jb), 0x4E4F534A) + jb
                + struct.pack("<II", len(binc), 0x004E4942) + bytes(binc))
print("wrote", GLB)
