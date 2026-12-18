"""Makes a generated model matte: every material's metallic 0 and roughness 0.9 (their
textures unlinked). The Necropolis's tomb-gate came out near black under the dim sky, read as
polished metal.

blender -b --python tools/pipeline/matte.py -- <in.glb> <out.glb>
"""
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=a[0])
for m in bpy.data.materials:
    if m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                for l in list(n.inputs["Metallic"].links) + list(n.inputs["Roughness"].links):
                    m.node_tree.links.remove(l)
                n.inputs["Metallic"].default_value = 0.0
                n.inputs["Roughness"].default_value = 0.9
bpy.ops.export_scene.gltf(filepath=a[1], export_format="GLB")
