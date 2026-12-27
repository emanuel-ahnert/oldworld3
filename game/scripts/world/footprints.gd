class_name Footprints
extends MultiMeshInstance3D
## The hero's footprints where the ground would keep them (design/world.md): snow (the North,
## and the snow caps above a zone's snow line) and sand (the Desert, the Ancient Desert). One
## print per step, left and right, pressed into the ground's slope; each stays a while, then
## fades. Not in water, not in a dungeon, not on what stands on the ground (a bridge, a floor).
## A pool of MAX quads in one MultiMesh, the oldest reused; each a shade of the ground it is in
## (bluish in snow, brown in sand, dark grey on a snowy land's roads, beaches and rock), lit like the ground, its texture only the shape (alpha).

const MAX := 80
const STRIDE := 0.72             ## m between prints (left, right, left...)
const SIDE := 0.11               ## m off the line of travel
const LIFE := 12.0               ## s a print lasts (fading over the last FADE)
const FADE := 5.0
const SIZE := Vector2(0.16, 0.34)

var _born := PackedFloat32Array()
var _next := 0
var _travel := 0.0
var _left := true
var _last := Vector3.INF
static var _tex: ImageTexture


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = SIZE
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true            # (the shades are sRGB: read as linear they came out pale)
	m.albedo_texture = _print_tex()
	m.disable_fog = true
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	multimesh = mm
	_born.resize(MAX)
	_born.fill(-1000.0)
	global_transform = Transform3D.IDENTITY
	custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))     # (prints anywhere: never culled as a whole)


## A boot's print (alpha: how deep): the ball of the foot and the heel pressed deepest (the
## weight is there), joined by the waist of the sole, pressed less; a faint pushed-up rim
## round the whole outline.
static func _print_tex() -> ImageTexture:
	if _tex:
		return _tex
	var w := 32
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h
			var sole := Vector2(u / 0.82, (v - 0.33) / 0.3).length()
			var heel := Vector2(u / 0.66, (v - 0.8) / 0.16).length()
			var waist := Vector2(u / (0.54 + 0.12 * (v - 0.6)), (v - 0.6) / 0.22).length()
			var d := minf(minf(sole, heel), waist)
			var deep := 1.0 - smoothstep(0.75, 1.0, minf(sole, heel))   # under the ball and the heel
			var light := 1.0 - smoothstep(0.7, 1.0, waist)              # the waist between them
			var k := maxf(deep, light * 0.5)
			var rim := smoothstep(0.85, 1.0, d) * (1.0 - smoothstep(1.0, 1.15, d))   # the pushed-up edge, lighter
			img.set_pixel(x, y, Color(1, 1, 1, 0.85 * k + 0.1 * rim))
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	return _tex


## Called each physics frame with the hero's feet, on the ground or not.
func step(feet: Vector3, on_floor: bool, wading: bool) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_fade(now)
	if _last == Vector3.INF:
		_last = feet
		return
	var moved := Vector2(feet.x - _last.x, feet.z - _last.z)
	_last = feet
	if not on_floor or wading or moved.length() > 3.0:      # (a teleport, a respawn: no trail)
		_travel = 0.0
		return
	_travel += moved.length()
	if _travel < STRIDE:
		return
	_travel = 0.0
	var shade := _ground_shade(feet)
	if shade.a == 0.0:
		return
	var fwd := Vector3(moved.x, 0, moved.y).normalized()
	var side := Vector3(-fwd.z, 0, fwd.x) * (SIDE if _left else -SIDE)
	_left = not _left
	var at := feet + side
	var gy := World.height_at(at.x, at.z)
	if absf(feet.y - World.height_at(feet.x, feet.z)) > 0.25:
		return                                       # on something standing on the ground
	# Pressed into the slope: the ground's normal from the heights round it.
	var e := 0.25
	var n := Vector3(World.height_at(at.x - e, at.z) - World.height_at(at.x + e, at.z), 2.0 * e,
		World.height_at(at.x, at.z - e) - World.height_at(at.x, at.z + e)).normalized()
	var x := n.cross(fwd).normalized()
	var z := x.cross(n).normalized()
	# The quad's +Z is the heel end (the texture's bottom): turned half round (-x, -z: still a
	# proper rotation, not a mirror, which turned it face down), toe forward.
	var b := Basis(-x, n, -z).rotated(n, randf_range(-0.08, 0.08))
	var i := _next
	_next = (_next + 1) % MAX
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, i + 1)
	multimesh.set_instance_transform(i, Transform3D(b, Vector3(at.x, gy + 0.03, at.z)))
	multimesh.set_instance_color(i, shade)
	_born[i] = now
	if OS.get_cmdline_user_args().has("--prints-log"):
		print("PRINT %d at %s, ground %.2f, feet %.2f, shade %s" % [i, at, gy, feet.y, shade])      # test


func _fade(now: float) -> void:
	for i in multimesh.visible_instance_count:
		var age := now - _born[i]
		if age > LIFE + 0.5:
			continue
		var c := multimesh.get_instance_color(i)
		c.a = clampf((LIFE - age) / FADE, 0.0, 1.0)
		multimesh.set_instance_color(i, c)


## The print's colour on the ground under these feet, alpha 0 where it keeps none: snow (the
## North, a snow cap high on a mountain) or sand (Desert, Ancient Desert).
const SNOW_SHADE := Color(0.25, 0.32, 0.5, 1.0)
const SAND_SHADE := Color(0.27, 0.18, 0.1, 1.0)
const BARE_SHADE := Color(0.15, 0.15, 0.15, 1.0)

func _ground_shade(feet: Vector3) -> Color:
	if World.dungeon or World.zones == null:
		return Color(0, 0, 0, 0)
	var z: Zone = World.zones.zone_at(feet)
	if z == null:
		return Color(0, 0, 0, 0)
	if z.type == "north":
		return BARE_SHADE if _bare(z, feet) else SNOW_SHADE
	if z.type in ["desert", "ancient"]:
		return SAND_SHADE
	if feet.y > float(z.info.get("snow_line", 1000.0)) + 6.0:
		return SNOW_SHADE
	return Color(0, 0, 0, 0)


## No snow in a snowy land: its roads and plazas, the shores' sand, steep rock (as
## shaders/terrain draws them, from the same weights).
func _bare(z: Zone, feet: Vector3) -> bool:
	var t := z.terrain
	var k := t._sample(feet.x - z.position.x, feet.z - z.position.z)
	return t.dirt[k] > 0.4 or t.shore[k] > 0.3 or World.ground_normal(feet.x, feet.z).y < 0.77
