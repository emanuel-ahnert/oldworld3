"""Recolour a generated model's textures: its saturated parts (a toadstool's red cap) to a target
colour, keeping their light and dark, and its pale parts dulled a little toward grey.
For models that came out in the wrong colour, e.g. the Undead lands' mushroom trees (red
toadstools from a prompt for sickly olive caps).

  blender -b --python tools/pipeline/recolor.py -- in.glb out.glb R,G,B [dull]

R,G,B: the target colour (0-1) of the saturated parts at full brightness; dull (default 0.3):
how much the unsaturated parts lose of their colour and brightness.
"""
import sys

import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
src, dst, rgb = argv[0], argv[1], [float(c) for c in argv[2].split(",")]
dull = float(argv[3]) if len(argv) > 3 else 0.3

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)

target = np.array(rgb, dtype=np.float32)
done = set()
for mat in bpy.data.materials:
    if not mat.use_nodes:
        continue
    for node in mat.node_tree.nodes:
        if node.type != "TEX_IMAGE" or node.image is None or node.image.name in done:
            continue
        # Only the base colour textures (linked into a shader's Base Color).
        if not any(l.to_socket.name == "Base Color" for o in node.outputs for l in o.links):
            continue
        img = node.image
        done.add(img.name)
        px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
        c = px[:, :3]
        mx = c.max(axis=1)
        mn = c.min(axis=1)
        sat = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0.0)
        lum = c @ np.array([0.3, 0.55, 0.15], dtype=np.float32)
        w = np.clip((sat - 0.25) / 0.3, 0.0, 1.0)[:, None]       # how much a pixel is "the colour"
        # The colour's parts: the target at the pixel's brightness (a red of lum 0.25 gives the target itself).
        coloured = target[None, :] * np.clip(lum / 0.25, 0.0, 1.6)[:, None]
        pale = c * (1.0 - dull) + lum[:, None] * dull * 0.8
        px[:, :3] = np.clip(coloured * w + pale * (1.0 - w), 0.0, 1.0)
        img.pixels[:] = px.ravel()
        img.pack()
        print("recoloured", img.name)

bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
