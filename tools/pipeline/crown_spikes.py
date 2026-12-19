# Usage: blender -b --python tools/pipeline/crown_spikes.py -- in.glb out.glb Z0 K RING
# (the Undead King's crown: king_skull.glb 0.14 2.8 0.74)
# Lengthens the crown's spikes: every vertex of the crown's ring (out from the skull's axis)
# above z0 (the crown band's top) raised, its height over z0 times k; the skull's dome inside
# the ring and the band stay as they were.
import bpy, sys, math
argv = sys.argv[sys.argv.index("--")+1:]
src, out, z0, k, rf = argv[0], argv[1], float(argv[2]), float(argv[3]), float(argv[4])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
pts = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
ring = [p for p in pts if z0 - 0.04 < p.z < z0]
# (The ring is oval, longer front to back: its bounds' middle and half-sizes.)
cx = (min(p.x for p in ring) + max(p.x for p in ring)) / 2
cy = (min(p.y for p in ring) + max(p.y for p in ring)) / 2
rx = (max(p.x for p in ring) - min(p.x for p in ring)) / 2
ry = (max(p.y for p in ring) - min(p.y for p in ring)) / 2
print("AXIS", cx, cy, "R", rx, ry)
moved = 0
for o in meshes:
    mw = o.matrix_world
    inv = mw.inverted()
    for v in o.data.vertices:
        w = mw @ v.co
        if w.z > z0:
            r = math.hypot((w.x - cx) / rx, (w.y - cy) / ry)
            f = min(max((r - rf) / 0.12, 0.0), 1.0)      # (the dome: 0; the ring: 1)
            if f > 0.0:
                w.z = z0 + (w.z - z0) * (1.0 + (k - 1.0) * f)
                v.co = inv @ w
                moved += 1
    o.data.update()
print("MOVED", moved)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
