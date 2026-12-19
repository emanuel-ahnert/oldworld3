# Usage: blender -b --python tools/pipeline/drop_floaters.py -- in.glb out.glb
# Drops the loose pieces of a model that float above its main piece (the biggest by vertices):
# stray bits image-to-3D made of something hanging over the object (the banner's cord).
import bpy, bmesh, sys
argv = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=argv[0])
for o in [o for o in bpy.context.scene.objects if o.type == 'MESH']:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.verts.ensure_lookup_table()
    seen = set()
    parts = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        part = []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            part.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen:
                    seen.add(y.index)
                    stack.append(y)
        parts.append(part)
    parts.sort(key=len, reverse=True)
    top = max((o.matrix_world @ v.co).z for v in parts[0])
    drop = [p for p in parts[1:] if min((o.matrix_world @ v.co).z for v in p) > top - 0.01]
    gone = [v for p in drop for v in p]
    print("PARTS", len(parts), "DROPPED", len(drop), "VERTS", len(gone))
    bmesh.ops.delete(bm, geom=gone, context='VERTS')
    bm.to_mesh(o.data)
    bm.free()
bpy.ops.export_scene.gltf(filepath=argv[1], export_format='GLB')
