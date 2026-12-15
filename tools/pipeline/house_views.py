"""Views of a house model as the game draws it (one-sided faces: the backs culled), from four
sides a little from above, on magenta: wherever magenta shows inside the house's outline, the
eye goes through it. Optionally with the plank panels of house_holes.py's JSON added.

    blender -b -P tools/pipeline/house_views.py -- OUT_DIR MODEL.glb [...] [--panels JSON] [--size PX]
"""
import bpy, sys, os, json, math
from mathutils import Vector


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    panels = {}
    size = 320
    if "--panels" in argv:
        i = argv.index("--panels"); panels = json.load(open(argv[i + 1])); del argv[i:i + 2]
    ground = "--ground" in argv
    if ground:
        argv.remove("--ground")
    if "--size" in argv:
        i = argv.index("--size"); size = int(argv[i + 1]); del argv[i:i + 2]
    out, models = argv[0], argv[1:]
    for m in models:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=m)
        objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        mid = (lo + hi) / 2
        ext = max(hi - lo)
        pd = panels.get(os.path.basename(m), {})
        fl = pd.get("floor") if isinstance(pd, dict) else None
        if fl:
            me = bpy.data.meshes.new("floor")
            vs = [(x, -z, fl["y"]) for x, z in fl["xz"]]
            me.from_pydata(vs, [], [list(range(len(vs)))])
            fo = bpy.data.objects.new("floor", me)
            bpy.context.scene.collection.objects.link(fo)
            fm = bpy.data.materials.new("floor"); fm.diffuse_color = (0.6, 0.35, 0.12, 1)
            me.materials.append(fm)
        for p in (pd.get("panels", []) if isinstance(pd, dict) else pd):
            c = Vector((p["c"][0], -p["c"][2], p["c"][1]))
            n = Vector((p["n"][0], -p["n"][2], 0))
            bpy.ops.mesh.primitive_cube_add(size=1, location=c)
            b = bpy.context.object
            b.rotation_euler = (0, 0, math.atan2(n.y, n.x))
            b.scale = (0.004 * ext, p["w"], p["h"])
            mat = bpy.data.materials.new("plank"); mat.diffuse_color = (0.45, 0.3, 0.15, 1)
            b.data.materials.append(mat)
        if ground:      # the grass the house stands on (what shows inside a house with no floor)
            bpy.ops.mesh.primitive_plane_add(size=ext * 4, location=(mid.x, mid.y, lo.z + 0.005 * ext))
            g = bpy.data.materials.new("grass"); g.diffuse_color = (0.1, 0.9, 0.1, 1)
            bpy.context.object.data.materials.append(g)
        sc = bpy.context.scene
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.show_backface_culling = True
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "TEXTURE"     # (the grass plane: its material colour)
        sc.world = bpy.data.worlds.new("w")
        sc.world.color = (1, 0, 1)
        sc.display.shading.background_type = "WORLD" if hasattr(sc.display.shading, "background_type") else None
        sc.render.resolution_x = sc.render.resolution_y = size
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        sc.camera = cam
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = ext * 1.15
        name = os.path.basename(m)[:-4]
        for k in range(4):
            t = k * math.pi / 2
            d = Vector((math.cos(t), math.sin(t), 0.5)).normalized()
            cam.location = mid + d * ext * 3
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(out, "%s_%d.png" % (name, k))
            bpy.ops.render.render(write_still=True)


main()
