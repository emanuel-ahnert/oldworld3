"""Pictures of the towns' houses without the game, in the game's colours (TownHouse's tables):

    blender -b -P tools/pipeline/house_preview.py -- LAND OUT.png [coat=N] KIND[:yaw[:dist[:height]]] ...

All views in one picture's worth of files: OUT_KIND_YAW.png. yaw 0: the front.
"""
import bpy, sys, math, os, re
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
land, out, *views = sys.argv[sys.argv.index("--") + 1:]
coat = 0
if views[0].startswith("coat="):
    coat = int(views.pop(0)[5:])
src = open(ROOT + "/game/scripts/world/town_house.gd").read()


def table(name):
    body = re.search(r"const %s := (\{.*?\n\})" % name, src, re.S).group(1)
    return eval(re.sub(r"#.*", "", body).replace("Color(", "("))


MATS, OWN, COATS = table("MATS"), table("LANDS")[land], table("COATS")[land][coat]
SKY = {"unholy": ((0.42, 0.44, 0.42), 0.55, 1.7), "undead": ((0.5, 0.52, 0.4), 0.6, 1.7)}.get(land, ((0.55, 0.72, 0.95), 0.75, 3.2))
GROUND = {"grass": (0.12, 0.17, 0.05), "north": (0.75, 0.8, 0.88), "desert": (0.6, 0.44, 0.26), "ancient": (0.6, 0.44, 0.26), "unholy": (0.05, 0.06, 0.03), "undead": (0.13, 0.12, 0.05)}.get(land, (0.2, 0.22, 0.08))
base = os.environ.get("HOUSES_OUT", ROOT + "/game/assets/buildings")
for v in views:
    kind, yaw, dist, h, *_ = (v.split(":") + ["0", "19", "6"][len(v.split(":")) - 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{base}/{kind if '/' in kind else land + '/' + kind}.glb")
    for o in list(bpy.data.objects):
        if "solid" in o.name:
            bpy.data.objects.remove(o)
    top = max(v.co.z if False else (o.matrix_world @ v.co).z for o in bpy.data.objects if o.type == "MESH" for v in o.data.vertices)
    for m in bpy.data.materials:
        k = m.name.split(".")[0]
        tex, c = MATS[k]
        c = OWN.get(k, c)
        c = COATS[0] if k == "wall" else COATS[1] if k == "paint" else c
        c = [x ** 2.2 for x in c]
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        o, b = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeBsdfDiffuse")
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = bpy.data.meshes[0].color_attributes[0].name
        mx = nt.nodes.new("ShaderNodeMixRGB")
        mx.blend_type, mx.inputs[0].default_value, mx.inputs[2].default_value = "MULTIPLY", 1, (*c, 1)
        nt.links.new(a.outputs[0], mx.inputs[1])
        last = mx
        if tex:
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(ROOT + "/game/assets/" + ("buildings/" if tex.startswith("tex/") else "") + tex + ".png", check_existing=True)
            last = nt.nodes.new("ShaderNodeMixRGB")
            last.blend_type, last.inputs[0].default_value = "MULTIPLY", 1
            nt.links.new(mx.outputs[0], last.inputs[1])
            nt.links.new(t.outputs[0], last.inputs[2])
        nt.links.new(last.outputs[0], b.inputs[0])
        glow = OWN.get("panes", 0.012) if k == "glass" else 0.9 if k in ("glow", "witch") else 0.12 if k == "witchpane" else 0
        if glow:
            e, s = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeAddShader")
            e.inputs[0].default_value = (*[x ** 2.2 for x in ((0.5, 1.0, 0.35) if k.startswith("witch") else OWN.get("lamp", (1, 0.6, 0.25)))], 1)
            e.inputs[1].default_value = glow
            nt.links.new(b.outputs[0], s.inputs[0])
            nt.links.new(e.outputs[0], s.inputs[1])
            nt.links.new(s.outputs[0], o.inputs[0])
        else:
            nt.links.new(b.outputs[0], o.inputs[0])
        m.use_backface_culling = k not in ("leaf", "flower", "cloth", "grass", "straw")
    bpy.ops.mesh.primitive_plane_add(size=120, location=(0, 0, -0.45))
    g = bpy.data.materials.new("g")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (*GROUND, 1)
    bpy.context.object.data.materials.append(g)
    sc = bpy.context.scene
    s = bpy.data.lights.new("s", "SUN")
    s.energy, s.color = SKY[2], (1, 0.95, 0.85)
    so = bpy.data.objects.new("s", s)
    so.rotation_euler = (math.radians(48), 0, math.radians(35 + float(yaw)))
    sc.collection.objects.link(so)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*SKY[0], 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = SKY[1]
    sc.world = w
    c = bpy.data.cameras.new("c")
    c.lens = 35
    co = bpy.data.objects.new("c", c)
    sc.collection.objects.link(co)
    sc.camera = co
    y, D = math.radians(float(yaw)), float(dist)
    co.location = (math.sin(y) * D, -math.cos(y) * D, float(h))
    co.rotation_euler = (Vector((0, 0, top * 0.44)) - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 8
    sc.render.resolution_x, sc.render.resolution_y = 760, 640
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = f"{out[:-4]}_{kind.replace("/", "-")}_{yaw}.png"
    bpy.ops.render.render(write_still=True)
