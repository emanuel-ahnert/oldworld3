"""Scales on a generated reptile's skin (the dragons: their generated textures came out smooth,
like painted rubber): baked into the model's own textures in its rest pose, in object space, so
they sit still on the skin as it moves and run on across the texture atlas's seams.

  blender -b --python tools/pipeline/scales.py -- in.glb out.glb [size=0.12] [depth=1.0] [reuv=1]

size: a scale's width (m, in the model's own units); depth: how strongly they show.

The pattern: Voronoi cells, each one a scale, domed (raised in its middle, falling to a dark
crevice at its edge), a little lighter or darker than its neighbours. Baked with Cycles:
- the base colour: the painted colour shaded by the pattern (crevices dark, domes a little lighter);
- a tangent-space normal map from the domes' height, hooked into the material (glTF exports it,
  Godot shows it).
"""
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
src, dst = argv[0], argv[1]
OPT = dict(a.split("=", 1) for a in argv[2:] if "=" in a)
SIZE = float(OPT.get("size", 0.12))
DEPTH = float(OPT.get("depth", 1.0))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 1
sc.render.bake.margin = 8

if OPT.get("reuv") == "1":
    # A fresh UV layout to bake into (reuv=1): in the generated atlas some islands share texels
    # (the dragon's right wing came out smooth: other faces' scales baked over its own and
    # blurred them). The painted texture is still read through the old layout (a UV Map node),
    # the bakes go into the new one, and the old one goes after.
    import math
    for ob in [o for o in sc.objects if o.type == "MESH"]:
        old_uv = ob.data.uv_layers.active.name
        new_uv = ob.data.uv_layers.new(name="Baked")
        ob.data.uv_layers.active = new_uv
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002, scale_to_bounds=True)
        bpy.ops.object.mode_set(mode="OBJECT")
        for slot in ob.material_slots:
            nt = slot.material.node_tree
            for n in [n for n in nt.nodes if n.type == "TEX_IMAGE"]:
                m = nt.nodes.new("ShaderNodeUVMap")
                m.uv_map = old_uv
                nt.links.new(m.outputs["UV"], n.inputs["Vector"])
        OLD_UV = (ob, old_uv)
        print("REUV", ob.name, "baking into a new layout (the old one read for the paint)")


def base_tex(mat):
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    link = next((l for l in bsdf.inputs["Base Color"].links), None)
    if link is None or link.from_node.type != "TEX_IMAGE":
        return bsdf, None
    return bsdf, link.from_node


def pattern(nt, at):
    """Nodes for the scales' height (0 crevice .. 1 dome top) and a per-scale shade (0..1)."""
    x, y = at
    coord = nt.nodes.new("ShaderNodeTexCoord")
    coord.location = (x - 900, y)
    vor_e = nt.nodes.new("ShaderNodeTexVoronoi")              # distance to the cell's edge
    vor_e.feature = "DISTANCE_TO_EDGE"
    vor_e.location = (x - 500, y)
    vor_e.inputs["Scale"].default_value = 1.0 / SIZE
    vor_e.inputs["Randomness"].default_value = 0.6
    nt.links.new(coord.outputs["Object"], vor_e.inputs["Vector"])
    vor_f = nt.nodes.new("ShaderNodeTexVoronoi")              # the cell itself (its colour: a random shade)
    vor_f.feature = "F1"
    vor_f.location = (x - 500, y - 300)
    vor_f.inputs["Scale"].default_value = 1.0 / SIZE
    vor_f.inputs["Randomness"].default_value = 0.6
    nt.links.new(coord.outputs["Object"], vor_f.inputs["Vector"])
    # Height: rises from the edge (0) to a rounded dome a little over a quarter of the way in
    # (a crisp crevice; a slower rise read as hammered metal).
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.location = (x - 300, y)
    ramp.interpolation_type = "SMOOTHSTEP"
    ramp.inputs["From Min"].default_value = 0.0
    ramp.inputs["From Max"].default_value = 0.28
    nt.links.new(vor_e.outputs["Distance"], ramp.inputs["Value"])
    shade = nt.nodes.new("ShaderNodeSeparateColor")
    shade.location = (x - 300, y - 300)
    nt.links.new(vor_f.outputs["Color"], shade.inputs[0])
    return ramp.outputs["Result"], shade.outputs[0]


def new_image(name, like, non_color):
    img = bpy.data.images.new(name, like.size[0], like.size[1], alpha=False)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    return img


done = {}
for ob in [o for o in sc.objects if o.type == "MESH"]:
    for slot in ob.material_slots:
        mat = slot.material
        if mat is None or not mat.use_nodes or mat.name in done:
            continue
        nt = mat.node_tree
        bsdf, tex = base_tex(mat)
        if tex is None:
            continue
        print("SCALES", ob.name, mat.name, tex.image.name, tex.image.size[:])
        h, s = pattern(nt, (bsdf.location.x - 600, bsdf.location.y - 600))
        # Only on the scaly skin: horns, claws and spikes (dark grey, unsaturated paint) stay
        # smooth. mask: 0.1 on grey .. 1 on coloured skin; the height flattened toward 1 off it.
        hsv = nt.nodes.new("ShaderNodeSeparateColor")
        hsv.mode = "HSV"
        nt.links.new(tex.outputs["Color"], hsv.inputs[0])
        mask = nt.nodes.new("ShaderNodeMapRange")
        mask.inputs["From Min"].default_value = 0.1
        mask.inputs["From Max"].default_value = 0.3
        mask.inputs["To Min"].default_value = 0.1
        nt.links.new(hsv.outputs[1], mask.inputs["Value"])
        inv = nt.nodes.new("ShaderNodeMath")              # 1 - h
        inv.operation = "SUBTRACT"
        inv.inputs[0].default_value = 1.0
        nt.links.new(h, inv.inputs[1])
        mh = nt.nodes.new("ShaderNodeMath")               # (1 - h) * mask
        mh.operation = "MULTIPLY"
        nt.links.new(inv.outputs[0], mh.inputs[0])
        nt.links.new(mask.outputs["Result"], mh.inputs[1])
        hm = nt.nodes.new("ShaderNodeMath")               # 1 - (1 - h) * mask
        hm.operation = "SUBTRACT"
        hm.inputs[0].default_value = 1.0
        nt.links.new(mh.outputs[0], hm.inputs[1])
        h = hm.outputs[0]
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        old_surface = out.inputs["Surface"].links[0].from_socket

        # 1. The colour: painted colour x (crevice dark .. dome full) x (0.88 .. 1.08 per scale).
        dark = nt.nodes.new("ShaderNodeMapRange")
        dark.inputs["To Min"].default_value = 1.0 - 0.5 * DEPTH
        dark.inputs["To Max"].default_value = 1.06
        nt.links.new(h, dark.inputs["Value"])
        vary = nt.nodes.new("ShaderNodeMapRange")
        vary.inputs["To Min"].default_value = 1.0 - 0.12 * DEPTH
        vary.inputs["To Max"].default_value = 1.0 + 0.08 * DEPTH
        nt.links.new(s, vary.inputs["Value"])
        m1 = nt.nodes.new("ShaderNodeMath")
        m1.operation = "MULTIPLY"
        nt.links.new(dark.outputs["Result"], m1.inputs[0])
        nt.links.new(vary.outputs["Result"], m1.inputs[1])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        nt.links.new(tex.outputs["Color"], mix.inputs["A"])
        nt.links.new(m1.outputs["Value"], mix.inputs["B"])
        emit = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(mix.outputs["Result"], emit.inputs["Color"])
        col_img = new_image(mat.name + "_scaled", tex.image, False)
        target = nt.nodes.new("ShaderNodeTexImage")
        target.image = col_img
        nt.nodes.active = target
        nt.links.new(emit.outputs[0], out.inputs["Surface"])
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.bake(type="EMIT")

        # 2. The relief: the domes' height through a bump, baked as a tangent-space normal map.
        nt.links.new(old_surface, out.inputs["Surface"])
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.8 * min(DEPTH, 1.0)
        bump.inputs["Distance"].default_value = SIZE * 0.25
        nt.links.new(h, bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
        nrm_img = new_image(mat.name + "_normal", tex.image, True)
        target.image = nrm_img
        sc.render.bake.normal_space = "TANGENT"
        bpy.ops.object.bake(type="NORMAL")

        # The material for export: the baked colour, the baked normal map (no procedural nodes).
        for l in list(bsdf.inputs["Normal"].links):
            nt.links.remove(l)
        tex.image = col_img
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmt = nt.nodes.new("ShaderNodeTexImage")
        nmt.image = nrm_img
        nt.links.new(nmt.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        nt.nodes.remove(target)
        done[mat.name] = True

if OPT.get("reuv") == "1":
    # Off the old layout: the other maps read through it (metal, roughness) as their average.
    import numpy as np
    ob, old_uv = OLD_UV
    for slot in ob.material_slots:
        nt = slot.material.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        for n in [n for n in nt.nodes if n.type == "TEX_IMAGE"]:
            if n.image.name.endswith("_scaled") or n.image.name.endswith("_normal"):
                for l in list(n.inputs["Vector"].links):
                    nt.links.remove(l)
                continue
            px = np.array(n.image.pixels[:]).reshape(-1, 4).mean(axis=0)
            print("REUV", n.image.name, "replaced by its average", px.round(2).tolist())
            for inp, ch in (("Roughness", 1), ("Metallic", 2)):
                if bsdf.inputs[inp].links:
                    nt.links.remove(bsdf.inputs[inp].links[0])
                    bsdf.inputs[inp].default_value = float(px[ch])
            nt.nodes.remove(n)
    ob.data.uv_layers.remove(ob.data.uv_layers[old_uv])

for img in bpy.data.images:
    if img.name.endswith("_scaled") or img.name.endswith("_normal"):
        img.pack()
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
print("wrote", dst)
