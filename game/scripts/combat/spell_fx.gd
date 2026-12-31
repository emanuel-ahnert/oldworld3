class_name SpellFx
extends RefCounted
## Spell visuals, all built in code: projectiles by element (a fireball with a flame trail, an
## ice shard, a shadow bolt trailing smoke, a holy orb with sparkles, a thorn with leaves, a
## crackling storm bolt, a water orb), impacts (a burst and a flash of light), the glow gathering
## in a caster's hand, rune circles on the ground, Moonbeam's column of light, and Hellfire
## Rain (its area marked by a burning circle, then meteors falling into it).

const COLORS := {
	"Fire": Color(1.0, 0.45, 0.1), "Ice": Color(0.55, 0.85, 1.0), "Water": Color(0.3, 0.6, 1.0),
	"Nature": Color(0.45, 0.9, 0.3), "Air": Color(0.7, 0.85, 1.0), "Holy": Color(1.0, 0.9, 0.5),
	"Dark": Color(0.65, 0.3, 1.0), "Physical": Color(0.9, 0.9, 0.9), "Arcane": Color(0.85, 0.45, 1.0),
}

static var _glow: Texture2D
static var _mats := {}


static func color(element: String) -> Color:
	return COLORS.get(element, Color.WHITE)


## A soft round dot (particles and glows).
static func glow_tex() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.75))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_glow = t
	return _glow


## Billboard material for particles and glows: additive (light) or mixed (smoke).
static func _sprite_mat(additive: bool) -> StandardMaterial3D:
	var key := "add" if additive else "mix"
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = glow_tex()
		m.no_depth_test = false
		m.disable_receive_shadows = true
		_mats[key] = m
	return _mats[key]


static func _emissive(c: Color, energy := 3.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## A particle emitter of soft dots. `colors`: start and end colour (alpha fades along).
static func particles(amount: int, life: float, size: float, c0: Color, c1: Color, additive := true,
		spread := 180.0, speed := Vector2(0.2, 0.8), gravity := Vector3.ZERO, box := 0.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.spread = spread
	pm.direction = Vector3.UP
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.gravity = gravity
	if box > 0.0:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = box
	var ramp := Gradient.new()
	ramp.set_color(0, c0)
	ramp.set_color(1, Color(c1.r, c1.g, c1.b, 0.0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.3))
	var st := CurveTexture.new()
	st.curve = sc
	pm.scale_curve = st
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _sprite_mat(additive)
	p.draw_pass_1 = q
	return p


## A glowing ball (billboarded) of `size` m.
static func orb(c: Color, size: float, energy := 2.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := _sprite_mat(true).duplicate() as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = false
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, 1.0)
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A crystal or thorn pointing along -Z: two cones base to base.
static func shard(c: Color, length: float, radius: float, sides := 6, energy := 1.5, alpha := 0.85) -> Node3D:
	var n := Node3D.new()
	var mat := _emissive(c, energy, alpha)
	for front in [true, false]:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = radius
		cm.height = length * (0.7 if front else 0.3)
		cm.radial_segments = sides
		cm.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# +Y -> -Z (front) or +Z (back); the bases meet at the origin.
		mi.rotation.x = -PI / 2 if front else PI / 2
		mi.position.z = -cm.height / 2 if front else cm.height / 2
		n.add_child(mi)
	return n


## The flying part of a spell: its look by element. Trails are the GPUParticles3D children
## (Projectile leaves them behind to fade when it hits).
static func bolt(element: String) -> Node3D:
	var n := Node3D.new()
	var c := color(element)
	match element:
		"Fire":
			n.add_child(Tail.make(Color(1.0, 0.4, 0.06), 0.42, 0.3))
			n.add_child(orb(Color(1.0, 0.75, 0.3), 0.55, 3.0))
			n.add_child(orb(Color(1.0, 0.95, 0.7), 0.25, 3.0))
			n.add_child(particles(160, 0.35, 0.18, Color(1.0, 0.7, 0.25, 0.6), Color(0.9, 0.15, 0.02), true, 60.0, Vector2(0.4, 1.2), Vector3(0, 1.5, 0), 0.18))
			n.add_child(particles(50, 0.8, 0.4, Color(0.25, 0.2, 0.18, 0.45), Color(0.1, 0.1, 0.1), false, 40.0, Vector2(0.2, 0.5), Vector3(0, 1.0, 0), 0.08))
		"Ice":
			n.add_child(Tail.make(c, 0.16, 0.25))
			n.add_child(shard(c, 0.7, 0.09, 6, 1.8))
			n.add_child(orb(c, 0.35, 1.5))
			n.add_child(particles(30, 0.5, 0.15, Color(0.85, 0.95, 1.0, 1), c, true, 60.0, Vector2(0.1, 0.4), Vector3(0, -1.0, 0), 0.1))
		"Water":
			n.add_child(Tail.make(c, 0.3, 0.3))
			n.add_child(orb(c, 0.5, 2.0))
			n.add_child(particles(30, 0.5, 0.14, Color(0.7, 0.85, 1.0, 1), c, true, 60.0, Vector2(0.2, 0.6), Vector3(0, -4.0, 0), 0.12))
		"Nature":
			n.add_child(Tail.make(c, 0.12, 0.3))
			n.add_child(shard(Color(0.35, 0.6, 0.2), 0.6, 0.05, 4, 1.0, 1.0))
			n.add_child(orb(c, 0.3, 1.6))
			n.add_child(particles(24, 0.7, 0.16, Color(0.5, 1.0, 0.35, 1), Color(0.2, 0.6, 0.1), true, 90.0, Vector2(0.2, 0.7), Vector3(0, -1.5, 0), 0.15))
		"Air":
			n.add_child(Tail.make(Color(0.75, 0.85, 1.0), 0.2, 0.2))
			n.add_child(orb(Color(0.8, 0.9, 1.0), 0.45, 3.5))
			n.add_child(orb(Color(1, 1, 1), 0.18, 4.0))
			var arcs := Crackle.new()
			arcs.tint = Color(0.75, 0.85, 1.0)
			n.add_child(arcs)
			n.add_child(particles(30, 0.3, 0.12, Color(0.9, 0.95, 1.0, 1), c, true, 180.0, Vector2(0.5, 1.5), Vector3.ZERO, 0.1))
		"Holy":
			n.add_child(Tail.make(c, 0.35, 0.35))
			n.add_child(orb(c, 0.6, 2.5))
			n.add_child(orb(Color(1, 1, 0.9), 0.22, 3.0))
			n.add_child(particles(36, 0.6, 0.12, Color(1.0, 0.97, 0.75, 1), c, true, 180.0, Vector2(0.2, 0.6), Vector3(0, 0.5, 0), 0.2))
		"Dark":
			n.add_child(Tail.make(Color(0.5, 0.18, 0.9), 0.4, 0.45))
			n.add_child(orb(Color(0.55, 0.2, 0.95), 0.6, 2.0))
			n.add_child(orb(Color(0.08, 0.02, 0.12), 0.3, 1.0))
			n.add_child(particles(40, 0.7, 0.45, Color(0.18, 0.05, 0.25, 0.8), Color(0.05, 0.0, 0.08), false, 40.0, Vector2(0.1, 0.4), Vector3(0, 0.6, 0), 0.12))
			n.add_child(particles(24, 0.4, 0.2, Color(0.75, 0.4, 1.0, 1), c, true, 60.0, Vector2(0.2, 0.6), Vector3.ZERO, 0.15))
		"Arcane":
			# Arcane Missiles: a bright violet spark with a pink-white core, a long thin trail
			# and glittering motes.
			n.add_child(Tail.make(Color(0.8, 0.4, 1.0), 0.18, 0.4))
			n.add_child(orb(c, 0.42, 3.0))
			n.add_child(orb(Color(1.0, 0.85, 1.0), 0.16, 3.5))
			n.add_child(particles(40, 0.45, 0.1, Color(1.0, 0.8, 1.0, 1), c, true, 180.0, Vector2(0.2, 0.7), Vector3.ZERO, 0.12))
		_:
			n.add_child(orb(c, 0.4, 2.5))
	return n


## Whether bolt(element) has a direction (a shard or thorn turns along its path).
static func pointed(element: String) -> bool:
	return element in ["Ice", "Nature"]


## A spell landing: a burst of particles and a short flash of light, cleaned up after.
static func impact(pos: Vector3, element: String, scale := 1.0) -> void:
	var c := color(element)
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = pos
	var burst := particles(int(28 * scale), 0.5, 0.3 * scale, Color(minf(c.r * 1.2, 1), minf(c.g * 1.2, 1), minf(c.b * 1.2, 1), 0.75), c,
		true, 180.0, Vector2(1.5, 4.0) * scale, Vector3(0, -3.0, 0) if element != "Dark" else Vector3(0, 1, 0), 0.1)
	burst.one_shot = true
	burst.explosiveness = 0.95
	n.add_child(burst)
	burst.emitting = true
	if element in ["Fire", "Dark"]:
		var smoke := particles(int(12 * scale), 1.0, 0.7 * scale, Color(0.2, 0.18, 0.16, 0.5), Color(0.1, 0.1, 0.1), false,
			180.0, Vector2(0.3, 1.0) * scale, Vector3(0, 1.0, 0), 0.2)
		smoke.one_shot = true
		smoke.explosiveness = 0.9
		n.add_child(smoke)
		smoke.emitting = true
	var light := OmniLight3D.new()
	light.light_color = c
	light.light_energy = 4.0 * scale
	light.omni_range = 4.0 * scale
	light.shadow_enabled = false
	n.add_child(light)
	var tw := n.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_interval(1.0)
	tw.tween_callback(n.queue_free)


## A meteor's blast: flames (orange to deep red) and sparks, rising smoke, a ring of heat
## running out over the ground, a flash of light and a scorch mark that fades.
static func explosion(at: Vector3) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = at
	var parts: Array[GPUParticles3D] = [
		particles(36, 0.6, 0.9, Color(1.0, 0.45, 0.08, 0.7), Color(0.55, 0.05, 0.0), true, 70.0, Vector2(2.0, 5.0), Vector3(0, -2.0, 0), 0.4),
		particles(30, 0.9, 0.18, Color(1.0, 0.8, 0.4, 1.0), Color(1.0, 0.3, 0.0), true, 80.0, Vector2(5.0, 10.0), Vector3(0, -9.0, 0), 0.2),
		particles(18, 2.2, 2.0, Color(0.14, 0.1, 0.08, 0.6), Color(0.06, 0.06, 0.06), false, 50.0, Vector2(0.8, 2.0), Vector3(0, 0.8, 0), 0.6),
	]
	for p in parts:
		p.one_shot = true
		p.explosiveness = 0.9
		p.position.y = 0.4
		n.add_child(p)
		p.emitting = true
	# The heat ring on the ground.
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	ring.mesh = q
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_texture = _ring_tex()
	rm.albedo_color = Color(1.0, 0.45, 0.1, 1.0)
	ring.material_override = rm
	ring.position.y = 0.12
	ring.scale = Vector3.ONE * 0.5
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ring)
	# The scorch mark.
	var scorch := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(2.6, 2.6)
	sq.orientation = PlaneMesh.FACE_Y
	scorch.mesh = sq
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = glow_tex()
	sm.albedo_color = Color(0.05, 0.03, 0.02, 0.85)
	scorch.material_override = sm
	scorch.position.y = 0.07
	scorch.rotation.y = randf() * TAU
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(scorch)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.1)
	light.light_energy = 7.0
	light.omni_range = 7.0
	light.position.y = 1.0
	n.add_child(light)
	var tw := n.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3.ONE * 6.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.45)
	tw.tween_property(light, "light_energy", 0.0, 0.5)
	tw.tween_property(sm, "albedo_color:a", 0.0, 3.0).set_delay(1.5)
	tw.chain().tween_callback(n.queue_free)


static var _ring: Texture2D


## A thin bright ring fading inward and outward (the heat ring of an explosion).
static func _ring_tex() -> Texture2D:
	if _ring == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.6, 0.85, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.15), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_ring = t
	return _ring


## Light gathering in a caster's hand while casting (attach it to the hand).
static func hand_glow(element: String) -> Node3D:
	var c := color(element)
	var n := Node3D.new()
	n.add_child(orb(c, 0.3, 2.5))
	n.add_child(orb(Color(1, 1, 1), 0.1, 3.0))
	var swirl := particles(24, 0.6, 0.1, Color(minf(c.r * 1.3, 1), minf(c.g * 1.3, 1), minf(c.b * 1.3, 1), 1), c, true, 180.0, Vector2(0.1, 0.3), Vector3(0, 0.4, 0), 0.25)
	n.add_child(swirl)
	var light := OmniLight3D.new()
	light.light_color = c
	light.light_energy = 1.2
	light.omni_range = 2.5
	n.add_child(light)
	return n


## A rune circle lying on the ground, `radius` m, turning. It lies on the ground's shape (a flat
## plane had rises in the ground poking through it: Blizzard, Hellfire Rain on a slope).
static func rune(c: Color, radius: float, fill := 0.12, spin := 0.3) -> MeshInstance3D:
	var mi := GroundRune.new()
	mi.size = radius * 2.0
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pm                         # (until it is in the world: then the draped grid)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rune.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("fill", fill)
	m.set_shader_parameter("spin", spin)
	m.set_shader_parameter("strength", 1.0)        # set, so tweens find it (its fade)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A square laid over the ground (World.height_at) a little above it, its UVs as a PlaneMesh's
## (the rune shader draws on them); laid again when it moves (a marker following its target, the
## rune under a caster) or turns. Local y of the node itself is ignored: the grid takes the
## ground's height wherever it is.
class GroundRune extends MeshInstance3D:
	const LIFT := 0.1
	var size := 2.0
	var _at := Transform3D()
	var _laid := false

	func _process(_dt: float) -> void:
		var xf := global_transform
		if _laid and xf.origin.distance_to(_at.origin) < 0.15 and xf.basis.is_equal_approx(_at.basis):
			return
		_at = xf
		_laid = true
		_lay()

	func _lay() -> void:
		var n := clampi(int(size * 1.5), 6, 32)
		var inv := global_transform.affine_inverse()
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var norms := PackedVector3Array()
		var idx := PackedInt32Array()
		for j in n + 1:
			for i in n + 1:
				var u := float(i) / n
				var v := float(j) / n
				var w := global_transform * Vector3((u - 0.5) * size, 0, (v - 0.5) * size)
				w.y = World.height_at(w.x, w.z) + LIFT
				verts.append(inv * w)
				uvs.append(Vector2(u, v))
				norms.append(Vector3.UP)
		for j in n:
			for i in n:
				var a := j * (n + 1) + i
				idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh = am
		custom_aabb = AABB(Vector3(-size, -50, -size), Vector3(size * 2, 100, size * 2))


## Smite: small golden rays of light bursting out of `pos` (the target's chest) in every
## direction, shooting out and fading in under half a second, with a bright core and a flash.
## `size`: the target's (1 for a man).
const SHADOW := Color(0.62, 0.38, 1.0)        ## the priest's shadow magic (Mind Blast, Mind Flay)
static func light_rays(pos: Vector3, size := 1.0, tint := Color(1.0, 0.82, 0.35)) -> void:
	var gold := tint
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = pos
	var mat := _emissive(gold, 4.0, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var spike := CylinderMesh.new()               # a thin needle, sharp at its far end
	spike.top_radius = 0.0
	spike.bottom_radius = 0.035 * size
	spike.height = 1.0
	spike.radial_segments = 5
	spike.rings = 1
	var tw := n.create_tween().set_parallel()
	for k in 14:
		# Spread round evenly (a spiral over the sphere), each a little off, more of them sideways.
		var y := 1.0 - (k + 0.5) / 14.0 * 2.0
		var r := sqrt(1.0 - y * y)
		var ang := k * 2.39996 + randf_range(-0.3, 0.3)
		var dir := Vector3(cos(ang) * r, y * 0.7, sin(ang) * r).normalized()
		var ray := Node3D.new()
		n.add_child(ray)
		ray.basis = Basis(Quaternion(Vector3.UP, dir))
		var mi := MeshInstance3D.new()
		mi.mesh = spike
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 0.5
		ray.add_child(mi)
		var length := randf_range(0.45, 0.95) * size
		ray.scale = Vector3(1, 0.05, 1)
		ray.position = dir * 0.1 * size
		tw.tween_property(ray, "scale", Vector3(1, length, 1), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(ray, "position", dir * 0.35 * size, 0.4)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12 * size
	sm.height = 0.24 * size
	core.mesh = sm
	var cmat := _emissive(gold.lerp(Color.WHITE, 0.6), 6.0, 1.0)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core.material_override = cmat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(core)
	var light := OmniLight3D.new()
	light.light_color = gold
	light.light_energy = 3.0
	light.omni_range = 4.0 * size
	n.add_child(light)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3).set_delay(0.15)
	tw.tween_property(cmat, "albedo_color:a", 0.0, 0.2)
	tw.tween_property(core, "scale", Vector3.ONE * 1.8, 0.2)
	tw.tween_property(light, "light_energy", 0.0, 0.4)
	tw.chain().tween_callback(n.queue_free)


static func _glint_quad(tint: Color, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = QuadMesh.new()                  # (1 m; the shader sizes it and turns it to the camera)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/seal.gdshader")
	for k: Array in [["tint", tint], ["size", size], ["strength", 1.0]]:
		m.set_shader_parameter(k[0], k[1])
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	return mi


## Holy Seal's extra hit: a small golden four-pointed glint on the target's side towards the
## hero (`from`) and a few sparks, gone in a quarter second. Small on purpose: every blow has it.
static func holy_glint(at: Vector3, from: Vector3, size := 1.0) -> void:
	var gold := Color(1.0, 0.84, 0.42)
	var n := Node3D.new()
	World.root.add_child(n)
	var side := Vector3(from.x - at.x, 0, from.z - at.z)
	n.global_position = at + side.limit_length(0.3 * size) + Vector3(randf_range(-0.12, 0.12), randf_range(-0.15, 0.1), randf_range(-0.12, 0.12))
	var star := _glint_quad(gold, 0.3)
	n.add_child(star)
	var m := star.material_override as ShaderMaterial
	m.set_shader_parameter("pull", 0.35 * size)
	m.set_shader_parameter("turn", randf_range(-0.35, 0.35))
	var sparks := particles(9, 0.4, 0.07, Color(1.0, 0.95, 0.7, 1.0), gold, true, 180.0, Vector2(0.9, 2.2), Vector3(0, -3.5, 0), 0.06)
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	n.add_child(sparks)
	sparks.emitting = true
	var full := 0.85 * clampf(size, 0.8, 1.6)
	var tw := n.create_tween()
	tw.tween_property(m, "shader_parameter/size", full, 0.07).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "shader_parameter/size", full * 0.6, 0.18)
	tw.parallel().tween_property(m, "shader_parameter/strength", 0.0, 0.18)
	tw.tween_callback(star.hide)
	tw.tween_interval(0.4)
	tw.tween_callback(n.queue_free)


## Casting a paladin's seal (with the "vow" clip): the seal's own light (SealGlow) wells up from
## his feet round the whole body, thick at first, and thins out into the faint glow that stays.
## Holy Seal: golden tongues and sparks; Seal of Wisdom: blue motes winding up fast, then slower.
class SealCast extends Node3D:
	const RISE := 0.6                   ## s the light keeps welling up
	var _spin := 0.0                    ## rad/s, dying away

	static func start(body: Node3D, id: String) -> void:
		var old := body.get_node_or_null("SealCastFx")
		if old:
			old.name = "SealCastOld"
			old.queue_free()
		var fx := SealCast.new()
		fx.name = "SealCastFx"
		body.add_child(fx)
		fx._play(id == "seal_of_wisdom")

	func _play(wisdom: bool) -> void:
		var tint := Color(0.42, 0.7, 1.0) if wisdom else Color(1.0, 0.78, 0.36)
		var parts: Array[GPUParticles3D] = []
		if wisdom:
			_spin = 7.0
			parts.append(SealGlow._ring(SpellFx.particles(110, 1.1, 0.042, Color(0.75, 0.9, 1.0, 0.95), Color(0.35, 0.6, 1.0), true, 8.0,
				Vector2(0.9, 1.9), Vector3(0, 0.3, 0)), 0.6, 0.42, 0.3))
			var wake := SealGlow._ring(SpellFx.particles(40, 0.8, 0.2, Color(0.5, 0.75, 1.0, 0.3), Color(0.25, 0.5, 1.0), true, 6.0,
				Vector2(1.2, 2.0), Vector3(0, 0.4, 0)), 0.55, 0.4, 0.4)
			(wake.draw_pass_1 as QuadMesh).size = Vector2(0.04, 0.26)
			parts.append(wake)
		else:
			var tongues := SealGlow._ring(SpellFx.particles(64, 0.7, 0.2, Color(1.0, 0.86, 0.45, 0.5), Color(1.0, 0.55, 0.12), true, 8.0,
				Vector2(1.3, 2.4), Vector3(0, 0.6, 0)), 0.5, 0.3, 0.5)
			(tongues.draw_pass_1 as QuadMesh).size = Vector2(0.06, 0.38)
			parts.append(tongues)
			parts.append(SealGlow._ring(SpellFx.particles(76, 1.0, 0.04, Color(1.0, 0.97, 0.8, 0.95), tint, true, 22.0,
				Vector2(0.9, 2.0), Vector3(0, 0.3, 0)), 0.55, 0.25, 0.5))
		for p in parts:
			p.local_coords = true              # (with him, not left behind as he runs)
			p.position.y = 0.3
			add_child(p)
		var light := OmniLight3D.new()
		light.light_color = tint
		light.light_energy = 0.0
		light.omni_range = 2.6
		light.position = Vector3(0, 0.5, -0.7)      # (before him: it shines on his front)
		add_child(light)
		var tw := create_tween()
		tw.tween_property(light, "light_energy", 1.3, 0.25)
		tw.parallel().tween_property(light, "position:y", 1.3, RISE).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			for p in parts:
				p.emitting = false)
		tw.tween_property(light, "light_energy", 0.0, 0.7)
		tw.tween_interval(0.6)
		tw.tween_callback(queue_free)

	func _process(dt: float) -> void:
		rotation.y += _spin * dt
		_spin = move_toward(_spin, 0.0, dt * 5.0)


## The paladin's active seal round his body for as long as it lasts, kept faint: Holy Seal a few
## thin golden wisps and sparks rising (as Inner Fire, far fewer, no light of its own), Seal of
## Wisdom small blue motes winding slowly up round him.
class SealGlow extends Node3D:
	const WAIT := 0.4                   ## s after the cast: it takes over as the surge thins out
	var stats: Combatant
	var _parts := {}                    ## seal -> its emitters
	var _turning: GPUParticles3D
	var _age := {}                      ## seal -> s it has been on

	static func keep(body: Node3D, p_stats: Combatant) -> void:
		if body.has_node("SealGlowFx"):
			return
		var fx := SealGlow.new()
		fx.name = "SealGlowFx"
		fx.stats = p_stats
		body.add_child(fx)

	func _ready() -> void:
		var gold := Color(1.0, 0.8, 0.38)
		var wisps := _ring(SpellFx.particles(16, 0.7, 0.2, Color(1.0, 0.86, 0.45, 0.42), Color(1.0, 0.55, 0.12), true, 8.0,
			Vector2(1.0, 1.7), Vector3(0, 0.5, 0)), 0.46, 0.3, 0.7)
		(wisps.draw_pass_1 as QuadMesh).size = Vector2(0.045, 0.3)      # (thin tongues, not puffs)
		wisps.position.y = 0.45
		var sparks := _ring(SpellFx.particles(13, 1.2, 0.055, Color(1.0, 0.97, 0.8, 0.9), gold, true, 25.0,
			Vector2(0.5, 1.1), Vector3(0, 0.25, 0)), 0.5, 0.25, 1.0)
		sparks.position.y = 0.75
		_turning = _ring(SpellFx.particles(14, 2.2, 0.06, Color(0.75, 0.9, 1.0, 0.85), Color(0.35, 0.6, 1.0), true, 6.0,
			Vector2(0.45, 0.75), Vector3.ZERO), 0.56, 0.48, 0.5)
		# (All of them move with him: left in the world they made a tail behind him as he ran.)
		for e: GPUParticles3D in [wisps, sparks, _turning]:
			e.local_coords = true
		_turning.position.y = 0.4
		_parts = {"holy_seal": [wisps, sparks], "seal_of_wisdom": [_turning]}
		for id: String in _parts:
			for e: GPUParticles3D in _parts[id]:
				e.emitting = false
				add_child(e)

	static func _ring(p: GPUParticles3D, outer: float, inner: float, high: float) -> GPUParticles3D:
		var pm := p.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = outer
		pm.emission_ring_inner_radius = inner
		pm.emission_ring_height = high
		return p

	func _process(dt: float) -> void:
		_turning.rotation.y += dt * 1.5
		for id: String in _parts:
			var on := not stats.dead and stats.has_buff(id)
			_age[id] = float(_age.get(id, 0.0)) + dt if on else 0.0
			for e: GPUParticles3D in _parts[id]:
				if e.emitting != (on and _age[id] > WAIT):
					e.emitting = not e.emitting


## Holy Shield (paladin): the shield on his arm glows gold for as long as the buff lasts
## (shaders/holy_shield.gdshader over it, and a small warm light), flashing when it blocks.
class ShieldGlow extends Node3D:
	const GOLD := Color(1.0, 0.78, 0.36)
	var stats: Combatant
	var _mat := ShaderMaterial.new()
	var _light := OmniLight3D.new()
	var _amount := 0.0
	var _flash := 0.0
	var _scan := 0.0
	var _covered: Array[GeometryInstance3D] = []

	static func keep(body: Node3D, p_stats: Combatant) -> void:
		if body.has_node("ShieldGlowFx"):
			(body.get_node("ShieldGlowFx") as ShieldGlow).flash()
			return
		var fx := ShieldGlow.new()
		fx.name = "ShieldGlowFx"
		fx.stats = p_stats
		body.add_child(fx)
		fx.flash()

	func flash() -> void:
		_flash = 1.0

	func _ready() -> void:
		_mat.shader = load("res://shaders/holy_shield.gdshader")
		_mat.set_shader_parameter("tint", GOLD)
		_light.light_color = GOLD
		_light.omni_range = 2.2
		_light.light_energy = 0.0
		add_child(_light)

	func _process(dt: float) -> void:
		var on := not stats.dead and stats.has_buff("holy_shield")
		_amount = move_toward(_amount, 1.0 if on else 0.0, dt * 3.0)
		_flash = move_toward(_flash, 0.0, dt * 3.0)
		_mat.set_shader_parameter("amount", _amount)
		_mat.set_shader_parameter("flash", _flash)
		if not on and _amount <= 0.0:
			queue_free()
			return
		_scan -= dt
		if _scan <= 0.0:
			_scan = 0.3                     # (another shield taken up meanwhile)
			_cover()
		var at := _covered[0] if not _covered.is_empty() and is_instance_valid(_covered[0]) else null
		_light.visible = at != null and at.is_visible_in_tree()
		if at:
			_light.global_position = at.global_transform * at.get_aabb().get_center()
		_light.light_energy = (0.7 + 1.5 * _flash) * _amount

	func _cover() -> void:
		_covered.clear()
		var model = get_parent().get("model")
		var att: Node = model._held.get("shield") if model else null
		if att == null:
			return
		for g: GeometryInstance3D in att.find_children("*", "MeshInstance3D", true, false):
			_covered.append(g)
			g.material_overlay = _mat

	func _exit_tree() -> void:
		for g in _covered:
			if is_instance_valid(g) and g.material_overlay == _mat:
				g.material_overlay = null


## Absolution (paladin): a burst of golden light in his casting hand, gone in half a second.
static func hand_flare(model: Humanoid) -> void:
	var glow := hand_glow("Holy")
	var att := model.attach_to_bone("RightHand", glow, Vector3(0, -0.08, 0.04))      # (the one he raises; the left is behind the shield)
	if att == null:
		return
	var star := _glint_quad(Color(1.0, 0.84, 0.42), 0.0)
	att.add_child(star)
	var m := star.material_override as ShaderMaterial
	var tw := att.create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("pull", v), 0.1, 1.3, 0.12)
	tw.tween_method(func(v: float): m.set_shader_parameter("pull", v), 1.3, 0.05, 0.5)
	tw.tween_callback(att.queue_free)


## Absolution: golden light closes round the target for about a second: laid over its body
## (shaders/holy_shield.gdshader), flames of light rising round it, a warm glow on the ground.
## It stays with the target, also as that falls.
class Engulf extends Node3D:
	const TIME := 1.05
	const GOLD := Color(1.0, 0.76, 0.3)
	var target: Enemy
	var _mat := ShaderMaterial.new()
	var _light := OmniLight3D.new()
	var _flames: Array[GPUParticles3D] = []
	var _covered: Array[GeometryInstance3D] = []
	var _t := 0.0

	static func on(e: Enemy) -> void:
		var fx := Engulf.new()
		fx.target = e
		World.root.add_child(fx)
		fx.global_position = e.global_position

	func _ready() -> void:
		var size := target.foot_size()
		var high := clampf((target.aim_point().y - target.global_position.y) / 0.7, 0.6, 5.0)
		_mat.shader = load("res://shaders/holy_shield.gdshader")
		_mat.set_shader_parameter("tint", GOLD)
		if target.kind != "sandworm":                    # (its body is bent in its own shader)
			for g: GeometryInstance3D in target._model.find_children("*", "MeshInstance3D", true, false):
				if g.material_overlay == null:
					_covered.append(g)
					g.material_overlay = _mat
		var tongues := SealGlow._ring(SpellFx.particles(46, 0.55, 0.3, Color(1.0, 0.86, 0.45, 0.6), Color(1.0, 0.6, 0.15), true, 6.0,
			Vector2(1.2, 2.2) * high * 0.8, Vector3(0, 0.5, 0)), 0.75 * size, 0.35 * size, high * 0.5)
		(tongues.draw_pass_1 as QuadMesh).size = Vector2(0.14 * size, 0.6 * high * 0.6)
		tongues.position.y = high * 0.3
		var sparks := SealGlow._ring(SpellFx.particles(30, 0.8, 0.07, Color(1.0, 0.97, 0.8, 1.0), GOLD, true, 30.0,
			Vector2(0.8, 2.0), Vector3(0, 0.6, 0)), 0.8 * size, 0.2, high)
		sparks.position.y = high * 0.5
		_flames = [tongues, sparks]
		for p in _flames:
			p.local_coords = true
			add_child(p)
		_light.light_color = GOLD
		_light.omni_range = 3.5 * size
		_light.position.y = high * 0.6
		_light.light_energy = 0.0
		add_child(_light)

	func _process(dt: float) -> void:
		_t += dt
		if is_instance_valid(target):
			global_position = target.global_position
		var a := minf(_t / 0.12, 1.0) * clampf((TIME - _t) / 0.35, 0.0, 1.0)
		_mat.set_shader_parameter("amount", a)
		_mat.set_shader_parameter("flash", a)
		_light.light_energy = 2.5 * a
		if _t > TIME - 0.4:
			for p in _flames:
				p.emitting = false
		if _t > TIME + 0.8:
			queue_free()

	func _exit_tree() -> void:
		for g in _covered:
			if is_instance_valid(g) and g.material_overlay == _mat:
				g.material_overlay = null


## Suffering (priest): purple darkness closes over the target and holds it for about a second: its body
## goes black with violet veins, dark smoke winds round it (shaders/suffering.gdshader, on the body
## and on a capsule about it), black flames lick up from the ground. It stays with the target, also as
## that falls.
class Suffering extends Node3D:
	const TIME := 1.1
	const CLOSE := 0.14            ## s until it has closed
	const VIOLET := Color(0.45, 0.12, 0.95)
	var target: Enemy
	var _body := ShaderMaterial.new()
	var _cloud := ShaderMaterial.new()
	var _shell := MeshInstance3D.new()
	var _light := OmniLight3D.new()
	var _smoke: Array[GPUParticles3D] = []
	var _covered: Array[GeometryInstance3D] = []
	var _t := 0.0

	static func on(e: Enemy) -> void:
		var fx := Suffering.new()
		fx.target = e
		World.root.add_child(fx)
		fx.global_position = e.global_position

	func _ready() -> void:
		var size := target.foot_size()
		var high := clampf((target.aim_point().y - target.global_position.y) / 0.7, 0.6, 5.0)
		for m: ShaderMaterial in [_body, _cloud]:
			m.shader = load("res://shaders/suffering.gdshader")
		_cloud.set_shader_parameter("shell", 1.0)
		_cloud.set_shader_parameter("grow", 0.0)
		if target.kind != "sandworm":                    # (its body is bent in its own shader)
			for g: GeometryInstance3D in target._model.find_children("*", "MeshInstance3D", true, false):
				if g.material_overlay == null:
					_covered.append(g)
					g.material_overlay = _body
		var cap := CapsuleMesh.new()
		cap.radius = 1.0 * size
		cap.height = maxf(high * 1.7, cap.radius * 2.0)
		_cloud.set_shader_parameter("half_high", cap.height * 0.5)
		_shell.mesh = cap
		_shell.material_override = _cloud
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.position.y = high * 0.52
		add_child(_shell)
		# (mixed, not added: dark)
		var flames := SealGlow._ring(SpellFx.particles(60, 0.6, 0.3, Color(0.16, 0.03, 0.34, 0.85), Color(0.02, 0.0, 0.05), false, 8.0,
			Vector2(1.2, 2.4) * high * 0.7, Vector3(0, 0.5, 0)), 0.8 * size, 0.4 * size, high * 0.3)
		(flames.draw_pass_1 as QuadMesh).size = Vector2(0.2 * size, 0.42 * high)
		flames.position.y = high * 0.2
		var puffs := SealGlow._ring(SpellFx.particles(44, 0.9, 0.65 * size, Color(0.05, 0.0, 0.11, 0.6), Color(0.1, 0.02, 0.2), false, 40.0,
			Vector2(0.3, 0.9), Vector3(0, 0.6, 0)), 0.7 * size, 0.2, high)
		puffs.position.y = high * 0.5
		var motes := SealGlow._ring(SpellFx.particles(26, 0.7, 0.07, Color(0.7, 0.35, 1.0, 1.0), VIOLET, true, 30.0,
			Vector2(0.6, 1.8), Vector3(0, 0.6, 0)), 0.9 * size, 0.3, high)
		motes.position.y = high * 0.5
		_smoke = [flames, puffs, motes]
		for p in _smoke:
			p.local_coords = true
			add_child(p)
		_light.light_color = VIOLET
		_light.omni_range = 3.5 * size
		_light.position.y = high * 0.6
		add_child(_light)
		_process(0.0)

	func _process(dt: float) -> void:
		_t += dt
		if is_instance_valid(target):
			global_position = target.global_position
		var shut := 1.0 - pow(1.0 - minf(_t / CLOSE, 1.0), 2.0)
		var a := shut * smoothstep(0.0, 1.0, clampf((TIME - _t) / 0.35, 0.0, 1.0))
		for m: ShaderMaterial in [_body, _cloud]:
			m.set_shader_parameter("amount", a)
			m.set_shader_parameter("turn", _t * 2.6)
		var wide := lerpf(1.7, 1.0, shut)
		_shell.scale = Vector3(wide, lerpf(1.15, 1.0, shut), wide)
		_shell.visible = a > 0.0
		_light.light_energy = 1.6 * a
		if _t > TIME - 0.35:
			for p in _smoke:
				p.emitting = false
		if _t > TIME + 0.9:
			queue_free()

	func _exit_tree() -> void:
		for g in _covered:
			if is_instance_valid(g) and g.material_overlay == _body:
				g.material_overlay = null


## Ward of Darkness (priest, in Shadow Form): Suffering's darkness round himself, a little larger, for as
## long as the ward holds (shaders/ward_of_darkness): it closes over him, then thins out to smoke with
## violet veins winding round him, seen through in the middle. Its light goes down with the shield, flares
## with every hit it soaks; used up it bursts, given up (Shadow Form left) it drifts apart.
class DarkWard extends Node3D:
	const VIOLET := Color(0.5, 0.15, 1.0)
	const SIZE := Vector2(1.2, 2.75)       ## its radius and height, m
	const CLOSED := 0.75                   ## s it stays closed all over when it goes up
	var stats: Combatant
	var _mat := ShaderMaterial.new()
	var _shell := MeshInstance3D.new()
	var _light := OmniLight3D.new()
	var _smoke: Array[GPUParticles3D] = []
	var _full := 1.0
	var _last := 0
	var _flash := 0.0
	var _t := 0.0
	var _over := -1.0                      ## s since it ended
	var _burst := false

	static func start(body: Node3D, p_stats: Combatant) -> DarkWard:
		var old := body.get_node_or_null("DarkWardFx")
		if old:
			old.name = "DarkWardOld"
			old.queue_free()
		var fx := DarkWard.new()
		fx.name = "DarkWardFx"
		fx.stats = p_stats
		body.add_child(fx)
		return fx

	func _ready() -> void:
		_full = maxf(1.0, float(stats.absorb))
		_last = stats.absorb
		_mat.shader = preload("res://shaders/ward_of_darkness.gdshader")
		var cap := CapsuleMesh.new()
		cap.radius = SIZE.x
		cap.height = SIZE.y
		_mat.set_shader_parameter("half_high", SIZE.y * 0.5)
		_shell.mesh = cap
		_shell.material_override = _mat
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.position.y = 1.02
		add_child(_shell)
		# (flames mixed, not added: dark; the motes glow)
		var flames := SealGlow._ring(SpellFx.particles(44, 0.8, 0.3, Color(0.2, 0.04, 0.45, 0.8), Color(0.03, 0.0, 0.08), false, 8.0,
			Vector2(0.8, 1.7), Vector3(0, 0.5, 0)), SIZE.x * 0.95, SIZE.x * 0.75, 0.2)
		(flames.draw_pass_1 as QuadMesh).size = Vector2(0.2, 0.45)
		flames.position.y = 0.15
		var motes := SealGlow._ring(SpellFx.particles(26, 1.3, 0.06, Color(0.75, 0.4, 1.0, 1.0), VIOLET, true, 25.0,
			Vector2(0.3, 1.1), Vector3(0, 0.4, 0)), SIZE.x, SIZE.x * 0.8, 1.6)
		motes.position.y = 0.9
		_smoke = [flames, motes]
		for p in _smoke:
			add_child(p)
		_light.light_color = VIOLET
		_light.omni_range = 4.5
		_light.position.y = 1.1
		add_child(_light)
		_process(0.0)

	func _process(dt: float) -> void:
		_t += dt
		if _over < 0.0:
			if stats == null or stats.dead or not stats.has_buff("ward_of_darkness") or stats.absorb <= 0:
				_burst = stats != null and not stats.dead and stats.has_buff("shadowform")       # (used up, not given up)
				_over = 0.0
				for p in _smoke:
					p.emitting = false
				if _burst:
					var sp := SpellFx.particles(46, 0.8, 0.08, Color(0.8, 0.5, 1.0, 1.0), VIOLET, true, 180.0, Vector2(2.0, 3.8), Vector3.ZERO, SIZE.x * 0.8)
					sp.position.y = 1.0
					sp.one_shot = true
					sp.explosiveness = 0.95
					add_child(sp)
			else:
				if stats.absorb < _last:
					_flash = 1.0
				_last = stats.absorb
		else:
			_over += dt
			if _over > 1.4:
				queue_free()
				return
		_flash = maxf(0.0, _flash - dt * 3.5)
		var shut := 1.0 - pow(1.0 - minf(_t / 0.18, 1.0), 2.0)
		var gone := clampf(_over / (0.3 if _burst else 0.7), 0.0, 1.0)
		var left := clampf(float(stats.absorb) / _full, 0.0, 1.0) if stats else 0.0
		_mat.set_shader_parameter("amount", shut * (1.0 - gone))
		_mat.set_shader_parameter("dense", 1.0 - smoothstep(CLOSED * 0.55, CLOSED * 1.5, _t))
		_mat.set_shader_parameter("strength", left)
		_mat.set_shader_parameter("flash", 1.0 if _burst else _flash)
		_mat.set_shader_parameter("turn", _t * 1.1 + 1.6 * (1.0 - exp(-_t * 2.0)))       # (faster as it closes)
		var wide := lerpf(1.6, 1.0, shut) * (1.0 + 0.015 * sin(_t * 3.0)) + gone * (0.35 if _burst else 0.12)
		_shell.scale = Vector3(wide, lerpf(1.12, 1.0, shut) + gone * 0.1, wide)
		_shell.visible = gone < 1.0
		_light.light_energy = (0.5 + 0.4 * left + 1.6 * _flash) * shut * (1.0 - gone)


## Counterspell: a blue magic circle closes on the target's chest, facing the camera, and bursts like
## glass with the spell in it (shaders/counterspell.gdshader): splinters, sparks, a flash.
class Counterspell extends Node3D:
	const BLUE := Color(0.08, 0.36, 1.0)
	const CLOSE := 0.13            ## s until the circle has closed
	const BURST := 0.2             ## when it breaks
	const TIME := 0.95
	var target: Enemy
	var _circle := MeshInstance3D.new()
	var _mat := ShaderMaterial.new()
	var _light := OmniLight3D.new()
	var _flash: MeshInstance3D
	var _sparks: GPUParticles3D
	var _size := 1.0
	var _t := 0.0

	static func on(e: Enemy) -> void:
		var fx := Counterspell.new()
		fx.target = e
		World.root.add_child(fx)
		fx.global_position = e.aim_point()

	func _ready() -> void:
		_size = 1.05 * clampf((target.aim_point().y - target.global_position.y) / 1.3, 0.7, 2.6)
		_mat.shader = load("res://shaders/counterspell.gdshader")
		_mat.set_shader_parameter("tint", BLUE)
		_mat.set_shader_parameter("strength", 0.0)
		_circle.mesh = _splinters()
		_circle.material_override = _mat
		_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_circle.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
		add_child(_circle)
		_flash = SpellFx.orb(Color(0.1, 0.4, 1.0), 1.5 * _size, 1.0)
		_flash.hide()
		add_child(_flash)
		_sparks = SpellFx.particles(34, 0.7, 0.09, Color(0.35, 0.7, 1.0, 1.0), BLUE, false, 180.0, Vector2(1.5, 4.0) * _size, Vector3(0, -4.0, 0), 0.25 * _size)
		_sparks.one_shot = true
		_sparks.explosiveness = 0.95
		_sparks.emitting = false
		add_child(_sparks)
		_light.light_color = BLUE
		_light.omni_range = 4.0 * _size
		_light.light_energy = 0.0
		add_child(_light)
		_process(0.0)

	func _process(dt: float) -> void:
		_t += dt
		if is_instance_valid(target) and target.is_inside_tree():
			global_position = target.aim_point()
		var cam := get_viewport().get_camera_3d()
		if cam:
			# Before the body, not in it; turned to the camera.
			var to := cam.global_position - global_position
			if to.length() > 1.0:
				_circle.global_position = global_position + to.normalized() * minf(0.55 * _size, to.length() * 0.4)
				_circle.global_basis = cam.global_basis
		var shut := clampf(_t / CLOSE, 0.0, 1.0)
		var b := clampf((_t - BURST) / (TIME - BURST), 0.0, 1.0)
		_circle.scale = Vector3.ONE * _size * lerpf(1.9, 1.0, 1.0 - pow(1.0 - shut, 2.0))
		_circle.rotate_object_local(Vector3.BACK, (1.0 - shut) * 1.6)
		_mat.set_shader_parameter("strength", shut * pow(1.0 - b, 1.3))
		_mat.set_shader_parameter("burst", 1.0 - pow(1.0 - b, 2.2))
		if _t >= BURST and not _flash.visible:
			_flash.show()
			_sparks.emitting = true
		if _flash.visible:
			_flash.scale = Vector3.ONE * maxf(0.01, 1.0 - b * 3.5)
		_light.light_energy = shut * 1.2 if _t < BURST else 4.0 * pow(1.0 - b, 3.0)
		if _t > TIME + 0.2:
			queue_free()

	## The circle (radius 1) cut into splinters: 13 slices, each in two or three pieces.
	static func _splinters() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 13
		var cuts: Array[float] = []
		for i in n:
			cuts.append((i + randf_range(-0.3, 0.3)) * TAU / n)
		for i in n:
			var a0 := cuts[i]
			var a1 := cuts[(i + 1) % n] + (TAU if i == n - 1 else 0.0)
			var rings: Array = [0.0, randf_range(0.35, 0.6), 1.02] if i % 2 == 0 else [0.0, randf_range(0.25, 0.4), randf_range(0.6, 0.75), 1.02]
			for k in rings.size() - 1:
				var mid: Vector2 = Vector2.from_angle((a0 + a1) * 0.5) * (rings[k] + rings[k + 1]) * 0.5
				var c := Color(randf(), randf(), randf())
				var steps := 3
				for s in steps:
					var b0 := lerpf(a0, a1, float(s) / steps)
					var b1 := lerpf(a0, a1, float(s + 1) / steps)
					var q := [Vector2.from_angle(b0) * rings[k], Vector2.from_angle(b0) * rings[k + 1], Vector2.from_angle(b1) * rings[k + 1], Vector2.from_angle(b1) * rings[k]]
					for v: Vector2 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
						st.set_color(c)
						st.set_uv(v)
						st.set_uv2(mid)
						st.add_vertex(Vector3(v.x, v.y, 0))
		return st.commit()


## Moonbeam: a column of pale light falling onto `pos`, a flash where it lands.
static func beam(pos: Vector3, element := "Holy", tint := Color(0.75, 0.85, 1.0)) -> void:
	var c := tint if element == "Holy" else color(element)
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = pos
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.6
	cm.height = 24.0
	cm.cap_top = false
	cm.cap_bottom = false
	col.mesh = cm
	var mat := _emissive(c, 2.5, 0.35)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	col.material_override = mat
	col.position.y = 12.0
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(col)
	var core := col.duplicate() as MeshInstance3D
	core.scale = Vector3(0.35, 1, 0.35)
	n.add_child(core)
	var r := rune(c, 1.8, 0.4, 0.6)
	r.position.y = 0.06
	n.add_child(r)
	var dust := particles(40, 1.0, 0.18, Color(0.9, 0.95, 1.0, 1), c, true, 20.0, Vector2(1.0, 3.0), Vector3.ZERO, 0.6)
	n.add_child(dust)
	impact(pos + Vector3(0, 0.8, 0), element)
	var tw := n.create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.parallel().tween_property(r.material_override, "shader_parameter/strength", 0.0, 0.5)
	tw.tween_callback(func(): dust.emitting = false)
	tw.tween_interval(1.0)
	tw.tween_callback(n.queue_free)


## The Lightning Orb's strike: a jagged bolt (and a branch) from the sky onto the foe, a flash,
## gone in a quarter second.
## A caster's lightning (the Storm Orb): a jagged bolt from `from` (the weapon) to `to`,
## redrawn a few times as it flickers, gone in a third of a second; a flash where it strikes.
static func lightning_arc(from: Vector3, to: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.material_override = EnchantFx.arc_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	World.root.add_child(mi)
	var segs := maxi(8, int(from.distance_to(to) / 0.45))
	var draw := func() -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		EnchantFx.add_bolt(st, from, to, 0.22, 0.03, segs)
		EnchantFx.add_bolt(st, from, to, 0.32, 0.012, segs)          # a thinner fork beside it
		mi.mesh = st.commit()
	draw.call()
	var l := OmniLight3D.new()
	l.light_color = Color(0.7, 0.85, 1.0)
	l.light_energy = 3.0
	l.omni_range = 6.0
	mi.add_child(l)
	l.global_position = to
	impact(to, "Air", 0.8)
	var tw := mi.create_tween()
	for k in 3:
		tw.tween_interval(0.08)
		tw.tween_callback(draw)
	tw.tween_callback(mi.queue_free)


static func lightning_strike(pos: Vector3) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = pos
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(randf_range(-1.0, 1.0), 9.0, randf_range(-1.0, 1.0))
	var hit := Vector3(0, 1.0, 0)
	EnchantFx.add_bolt(st, top, hit, 0.35, 0.05, 12)
	var mid := top.lerp(hit, 0.45)
	EnchantFx.add_bolt(st, mid, mid + Vector3(randf_range(-1.6, 1.6), -2.2, randf_range(-1.6, 1.6)), 0.2, 0.03, 6)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := EnchantFx.arc_material().duplicate() as StandardMaterial3D
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(0.7, 0.85, 1.0)
	l.light_energy = 4.0
	l.omni_range = 9.0
	l.position = Vector3(0, 2.0, 0)
	n.add_child(l)
	impact(pos + hit, "Air", 0.7)
	var tw := n.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.parallel().tween_property(l, "light_energy", 0.0, 0.25)
	tw.tween_callback(n.queue_free)


## Arcane Domination's bolt: a lightning strike in Arcane Power's colours (a wide violet glow
## round a thin white core, as its arcs), leaping from the mage (`from`) straight into the foe
## (`to`), with a fork; it flickers three times, fades in a quarter second, a violet flash and
## light where it strikes.
static func arcane_strike(from: Vector3, to: Vector3) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(0.62, 0.28, 1.0, 0.6)
	var core := glow.duplicate() as StandardMaterial3D
	core.albedo_color = Color(1.0, 0.88, 1.0, 1.0)
	var layers: Array[MeshInstance3D] = []
	for m in [glow, core]:
		var mi := MeshInstance3D.new()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		layers.append(mi)
	var segs := maxi(8, int(from.distance_to(to) / 0.45))
	var dir := (to - from).normalized()
	var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.95 else Vector3.RIGHT
	var fork_a := from.lerp(to, randf_range(0.35, 0.6))
	var fork_b := fork_a + dir * randf_range(0.8, 1.4) + side * randf_range(-1.2, 1.2) + Vector3(0, randf_range(-1.0, -0.3), 0)
	var draw := func() -> void:
		# The same jagged path for the glow and the core (seeded), a new one each flicker.
		var sd := randi()
		for k in 2:
			seed(sd)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			EnchantFx.add_bolt(st, from, to, 0.28, 0.06 if k == 0 else 0.016, segs)
			EnchantFx.add_bolt(st, fork_a, fork_b, 0.18, 0.035 if k == 0 else 0.009, 5)
			layers[k].mesh = st.commit()
		randomize()
	draw.call()
	var l := OmniLight3D.new()
	l.light_color = ArcanePower.TINT
	l.light_energy = 4.0
	l.omni_range = 6.0
	n.add_child(l)
	l.global_position = to
	impact(to, "Arcane", 0.6)
	var tw := n.create_tween()
	for k in 2:
		tw.tween_interval(0.07)
		tw.tween_callback(draw)
	tw.tween_property(glow, "albedo_color:a", 0.0, 0.18)
	tw.parallel().tween_property(core, "albedo_color:a", 0.0, 0.18)
	tw.parallel().tween_property(l, "light_energy", 0.0, 0.18)
	tw.tween_callback(n.queue_free)


## Hellfire Rain's marker while it is cast: a burning circle the size of the area, glowing in,
## following `follow` (the target) until the spell goes off. Returns it (free it when done).
static func area_marker(radius: float, c := Color(1.0, 0.35, 0.05)) -> Node3D:
	# The circle shown by a ring of embers alone (its pentagram went to the caster's feet).
	var n := Node3D.new()
	var embers := particles(60, 1.4, 0.22, Color(1.0, 0.6, 0.2, 1), Color(0.8, 0.1, 0.0), true, 15.0, Vector2(0.5, 1.6), Vector3(0, 0.5, 0), radius * 0.8)
	(embers.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	(embers.process_material as ParticleProcessMaterial).emission_ring_radius = radius * 0.95
	(embers.process_material as ParticleProcessMaterial).emission_ring_inner_radius = radius * 0.6
	(embers.process_material as ParticleProcessMaterial).emission_ring_height = 0.1
	(embers.process_material as ParticleProcessMaterial).emission_ring_axis = Vector3.UP
	n.add_child(embers)
	return n


## Hellfire Rain: meteors falling from the sky into the circle at `center` (`radius` m) over
## about a second and a half, each with a flame trail and a burst where it lands; the circle
## flares and burns out. `on_first_land` is called when the first wave lands (the damage).
## `duration` s of meteors (spread over it), the circle burning that long.
static func hellfire(center: Vector3, radius: float, on_first_land: Callable, meteors := 16, duration := 1.3) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = center
	# (No pentagram on the ground: the warlock casting it stands in one, Player._cast_fx.)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.4, 0.1)
	glow.light_energy = 2.5
	glow.omni_range = radius * 1.6
	glow.position.y = 2.0
	n.add_child(glow)
	var first := true
	for i in meteors:
		var a := randf() * TAU
		var d := sqrt(randf()) * radius * 0.92
		var land := center + Vector3(cos(a) * d, 0, sin(a) * d)
		land.y = World.height_at(land.x, land.z)
		var delay := duration * float(i) / float(meteors) + randf() * 0.12
		var cb := on_first_land if first else Callable()
		first = false
		# (On the rain's own node: gone with the world. A SceneTree timer outlived it on "save and
		# exit" and the meteor was added to the freed world: 0.59.0 crashed.)
		n.create_tween().tween_callback(func(): _meteor(land, cb)).set_delay(delay)
	var tw := n.create_tween()
	tw.tween_interval(duration + 0.8)
	tw.tween_property(glow, "light_energy", 0.0, 0.8)
	tw.tween_callback(n.queue_free)


static func _meteor(land: Vector3, on_land: Callable) -> void:
	if not is_instance_valid(World.root) or not World.root.is_inside_tree():
		return
	var m := Node3D.new()
	World.root.add_child(m)
	# From high up and a little to the side, so it comes down at a slant.
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 6.0
	var from := land + Vector3(0, 22.0, 0) + side
	m.global_position = from
	m.add_child(Tail.make(Color(0.85, 0.18, 0.02), 0.77, 0.35))
	m.add_child(orb(Color(1.0, 0.35, 0.05), 0.91, 1.6))
	m.add_child(orb(Color(1.0, 0.75, 0.35), 0.35, 2.0))
	m.add_child(particles(70, 0.45, 0.42, Color(1.0, 0.4, 0.06, 0.55), Color(0.5, 0.04, 0.0), true, 25.0, Vector2(0.3, 1.0), Vector3(0, 2.0, 0), 0.21))
	m.add_child(particles(30, 1.3, 0.91, Color(0.12, 0.08, 0.06, 0.6), Color(0.05, 0.05, 0.05), false, 30.0, Vector2(0.2, 0.6), Vector3(0, 1.0, 0), 0.21))
	var fall := 0.45 + randf() * 0.15
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", land + Vector3(0, 0.3, 0), fall).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		explosion(land)
		Audio.sfx("fireball", -10.0)
		if on_land.is_valid():
			on_land.call()
		# The trails stay where they are and fade.
		for c in m.get_children():
			if c is GPUParticles3D:
				(c as GPUParticles3D).emitting = false
			elif c is Tail:
				(c as Tail).stop()
			else:
				c.queue_free())
	tw.tween_interval(1.3)
	tw.tween_callback(m.queue_free)


## A continuous glowing ribbon behind a moving spell: the path of the last `life` seconds,
## facing the camera, tapering and fading toward its end. It draws in world space; when its
## spell lands, stop() lets it shrink away on its own.
class Tail extends MeshInstance3D:
	var tint := Color.WHITE
	var width := 0.3
	var life := 0.3
	var _pts: Array = []          ## [time, position]
	var _im := ImmediateMesh.new()
	var _stopped := false

	static func make(c: Color, w: float, l: float) -> Tail:
		var t := Tail.new()
		t.tint = c
		t.width = w
		t.life = l
		return t

	func _ready() -> void:
		top_level = true
		global_transform = Transform3D.IDENTITY
		mesh = _im
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		material_override = m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func stop() -> void:
		_stopped = true

	func _process(_dt: float) -> void:
		var now := Time.get_ticks_msec() / 1000.0
		if not _stopped:
			_pts.append([now, (get_parent() as Node3D).global_position])
		while not _pts.is_empty() and now - float(_pts[0][0]) > life:
			_pts.pop_front()
		_im.clear_surfaces()
		if _pts.size() < 2:
			if _stopped:
				queue_free()
			return
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := _pts.size()
		for i in n:
			var p: Vector3 = _pts[i][1]
			var along: Vector3 = (_pts[mini(i + 1, n - 1)][1] - _pts[maxi(i - 1, 0)][1])
			var side := along.cross(cam.global_position - p).normalized()
			var k := 1.0 - clampf((now - float(_pts[i][0])) / life, 0.0, 1.0)   # 1 at the head
			var w := width * (0.15 + 0.85 * k)
			var col := Color(tint.r * 1.3, tint.g * 1.3, tint.b * 1.3, k * k * k)
			_im.surface_set_color(col)
			_im.surface_add_vertex(p + side * w * 0.5)
			_im.surface_set_color(col)
			_im.surface_add_vertex(p - side * w * 0.5)
		_im.surface_end()


## Blizzard (mage, channelled): over the circle at `center` an icy rune lies on the ground,
## snow drives down slanting, ice shards crash into it and burst, frost mist swirls low, and a
## cold light hangs over it, until stop().
class Blizzard extends Node3D:
	var radius := 8.0
	var _rune: MeshInstance3D
	var _emitters: Array[GPUParticles3D] = []
	var _light: OmniLight3D
	var _next_shard := 0.0
	var _stopped := false
	var _slivers: CPUParticles3D

	static func start(at: Vector3, r: float) -> Blizzard:
		var b := Blizzard.new()
		b.radius = r
		World.root.add_child(b)
		b.global_position = at
		return b

	func _ready() -> void:
		var ice := Color(0.6, 0.85, 1.0)
		# (No rune on the area: the channelling rune is under the mage, Player._cast_fx_process.)
		# Snow driving down at a slant over the whole circle.
		var snow := SpellFx.particles(1100, 1.3, 0.22, Color(0.95, 0.98, 1.0, 0.9), Color(0.8, 0.9, 1.0), true, 8.0, Vector2(9.0, 13.0), Vector3(2.5, -6.0, 1.0))
		var sm := snow.process_material as ParticleProcessMaterial
		sm.direction = Vector3(0.25, -1, 0.1)
		sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		sm.emission_box_extents = Vector3(radius * 0.85, 0.5, radius * 0.85)
		snow.position.y = 13.0
		snow.visibility_aabb = AABB(Vector3(-radius - 4, -16, -radius - 4), Vector3(radius * 2 + 8, 20, radius * 2 + 8))
		# Frost mist swirling low over the ground.
		var mist := SpellFx.particles(70, 2.2, 2.6, Color(0.75, 0.88, 1.0, 0.22), Color(0.6, 0.75, 0.9), false, 180.0, Vector2(0.2, 0.6), Vector3.ZERO)
		var mm := mist.process_material as ParticleProcessMaterial
		mm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		mm.emission_ring_axis = Vector3.UP
		mm.emission_ring_radius = radius * 0.8
		mm.emission_ring_inner_radius = radius * 0.1
		mm.emission_ring_height = 0.2
		mm.orbit_velocity_min = 0.08
		mm.orbit_velocity_max = 0.15
		mist.position.y = 0.5
		for p in [snow, mist]:
			add_child(p)
			_emitters.append(p)
		# Ice slivers driving down with the snow, pointing the way they fly.
		var sl := CPUParticles3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.07, 0.42, 0.07)
		pm.material = SpellFx._emissive(Color(0.72, 0.9, 1.0), 1.4, 0.85)
		sl.mesh = pm
		sl.amount = 70
		sl.lifetime = 1.0
		sl.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		sl.emission_box_extents = Vector3(radius * 0.85, 0.5, radius * 0.85)
		sl.direction = Vector3(0.25, -1, 0.1)
		sl.spread = 4.0
		sl.initial_velocity_min = 12.0
		sl.initial_velocity_max = 16.0
		sl.gravity = Vector3(0, -4.0, 0)
		sl.particle_flag_align_y = true
		sl.scale_amount_min = 0.6
		sl.scale_amount_max = 1.3
		sl.position.y = 13.0
		sl.local_coords = false
		add_child(sl)
		_slivers = sl
		_light = OmniLight3D.new()
		_light.light_color = ice
		_light.light_energy = 0.0
		_light.omni_range = radius * 1.6
		_light.position.y = 3.0
		add_child(_light)
		create_tween().tween_property(_light, "light_energy", 2.0, 0.5)

	func _process(_dt: float) -> void:
		if _stopped:
			return
		var t := Time.get_ticks_msec() / 1000.0
		if t >= _next_shard:
			_next_shard = t + randf_range(0.05, 0.12)
			_shard()

	## An ice shard crashing down at a random spot of the circle.
	func _shard() -> void:
		var a := randf() * TAU
		var d := sqrt(randf()) * radius * 0.9
		var land := global_position + Vector3(cos(a) * d, 0, sin(a) * d)
		land.y = World.height_at(land.x, land.z)
		var from := land + Vector3(-3.0, 15.0, -1.2)
		var s := SpellFx.shard(Color(0.7, 0.9, 1.0), randf_range(1.0, 1.6), 0.13, 6, 1.8)
		World.root.add_child(s)
		s.global_position = from
		s.global_basis = Basis.looking_at((land - from).normalized())
		var tw := s.create_tween()
		tw.tween_property(s, "global_position", land + Vector3(0, 0.2, 0), randf_range(0.45, 0.6)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func():
			SpellFx.impact(land + Vector3(0, 0.3, 0), "Ice", 1.0))
		# Stuck in the ground where it struck, a third of it in, for a moment; then it sinks
		# away (melting into the frost).
		var stuck := s.global_basis.z * -0.35
		tw.tween_property(s, "global_position", land + stuck + Vector3(0, -0.1, 0), 0.05)
		tw.tween_interval(randf_range(1.6, 2.6))
		tw.tween_property(s, "global_position", land + stuck + Vector3(0, -1.2, 0), 0.8).set_ease(Tween.EASE_IN)
		tw.tween_callback(s.queue_free)

	## The channel ended: the snow stops, the circle and the light fade.
	func stop() -> void:
		if _stopped:
			return
		_stopped = true
		for p in _emitters:
			p.emitting = false
		if _slivers:
			_slivers.emitting = false
		var tw := create_tween().set_parallel()
		if _rune:
			tw.tween_property(_rune.material_override, "shader_parameter/strength", 0.0, 0.8)
		tw.tween_property(_light, "light_energy", 0.0, 0.8)
		tw.chain().tween_interval(2.0)
		tw.chain().tween_callback(queue_free)


## Evocation (the mage drawing mana back in): a blue rune under the feet, blue motes rising and a
## blue wind swirling round the body (Whirlwind's, fainter), all growing stronger over the
## channel; stop() fades them.
class Evocation extends Node3D:
	var _rune: MeshInstance3D
	var _motes: GPUParticles3D
	var _light: OmniLight3D
	var _wind: WhirlFx
	var _sound: AudioStreamPlayer
	var _stopped := false
	const SPIN := Vector2(3.4, 5.2)      ## turns a second of its wind, at first .. as it ends
	var _pace := SPIN.x

	static func start(body: Node3D) -> Evocation:
		var ev := Evocation.new()
		body.add_child(ev)
		ev.position = Vector3(0, 0.06, 0)
		return ev

	func _ready() -> void:
		var c := Color(0.35, 0.6, 1.0)
		_wind = WhirlFx.new()
		_wind.tint = Color(0.45, 0.7, 1.0)
		_wind.alpha = 0.85           # (0.55 was too faint)
		_wind.tall = 1.4             # up over the head
		_wind.position.y = -0.06
		add_child(_wind)
		_wind.set_on(true)
		_rune = SpellFx.rune(c, 1.4, 0.18, 0.5)
		_rune.material_override.set_shader_parameter("strength", 0.0)
		add_child(_rune)
		_motes = SpellFx.particles(110, 1.0, 0.12, Color(0.6, 0.8, 1.0, 0.95), Color(0.3, 0.55, 1.0), true, 15.0, Vector2(2.2, 4.0), Vector3(0, 0.8, 0), 0.6)
		(_motes.process_material as ParticleProcessMaterial).direction = Vector3.UP
		_motes.position.y = 0.2
		_motes.amount_ratio = 0.3
		add_child(_motes)
		_light = OmniLight3D.new()
		_light.light_color = c
		_light.light_energy = 0.0
		_light.omni_range = 3.0
		_light.position.y = 1.2
		add_child(_light)
		# The whole channel's whoosh, one long breath (tools/audio/makeaudio.py), cut short with it.
		_sound = AudioStreamPlayer.new()
		_sound.stream = load("res://assets/audio/sounds/evocation.wav")
		_sound.bus = "SFX"
		_sound.volume_db = -11.0
		add_child(_sound)
		_sound.play()
		# Over the 8 s: more motes, a brighter rune and light.
		var tw := create_tween().set_parallel()
		tw.tween_property(_rune.material_override, "shader_parameter/strength", 1.0, 8.0).from(0.3)
		tw.tween_property(_motes, "amount_ratio", 1.0, 8.0)
		tw.tween_property(_light, "light_energy", 1.4, 8.0).from(0.3)

	func _process(dt: float) -> void:
		if _wind:
			_pace = move_toward(_pace, SPIN.y, dt * (SPIN.y - SPIN.x) / 8.0)
			_wind.turn -= dt * _pace         # the wind circles round the mage (1.8 all along looked slow)

	func stop() -> void:
		if _stopped:
			return
		_stopped = true
		_motes.emitting = false
		_wind.set_on(false)
		var tw := create_tween().set_parallel()
		tw.tween_property(_rune.material_override, "shader_parameter/strength", 0.0, 0.5)
		tw.tween_property(_light, "light_energy", 0.0, 0.5)
		if _sound.get_playback_position() < 7.9:          # (broken off; else it runs out by itself)
			tw.tween_property(_sound, "volume_db", -60.0, 0.6).set_ease(Tween.EASE_IN)
		tw.chain().tween_interval(1.6)
		tw.chain().tween_callback(queue_free)


## Lightning crackling around a storm bolt: a few jagged arcs, redrawn every frame.
class Crackle extends MeshInstance3D:
	var tint := Color(0.8, 0.9, 1.0)
	var _im := ImmediateMesh.new()

	func _ready() -> void:
		mesh = _im
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(tint.r * 3.0, tint.g * 3.0, tint.b * 3.0)
		material_override = m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _process(_dt: float) -> void:
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_LINES)
		for arc in 3:
			var p := Vector3.ZERO
			var dir := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
			for k in 4:
				var q := p + (dir + Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))).normalized() * 0.18
				_im.surface_add_vertex(p)
				_im.surface_add_vertex(q)
				p = q
		_im.surface_end()


## Lightning living on an orb (Lightning Shield): each arc breaks out of the orb on one side, runs
## round it for a part of the way and strikes back into it, its tail following; then another
## starts elsewhere. Thin ribbons turned to the camera, a white core in a violet shine.
class OrbArcs extends MeshInstance3D:
	const ARCS := 3
	const STEPS := 22
	const CORE := 0.045               ## m: where they leave and enter the orb
	const JAG_EVERY := 0.045          ## s between new kinks
	var _im := ImmediateMesh.new()
	var _arcs: Array[Dictionary] = []

	func _ready() -> void:
		mesh = _im
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(1.6, 1.6, 1.6)
		material_override = m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3.ONE * -0.35, Vector3.ONE * 0.7)
		for i in ARCS:
			var a := _new_arc()
			a.t = float(a.life) * i / ARCS
			_arcs.append(a)

	func _new_arc() -> Dictionary:
		var out := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		var axis := out.cross(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1))).normalized()
		if axis == Vector3.ZERO:
			axis = out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		return {"out": out, "axis": axis, "sweep": randf_range(2.4, 4.4), "high": randf_range(0.13, 0.2),
			"life": randf_range(0.5, 0.8), "t": 0.0, "jag_at": 0.0, "jag": PackedVector3Array()}

	func _process(dt: float) -> void:
		_im.clear_surfaces()
		var cam := get_viewport().get_camera_3d()
		if cam == null or not is_visible_in_tree() or global_basis.determinant() == 0.0:
			return
		var eye := to_local(cam.global_position)
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in _arcs.size():
			var a := _arcs[i]
			a.t += dt
			if a.t >= a.life:
				a = _new_arc()
				_arcs[i] = a
			a.jag_at -= dt
			if a.jag_at <= 0.0:
				a.jag_at = JAG_EVERY
				var jag := PackedVector3Array()
				for k in STEPS + 1:
					jag.append(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.022)
				a.jag = jag
			# The head runs ahead and reaches the orb again while the tail still hangs on it.
			var u: float = a.t / a.life
			var head := smoothstep(0.0, 0.5, u)
			var tail := smoothstep(0.55, 1.0, u)
			var pts := PackedVector3Array()
			for k in STEPS + 1:
				pts.append(_point(a, lerpf(tail, head, float(k) / STEPS)))
			_ribbon(pts, eye, 0.0075, Color(0.16, 0.1, 0.85, 0.5))
			_ribbon(pts, eye, 0.0022, Color(0.85, 0.82, 1.0, 1.0))
		_im.surface_end()

	## The arc's way at s (0: out of the orb, 1: back in it).
	func _point(a: Dictionary, s: float) -> Vector3:
		var r := lerpf(CORE, float(a.high), pow(sin(PI * clampf(s, 0.0, 1.0)), 0.6))
		var p: Vector3 = (a.out as Vector3).rotated(a.axis, float(a.sweep) * s) * r
		var j := s * STEPS
		var k := clampi(int(j), 0, STEPS - 1)
		var jag: PackedVector3Array = a.jag
		return p + jag[k].lerp(jag[k + 1], j - k) * minf(1.0, 5.0 * minf(s, 1.0 - s))

	func _ribbon(pts: PackedVector3Array, eye: Vector3, w: float, col: Color) -> void:
		var pl := Vector3.ZERO
		var pr := Vector3.ZERO
		for k in pts.size():
			var along := pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
			var side := along.cross(eye - pts[k]).normalized() * w
			var l := pts[k] - side
			var r := pts[k] + side
			if k > 0:
				for v: Vector3 in [pl, pr, l, pr, r, l]:
					_im.surface_set_color(col)
					_im.surface_add_vertex(v)
			pl = l
			pr = r


## The warning before a Frost Nova goes off at `at`: frost creeps out over the ground to `radius`
## for `warn` s (a pale disc laid on the ground, brightest at its edge, cold mist rising along the
## edge): out of it by the time it is full, and the nova misses.
static func frost_warning(at: Vector3, radius: float, warn: float) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = at
	var d := Decal.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 0.93, 1.0])
	g.colors = PackedColorArray([Color(0.75, 0.9, 1.0, 0.25), Color(0.75, 0.9, 1.0, 0.45), Color(0.9, 0.97, 1.0, 1.0), Color(0.9, 0.97, 1.0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	d.texture_albedo = gt          # (no emission texture: it lit the whole square, alpha or not)
	d.size = Vector3(radius * 2.0, 3.0, radius * 2.0)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.modulate = Color(1, 1, 1, 0.0)
	d.scale = Vector3(0.15, 1, 0.15)
	n.add_child(d)
	var tw := d.create_tween().set_parallel()
	tw.tween_property(d, "scale", Vector3.ONE, warn * 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(d, "modulate:a", 0.7, warn * 0.5)
	var mist := particles(50, 1.0, 0.35, Color(0.85, 0.95, 1.0, 0.7), Color(0.6, 0.8, 1.0), true, 10.0, Vector2(0.3, 1.2), Vector3(0, 0.4, 0), radius * 0.8)
	var pm := mist.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = radius * 0.98
	pm.emission_ring_inner_radius = radius * 0.85
	pm.emission_ring_height = 0.1
	pm.emission_ring_axis = Vector3.UP
	mist.position.y = 0.2
	mist.emitting = false
	n.add_child(mist)
	var t2 := n.create_tween()
	t2.tween_interval(warn * 0.6)
	t2.tween_callback(func() -> void: mist.emitting = true)
	t2.tween_interval(warn * 0.4)
	t2.tween_callback(n.queue_free)


## Frost Ring (frost nova): ice spikes burst from the ground in a wave running out to `radius`,
## a frost mist and a frosted disc on the ground, a flash of cold light; the spikes sink back.
static func frost_nova(at: Vector3, radius: float) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = at
	var ice := Color(0.62, 0.86, 1.0)
	var count := int(radius * 6)
	for i in count:
		var a := TAU * i / count + randf_range(-0.12, 0.12)
		var r := radius * sqrt(randf_range(0.08, 1.0))
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := randf_range(0.5, 1.3) * (1.1 - 0.5 * r / radius)
		var sp := shard(ice, h, h * 0.16, 5, 1.6, 0.9)
		n.add_child(sp)
		sp.position = Vector3(p.x, World.height_at(at.x + p.x, at.z + p.z) - at.y - 0.05, p.z)
		# Pointing up and a little outward.
		var out := Vector3(cos(a), 0, sin(a))
		sp.basis = Basis.looking_at((Vector3.UP + out * randf_range(0.15, 0.45)).normalized(), out)
		sp.scale = Vector3.ONE * 0.01
		var tw := sp.create_tween()
		tw.tween_interval(0.28 * r / radius)
		tw.tween_property(sp, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(randf_range(0.9, 1.3))
		tw.tween_property(sp, "position:y", sp.position.y - h * 0.9, 0.5).set_ease(Tween.EASE_IN)
	var mist := particles(70, 0.9, 0.9, Color(0.8, 0.92, 1.0, 0.55), Color(0.6, 0.8, 1.0), false, 80.0, Vector2(2.5, radius * 1.1), Vector3(0, -0.5, 0), 0.3)
	mist.one_shot = true
	mist.explosiveness = 0.9
	n.add_child(mist)
	mist.emitting = true
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 40
	disc.mesh = cm
	var dm := _emissive(Color(0.75, 0.9, 1.0), 0.5, 0.16)
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = 0.06
	disc.scale = Vector3(0.1, 1, 0.1)
	n.add_child(disc)
	var light := OmniLight3D.new()
	light.light_color = ice
	light.light_energy = 3.0
	light.omni_range = radius * 1.2
	light.position.y = 1.0
	n.add_child(light)
	var tw2 := n.create_tween().set_parallel(true)
	tw2.tween_property(disc, "scale", Vector3.ONE, 0.3)
	tw2.tween_property(light, "light_energy", 0.0, 0.6)
	tw2.tween_property(dm, "albedo_color:a", 0.0, 1.1).set_delay(0.2)
	tw2.chain().tween_interval(0.4)
	tw2.chain().tween_callback(n.queue_free)


## The ground shaken (the cyclops's Thunder Clap): a ring of dust thrown up and rolling out to
## `radius` round `at`, a dark wave on the ground under it, and clods flung up.
static func quake(at: Vector3, radius: float, dust := Color(0.62, 0.54, 0.42)) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = at
	var count := 18
	for i in count:
		var a := TAU * i / count + randf_range(-0.1, 0.1)
		var out := Vector3(cos(a), 0, sin(a))
		var p := particles(10, 0.9, 1.6, Color(dust, 0.7), dust, false, 25.0, Vector2(0.6, 1.6), Vector3(0, -0.6, 0), 0.4)
		p.one_shot = true
		p.explosiveness = 0.8
		n.add_child(p)
		var start := out * 1.2
		p.position = Vector3(start.x, World.height_at(at.x + start.x, at.z + start.z) - at.y + 0.2, start.z)
		p.emitting = true
		# Rolling outward: the emitter carried to the edge (its puffs left along the way).
		var end := out * radius
		p.create_tween().tween_property(p, "position", Vector3(end.x, World.height_at(at.x + end.x, at.z + end.z) - at.y + 0.2, end.z), 0.45).set_ease(Tween.EASE_OUT)
	var clods := particles(26, 1.0, 0.25, Color(0.35, 0.28, 0.2), Color(0.35, 0.28, 0.2), false, 35.0, Vector2(3.0, 6.0), Vector3(0, -12.0, 0), radius * 0.3)
	clods.one_shot = true
	clods.explosiveness = 0.95
	n.add_child(clods)
	clods.position.y = 0.3
	clods.emitting = true
	var wave := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 48
	wave.mesh = tm
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.3, 0.24, 0.16, 0.45)
	wave.material_override = wm
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.position.y = 0.1
	wave.scale = Vector3(1.0, 0.05, 1.0)
	n.add_child(wave)
	var tw := n.create_tween().set_parallel(true)
	tw.tween_property(wave, "scale", Vector3(radius, 0.05, radius), 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_property(wm, "albedo_color:a", 0.0, 0.7).set_delay(0.2)
	tw.chain().tween_interval(1.0)
	tw.chain().tween_callback(n.queue_free)


## Held fast (Frost Ring's ice, Grasping Roots): on `body`'s feet for `duration` s, then gone.
## kind "ice": a block of ice crystals around the feet; "roots": gnarled roots grow up out of the
## ground and coil round the legs, and sink back at the end.
static func bind_feet(body: Node3D, duration: float, kind: String, size := 1.0) -> void:
	if body is Player and (body as Player).stats.warded():
		return                               # (Divine Shield: nothing holds him)
	var n := Node3D.new()
	n.add_to_group("bound_feet")          # (gone at once when the hold is broken: Combatant.clear_debuffs)
	body.add_child(n)
	n.top_level = false
	if kind == "ice":
		var ice := Color(0.7, 0.9, 1.0)
		for i in 9:
			var a := TAU * i / 9 + randf_range(-0.2, 0.2)
			var h := randf_range(0.35, 0.7) * size
			var sp := shard(ice, h, h * 0.28, 5, 1.0, 0.75)
			n.add_child(sp)
			var out := Vector3(cos(a), 0, sin(a))
			sp.position = out * 0.25 * size
			sp.basis = Basis.looking_at((Vector3.UP + out * 0.5).normalized(), out)
			sp.scale = Vector3.ONE * 0.01
			var tw := sp.create_tween()
			tw.tween_property(sp, "scale", Vector3.ONE, 0.15).set_delay(i * 0.012)
			tw.tween_interval(maxf(0.1, duration - 0.5))
			tw.tween_property(sp, "scale", Vector3.ONE * 0.01, 0.3)
	elif kind == "trap":
		# A bear trap (hunter): a ring of dark steel jaws round the feet, the teeth snapping up and
		# in, shut on the legs for as long as it holds; then they fall open.
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.55, 0.55, 0.58)
		steel.metallic = 0.6
		steel.roughness = 0.35
		var r := 0.4 * size
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r - 0.035 * size
		tm.outer_radius = r + 0.035 * size
		tm.rings = 24
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = steel
		ring.position.y = 0.08
		n.add_child(ring)
		for side: float in [-1.0, 1.0]:
			var jaw := Node3D.new()
			jaw.position.y = 0.08
			n.add_child(jaw)
			for i in 7:
				var a := (PI * (i + 0.5) / 7.0) * side
				var out := Vector3(cos(a), 0, sin(a))
				var tooth := shard(Color(0.6, 0.6, 0.62), 0.3 * size, 0.045 * size, 4, 0.2, 1.0)
				for mi: MeshInstance3D in tooth.find_children("*", "MeshInstance3D", true, false):
					mi.material_override = steel
				tooth.position = out * r
				# Pointing up and in (shut) from lying flat, outward (open).
				var shut := Basis.looking_at((Vector3.UP * 1.2 - out).normalized(), out)
				var open := Basis.looking_at(out, Vector3.UP)
				tooth.basis = open
				jaw.add_child(tooth)
				var tw := tooth.create_tween()
				tw.tween_property(tooth, "basis", shut, 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
				tw.tween_interval(maxf(0.1, duration - 0.45))
				tw.tween_property(tooth, "basis", open, 0.3)
		var spark := particles(14, 0.35, 0.05, Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.5, 0.2), true, 70.0, Vector2(1.5, 3.0), Vector3(0, -6.0, 0), 0.1 * size)
		spark.one_shot = true
		spark.explosiveness = 1.0
		spark.position.y = 0.15
		n.add_child(spark)
		spark.emitting = true
	elif kind == "web":
		# A web spread on the ground round the feet, silk drawn up round the legs.
		var d := Decal.new()
		d.texture_albedo = web_tex()
		d.modulate = Color(1, 1, 1, 0.95)
		d.size = Vector3(2.0, 1.2, 2.0) * size
		d.upper_fade = 0.5
		d.lower_fade = 0.3
		n.add_child(d)
		d.rotation.y = randf() * TAU
		d.scale = Vector3(0.2, 1, 0.2)
		var dt := d.create_tween()
		dt.tween_property(d, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		dt.tween_interval(maxf(0.1, duration - 0.6))
		dt.tween_property(d, "modulate:a", 0.0, 0.35)
		var silk := _silk()
		for i in 10:
			var a := TAU * i / 10 + randf_range(-0.2, 0.2)
			var foot := Vector3(cos(a), 0.02, sin(a)) * randf_range(0.55, 0.9) * size
			var leg := Vector3(cos(a + 0.6), randf_range(0.25, 0.85), sin(a + 0.6)) * Vector3(0.14, 1, 0.14) * size
			var th := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.008
			cm.bottom_radius = 0.014
			cm.height = 1.0
			cm.radial_segments = 4
			cm.rings = 1
			th.mesh = cm
			th.material_override = silk
			th.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(th)
			var len := foot.distance_to(leg)
			th.position = (foot + leg) * 0.5
			th.basis = Basis(Quaternion(Vector3.UP, (leg - foot).normalized())).scaled(Vector3(1, len, 1))
			var full := th.basis
			th.basis = full.scaled(Vector3(1, 0.01, 1))
			var tt := th.create_tween()
			tt.tween_property(th, "basis", full, 0.2).set_delay(0.05 + i * 0.02)
		var st := n.create_tween()
		st.tween_interval(maxf(0.1, duration - 0.5))
		st.tween_property(silk, "albedo_color:a", 0.0, 0.35)       # torn free
	else:
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color(0.24, 0.17, 0.1)
		bark.roughness = 1.0
		var leaf := _emissive(Color(0.45, 0.8, 0.3), 0.6, 1.0)
		for i in 6:
			var root := _root_mesh(randf_range(0.7, 1.1) * size, TAU * i / 6 + randf_range(-0.3, 0.3), size)
			root.material_override = bark
			n.add_child(root)
			root.scale = Vector3(1, 0.01, 1)
			var tw := root.create_tween()
			tw.tween_property(root, "scale", Vector3.ONE, 0.45).set_delay(i * 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_interval(maxf(0.1, duration - 0.9))
			tw.tween_property(root, "scale", Vector3(1, 0.01, 1), 0.4)
		var sprout := particles(10, 1.2, 0.12, Color(0.55, 0.9, 0.35, 0.8), Color(0.3, 0.6, 0.2), false, 50.0, Vector2(0.2, 0.5), Vector3(0, -0.3, 0), 0.4 * size)
		sprout.one_shot = true
		sprout.explosiveness = 0.8
		n.add_child(sprout)
		sprout.emitting = true
	var t := n.create_tween()
	t.tween_interval(duration + 0.5)
	t.tween_callback(n.queue_free)


## A spider's web, drawn once: radial threads and a spiral of catching silk (white, alpha).
static var _web_tex: ImageTexture


static func web_tex() -> ImageTexture:
	if _web_tex:
		return _web_tex
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var spokes := 14
	for y in n:
		for x in n:
			var v := Vector2(x - n / 2.0 + 0.5, y - n / 2.0 + 0.5)
			var r := v.length() / (n / 2.0)
			if r > 1.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			var th := fposmod(v.angle(), TAU)
			# Radial threads (a little wavy), thinner toward the middle.
			var sp := fposmod(th + sin(r * 9.0) * 0.03, TAU / spokes)
			var dsp := minf(sp, TAU / spokes - sp) * r * n / 2.0
			var a := 1.0 - smoothstep(0.4, 1.3, dsp)
			# The spiral: rings every 0.085 of the radius, sagging between the spokes.
			var sag := 0.012 * sin(sp / (TAU / spokes) * PI)
			var rr := r + th / TAU * 0.085 - sag
			var ds := absf(fposmod(rr, 0.085) - 0.0425) - 0.0425 + 0.004
			if r > 0.12:
				a = maxf(a, 1.0 - smoothstep(0.0, 0.006, absf(ds)))
			a *= 1.0 - smoothstep(0.82, 1.0, r)        # the rim frays away
			img.set_pixel(x, y, Color(1, 1, 1, a * 0.9))
	img.generate_mipmaps()
	_web_tex = ImageTexture.create_from_image(img)
	return _web_tex


static func _silk() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.95, 0.92, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.5, 0.5, 0.48)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A spider's web shot: a spinning ball of silk flies from `from` to `body`, a thread trailing
## back to the spider; `on_land` when it arrives (the root starts then).
static func web_shot(from: Vector3, body: Node3D, on_land: Callable) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	var silk := _silk()
	var ball := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	ball.mesh = q
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = web_tex()
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	ball.material_override = wm
	n.add_child(ball)
	var thread := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.012
	c.bottom_radius = 0.012
	c.height = 1.0
	c.radial_segments = 4
	c.rings = 1
	thread.mesh = c
	thread.material_override = silk
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(thread)
	var dist := from.distance_to(body.global_position)
	var time := clampf(dist / 22.0, 0.15, 0.7)
	var tw := n.create_tween()
	var wb: WeakRef = weakref(body)            # (weak: a body freed in flight, captured as itself, logged an error a frame)
	tw.tween_method(func(k: float) -> void:
		var body_now: Node3D = wb.get_ref()
		if body_now == null:
			return
		var to := body_now.global_position + Vector3(0, 0.7, 0)
		var p := from.lerp(to, k) + Vector3(0, sin(k * PI) * dist * 0.06, 0)
		ball.global_position = p
		var cam := body_now.get_viewport().get_camera_3d()
		if cam:
			ball.look_at(cam.global_position, Vector3.UP)
			ball.rotate_object_local(Vector3.FORWARD, k * 9.0)        # spinning as it flies
		ball.scale = Vector3.ONE * (0.4 + 0.6 * k)
		var mid := (from + p) * 0.5
		var len := maxf(from.distance_to(p), 0.01)
		thread.global_position = mid
		thread.global_basis = Basis(Quaternion(Vector3.UP, (p - from).normalized())).scaled(Vector3(1, len, 1)) if len > 0.02 else Basis(), 0.0, 1.0, time)
	tw.tween_callback(func() -> void:
		if wb.get_ref() != null:
			on_land.call()
		ball.visible = false)
	# The thread hangs on a moment, then is gone.
	tw.tween_property(silk, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(n.queue_free)


## One root: a tapering tube rising out of the ground beside the feet and curling in round them.
static func _root_mesh(height: float, angle: float, size: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 9
	var sides := 5
	var rings: Array = []
	for i in steps + 1:
		var f := float(i) / steps
		# A spiral: out at the ground, round and in toward the legs as it climbs.
		var a := angle + f * 2.4
		var rad := (0.42 - 0.22 * f) * size
		var c := Vector3(cos(a) * rad, -0.1 + f * height, sin(a) * rad)
		var thick := (0.07 * (1.0 - f) + 0.012) * size
		var ring: Array = []
		for k in sides:
			var b := TAU * k / sides
			ring.append(c + Vector3(cos(b) * thick, sin(b) * thick * 0.5, sin(b) * thick))
		rings.append(ring)
	for i in steps:
		for k in sides:
			var a0: Vector3 = rings[i][k]
			var a1: Vector3 = rings[i][(k + 1) % sides]
			var b0: Vector3 = rings[i + 1][k]
			var b1: Vector3 = rings[i + 1][(k + 1) % sides]
			for v in [a0, b0, b1, a0, b1, a1]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A puff of colored sparkles (Polymorph turning someone into a sheep and back).
static func puff(at: Vector3, c: Color) -> void:
	var n := Node3D.new()
	World.root.add_child(n)
	n.global_position = at
	var p := particles(40, 0.7, 0.25, Color(c.r, c.g, c.b, 0.9), Color(1, 1, 1), true, 180.0, Vector2(1.0, 2.5), Vector3(0, -1.0, 0), 0.4)
	p.one_shot = true
	p.explosiveness = 0.95
	n.add_child(p)
	p.emitting = true
	var smoke := particles(14, 0.9, 0.7, Color(1, 0.9, 1, 0.5), Color(1, 1, 1), false, 180.0, Vector2(0.3, 0.9), Vector3(0, 0.5, 0), 0.3)
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	n.add_child(smoke)
	smoke.emitting = true
	var t := n.create_tween()
	t.tween_interval(1.5)
	t.tween_callback(n.queue_free)


## A spirit falling to pieces (Enemy: wisps, ember and wind spirits on death): glowing shards of
## its colour burst out from `at`, tumbling, bounce once on the ground and fade.
class Shatter extends Node3D:
	var _parts: Array = []           ## [MeshInstance3D, velocity, spin axis, spin speed]
	var _age := 0.0
	const LIFE := 1.8

	static func burst(at: Vector3, c: Color, size: float) -> void:
		var sh := Shatter.new()
		World.root.add_child(sh)
		sh.global_position = at
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.4
		m.roughness = 0.3
		for k in 16:
			var pm := PrismMesh.new()
			var r := randf_range(0.08, 0.22) * size
			pm.size = Vector3(r, r * randf_range(1.2, 2.2), r * 0.8)
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh.add_child(mi)
			mi.position = Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.4), randf_range(-0.3, 0.3)) * size
			var v := (mi.position.normalized() + Vector3(0, 0.6, 0)) * randf_range(2.0, 4.5)
			sh._parts.append([mi, v, Vector3(randf(), randf(), randf()).normalized(), randf_range(4.0, 10.0)])
		SpellFx.impact(at, "Ice" if c.b > c.r else "Fire", 0.8)

	func _process(dt: float) -> void:
		_age += dt
		for p: Array in _parts:
			var mi: MeshInstance3D = p[0]
			var v: Vector3 = p[1]
			v.y -= 9.0 * dt
			mi.position += v * dt
			var gy := World.height_at(mi.global_position.x, mi.global_position.z) + 0.05
			if mi.global_position.y < gy:
				mi.global_position.y = gy
				v = Vector3(v.x * 0.4, absf(v.y) * 0.3, v.z * 0.4)        # a bounce, then it lies
			p[1] = v
			mi.rotate(p[2], float(p[3]) * dt * (1.0 if v.length() > 0.5 else 0.1))
		var fade := clampf((_age - 0.9) / (LIFE - 0.9), 0.0, 1.0)
		if not _parts.is_empty():
			((_parts[0][0] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - fade)
		if _age >= LIFE:
			queue_free()


## Drain Life's ray: one thin wobbly green beam from the caster's hand to the target, glowing,
## for as long as the channel lasts (stop() fades it).
class DrainRay extends Node3D:
	const SEGS := 28
	var caster: Node3D
	var target: Node3D
	var _mesh := ImmediateMesh.new()
	var _mat: StandardMaterial3D
	var _fade := 1.0
	var _stopping := false

	var color := Color(0.5, 1.0, 0.55)
	var strands := 1
	var speed := 1.0
	var to_head := false          ## ends at the target's head (Mind Flay), not its chest

	## `c`: its colour (Drain Life's green; Mind Flay's shadow violet), `n` strands twisting,
	## `spd` how fast they wobble (Mind Flay's quicker).
	static func start(p_caster: Node3D, p_target: Node3D, c := Color(0.5, 1.0, 0.55), n := 1, spd := 1.0) -> DrainRay:
		var r := DrainRay.new()
		r.speed = spd
		r.caster = p_caster
		r.target = p_target
		r.color = c
		r.strands = n
		World.root.add_child(r)
		return r

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.no_depth_test = false
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var l := OmniLight3D.new()
		l.name = "Glow"
		l.light_color = color
		l.light_energy = 1.5
		l.omni_range = 4.0
		add_child(l)

	## Where the ray leaves the caster: his left hand (the casting hand) as the animation moves it,
	## or, without a figure to find it on, a point before his chest.
	func _hand() -> Vector3:
		var m = caster.get("model")
		if m is Humanoid:
			var h: Vector3 = m.bone_global("LeftHand")
			if h.is_finite():
				return h
		return caster.global_position + Vector3(0, 1.35, 0) - caster.global_basis.z * 0.45


	func stop() -> void:
		_stopping = true

	func _process(dt: float) -> void:
		if _stopping:
			_fade -= dt * 4.0
			if _fade <= 0.0:
				queue_free()
				return
		if not is_instance_valid(caster) or not is_instance_valid(target):
			queue_free()
			return
		var a := _hand()
		var b: Vector3 = target.global_position + Vector3(0, 0.8, 0)
		if to_head and target.has_method("head_point"):
			b = target.head_point()
		elif target.has_method("aim_point"):
			b = target.aim_point()
		var cam := get_viewport().get_camera_3d()
		var t := Time.get_ticks_msec() / 1000.0 * speed
		_mesh.clear_surfaces()
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		# One strand, thin and glowing, wobbling along its length.
		for k in strands:
			var width := 0.035
			var amp := 0.12
			var ph := k * PI
			var col := Color(color.r, color.g, color.b, 0.9)
			var prev_l := Vector3.ZERO
			var prev_r := Vector3.ZERO
			for i in SEGS + 1:
				var s := float(i) / SEGS
				var dir := (b - a).normalized()
				var side := dir.cross(Vector3.UP).normalized()
				var up := side.cross(dir).normalized()
				var env := sin(s * PI)                         # (still at both ends, widest between)
				var w1 := sin(s * 9.0 - t * 7.0 + ph) * amp * env
				var w2 := cos(s * 7.0 - t * 5.5 + ph) * amp * env
				var p := a.lerp(b, s) + side * w1 + up * w2
				var view := (cam.global_position - p).normalized() if cam else Vector3.UP
				var across := dir.cross(view).normalized() * width * (0.6 + 0.4 * env) * _fade
				var pl := p + across - global_position
				var pr := p - across - global_position
				if i > 0:
					var c := Color(col.r, col.g, col.b, col.a * _fade)
					for v in [prev_l, prev_r, pr, prev_l, pr, pl]:
						_mesh.surface_set_color(c)
						_mesh.surface_add_vertex(v)
				prev_l = pl
				prev_r = pr
		_mesh.surface_end()
		(get_node("Glow") as OmniLight3D).global_position = b



## Shadow Form (priest): for as long as the stance lasts the priest is black from head to toe
## (every part he wears or holds drawn with shaders/shadow_form in place of its own material, not
## his weapon's enchantment,
## put back after: a violet glow only along his outline), dark smoke winds round his limbs (StealthSmoke, near black violet), and dark
## flames lick up round him from the ground. It fades in, and out when the stance ends; gear put
## on meanwhile is darkened too.
class ShadowForm extends Node3D:
	var stats: Combatant
	var player: Node3D
	var _mat := ShaderMaterial.new()
	var _smoke: StealthSmoke
	var _flames: GPUParticles3D
	var _wisps: GPUParticles3D
	var _amount := 0.0
	var _on := true
	var _h := 1.0                            ## the body's height, 1 standing (eased to SIT_HEIGHT sitting)
	const SIT_HEIGHT := 0.55
	var _scan := 0.0
	var _covered: Array[GeometryInstance3D] = []

	static func start(p: Node3D, p_stats: Combatant) -> ShadowForm:
		var old := p.get_node_or_null("ShadowFormFx") as ShadowForm
		if old and old._on:
			return old
		if old:
			old.name = "ShadowFormOld"
		var fx := ShadowForm.new()
		fx.name = "ShadowFormFx"
		fx.stats = p_stats
		fx.player = p
		p.add_child(fx)
		return fx

	func _ready() -> void:
		_mat.shader = load("res://shaders/shadow_form.gdshader")
		var model = player.get("model")
		var skel: Skeleton3D = model.get("_skel") if model else null
		if skel:
			_smoke = StealthSmoke.new()
			_smoke.tint = Color(0.07, 0.02, 0.14, 0.9)
			add_child(_smoke)
			_smoke.build(skel)
			_smoke.set_on(true)
		# Dark flames from a ring at his feet (mixed, not added: dark), and wisps off the body.
		_flames = SpellFx.particles(90, 0.8, 0.2, Color(0.1, 0.02, 0.2, 0.85), Color(0.0, 0.0, 0.0), false, 8.0,
			Vector2(1.2, 2.2), Vector3(0, 0.5, 0))
		var pm := _flames.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = 0.45
		pm.emission_ring_inner_radius = 0.25
		pm.emission_ring_height = 0.2
		pm.radial_accel_min = -0.5
		pm.radial_accel_max = -0.2
		(_flames.draw_pass_1 as QuadMesh).size = Vector2(0.16, 0.45)
		_flames.position.y = 0.1
		_flames.local_coords = true           # (they go with him as he moves, not left trailing behind)
		add_child(_flames)
		_wisps = SpellFx.particles(70, 1.6, 0.6, Color(0.04, 0.0, 0.08, 0.6), Color(0.0, 0.0, 0.0), false, 60.0,
			Vector2(0.2, 0.6), Vector3(0, 0.5, 0), 0.4)
		_wisps.position.y = 1.0
		_wisps.local_coords = true
		add_child(_wisps)
		SpellFx.light_rays(global_position + Vector3(0, 1.2, 0), 1.0, SpellFx.SHADOW)

	func _process(dt: float) -> void:
		# Sitting (at a camp fire): the flames and the wisps keep to his lower, seated body, a
		# little wider round his folded legs.
		if stats:
			_h = lerpf(_h, SIT_HEIGHT if stats.sitting else 1.0, 1.0 - exp(-3.0 * dt))      # (he sits down in about a second)
			var wide := lerpf(1.25, 1.0, (_h - SIT_HEIGHT) / (1.0 - SIT_HEIGHT))
			_flames.scale = Vector3(wide, _h, wide)
			_wisps.scale = Vector3(wide, _h, wide)
			# Round his hips, not the spot he stood on (seated, his body is off to one side of it).
			var model = player.get("model")
			var hips: Vector3 = model.bone_global("Hips") if model else Vector3.INF
			var off := Vector3.ZERO
			if hips.is_finite():
				off = global_basis.inverse() * (hips - global_position)
				off.y = 0.0
			_flames.position = Vector3(off.x, 0.1, off.z)
			_wisps.position = Vector3(off.x, 1.0 * _h, off.z)
		if _on and (stats == null or stats.dead or not stats.has_buff("shadowform")):
			_on = false
			_flames.emitting = false
			_wisps.emitting = false
			if _smoke:
				_smoke.set_on(false)
		_amount = move_toward(_amount, 1.0 if _on else 0.0, dt * 2.0)
		var figure := player.get("model") as Humanoid
		_mat.set_shader_parameter("solid", 1.0 - (figure._fade if figure else 0.0))      # (the camera close up: Player._camera_fade)
		_scan -= dt
		if _on and _scan <= 0.0:
			_scan = 0.5
			_cover()
		if not _on and _covered.size() > 0:
			_uncover()                     # (black off at once: the smoke and flames fade on)
		if not _on and _amount <= 0.0:
			_uncover()
			if _smoke:
				for mi in _smoke._rings:              # (the smoke's rings hang on the skeleton's bones)
					if is_instance_valid(mi):
						mi.get_parent().queue_free()
			queue_free()

	## Every part of the figure (body, clothes, armour, weapon), not the smoke's own rings.
	func _cover() -> void:
		var model = player.get("model")
		if model == null:
			return
		var skip: Array = _smoke._rings if _smoke else []
		for gi in (model as Node).find_children("*", "GeometryInstance3D", true, false):
			var g := gi as GeometryInstance3D
			# (particles first: `skip` is typed to MeshInstance3D and errors on anything else)
			if g is GPUParticles3D or g is CPUParticles3D or g in skip or g.material_override == _mat or _enchant(g, model):
				continue
			g.set_meta("shadow_own", g.material_override)
			g.material_override = _mat
			_covered.append(g)

	## Part of a weapon's enchantment (EnchantFx: its flames, sparks, haze): left as it is (blacked
	## out, the lightning's arcs crawled along the blade as black lines).
	func _enchant(g: Node, model: Node) -> bool:
		var n := g.get_parent()
		while n and n != model:
			if n is EnchantFx:
				return true
			n = n.get_parent()
		return false

	func _uncover() -> void:
		for g in _covered:
			if is_instance_valid(g) and g.material_override == _mat:
				g.material_override = g.get_meta("shadow_own", null)
				g.remove_meta("shadow_own")
		_covered.clear()


## Ward of Light: a bubble of golden light round the priest while the ward holds. It swells up
## round him (overshooting a little), shimmers, glows less as the shield wears down, lights up
## for a moment with every hit it soaks, and bursts in a flash of sparks when it is used up (or
## fades when it ends otherwise). It follows `stats.absorb`. Mana Shield (mage) is the same
## bubble in blue (start_mana): it holds while the buff does, glows less as the mana runs down,
## lights up with every hit it soaks and bursts when the mana is gone. Divine Shield (paladin,
## start_divine): a bigger one in white gold with ribs of light turning round it, raised in a burst of
## light; it lights up with every blow it turns away, flickers in its last second and a half and bursts.
class WardBubble extends Node3D:
	const GOLD := Color(1.0, 0.82, 0.4)
	const BLUE := Color(0.35, 0.6, 1.0)
	const BLUE_SPARK := Color(0.8, 0.9, 1.0, 1.0)
	const DIVINE := Color(1.0, 0.88, 0.55)
	var mana_mode := false
	var divine := false
	var shape := SHAPE
	var tint := GOLD
	var spark := Color(1.0, 0.95, 0.75, 1.0)
	const RADIUS := 1.05
	const SHAPE := Vector3(0.8, 1.1, 0.8)   ## an upright oval round the body
	var stats: Combatant
	var _mat := ShaderMaterial.new()
	var _mesh := MeshInstance3D.new()
	var _full := 1.0
	var _last := 0
	var _flash := 0.0
	var _ending := false
	var _grown := false

	static func start(body: Node3D, p_stats: Combatant) -> WardBubble:
		var old := body.get_node_or_null("WardBubbleFx")
		if old:
			old.queue_free()                  # (a new ward: the old bubble gives way, no burst)
		var fx := WardBubble.new()
		fx.name = "WardBubbleFx"
		fx.stats = p_stats
		body.add_child(fx)
		return fx

	static func start_mana(body: Node3D, p_stats: Combatant) -> WardBubble:
		var old := body.get_node_or_null("ManaShieldFx")
		if old:
			old.queue_free()
		var fx := WardBubble.new()
		fx.name = "ManaShieldFx"
		fx.stats = p_stats
		fx.mana_mode = true
		fx.tint = BLUE
		fx.spark = BLUE_SPARK
		body.add_child(fx)
		return fx

	static func start_divine(body: Node3D, p_stats: Combatant) -> WardBubble:
		var old := body.get_node_or_null("DivineShieldFx")
		if old:
			old.queue_free()
		var fx := WardBubble.new()
		fx.name = "DivineShieldFx"
		fx.stats = p_stats
		fx.divine = true
		fx.shape = SHAPE * 1.12
		fx.tint = DIVINE
		body.add_child(fx)
		return fx

	func _ready() -> void:
		_full = maxf(1.0, float(stats.absorb))
		_last = stats.absorb
		if mana_mode:
			stats.damaged.connect(_soaked)
		if divine:
			stats.attacked.connect(_turned_away)
			_mat.set_shader_parameter("ribs", 1.0)
		var sm := SphereMesh.new()
		sm.radius = RADIUS
		sm.height = RADIUS * 2.0
		sm.radial_segments = 48
		sm.rings = 24
		_mesh.mesh = sm
		_mat.shader = preload("res://shaders/ward_bubble.gdshader")
		_mat.set_shader_parameter("tint", tint)
		_mesh.material_override = _mat
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh.position.y = 0.95
		_mesh.scale = Vector3(0.2, 0.2, 0.2)
		add_child(_mesh)
		var tw := create_tween()
		tw.tween_property(_mesh, "scale", shape, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): _grown = true)
		_flash = 1.0
		var sp := SpellFx.particles(24, 0.9, 0.06, spark, tint, true, 180.0, Vector2(0.4, 1.2), Vector3.ZERO, RADIUS * 0.9)
		sp.position.y = 0.95
		sp.one_shot = true
		sp.explosiveness = 0.8
		add_child(sp)
		if divine:
			_raise()

	## Divine Shield going up: light bursting from him and rising off the ground, a glow that stays.
	func _raise() -> void:
		var up := SpellFx.particles(60, 1.1, 0.07, spark, tint, true, 12.0, Vector2(1.6, 3.4), Vector3.ZERO, 0.9)
		up.position.y = 0.1
		up.one_shot = true
		up.explosiveness = 0.6
		add_child(up)
		_light = OmniLight3D.new()
		_light.light_color = tint
		_light.omni_range = 5.0
		_light.light_energy = 5.0
		_light.position.y = 1.1
		add_child(_light)
		create_tween().tween_property(_light, "light_energy", 1.1, 0.7).set_ease(Tween.EASE_OUT)

	var _light: OmniLight3D

	func _turned_away(_source: Combatant) -> void:
		_flash = 1.0

	func _process(dt: float) -> void:
		if _ending:
			return
		if divine:
			var left := stats.immune_until - Combatant.now() if stats and not stats.dead else 0.0
			if left <= 0.0:
				_end(stats != null and not stats.dead)
				return
			_flash = maxf(0.0, _flash - dt * 4.0)
			var flicker := 0.5 + 0.5 * sin(left * 16.0) if left < 1.5 else 0.0
			_mat.set_shader_parameter("flash", _flash * 0.8)
			_mat.set_shader_parameter("strength", 1.0 - 0.9 * flicker)
			if _grown:
				_mesh.scale = shape * (1.0 + sin(Time.get_ticks_msec() * 0.003) * 0.015)
			return
		if mana_mode:
			if stats == null or stats.dead or not stats.has_buff("mana_shield"):
				_end(stats != null and not stats.dead and stats.mana < 1.0)     # (the mana gone: it bursts)
				return
			_flash = maxf(0.0, _flash - dt * 5.0)
			_mat.set_shader_parameter("flash", _flash)
			_mat.set_shader_parameter("strength", clampf(stats.mana / maxf(1.0, stats.max_mana), 0.0, 1.0))
			if _grown:
				_mesh.scale = shape * (1.0 + sin(Time.get_ticks_msec() * 0.003) * 0.015)
			return
		if stats == null or stats.dead or stats.absorb <= 0:
			_end(stats != null and not stats.dead and _last > 0 and stats.absorb <= 0)
			return
		if stats.absorb < _last:
			_flash = 1.0                         # a hit soaked
		elif stats.absorb > _last:
			_full = maxf(_full, float(stats.absorb))
		_last = stats.absorb
		_flash = maxf(0.0, _flash - dt * 5.0)
		_mat.set_shader_parameter("flash", _flash)
		_mat.set_shader_parameter("strength", clampf(float(stats.absorb) / _full, 0.0, 1.0))
		# A slow breathing of the bubble.
		var b := 1.0 + sin(Time.get_ticks_msec() * 0.003) * 0.015
		if _grown:                             # (not while still swelling up)
			_mesh.scale = shape * b

	func _soaked(_amount: int, _crit: bool, _source: Combatant) -> void:
		_flash = 1.0                             # (Mana Shield: a hit soaked)

	## Used up: it bursts (swells, flashes, sparks fly off); otherwise it just fades.
	func _end(burst: bool) -> void:
		_ending = true
		if _light:
			create_tween().tween_property(_light, "light_energy", 0.0, 0.5)
		var tw := create_tween().set_parallel()
		if burst:
			_mat.set_shader_parameter("flash", 1.0)
			tw.tween_property(_mesh, "scale", _mesh.scale * 1.3, 0.25)
			var sp := SpellFx.particles(40, 0.7, 0.07, spark, tint, true, 180.0, Vector2(2.0, 3.5), Vector3.ZERO, RADIUS)
			sp.position.y = 0.95
			sp.one_shot = true
			sp.explosiveness = 0.95
			add_child(sp)
		tw.tween_method(func(f: float): _mat.set_shader_parameter("fade", f), 1.0, 0.0, 0.25 if burst else 0.6)
		tw.chain().tween_interval(1.0)
		tw.chain().tween_callback(queue_free)


## The shaman's shields: globes of water, or balls of lightning, circling him at chest height, one
## for each charge of the buff left (Water Shield and Lightning Shield turn opposite ways, on
## rings of their own, so both can be up). spend() takes one off; the rest close the gap.
class ShieldOrbs extends Node3D:
	const NAMES := {"water_shield": "WaterShieldFx", "lightning_shield": "LightningShieldFx"}
	var stats: Combatant
	var id := ""
	var _orbs: Array[Node3D] = []
	var _at: Array[float] = []           ## each one's angle on the ring
	var _spin := 0.0
	var _grown := 0.0
	var _ending := false

	static func start(body: Node3D, p_stats: Combatant, p_id: String) -> ShieldOrbs:
		var old := body.get_node_or_null(NodePath(NAMES[p_id]))
		if old:
			old.name = NAMES[p_id] + "Old"
			old.queue_free()
		var fx := ShieldOrbs.new()
		fx.name = NAMES[p_id]
		fx.stats = p_stats
		fx.id = p_id
		body.add_child(fx)
		return fx

	func _ready() -> void:
		var n := int(stats.buffs[id].charges)
		for i in n:
			var o := _water() if id == "water_shield" else _lightning()
			add_child(o)
			_orbs.append(o)
			_at.append(TAU * i / n)
		_place(0.0)

	func _water() -> Node3D:
		var n := Node3D.new()
		var globe := MeshInstance3D.new()
		var fine := GameMenu.quality == "High"
		if fine:
			# High: a ball of real-looking water, bending what is behind it (water_orb.gdshader).
			var ball := SphereMesh.new()
			ball.radius = 1.0                    # (the shader gives it its size)
			ball.height = 2.0
			ball.radial_segments = 40
			ball.rings = 24
			globe.mesh = ball
			globe.custom_aabb = AABB(Vector3.ONE * -0.17, Vector3.ONE * 0.34)
			var wm := ShaderMaterial.new()
			wm.shader = load("res://shaders/water_orb.gdshader")
			wm.set_shader_parameter("phase", randf() * 50.0)
			globe.material_override = wm
			globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(globe)
			n.add_child(SpellFx.particles(10, 0.55, 0.035, Color(0.75, 0.9, 1.0, 0.8), Color(0.5, 0.75, 1.0), false, 60.0, Vector2(0.1, 0.4), Vector3(0, -4.0, 0), 0.1))
			return n
		var sm := SphereMesh.new()
		sm.radius = 0.13
		sm.height = 0.26
		globe.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.08, 0.36, 0.75, 0.72)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.rim_enabled = true
		m.rim = 1.0
		m.rim_tint = 0.2
		m.emission_enabled = true
		m.emission = Color(0.08, 0.3, 0.7)
		m.emission_energy_multiplier = 0.25
		m.metallic_specular = 1.0
		globe.material_override = m
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(globe)
		n.add_child(SpellFx.orb(Color(0.15, 0.5, 1.0), 0.4, 0.22))
		n.add_child(SpellFx.particles(14, 0.55, 0.06, Color(0.7, 0.88, 1.0, 0.9), Color(0.3, 0.6, 1.0), true, 60.0, Vector2(0.1, 0.4), Vector3(0, -4.0, 0), 0.1))
		return n

	func _lightning() -> Node3D:
		var n := Node3D.new()
		n.add_child(SpellFx.orb(Color(0.5, 0.35, 1.0), 0.36, 0.9))
		n.add_child(SpellFx.orb(Color(0.95, 0.9, 1.0), 0.11, 2.5))
		n.add_child(OrbArcs.new())
		return n

	func _place(dt: float) -> void:
		var water := id == "water_shield"
		_spin += dt * (1.7 if water else -2.4)
		var r := (0.8 if water else 0.95) * _grown
		for i in _orbs.size():
			_at[i] = lerpf(_at[i], TAU * i / _orbs.size(), 1.0 - exp(-4.0 * dt))
			var a := _at[i] + _spin
			_orbs[i].position = Vector3(cos(a) * r, (1.0 if water else 1.3) + sin(a * 2.0 + i) * 0.1, sin(a) * r)
			_orbs[i].scale = Vector3.ONE * maxf(_grown, 0.01)

	func _process(dt: float) -> void:
		if _ending:
			return
		if stats == null or stats.dead or not stats.has_buff(id):
			_ending = true
			var tw := create_tween().set_parallel()
			for o in _orbs:
				tw.tween_property(o, "scale", Vector3.ONE * 0.01, 0.3)
			tw.tween_interval(0.35)              # (none left: the tween needs something to run)
			tw.chain().tween_callback(queue_free)
			return
		_grown = minf(1.0, _grown + dt * 2.5)
		_place(dt)

	## One more orb (Lord of Thunder).
	func add() -> void:
		var o := _water() if id == "water_shield" else _lightning()
		add_child(o)
		_orbs.append(o)
		_at.append(TAU * (_orbs.size() - 1) / _orbs.size())
		_place(0.0)

	## Where the orb nearest `toward` is.
	func nearest(toward: Vector3) -> Vector3:
		var best := global_position + Vector3(0, 1.3, 0)
		for i in _orbs.size():
			if i == 0 or _orbs[i].global_position.distance_to(toward) < best.distance_to(toward):
				best = _orbs[i].global_position
		return best

	## The orb nearest `toward` is gone; where it was.
	func spend(toward: Vector3) -> Vector3:
		if _orbs.is_empty():
			return global_position + Vector3(0, 1.1, 0)
		var best := 0
		for i in _orbs.size():
			if _orbs[i].global_position.distance_to(toward) < _orbs[best].global_position.distance_to(toward):
				best = i
		var at := _orbs[best].global_position
		_orbs[best].queue_free()
		_orbs.remove_at(best)
		_at.remove_at(best)
		return at


## Bloodlust (shaman): a burst of red rays, then he is tinted red (body, gear and weapons:
## shaders/bloodlust.gdshader), red embers rising round him and a dim red light, for as long as
## the buff lasts.
class Bloodlust extends Node3D:
	const RED := Color(1.0, 0.12, 0.06)
	var stats: Combatant
	var _embers: GPUParticles3D
	var _light := OmniLight3D.new()
	var _mat := ShaderMaterial.new()
	var _fading := false
	var _amount := 0.0
	var _scan := 0.0

	static func start(body: Node3D, p_stats: Combatant) -> void:
		SpellFx.light_rays(body.global_position + Vector3(0, 1.2, 0), 1.0, RED)
		if body.has_node("BloodlustFx"):
			return                          # (still on from the last one)
		var fx := Bloodlust.new()
		fx.name = "BloodlustFx"
		fx.stats = p_stats
		body.add_child(fx)

	func _ready() -> void:
		_embers = SpellFx.particles(40, 0.9, 0.08, Color(1.0, 0.25, 0.12, 0.9), RED, true, 15.0, Vector2(0.8, 1.7), Vector3(0, 0.4, 0), 0.5)
		_embers.position.y = 0.6
		add_child(_embers)
		_mat.shader = load("res://shaders/bloodlust.gdshader")
		_light.light_color = RED
		_light.light_energy = 0.7
		_light.omni_range = 3.0
		_light.position.y = 1.2
		add_child(_light)

	func _process(dt: float) -> void:
		_amount = move_toward(_amount, 0.0 if _fading else 1.0, dt * 2.0)
		_mat.set_shader_parameter("amount", _amount)
		_scan -= dt
		if not _fading and _scan <= 0.0:
			_scan = 0.5                     # (gear changed meanwhile: tinted too)
			_cover(true)
		if _fading or (stats and not stats.dead and stats.has_buff("bloodlust")):
			return
		_fading = true
		name = "BloodlustOld"
		_embers.emitting = false
		var tw := create_tween()
		tw.tween_property(_light, "light_energy", 0.0, 0.6)
		tw.tween_interval(0.6)
		tw.tween_callback(queue_free)

	func _exit_tree() -> void:
		_cover(false)

	## The tint laid over every part of the figure, or taken off; not the enchantments' effects.
	func _cover(on: bool) -> void:
		var model = get_parent().get("model")
		if model == null:
			return
		for g: GeometryInstance3D in (model as Node).find_children("*", "MeshInstance3D", true, false):
			if on and g.material_overlay == null and not _enchant(g, model):
				g.material_overlay = _mat
			elif not on and g.material_overlay == _mat:
				g.material_overlay = null

	func _enchant(g: Node, model: Node) -> bool:
		var n := g.get_parent()
		while n and n != model:
			if n is EnchantFx:
				return true
			n = n.get_parent()
		return false


## Inner Fire (priest passive): holy flames, white-gold, licking up round the priest's body from
## a ring at his feet, with bright sparks rising out of them and a warm flickering light, for as
## long as the buff lasts; fewer flames as its charges run down. It comes on with a burst of
## golden rays and fades when the last charge is spent (or a new fight renews it).
class InnerFire extends Node3D:
	const GOLD := Color(1.0, 0.8, 0.35)
	var stats: Combatant
	var _flames: GPUParticles3D
	var _black: GPUParticles3D          ## the same flames black (in Shadow Form)
	var _sparks: GPUParticles3D
	var _light := OmniLight3D.new()
	var _fading := false

	static func start(body: Node3D, p_stats: Combatant) -> InnerFire:
		var old := body.get_node_or_null("InnerFireFx")
		if old:
			old.name = "InnerFireOld"
			old._fade()
		var fx := InnerFire.new()
		fx.name = "InnerFireFx"
		fx.stats = p_stats
		body.add_child(fx)
		return fx

	func _ready() -> void:
		_flames = SpellFx.particles(110, 0.65, 0.2, Color(1.0, 0.88, 0.45, 0.8), Color(1.0, 0.45, 0.05), true, 8.0,
			Vector2(1.6, 2.6), Vector3(0, 0.6, 0))
		var pm := _flames.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = 0.5
		pm.emission_ring_inner_radius = 0.3
		pm.emission_ring_height = 0.2
		pm.radial_accel_min = -0.6            # (the flames lean in toward him as they rise)
		pm.radial_accel_max = -0.3
		# Tongues of flame, not puffs: each a tall narrow wisp, stretched along its way up.
		var q := _flames.draw_pass_1 as QuadMesh
		q.size = Vector2(0.065, 0.45)          # (thin: at 0.13 m wide they read as blobs, not tongues)

		_flames.position.y = 0.15
		add_child(_flames)
		# In Shadow Form the holy fire burns black: the same tongues, mixed (dark), black to violet.
		_black = _flames.duplicate() as GPUParticles3D
		var bq := (_black.draw_pass_1 as QuadMesh).duplicate() as QuadMesh
		bq.material = SpellFx._sprite_mat(false)
		_black.draw_pass_1 = bq
		var bpm := (_black.process_material as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.02, 0.0, 0.04, 0.95))
		ramp.set_color(1, Color(0.3, 0.08, 0.5, 0.0))
		var rt := GradientTexture1D.new()
		rt.gradient = ramp
		bpm.color_ramp = rt
		_black.process_material = bpm
		_black.emitting = false
		add_child(_black)
		_sparks = SpellFx.particles(30, 1.2, 0.07, Color(1.0, 1.0, 0.9, 1.0), GOLD, true, 25.0, Vector2(1.2, 2.4), Vector3(0, 0.3, 0), 0.45)
		_sparks.position.y = 0.6
		add_child(_sparks)
		_light.light_color = GOLD
		_light.omni_range = 3.5
		_light.position.y = 1.0
		add_child(_light)
		SpellFx.light_rays(global_position + Vector3(0, 1.2, 0), 1.0)

	func _process(dt: float) -> void:
		if _fading:
			return
		if stats == null or stats.dead or not stats.buffs.has("inner_fire"):
			_fade()
			return
		var left := float(stats.buffs.inner_fire.get("charges", 20)) / 20.0
		var dark := stats.has_buff("shadowform")
		_flames.emitting = not dark
		_sparks.emitting = not dark
		_black.emitting = dark
		_flames.amount_ratio = clampf(0.35 + 0.65 * left, 0.0, 1.0)
		_black.amount_ratio = _flames.amount_ratio
		_light.light_color = Color(0.45, 0.2, 0.8) if dark else GOLD
		_light.light_energy = lerpf(_light.light_energy, randf_range(0.8, 1.6) * (0.5 if dark else 1.0), 1.0 - exp(-15.0 * dt))

	func _fade() -> void:
		_fading = true
		_flames.emitting = false
		_sparks.emitting = false
		if _black:
			_black.emitting = false
		var tw := create_tween()
		tw.tween_property(_light, "light_energy", 0.0, 0.5)
		tw.tween_interval(1.2)
		tw.tween_callback(queue_free)


## Arcane Power: lightning round the mage for as long as the buff lasts. It comes on with three
## violet bolts striking down onto him and a flash; then jagged arcs crackle round his body
## (redrawn many times a second), now and then one leaps to the ground, sparks rise and a violet
## light flickers. It follows the buff on `stats` (lengthened by kills) and fades when it ends.
## Sitting at a camp fire the arcs keep to his lower body (SIT_HEIGHT of the standing heights),
## round his seated body (forward of where he stood).
class ArcanePower extends Node3D:
	const TINT := Color(0.8, 0.55, 1.0)
	var stats: Combatant
	var _mi := MeshInstance3D.new()          ## the arcs' violet glow (wide)
	var _core := MeshInstance3D.new()        ## their bright core (thin)
	var _mat: StandardMaterial3D
	var _light := OmniLight3D.new()
	var _sparks: GPUParticles3D
	var _next := 0.0
	var _ground_next := 0.0
	var _fading := false
	var _h := 1.0                            ## the body's height, 1 standing (eased to SIT_HEIGHT sitting)
	const SIT_HEIGHT := 0.55

	static func start(body: Node3D, p_stats: Combatant) -> ArcanePower:
		var old := body.get_node_or_null("ArcanePowerFx") as ArcanePower
		if old and not old._fading:
			old._strike()           # (cast again while it lasts, lengthened by kills: it goes on, struck anew)
			return old
		if old:
			# Still fading out from the last one (ended a moment before): out of the new one's
			# way. It was taken for the new one, and nothing showed while the buff was on.
			old.name = "ArcanePowerFxEnding"
		var fx := ArcanePower.new()
		fx.name = "ArcanePowerFx"
		fx.stats = p_stats
		body.add_child(fx)
		return fx

	func _ready() -> void:
		# Mixed, not added: added light washed out to white in daylight and lost its violet.
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.albedo_color = Color(0.62, 0.28, 1.0, 0.55)
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)
		var cm := _mat.duplicate() as StandardMaterial3D
		cm.albedo_color = Color(1.0, 0.88, 1.0, 1.0)
		_core.material_override = cm
		_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_core)
		_light.light_color = TINT
		_light.omni_range = 4.0
		_light.position.y = 1.2
		add_child(_light)
		_sparks = SpellFx.particles(70, 0.9, 0.045, Color(0.85, 0.5, 1.0, 1), Color(0.5, 0.2, 1.0), false, 40.0, Vector2(0.6, 1.6), Vector3(0, 0.5, 0), 0.5)
		_sparks.position.y = 0.4
		add_child(_sparks)
		_strike()

	## The coming on: three bolts out of the sky onto the mage, a flash, a ring on the ground.
	func _strike() -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:
			var ang := TAU * k / 3.0 + randf() * 0.6
			var top := Vector3(cos(ang) * 2.5, 9.0, sin(ang) * 2.5)
			EnchantFx.add_bolt(st, top, Vector3(cos(ang) * 0.3, 1.3, sin(ang) * 0.3), 0.25, 0.022, 14)
		var strike := MeshInstance3D.new()
		strike.mesh = st.commit()
		var smat := _mat.duplicate() as StandardMaterial3D
		smat.albedo_color = Color(0.85, 0.6, 1.0, 0.95)
		strike.material_override = smat
		strike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strike)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.95
		tm.outer_radius = 1.0
		ring.mesh = tm
		ring.scale = Vector3(1, 0.05, 1)
		ring.position.y = 0.08
		var rmat := SpellFx._emissive(TINT, 4.0, 0.9)
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_light.light_energy = 6.0
		var tw := create_tween().set_parallel()
		tw.tween_property(smat, "albedo_color:a", 0.0, 0.35)
		tw.tween_property(ring, "scale", Vector3(4.0, 0.05, 4.0), 0.5)
		tw.tween_property(rmat, "albedo_color:a", 0.0, 0.5)
		tw.chain().tween_callback(strike.queue_free)
		tw.tween_callback(ring.queue_free)
		SpellFx.impact(global_position + Vector3(0, 1.2, 0), "Arcane", 0.8)

	func _process(dt: float) -> void:
		if _fading:
			return
		if stats == null or not stats.has_buff("arcane_power") or stats.dead:
			_fade()
			return
		_light.light_energy = lerpf(_light.light_energy, randf_range(1.2, 2.8), 1.0 - exp(-20.0 * dt))
		_h = lerpf(_h, SIT_HEIGHT if stats.sitting else 1.0, 1.0 - exp(-3.0 * dt))     # (he sits down in about a second)
		_light.position.y = 1.2 * _h
		# Seated, round his seated body (halfway from the hips to the knees), not the spot he
		# stood on: round that, the arcs crackled behind his back.
		var sit := clampf((1.0 - _h) / (1.0 - SIT_HEIGHT), 0.0, 1.0)
		var body := get_parent() as Node3D
		var model = body.get("model") if body else null
		var mid := Vector3.INF
		if model and sit > 0.01:
			var hips: Vector3 = model.bone_global("Hips")
			var kl: Vector3 = model.bone_global("LeftLowerLeg")
			var kr: Vector3 = model.bone_global("RightLowerLeg")
			mid = hips.lerp((kl + kr) * 0.5, 0.5) if hips.is_finite() and kl.is_finite() and kr.is_finite() else hips
		var off := Vector3.ZERO
		if mid.is_finite():
			off = body.global_basis.inverse() * (mid - body.global_position)
			off.y = 0.0
		position = off * sit
		var t := Time.get_ticks_msec() / 1000.0
		if t < _next:
			return
		_next = t + randf_range(0.05, 0.09)
		# The same arcs twice: a wide violet glow and a thin white core (same random path: seeded).
		var arcs: Array = []
		for k in 7:
			# An arc from one point round the body to another a little way round it.
			var a0 := randf() * TAU
			var a1 := a0 + randf_range(0.8, 2.2) * (1.0 if randf() < 0.5 else -1.0)
			var h0 := randf_range(0.15, 1.9) * _h
			arcs.append([Vector3(cos(a0), 0, sin(a0)) * randf_range(0.35, 0.6) + Vector3(0, h0, 0),
				Vector3(cos(a1), 0, sin(a1)) * randf_range(0.35, 0.6) + Vector3(0, clampf(h0 + randf_range(-0.8, 0.8) * _h, 0.1, 2.0 * _h), 0), 0.09, 8])
		if t >= _ground_next:
			# Now and then one leaps from the body down to the ground beside him.
			_ground_next = t + randf_range(0.3, 0.7)
			var ag := randf() * TAU
			var out := randf_range(1.1, 1.8)
			arcs.append([Vector3(cos(ag) * 0.35, randf_range(0.9, 1.5) * _h, sin(ag) * 0.35), Vector3(cos(ag) * out, 0.05, sin(ag) * out), 0.15, 10])
		var seed := randi()
		for layer in 2:
			seed(seed)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for arc: Array in arcs:
				EnchantFx.add_bolt(st, arc[0], arc[1], arc[2], 0.022 if layer == 0 else 0.006, arc[3])
			(_mi if layer == 0 else _core).mesh = st.commit()
		randomize()

	func _fade() -> void:
		_fading = true
		_sparks.emitting = false
		_mi.mesh = null
		_core.mesh = null
		var tw := create_tween()
		tw.tween_property(_light, "light_energy", 0.0, 0.4)
		tw.tween_interval(1.0)
		tw.tween_callback(queue_free)


## Unshaded, double-sided vertex-colour material for the hand-drawn (ImmediateMesh) mind
## effects: blended, not added, so the violet still shows against a bright meadow or sand.
static func _line_mat() -> StandardMaterial3D:
	if not _mats.has("line"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.disable_receive_shadows = true
		_mats["line"] = m
	return _mats["line"]


## A band facing the camera from `a` to `b` (local to `origin`), `w0` wide at a and `w1` at b.
static func _ribbon(mesh: ImmediateMesh, origin: Vector3, cam: Vector3, a: Vector3, b: Vector3,
		w0: float, w1: float, c0: Color, c1: Color) -> void:
	var dir := b - a
	var view := cam - (origin + (a + b) * 0.5)
	var across := dir.cross(view).normalized()
	if not across.is_finite() or across.is_zero_approx():
		return
	var al := a + across * w0
	var ar := a - across * w0
	var bl := b + across * w1
	var br := b - across * w1
	for v in [[al, c0], [ar, c0], [br, c1], [al, c0], [br, c1], [bl, c1]]:
		mesh.surface_set_color(v[1])
		mesh.surface_add_vertex(v[0])


## The priest's effects on an enemy's mind, drawn at its head (Enemy.head_point), one per enemy:
## - Mind Pain: a crown of violet thorns turning slowly round the head for as long as the pain is
##   on it, the thorns flaring out at every tick;
## - Mind Flay: while it is channelled, rings of blue light closing in on the head, over and over.
## With both on, the crown rises over the head (and the rings keep to the head itself), so the
## two never overlap; it settles back when the Flay ends.
class MindHead extends Node3D:
	const PAIN := Color(0.62, 0.38, 1.0)
	const FLAY := Color(0.35, 0.6, 1.0)
	const THORNS := 8
	var body: Node3D
	var flaying := false
	var _mesh := ImmediateMesh.new()
	var _pain := 0.0          ## 0..1: how much of each is shown (fading in and out)
	var _flay := 0.0
	var _lift := 0.0          ## 0..1: the crown raised over the head while the Flay is on
	var _flare := 0.0
	var _tick := -1.0
	var _t := 0.0
	var _light: OmniLight3D

	## The one on `e`, made if it has none.
	static func of(e: Node3D) -> MindHead:
		if e.has_meta("mind_head"):
			var h = e.get_meta("mind_head")
			if is_instance_valid(h):
				return h
		var m := MindHead.new()
		m.body = e
		e.set_meta("mind_head", m)
		World.root.add_child(m)
		m.global_position = e.head_point()
		return m

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.material_override = SpellFx._line_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_light = OmniLight3D.new()
		_light.light_color = PAIN
		_light.light_energy = 0.0
		_light.omni_range = 2.5
		add_child(_light)

	func _process(dt: float) -> void:
		if not is_instance_valid(body):
			queue_free()
			return
		var st = body.get("stats")
		var alive: bool = st != null and not st.dead and body.visible
		var pain_on: bool = alive and st.dots.has("mind_pain")
		var flay_on := alive and flaying
		if pain_on:
			var nx := float(st.dots["mind_pain"].get("next", 0.0))
			if _tick >= 0.0 and nx != _tick:
				_flare = 1.0
			_tick = nx
		else:
			_tick = -1.0
		_pain = move_toward(_pain, 1.0 if pain_on else 0.0, dt * 4.0)
		_flay = move_toward(_flay, 1.0 if flay_on else 0.0, dt * 5.0)
		_lift = move_toward(_lift, 1.0 if flay_on and _pain > 0.0 else 0.0, dt * 3.0)
		_flare = maxf(0.0, _flare - dt * 2.5)
		if _pain <= 0.0 and _flay <= 0.0 and not pain_on and not flay_on:
			if body.get_meta("mind_head", null) == self:
				body.remove_meta("mind_head")
			queue_free()
			return
		_t += dt
		global_position = body.head_point()
		var s := clampf(body.foot_size(), 0.8, 2.0)
		var cam := get_viewport().get_camera_3d()
		var eye := cam.global_position if cam else global_position + Vector3(0, 5, 5)
		_mesh.clear_surfaces()
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		if _pain > 0.0:
			_draw_crown(s, eye)
		if _flay > 0.0:
			_draw_ripples(s, eye)
		_mesh.surface_end()
		var e := smoothstep(0.0, 1.0, _lift)
		_light.position.y = lerpf(0.05, 0.4, e) * s
		_light.light_color = PAIN.lerp(FLAY, _flay * 0.6)
		_light.light_energy = 0.5 * _pain * (1.0 + _flare) + 0.6 * _flay

	## Mind Pain: a turning ring with thorns pointing out and up; raised by `_lift`.
	func _draw_crown(s: float, eye: Vector3) -> void:
		var e := smoothstep(0.0, 1.0, _lift)
		var y := lerpf(0.04, 0.4, e) * s
		var r := lerpf(0.24, 0.18, e) * s * (0.85 + 0.15 * _pain)
		var a := _pain * (0.8 + 0.2 * _flare)
		var col := Color(0.55, 0.25, 0.95, a)
		var dim := Color(0.3, 0.1, 0.55, a * 0.9)
		var spin := _t * 0.9
		var n := 36
		for i in n:
			var t0 := spin + TAU * i / n
			var t1 := spin + TAU * (i + 1) / n
			var w0 := 0.02 * s * (1.0 + 0.5 * sin(t0 * 5.0 + _t * 3.0))
			var p0 := Vector3(cos(t0) * r, y + sin(t0 * 3.0 + _t * 2.0) * 0.015 * s, sin(t0) * r)
			var p1 := Vector3(cos(t1) * r, y + sin(t1 * 3.0 + _t * 2.0) * 0.015 * s, sin(t1) * r)
			SpellFx._ribbon(_mesh, global_position, eye, p0, p1, w0, w0, dim, dim)
		var reach := (0.12 + 0.08 * _flare) * s
		for k in THORNS:
			var th := spin + TAU * k / THORNS + sin(_t * 1.7 + k) * 0.06
			var out := Vector3(cos(th), 0, sin(th))
			var base := out * r + Vector3(0, y, 0)
			var tip := base + (out * 0.75 + Vector3(0, 0.65, 0)).normalized() * reach * (0.8 + 0.3 * sin(k * 2.3))
			SpellFx._ribbon(_mesh, global_position, eye, base, tip, 0.035 * s, 0.0, col, Color(0.95, 0.75, 1.0, a))

	## Mind Flay: three wavering rings at the head closing in on it, fading in as they shrink.
	func _draw_ripples(s: float, eye: Vector3) -> void:
		var n := 32
		for k in 3:
			var p := fposmod(_t * 1.1 + k / 3.0, 1.0)
			var r := lerpf(0.45, 0.07, p) * s
			var a := sin(p * PI) * _flay * 0.8
			var col := Color(FLAY.r, FLAY.g, FLAY.b, a)
			var y := (sin(_t * 3.0 + k) * 0.02 - 0.02) * s
			var ph := _t * 6.0 + k * 2.0
			var prev := Vector3.ZERO
			for i in n + 1:
				var th := TAU * i / n
				var rr := r * (1.0 + 0.12 * sin(th * 5.0 + ph) * (1.0 - p))
				var q := Vector3(cos(th) * rr, y + sin(th * 4.0 - ph) * 0.025 * s, sin(th) * rr)
				if i > 0:
					SpellFx._ribbon(_mesh, global_position, eye, prev, q, 0.014 * s, 0.014 * s, col, col)
				prev = q


## Mind Blast at the head: a flash, two violet shockwaves running out from it and jagged
## splinters of shadow bursting out every way, all gone in half a second.
class MindBurst extends Node3D:
	const LIFE := 0.55
	const SPIKES := 11
	var size := 1.0
	var _mesh := ImmediateMesh.new()
	var _t := 0.0
	var _dirs: Array[Vector3] = []
	var _rings: Array[Sprite3D] = []
	var _flash: Sprite3D
	var _light: OmniLight3D

	static func at(pos: Vector3, s := 1.0) -> void:
		var b := MindBurst.new()
		b.size = clampf(s, 0.8, 2.0)
		World.root.add_child(b)
		b.global_position = pos

	func _ready() -> void:
		for k in SPIKES:
			var d := Vector3(randf_range(-1, 1), randf_range(-0.6, 1.0), randf_range(-1, 1))
			_dirs.append(d.normalized() if d.length() > 0.1 else Vector3.UP)
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.material_override = SpellFx._line_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		for k in 2:
			var r := Sprite3D.new()
			r.texture = SpellFx._ring_tex()
			r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			r.shaded = false
			r.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			r.modulate = SpellFx.SHADOW
			r.pixel_size = 0.01
			r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(r)
			_rings.append(r)
		_flash = Sprite3D.new()
		_flash.texture = SpellFx.glow_tex()
		_flash.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_flash.shaded = false
		_flash.modulate = Color(0.85, 0.7, 1.0)
		_flash.pixel_size = 0.012 * size
		_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_flash)
		_light = OmniLight3D.new()
		_light.light_color = SpellFx.SHADOW
		_light.light_energy = 3.0
		_light.omni_range = 3.5 * size
		add_child(_light)

	func _process(dt: float) -> void:
		_t += dt
		var p := _t / LIFE
		if p >= 1.0:
			queue_free()
			return
		var s := size
		for k in _rings.size():
			var q := clampf((_t - k * 0.09) / (LIFE * 0.75), 0.0, 1.0)
			var e := 1.0 - pow(1.0 - q, 3.0)
			_rings[k].pixel_size = lerpf(0.002, 0.012, e) * s
			_rings[k].modulate.a = (1.0 - q) * (0.9 if q > 0.0 else 0.0)
		_flash.modulate.a = maxf(0.0, 1.0 - p * 3.0)
		_flash.pixel_size = (0.012 + 0.01 * p) * s
		_light.light_energy = 3.0 * (1.0 - p)
		var cam := get_viewport().get_camera_3d()
		var eye := cam.global_position if cam else global_position + Vector3(0, 5, 5)
		var out := 1.0 - pow(1.0 - minf(p * 1.6, 1.0), 2.0)
		var a := 1.0 - p
		_mesh.clear_surfaces()
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in SPIKES:
			var d := _dirs[k]
			var kink := d.cross(Vector3.UP).normalized() * 0.04 * s if absf(d.y) < 0.95 else Vector3.RIGHT * 0.04 * s
			var a0 := d * (0.08 + 0.25 * out) * s
			var mid := d * (0.18 + 0.4 * out) * s + kink
			var tip := d * (0.25 + 0.6 * out) * s
			var c0 := Color(SpellFx.SHADOW.r, SpellFx.SHADOW.g, SpellFx.SHADOW.b, a)
			var c1 := Color(0.9, 0.75, 1.0, a)
			SpellFx._ribbon(_mesh, global_position, eye, a0, mid, 0.03 * s * a, 0.02 * s * a, c0, c0)
			SpellFx._ribbon(_mesh, global_position, eye, mid, tip, 0.02 * s * a, 0.0, c0, c1)
		_mesh.surface_end()
