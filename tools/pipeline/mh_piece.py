"""Shared by the scripts that lay gear on the finished shells of mh_body.py (mh_tribal.py,
mh_robe.py): the MakeHuman body with its bones, a shell to lay things on (Surface), and a piece
of gear being made (Piece), written as a skinned gear/<name>.glb.

The script's arguments: <male dir (body.glb, gear/)> <out_dir>.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import common  # noqa: E402

DIR, OUT = (Path(x) for x in common.args()[:2])
(OUT / "gear").mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(DIR / "body.glb"), bone_heuristic="BLENDER")
body = bpy.data.objects["Body"]
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
J = {b.name: rig.matrix_world @ b.head_local for b in rig.data.bones}
WAIST, HEM, ANKLE = J["Spine"].z - 0.02, J["LeftUpperLeg"].z + 0.01, J["LeftFoot"].z
UP, DOWN, FRONT, BACK = Vector((0, 0, 1)), Vector((0, 0, -1)), Vector((0, -1, 0)), Vector((0, 1, 0))


def ss(lo, hi, x):
    t = min(max((x - lo) / (hi - lo), 0.0), 1.0)
    return t * t * (3 - 2 * t)


class Surface:
    """A finished shell: its mesh, bone weights and a tree to lay things on it."""

    def __init__(self, path):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(path), bone_heuristic="BLENDER")
        new = [o for o in bpy.data.objects if o not in before]
        ob = max((o for o in new if o.type == "MESH" and o.vertex_groups), key=lambda o: len(o.data.vertices))
        me = ob.data
        names = {g.index: g.name for g in ob.vertex_groups}
        self.co = [ob.matrix_world @ v.co for v in me.vertices]
        self.w = [{names[g.group]: g.weight for g in v.groups if g.weight > 1e-4} for v in me.vertices]
        self.faces = [tuple(p.vertices) for p in me.polygons]
        self.uv, self.col = [(0.0, 0.0)] * len(self.co), [(1, 1, 0.5, 0.5)] * len(self.co)
        ca = me.color_attributes[0].data if me.color_attributes else None
        for lp in me.loops:
            self.uv[lp.vertex_index] = tuple(me.uv_layers[0].data[lp.index].uv)
            if ca:
                self.col[lp.vertex_index] = tuple(ca[lp.index].color)
        self.tree = BVHTree.FromPolygons(self.co, self.faces)
        for o in new:
            bpy.data.objects.remove(o)

    def weights(self, i, p):
        """The face's weights at p, by nearness to its corners."""
        out, total = {}, 0.0
        for v in self.faces[i]:
            k = 1.0 / ((self.co[v] - p).length + 1e-4)
            total += k
            for n, x in self.w[v].items():
                out[n] = out.get(n, 0.0) + x * k
        return {n: x / total for n, x in out.items()}

    def ray(self, c, d):
        """The surface seen from outside along -d toward c: (point, outward normal, weights)."""
        d = d.normalized()
        p, n, i, _ = self.tree.ray_cast(c + d * 0.4, -d)
        if p is None:
            return self.near(c + d * 0.1)
        return p, (n if n.dot(d) > 0 else -n), self.weights(i, p)

    def near(self, q):
        p, n, i, _ = self.tree.find_nearest(q)
        return p, (n if n.dot(q - p) >= 0 else -n), self.weights(i, p)


class Piece:
    def __init__(self, name):
        self.name, self.v, self.f, self.uv, self.col, self.w = name, [], [], [], [], []

    def add(self, p, uv, w, col=(1, 1, 0.5, 0.5)):
        self.v.append(Vector(p))
        self.uv.append(uv)
        self.w.append(w)
        self.col.append(col)
        return len(self.v) - 1

    def shell(self, s):
        o = len(self.v)
        for p, uv, w, c in zip(s.co, s.uv, s.w, s.col):
            self.add(p, uv, w, c)
        self.f += [tuple(i + o for i in f) for f in s.faces]
        return self

    def grid(self, rows, close=False):
        """rows of [(p, uv, w, col?)...] joined into a sheet."""
        ids = [[self.add(*x) for x in r] for r in rows]
        for a, b in zip(ids, ids[1:]):
            for j in range(len(a) - 1):
                self.f.append((a[j], a[j + 1], b[j + 1], b[j]))
        return self

    def write(self):
        m = bpy.data.meshes.new(self.name)
        inv = body.matrix_world.inverted()
        m.from_pydata([inv @ p for p in self.v], [], self.f)
        uv = m.uv_layers.new(name="UVMap")
        for lp in m.loops:
            uv.data[lp.index].uv = self.uv[lp.vertex_index]
        at = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for c, x in zip(at.data, self.col):
            c.color = x
        m.color_attributes.active_color = at
        for p in m.polygons:
            p.use_smooth = True
        m.materials.append(bpy.data.materials.new(self.name))
        ob = body.copy()
        ob.data = m
        ob.name = self.name
        bpy.context.scene.collection.objects.link(ob)
        ob.vertex_groups.clear()
        for vg in body.vertex_groups:
            ob.vertex_groups.new(name=vg.name)
        for i, w in enumerate(self.w):
            for n, x in w.items():
                ob.vertex_groups[n].add([i], x, "REPLACE")
        common.export_glb([rig, ob], OUT / "gear" / f"{self.name}.glb", animations=False)
        print("PIECE", self.name, len(self.v), "verts", sum(len(f) - 2 for f in self.f), "tris")


def smooth(pts, n=3):
    a = np.array([tuple(p) for p in pts])
    for _ in range(n):
        a[1:-1] = (a[:-2] + 2 * a[1:-1] + a[2:]) / 4
    return [Vector(p) for p in a]
