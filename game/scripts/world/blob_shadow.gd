class_name BlobShadow
extends Decal
## A round dark spot on the ground under a unit (old WoW style): stands in for real shadows on
## Low quality, where the sun casts none (GameMenu.apply_quality). Stays on the terrain when the
## unit jumps, and gets smaller and lighter the higher the unit is above it.
## A decal, projected down onto the ground: the flat disc it was sank half into uneven terrain
## (only the part behind the feet showed, and the hero seemed to float).

static var enabled := false        ## true while sun shadows are off
static var _tex: ImageTexture

var radius := 0.5


## Adds a blob under `unit` (its origin at the feet).
static func attach(unit: Node3D, p_radius: float) -> BlobShadow:
	var b := BlobShadow.new()
	b.radius = p_radius
	unit.add_child(b)
	return b


func _ready() -> void:
	if _tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				img.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0.55, 1.0, d)))
		_tex = ImageTexture.create_from_image(img)
	texture_albedo = _tex
	modulate = Color(0, 0, 0, 0.72)
	albedo_mix = 1.0
	upper_fade = 0.6                     # (it reaches a little up the boots, fading)
	lower_fade = 0.3
	top_level = true                     # placed on the ground, not carried up by jumps


func _process(_dt: float) -> void:
	var unit := get_parent() as Node3D
	visible = enabled and unit.visible
	if not visible:
		return
	var p := unit.global_position
	var ground := World.height_at(p.x, p.z) if World.zones else p.y
	var lift := clampf((p.y - ground) / 3.0, 0.0, 0.7)
	var r := radius * (1.0 - lift * 0.6)
	size = Vector3(r * 2.0, 1.2, r * 2.0)
	global_position = Vector3(p.x, ground, p.z)
	modulate.a = 0.72 * (1.0 - lift)
