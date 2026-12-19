# Usage: blender -b --python tools/pipeline/stone_tint.py -- in.glb out.glb R G B [CONTRAST]
# Turns a model's colour textures to stone: each pixel's lightness (its colours gone), times the
# tint (sRGB 0..1), the contrast round mid-grey raised or lowered (1 = as it was). For a statue
# that came out painted (the Necropolis's king_statue: carved basalt).
import bpy, sys
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
tint = np.array([float(argv[2]), float(argv[3]), float(argv[4])])
contrast = float(argv[5]) if len(argv) > 5 else 1.0
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
done = set()
for mat in bpy.data.materials:
    if not mat.use_nodes:
        continue
    for node in mat.node_tree.nodes:
        if node.type != 'BSDF_PRINCIPLED':
            continue
        link = node.inputs['Base Color'].links
        if not link or link[0].from_node.type != 'TEX_IMAGE':
            continue
        img = link[0].from_node.image
        if img is None or img.name in done:
            continue
        done.add(img.name)
        px = np.empty(len(img.pixels), dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(-1, 4)
        lum = px[:, 0] * 0.299 + px[:, 1] * 0.587 + px[:, 2] * 0.114
        lum = np.clip((lum - 0.5) * contrast + 0.5, 0.0, 1.0)
        px[:, :3] = lum[:, None] * tint[None, :]
        img.pixels.foreach_set(px.ravel())
        img.pack()
        print("TINTED", img.name, img.size[0], img.size[1])
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
