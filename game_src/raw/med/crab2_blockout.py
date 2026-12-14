# blender -b --python blockout.py -- out_depth.png [elev] [azim] [preview.png]
# A crab built from simple shapes (front = -Y), rendered as a depth map (near white) for ControlNet.
import bpy, sys, math
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
out = a[0]
elev = math.radians(float(a[1]) if len(a) > 1 else 35)
azim = math.radians(float(a[2]) if len(a) > 2 else 30)
prev = a[3] if len(a) > 3 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def seg(p, q, r1, r2):
    p, q = Vector(p), Vector(q)
    d = q - p
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=r1, radius2=r2, depth=d.length,
                                    location=(p + q) / 2)
    o = bpy.context.object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    ball(p, r1)
    return o


def ball(c, r, s=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=r, location=c)
    bpy.context.object.scale = s


def chain(pts, rs):
    for i in range(len(pts) - 1):
        seg(pts[i], pts[i + 1], rs[i], rs[i + 1])


# Carapace: broad, wider at the front, domed; the underside a flatter plate.
ball((0, 0.02, 0.36), 0.5, (1.25, 0.95, 0.38))
ball((0, -0.12, 0.33), 0.4, (1.35, 0.7, 0.3))
ball((0, 0.05, 0.25), 0.45, (1.1, 0.85, 0.25))
# Eyes on short stalks at the front edge.
for sx in (-1, 1):
    seg((0.09 * sx, -0.38, 0.4), (0.12 * sx, -0.47, 0.5), 0.03, 0.025)
    ball((0.12 * sx, -0.47, 0.52), 0.04)

# Walking legs: four a side, from the front-side to the back, each up to a knee and down.
for sx in (-1, 1):
    for k, ang in enumerate((-20, 5, 30, 55)):
        t = math.radians(ang)
        out_d = Vector((math.cos(t) * sx, math.sin(t), 0))
        root = Vector((0.5 * sx * math.cos(t) * 0.95, 0.38 * math.sin(t) + 0.05, 0.27))
        knee = root + out_d * 0.34 + Vector((0, 0, 0.26))
        ankle = knee + out_d * 0.3 + Vector((0, 0, -0.22))
        tip = ankle + out_d * 0.12 + Vector((0, 0, -0.32))
        tip.z = 0.0
        chain([root, knee, ankle, tip], [0.07, 0.06, 0.045, 0.012])

# Claws: arm out and forward from the front corners, a heavy palm held in front, pincers open
# a little, pointing forward and in.
for sx in (-1, 1):
    sh = Vector((0.42 * sx, -0.32, 0.3))
    elbow = Vector((0.75 * sx, -0.62, 0.42))
    wrist = Vector((0.55 * sx, -0.95, 0.38))
    chain([sh, elbow, wrist], [0.08, 0.075, 0.09])
    palm_c = wrist + Vector((-0.08 * sx, -0.18, 0.0))
    ball(palm_c, 0.22, (0.85, 1.35, 0.9))
    base = palm_c + Vector((-0.05 * sx, -0.2, 0.0))
    # fixed finger (lower, toward the middle) and the moving finger (upper)
    chain([base + Vector((0, 0, -0.04)), base + Vector((-0.12 * sx, -0.22, -0.06)),
           base + Vector((-0.2 * sx, -0.32, -0.04))], [0.075, 0.05, 0.012])
    chain([base + Vector((0.02 * sx, 0, 0.07)), base + Vector((-0.06 * sx, -0.24, 0.13)),
           base + Vector((-0.17 * sx, -0.34, 0.08))], [0.075, 0.05, 0.012])

objs = [o for o in bpy.data.objects if o.type == "MESH"]
lo = Vector((min(v[i] for o in objs for v in o.bound_box for v in [o.matrix_world @ Vector(v)]) for i in range(3)))
hi = Vector((max(v[i] for o in objs for v in o.bound_box for v in [o.matrix_world @ Vector(v)]) for i in range(3)))
c = (lo + hi) / 2
R = (hi - lo).length * 0.5

cam_d = Vector((math.sin(azim) * math.cos(elev), -math.cos(azim) * math.cos(elev), math.sin(elev)))
bpy.ops.object.camera_add(location=c + cam_d * R * 2.3)
cam = bpy.context.object
cam.data.lens = 50
cam.data.sensor_width = 36
cam.rotation_mode = "QUATERNION"
cam.rotation_quaternion = (-cam_d).to_track_quat("-Z", "Y")
sc.camera = cam
near = (cam.location - c).length - R * 0.75
far = near + R * 1.3

mat = bpy.data.materials.new("depth")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
geo = nt.nodes.new("ShaderNodeNewGeometry")
cl = nt.nodes.new("ShaderNodeCombineXYZ")
cl.inputs[0].default_value, cl.inputs[1].default_value, cl.inputs[2].default_value = cam.location
dist = nt.nodes.new("ShaderNodeVectorMath")
dist.operation = "DISTANCE"
nt.links.new(geo.outputs["Position"], dist.inputs[0])
nt.links.new(cl.outputs[0], dist.inputs[1])
mr = nt.nodes.new("ShaderNodeMapRange")
mr.inputs["From Min"].default_value = near
mr.inputs["From Max"].default_value = far
mr.inputs["To Min"].default_value = 1.0
mr.inputs["To Max"].default_value = 0.08
nt.links.new(dist.outputs["Value"], mr.inputs["Value"])
em = nt.nodes.new("ShaderNodeEmission")
nt.links.new(mr.outputs["Result"], em.inputs["Color"])
o_ = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(em.outputs[0], o_.inputs[0])
for o in objs:
    o.data.materials.clear()
    o.data.materials.append(mat)

eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
sc.render.resolution_x = sc.render.resolution_y = 1024
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0, 0, 0, 1)
sc.world = w
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
