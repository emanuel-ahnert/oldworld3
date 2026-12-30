class_name KilrogEye
extends CharacterBody3D
## Eye of Kilrog (warlock, level 12): a green eye the warlock sends out to look round the world.
## It is always stealthed (half seen, shimmering; no Combatant: nothing can target or attack it),
## floats HOVER m over the ground or the water (up over what it runs into) and goes SPEED_FACTOR times his run speed. While it
## is out the movement keys and the mouse drive it, the camera follows it and the warlock stands
## where he cast it (Player.eye); Esc (main), his death, LIFE s or the zone's border (strayed) end it, the view back on him.

const LIFE := 300.0
const SPEED_FACTOR := 5.0          ## 400% faster than his run
const HOVER := 1.4                 ## m over the ground (or the water) it floats
const RADIUS := 0.22

var owner_player: Player
var born := 0.0
var _cell := Vector2i.ZERO          ## the zone it was summoned in
var _bob := 0.0
var _climb := 0.0                  ## s it still rises (it ran into a wall: up over it)
var _leaping := false              ## in a jump...
var _leap_v := 0.0                 ## ...and how fast up or down
var _model: MeshInstance3D


static func summon(p: Player) -> KilrogEye:
	var eye := KilrogEye.new()
	eye.owner_player = p
	World.root.add_child(eye)
	var fwd := -p.global_basis.z
	var at := p.global_position + fwd * 1.2
	eye.global_position = Vector3(at.x, World.height_at(at.x, at.z) + HOVER, at.z)
	eye.rotation.y = p.rotation.y
	if World.zones:
		eye._cell = World.zones.cell_of(eye.global_position)
	return eye


func _ready() -> void:
	born = Combatant.now()
	collision_layer = 0
	safe_margin = World.BODY_MARGIN
	collision_mask = 1 | 8              # terrain, buildings, trunks: it flies round them
	var col := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	col.shape = ball
	add_child(col)
	_model = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = RADIUS
	sph.height = RADIUS * 2.0
	sph.radial_segments = 24
	sph.rings = 12
	_model.mesh = sph
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/kilrog_eye.gdshader")
	_model.material_override = m
	_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_model)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.35, 1.0, 0.3)
	glow.light_energy = 0.35
	glow.omni_range = 2.0
	glow.shadow_enabled = false
	add_child(glow)
	SpellFx.impact(global_position, "Nature", 0.5)
	Audio.sfx("dark", -8.0)


## Each physics frame from Player._physics_process: fwd, side (-1..1) and turn (keys) move it;
## `jump` makes it leap as high as he does.
func drive(fwd: float, side: float, turn: float, jump: bool, dt: float) -> void:
	rotation.y += turn * Player.TURN_SPEED * dt
	var local := Vector3(side, 0, -fwd)
	if local.length() > 1.0:
		local = local.normalized()
	var speed := Player.RUN_SPEED * SPEED_FACTOR * (0.5 if fwd < 0.0 else 1.0)
	var flat := global_basis * local * speed
	# Up and down with the ground under it (a ray: the floor of a dungeon, a roof), never under
	# the water.
	var want := global_position.y
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -12.0, 0), 1 | 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		want = (hit.position as Vector3).y + HOVER
	else:
		want = World.height_at(global_position.x, global_position.z) + HOVER
	if World.zones and not World.dungeon:
		var wl: float = World.zones.water_level(global_position.x, global_position.z)
		if not is_nan(wl):
			want = maxf(want, wl + HOVER * 0.6)
	var vy := clampf((want - global_position.y) * 8.0, -speed, speed)
	if jump and not _leaping:
		_leaping = true
		_leap_v = Player.JUMP_VELOCITY
	if _leaping:
		vy = _leap_v
		_leap_v -= Player.GRAVITY * dt
		_leaping = _leap_v > 0.0 or global_position.y > want      # (down again at the height it floats at)
	if _climb > 0.0:
		_climb -= dt
		vy = speed * 0.6                             # up over a palisade, a house, a tree
	velocity = Vector3(flat.x, vy, flat.z)
	move_and_slide()
	if is_on_wall() and local.length() > 0.01:
		_climb = 0.2
	_bob += dt
	_model.position.y = sin(_bob * 2.2) * 0.06
	_model.rotation.z = sin(_bob * 1.3) * 0.12


## Over the border of the zone it was summoned in: the warlock's hold on it ends there.
func strayed() -> bool:
	return World.zones != null and World.dungeon == null and World.zones.cell_of(global_position) != _cell


func expired() -> bool:
	return Combatant.now() - born > LIFE


func dismiss() -> void:
	SpellFx.impact(global_position, "Nature", 0.4)
	queue_free()
