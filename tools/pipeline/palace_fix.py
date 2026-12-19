# Usage: blender -b --python tools/pipeline/palace_fix.py -- in.glb out.glb CUT [REPEAT]
# Finishes a building made from one front view (image-to-3D guesses its back and sides: torn,
# hanging in the air): keeps its front from glTF z = CUT up to its facade (where its full
# width starts; the steps before it and the stray skulls on them dropped: the game builds its
# own podium and steps), mirrors that part behind CUT as its back, and drops every loose
# piece of under 1% of the vertices. REPEAT (1) copies of the whole (front and mirrored back) one
# behind the other: a longer building, its bays alike (each copy's ends the same section). glTF: y up, +z the front; Blender: z up, -y the front.
import bpy, bmesh, sys
from mathutils import Vector, Matrix
argv = sys.argv[sys.argv.index("--") + 1:]
src, out, cut = argv[0], argv[1], float(argv[2])
repeat = int(argv[3]) if len(argv) > 3 else 1
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in obs:
    o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]
if len(obs) > 1:
    bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = o.data

def gz(v):        # glTF z of a Blender point
    return -v.y

bm = bmesh.new()
bm.from_mesh(me)
# The mesh comes split along its texture seams: joined first.
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
# The facade: where the building's full width starts (the steps before it are narrower).
front = max(gz(v.co) for v in bm.verts if abs(v.co.x) > 0.4)
# Everything before it and behind the cut.
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=Vector((0, -front, 0)), plane_no=Vector((0, -1, 0)),
    clear_outer=True)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=Vector((0, -cut, 0)), plane_no=Vector((0, 1, 0)),
    clear_outer=True)
# The cut through the facade is open (its plinth and column feet stood before it): capped, or
# one looks into the walls and sees their insides. Each cap corner takes its vertex's texture
# coordinate from a face beside it.
edge = [e for e in bm.edges if e.is_boundary and all(abs(gz(v.co) - front) < 1e-4 for v in e.verts)]
caps = bmesh.ops.holes_fill(bm, edges=edge, sides=0)["faces"]
uv = bm.loops.layers.uv.active
cap_set = set(caps)
for f in caps:
    f.normal_update()
    if f.normal.y > 0:                       # facing into the building: turned out (glTF +z)
        f.normal_flip()
    for l in f.loops:
        if uv is None:
            continue
        for l2 in l.vert.link_loops:
            if l2.face not in cap_set:
                l[uv].uv = l2[uv].uv
                break
print("PALACE_FIX capped %d open edges with %d faces" % (len(edge), len(caps)))
# Small loose pieces.
bm.verts.ensure_lookup_table()
seen, parts = set(), []
for v in bm.verts:
    if v.index in seen:
        continue
    stack, part = [v], []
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
total = len(bm.verts)
small = [v for p in parts if len(p) < total * 0.01 for v in p]
bmesh.ops.delete(bm, geom=small, context='VERTS')
# The mirrored copy behind the cut.
dup = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
dverts = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMVert)]
dfaces = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)]
for v in dverts:
    v.co.y = -2.0 * cut - v.co.y            # glTF z -> 2 cut - z
bmesh.ops.reverse_faces(bm, faces=[f for f in dfaces if f.is_valid])
# More copies behind it, each the whole's length further back.
length = 2.0 * (front - cut)
base = bm.verts[:] + bm.edges[:] + bm.faces[:]
for k in range(1, repeat):
    dup = bmesh.ops.duplicate(bm, geom=base)
    for v in dup["geom"]:
        if isinstance(v, bmesh.types.BMVert):
            v.co.y += k * length                # glTF z -> z - k length
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
bm.to_mesh(me)
bm.free()
me.update()
print("PALACE_FIX cut %.3f front %.3f repeat %d depth %.3f verts %d (dropped %d small)" % (cut, front, repeat, repeat * length, len(me.vertices), len(small)))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False)
