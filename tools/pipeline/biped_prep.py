"""Prepares a generated standing figure (static mesh) for tools/pipeline/creature_rig.py's biped:
the generator's loose bits gone, real height, feet on the ground, centred over the origin,
facing Blender -Y (glTF +Z, the game's model front), decimated to a face budget.

blender -b --python tools/pipeline/biped_prep.py -- <in.glb> <out.glb> <height_m> [faces=N] [turn=deg]

turn: rotate about the vertical first, if the generator's figure faced another way.
"""

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix  # noqa: E402

import common  # noqa: E402

a = common.args()
src, dst, height = a[0], a[1], float(a[2])
opt = dict(s.split("=", 1) for s in a[3:] if "=" in s)
common.reset()
obj = common.import_glb(src, "Figure")
common.largest_part(obj)
if float(opt.get("turn", 0)):
    obj.data.transform(Matrix.Rotation(math.radians(float(opt["turn"])), 4, "Z"))
co = np.array([v.co[:] for v in obj.data.vertices])
lo, hi = co.min(axis=0), co.max(axis=0)
k = height / (hi[2] - lo[2])
obj.data.transform(Matrix.Scale(k, 4))
obj.data.transform(Matrix.Translation((-(lo[0] + hi[0]) / 2 * k, -(lo[1] + hi[1]) / 2 * k, -lo[2] * k)))
faces = int(opt.get("faces", 0))
if faces and len(obj.data.polygons) > faces:
    md = obj.modifiers.new("dec", "DECIMATE")
    md.ratio = faces / len(obj.data.polygons)
    common.select_only([obj])
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="dec")
co = np.array([v.co[:] for v in obj.data.vertices])
print("PREP", len(obj.data.polygons), "faces, size", np.round(co.max(axis=0) - co.min(axis=0), 2).tolist())
common.export_glb([obj], dst)
