class_name Icons
## Ability, passive and effect icons (assets/ui/icons/<id>.png, generated: tools/icons). An id is
## the snake_case of the name ("Thunder Clap" -> thunder_clap); a few effects have names of
## their own (Dazed, Frozen -> slowed). get() returns null when there is no icon, and
## the caller shows the name instead.

const DIR := "res://assets/ui/icons/%s.png"
const ALIASES := {"shadow_vulnerability": "shadow_bolt", "dazed": "slowed", "frozen": "slowed", "slow": "slowed",
	"stun": "stunned", "root": "rooted", "terrified": "fear", "dazzled": "stunned",
	"shadow_form": "shadowform", "devotion_aura": "devotion", "aspect_of_the_cheetah": "aspect_cheetah", "concussed": "concussive_shots", "crippled": "poisoned_blade"}     # (Shadow Form: its id and buff are "shadowform", the name gives "shadow_form"; the same for Devotion Aura, Aspect of the Cheetah)

static var _cache := {}


static func id_of(name: String) -> String:
	var id := name.to_lower().strip_edges().replace("'", "").replace("-", "_").replace(" ", "_")
	return String(ALIASES.get(id, id))


static func get_icon(name_or_id: String) -> Texture2D:
	var id := id_of(name_or_id)
	if _cache.has(id):
		return _cache[id]
	var path := DIR % id
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[id] = tex
	return tex
