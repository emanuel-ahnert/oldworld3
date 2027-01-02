class_name EnemyData
extends RefCounted
## Grassland enemies (design/world.md, section 4.1). Level-1 values.
## behavior: aggressive / normal / passive / defensive (design/mechanics.md, section 7).
## speed: m/s while chasing. model: "creature:<glb>" (uses <name>_rig.glb with its clips when built, else the static mesh moved procedurally) or
## "humanoid:<outfit>" (base body with a baked outfit and the shared animations).

const PIRATE_HATS := "res://assets/characters/pirate/"
const KINDS := {
	"wolf": {
		"name": "Wolf", "types": ["Physical"], "resistance": 8, "tier": "trash", "hp": 200, "attack": 8, "defense": 10,
		"behavior": "aggressive", "speed": 7.5, "swing": 2.0, "reach": 1.4, "radius": 0.5,
		"model": "creature:res://assets/creatures/wolf.glb", "group": Vector2i(2, 4),
		"abilities": ["howl"],
	},
	"boar": {
		"name": "Boar", "types": ["Physical", "Nature"], "resistance": 6, "tier": "trash", "hp": 240, "attack": 9, "defense": 12,
		"behavior": "defensive", "speed": 6.0, "swing": 2.4, "reach": 1.4, "radius": 0.5,
		"model": "creature:res://assets/creatures/boar.glb", "group": Vector2i(1, 2),
		"abilities": ["tusk_charge"],
	},
	"pig": {
		# The farms' pigs (Farm, Spawner): like a wild boar, minding their own business until
		# struck; only the one struck fights back (loner: the pen roots on). Each has a name.
		# No tusks, a little softer.
		"name": "Pig", "types": ["Physical", "Nature"], "resistance": 5, "tier": "trash", "hp": 200, "attack": 8, "defense": 10,
		"behavior": "defensive", "speed": 5.4, "swing": 2.4, "reach": 1.3, "radius": 0.45,
		"model": "creature:res://assets/creatures/pig.glb", "fallback": "res://assets/creatures/boar.glb", "group": Vector2i(3, 5), "loner": true,
		"abilities": [],
	},
	"goblin": {
		"name": "Goblin", "types": ["Physical", "Dark"], "resistance": 7, "tier": "trash", "hp": 180, "attack": 9, "defense": 8,
		"behavior": "normal", "speed": 7.0, "swing": 2.0, "reach": 1.2, "radius": 0.35,
		"model": "humanoid:goblin", "scale": 0.72, "group": Vector2i(2, 3),
		# Bodies of their own on MakeHuman's (tools/pipeline/mh_kinds.py), their looks taking turns:
		# hides and wraps, some with a pelt over the shoulder, some with the black crest.
		"mh_look": [
			{"mh": "goblin", "mh_eyes": Color(0.95, 0.72, 0.1), "mh_white": Color(0.93, 0.84, 0.42), "dress": {"horn_teeth": Color(0.82, 0.74, 0.54), "horn_claws": Color(0.30, 0.25, 0.18), "hair_crest": Color(0.05, 0.045, 0.04),
				"hide_loin": Color(0.36, 0.24, 0.13), "belt_rope": Color(0.42, 0.33, 0.2), "hide_vest": Color(0.30, 0.20, 0.11), "fur_vest": Color(0.34, 0.24, 0.14),
				"wrap_arms": Color(0.50, 0.42, 0.29), "wrap_legs": Color(0.46, 0.38, 0.26)}},
			{"mh": "goblin", "mh_eyes": Color(0.95, 0.72, 0.1), "mh_white": Color(0.93, 0.84, 0.42), "mh_skin": Color(0.62, 0.62, 0.26), "mh_pale": 0.5, "dress": {"horn_teeth": Color(0.82, 0.74, 0.54), "horn_claws": Color(0.30, 0.25, 0.18),
				"hide_loin": Color(0.27, 0.19, 0.12), "belt_rope": Color(0.24, 0.17, 0.1), "horn_necklace": Color(0.80, 0.74, 0.60), "wrap_arms": Color(0.36, 0.25, 0.15)}},
			{"mh": "goblin", "mh_eyes": Color(0.95, 0.72, 0.1), "mh_white": Color(0.93, 0.84, 0.42), "mh_skin": Color(0.42, 0.62, 0.30), "mh_pale": 0.5, "dress": {"horn_teeth": Color(0.82, 0.74, 0.54), "horn_claws": Color(0.30, 0.25, 0.18), "hair_crest": Color(0.20, 0.07, 0.03),
				"hide_loin": Color(0.42, 0.31, 0.19), "belt_rope": Color(0.3, 0.2, 0.12), "wrap_legs": Color(0.40, 0.31, 0.2), "hide_vest": Color(0.38, 0.29, 0.18)}},
		],
		"abilities": ["sling_stone"], "weapon": "club",
	},
	# The Goblin Lair's own (design/dungeons.md): a big axe goblin and a hexer throwing dark
	# bolts, besides the ordinary goblins (all champion strength in there).
	"goblin_brute": {
		"name": "Goblin Brute", "types": ["Physical", "Dark"], "resistance": 7, "tier": "trash", "hp": 230, "attack": 11, "defense": 10,
		"behavior": "normal", "speed": 6.4, "swing": 2.4, "reach": 1.4, "radius": 0.42,
		"model": "humanoid:goblin", "scale": 0.86, "build": Vector3(1.22, 1.0, 1.2), "group": Vector2i(1, 2),
		"mh_look": {"mh": "goblin", "mh_eyes": Color(0.95, 0.72, 0.1), "mh_white": Color(0.93, 0.84, 0.42), "mh_skin": Color(0.42, 0.52, 0.22), "mh_pale": 0.6, "dress": {"horn_teeth": Color(0.82, 0.74, 0.54), "horn_claws": Color(0.30, 0.25, 0.18), "hair_crest": Color(0.04, 0.04, 0.04),
			"hide_loin": Color(0.24, 0.16, 0.1), "belt_rope": Color(0.2, 0.13, 0.08), "wrap_arms": Color(0.26, 0.17, 0.1), "wrap_legs": Color(0.3, 0.22, 0.14),
			"plate_pads": Color(0.34, 0.31, 0.28), "horn_spikes": Color(0.80, 0.73, 0.56)}},
		"abilities": ["berserk"], "weapon": "axe",
	},
	"goblin_hexer": {
		"name": "Goblin Hexer", "types": ["Dark"], "resistance": 10, "tier": "trash", "hp": 150, "attack": 6, "magic": 11, "defense": 7,
		"behavior": "normal", "speed": 6.8, "swing": 2.4, "reach": 1.2, "radius": 0.35, "ranged": 13.0, "element": "Dark",
		"model": "humanoid:goblin", "scale": 0.68, "build": Vector3(0.94, 1.0, 0.94), "group": Vector2i(1, 1),
		"mh_look": {"mh": "goblin", "mh_eyes": Color(0.75, 0.25, 0.95), "mh_white": Color(0.85, 0.75, 0.9), "mh_skin": Color(0.58, 0.64, 0.46), "mh_pale": 0.7, "dress": {"horn_teeth": Color(0.82, 0.74, 0.54), "horn_claws": Color(0.30, 0.25, 0.18),
			"rag_hood": Color(0.17, 0.12, 0.2), "hide_loin": Color(0.2, 0.15, 0.2), "belt_rope": Color(0.4, 0.32, 0.2), "horn_necklace": Color(0.84, 0.79, 0.66),
			"wrap_arms": Color(0.24, 0.18, 0.27), "wrap_legs": Color(0.24, 0.18, 0.27)}},
		"abilities": ["dark_pact"], "weapon": "staff",
	},
	"bear": {
		"name": "Brown Bear", "types": ["Physical", "Nature"], "resistance": 7, "tier": "trash", "hp": 320, "attack": 11, "defense": 12,
		"behavior": "normal", "speed": 6.5, "swing": 2.6, "reach": 1.7, "radius": 0.8,
		"model": "creature:res://assets/creatures/bear.glb", "fallback": "res://assets/creatures/boar.glb",
		"group": Vector2i(1, 1), "abilities": ["savage_bite"],
	},
	"spider": {
		"name": "Giant Spider", "types": ["Physical", "Nature"], "resistance": 7, "tier": "trash", "hp": 170, "attack": 9, "defense": 9,
		"behavior": "aggressive", "speed": 7.0, "swing": 1.8, "reach": 1.4, "radius": 0.6,
		"model": "creature:res://assets/creatures/spider.glb", "fallback": "res://assets/creatures/scorpion.glb",
		"group": Vector2i(1, 3), "abilities": ["venom_bite", "web"],
	},
	"bandit": {
		"name": "Bandit", "types": ["Physical", "Dark"], "resistance": 8, "tier": "elite", "hp": 320, "attack": 13, "defense": 9,
		"behavior": "normal", "speed": 6.0, "swing": 1.8, "reach": 1.3, "radius": 0.35,
		"model": "humanoid:bandit", "scale": 1.0, "group": Vector2i(2, 3), "crit": 0.2,
		"mh_look": [
			{"mh": "male", "dress": {"shirt": Color(0.16, 0.14, 0.12), "gear/leather_chest": Color(0.17, 0.11, 0.07), "trousers": Color(0.13, 0.12, 0.11),
				"gear/belt": Color(0.08, 0.05, 0.03), "gear/leather_hands": Color(0.1, 0.07, 0.05), "gear/leather_feet": Color(0.1, 0.07, 0.045), "gear/leather_head": Color(0.1, 0.08, 0.07)}},
			{"mh": "male", "dress": {"gear/leather_coat": Color(0.15, 0.1, 0.07), "trousers": Color(0.2, 0.17, 0.13), "gear/belt": Color(0.07, 0.05, 0.03),
				"gear/leather_hands": Color(0.09, 0.07, 0.05), "gear/leather_feet": Color(0.08, 0.06, 0.04), "hair_messy": Color(0.09, 0.06, 0.04), "beard_short": Color(0.09, 0.06, 0.04)}},
			{"mh": "male", "dress": {"shirt": Color(0.24, 0.2, 0.15), "gear/cloth_mantle": Color(0.1, 0.13, 0.09), "gear/cloth_head": Color(0.1, 0.13, 0.09), "trousers": Color(0.15, 0.12, 0.1),
				"gear/sash": Color(0.3, 0.07, 0.05), "gear/leather_hands": Color(0.1, 0.07, 0.05), "gear/leather_feet": Color(0.1, 0.07, 0.045), "beard_full": Color(0.13, 0.08, 0.05)}},
		],
		"abilities": ["poisoned_blade"], "weapon": "dagger",
	},
}

# The North (design/world.md, 7).
const NORTH := {
	"snow_wolf": {
		"name": "Snow Wolf", "types": ["Ice"], "resistance": 9, "tier": "trash", "hp": 200, "attack": 9, "defense": 9,
		"behavior": "aggressive", "speed": 7.5, "swing": 2.0, "reach": 1.4, "radius": 0.5,
		"model": "creature:res://assets/creatures/snowwolf.glb", "fallback": "res://assets/creatures/wolf.glb",
		"group": Vector2i(2, 3), "abilities": ["howl"],
	},
	"frost_wisp": {"dodge": 0.0, 
		"name": "Frost Wisp", "types": ["Ice"], "resistance": 11, "tier": "trash", "hp": 160, "attack": 4, "magic": 11,
		"defense": 7, "behavior": "passive", "speed": 6.0, "swing": 2.4, "reach": 1.2, "radius": 0.45,
		"model": "creature:res://assets/creatures/wisp.glb", "fallback": "res://assets/creatures/wolf.glb",
		"group": Vector2i(1, 2), "abilities": [], "ranged": 14.0, "element": "Ice", "float": 1.4,
	},
	"ice_troll": {"dodge": 0.0, 
		"name": "Ice Troll", "types": ["Physical", "Ice"], "resistance": 6, "tier": "trash", "hp": 300, "attack": 12, "defense": 13,
		"behavior": "normal", "speed": 4.5, "swing": 2.8, "reach": 1.8, "radius": 0.6,
		"model": "humanoid:troll", "scale": 1.35, "group": Vector2i(1, 2), "abilities": ["troll_smash"], "weapon": "club",
		"mh_look": {"mh": "troll", "mh_eyes": Color(0.55, 0.85, 1.0), "mh_white": Color(0.80, 0.84, 0.80), "dress": {"horn_tusks": Color(0.86, 0.80, 0.64), "horn_claws": Color(0.22, 0.21, 0.22),
			"hair_mane": Color(0.56, 0.62, 0.68), "hair_beard": Color(0.60, 0.65, 0.70), "hide_loin": Color(0.30, 0.24, 0.19), "fur_loin": Color(0.36, 0.31, 0.27),
			"belt_hide": Color(0.22, 0.15, 0.1), "fur_pelt": Color(0.40, 0.36, 0.33), "wrap_arms": Color(0.30, 0.22, 0.15), "ice_spikes": Color(0.72, 0.88, 1.0)}},
	},
	"berserker": {
		"name": "Berserker", "types": ["Physical", "Ice"], "resistance": 8, "tier": "elite", "hp": 360, "attack": 15, "defense": 8,
		"behavior": "normal", "speed": 6.5, "swing": 2.2, "reach": 1.4, "radius": 0.4,
		"model": "humanoid:berserker", "scale": 1.05, "group": Vector2i(2, 3), "abilities": ["berserk", "cleave"],
		"mh_look": [
			{"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/leather_mantle": Color(0.3, 0.22, 0.15), "trousers": Color(0.14, 0.2, 0.28), "gear/belt": Color(0.1, 0.07, 0.04),
				"gear/leather_hands": Color(0.17, 0.11, 0.07), "gear/leather_feet": Color(0.17, 0.12, 0.08), "hair_wild": Color(0.45, 0.17, 0.05), "beard_full": Color(0.45, 0.17, 0.05)}},
			{"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/leather_mantle": Color(0.2, 0.17, 0.15), "trousers": Color(0.24, 0.19, 0.13), "gear/belt": Color(0.1, 0.07, 0.04),
				"gear/leather_hands": Color(0.12, 0.09, 0.07), "gear/leather_feet": Color(0.14, 0.1, 0.07), "hair_mohawk": Color(0.62, 0.45, 0.22), "beard_full": Color(0.62, 0.45, 0.22)}},
			{"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/leather_chest": Color(0.24, 0.17, 0.11), "trousers": Color(0.13, 0.15, 0.19), "gear/belt": Color(0.1, 0.07, 0.04),
				"gear/leather_hands": Color(0.17, 0.11, 0.07), "gear/leather_feet": Color(0.17, 0.12, 0.08), "hair_long": Color(0.16, 0.1, 0.06), "beard_full": Color(0.16, 0.1, 0.06)}},
		],
		"weapon": "club", "crit": 0.1, "tint": Color(0.85, 0.7, 0.6),
	},
}


# The Desert (design/world.md, 7).
const DESERT := {
	"sand_snake": {
		"name": "Sand Snake", "types": ["Nature"], "resistance": 8, "tier": "trash", "hp": 180, "attack": 9, "defense": 9,
		"behavior": "normal", "speed": 7.0, "swing": 1.8, "reach": 1.3, "radius": 0.45,
		"model": "serpent:sand", "fallback": "res://assets/creatures/sandsnake.glb",
		"group": Vector2i(1, 2), "abilities": ["venom_bite"],
	},
	"scorpion": {
		"name": "Scorpion", "types": ["Physical", "Nature"], "resistance": 6, "tier": "trash", "hp": 220, "attack": 10, "defense": 13,
		"behavior": "defensive", "speed": 6.0, "swing": 2.2, "reach": 1.5, "radius": 0.6,
		"model": "creature:res://assets/creatures/scorpion.glb", "fallback": "res://assets/creatures/boar.glb",
		"group": Vector2i(1, 2), "abilities": ["venom_bite"],
	},
	"ember_spirit": {"dodge": 0.0, 
		"name": "Ember Spirit", "types": ["Fire"], "resistance": 11, "tier": "trash", "hp": 160, "attack": 4, "magic": 11,
		"defense": 7, "behavior": "passive", "speed": 6.0, "swing": 2.4, "reach": 1.2, "radius": 0.45,
		"model": "creature:res://assets/creatures/ember.glb", "fallback": "res://assets/creatures/wisp.glb",
		"group": Vector2i(1, 2), "abilities": [], "ranged": 14.0, "element": "Fire", "float": 1.4,
	},
	"nomad": {
		"name": "Nomad Raider", "types": ["Physical", "Fire"], "resistance": 8, "tier": "elite", "hp": 340, "attack": 14, "defense": 10,
		"behavior": "normal", "speed": 6.5, "swing": 1.9, "reach": 1.3, "radius": 0.4,
		"model": "humanoid:nomad", "scale": 1.0, "group": Vector2i(2, 3), "abilities": ["fire_brand"],
		"mh_look": [
			{"mh": "male", "mh_skin": Color(0.62, 0.42, 0.28), "mh_pale": 0.55, "mh_eyes": Color(0.25, 0.14, 0.06), "dress": {"gear/cloth_chest": Color(0.62, 0.53, 0.38), "gear/leather_chest": Color(0.24, 0.14, 0.08),
				"trousers": Color(0.58, 0.5, 0.37), "gear/sash": Color(0.5, 0.08, 0.05), "gear/leather_feet": Color(0.24, 0.15, 0.08), "gear/cloth_head": Color(0.5, 0.08, 0.05), "beard_full": Color(0.04, 0.03, 0.025)}},
			{"mh": "male", "mh_skin": Color(0.62, 0.42, 0.28), "mh_pale": 0.55, "mh_eyes": Color(0.25, 0.14, 0.06), "dress": {"gear/cloth_chest": [Color(0.55, 0.46, 0.32), 1, Color(0.2, 0.22, 0.34)], "trousers": Color(0.3, 0.24, 0.17),
				"gear/cloth_mantle": Color(0.13, 0.18, 0.32), "gear/sash": Color(0.66, 0.42, 0.13), "gear/leather_hands": Color(0.2, 0.13, 0.07), "gear/leather_feet": Color(0.2, 0.13, 0.07), "gear/cloth_head": Color(0.13, 0.18, 0.32), "beard_short": Color(0.04, 0.03, 0.025)}},
		],
		"weapon": "scimitar", "crit": 0.1, "tint": Color(0.9, 0.8, 0.65),
	},
}


# The Ancient Desert.
const ANCIENT := {
	"scarab": {
		"name": "Scarab", "types": ["Physical", "Nature"], "resistance": 7, "tier": "trash", "hp": 160, "attack": 9, "defense": 12,
		"behavior": "aggressive", "speed": 7.5, "swing": 1.6, "reach": 1.2, "radius": 0.5,
		"model": "creature:res://assets/creatures/scarab.glb", "fallback": "res://assets/creatures/scorpion.glb",
		"group": Vector2i(2, 3), "abilities": ["hard_shell"],
	},
	"cobra": {
		"name": "Cobra", "types": ["Nature"], "resistance": 9, "tier": "trash", "hp": 180, "attack": 9, "magic": 9, "defense": 8,
		"behavior": "normal", "speed": 6.5, "swing": 2.2, "reach": 1.4, "radius": 0.45,
		"model": "creature:res://assets/creatures/cobra.glb", "fallback": "res://assets/creatures/sandsnake.glb",     # (rigged, stretched out: creature_rig.py serpent)
		"group": Vector2i(1, 2), "abilities": ["venom_bite"], "ranged": 12.0, "element": "Nature", "spit": true,     # (venom, no spell)
	},
	"mummy": {"dodge": 0.0, 
		"name": "Mummy", "types": ["Physical", "Dark"], "resistance": 6, "tier": "trash", "hp": 240, "attack": 10, "magic": 8, "defense": 12,
		"behavior": "normal", "speed": 4.2, "swing": 2.4, "reach": 1.3, "radius": 0.4,
		"model": "humanoid:mummy", "scale": 1.0, "group": Vector2i(1, 3), "abilities": ["wrap", "ancient_curse"],
		"mh_look": {"mh": "male", "mh_skin": Color(0.3, 0.23, 0.16), "mh_pale": 0.95, "mh_eyes": Color(1.0, 0.7, 0.2), "mh_white": Color(0.35, 0.22, 0.1), "dress": {"trousers": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/cloth_chest": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/cloth_hands": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/leather_feet": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/leather_head": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/belt": [Color(0.5, 0.42, 0.29), 0, Color.BLACK, 0]}},
		"tint": Color(0.85, 0.78, 0.6),
	},
	"tomb_guardian": {"dodge": 0.0, 
		"name": "Tomb Guardian", "types": ["Physical", "Holy"], "resistance": 10, "tier": "elite", "hp": 380, "attack": 14, "magic": 10, "defense": 14,
		"behavior": "normal", "speed": 5.5, "swing": 2.2, "reach": 1.4, "radius": 0.45,
		"model": "humanoid:guardian", "scale": 1.1, "group": Vector2i(1, 2), "abilities": ["sun_strike", "sacred_ward"],
		"mh_look": {"mh": "male", "mh_skin": Color(0.5, 0.32, 0.2), "mh_pale": 0.6, "mh_eyes": Color(0.2, 0.12, 0.05), "dress": {"trousers": Color(0.72, 0.67, 0.55), "gear/cloth_chest": Color(0.72, 0.67, 0.55), "gear/scale_chest": [Color(0.55, 0.39, 0.15), 1, Color(0.12, 0.25, 0.42)],
			"gear/belt_plate": Color(0.6, 0.43, 0.16), "gear/leather_hands": Color(0.3, 0.2, 0.1), "gear/leather_feet": Color(0.3, 0.2, 0.1), "gear/cloth_head": Color(0.12, 0.25, 0.42)}},
		"weapon": "mace", "shield": true, "tint": Color(0.75, 0.55, 0.35),
	},
	# The pyramid tomb's bosses (design/dungeons.md): a giant warden with a jackal's head, in
	# gold over black; heavy, slow blows, a whirling sandstorm round him, warded when hurt.
	"anubite": {
		"name": "Anubite Warden", "types": ["Physical", "Dark"], "resistance": 13, "tier": "elite", "hp": 460, "attack": 16, "magic": 12,
		"defense": 15, "behavior": "normal", "speed": 6.2, "swing": 2.6, "reach": 1.9, "radius": 0.55, "dodge": 0.0,
		"model": "humanoid:warden", "scale": 1.25, "group": Vector2i(1, 1), "weapon": "axe",
		"mh_look": {"mh": "male", "mh_skin": Color(0.1, 0.09, 0.1), "mh_pale": 0.95, "dress": {"trousers": [Color(0.75, 0.68, 0.52), 3, Color(0.75, 0.52, 0.16)], "gear/scale_chest": [Color(0.12, 0.16, 0.36), 1, Color(0.75, 0.53, 0.17)], "gear/plate_shoulders": [Color(0.72, 0.5, 0.17), 1, Color(0.12, 0.16, 0.36)],
			"gear/belt_plate": Color(0.75, 0.53, 0.17), "gear/plate_hands": Color(0.72, 0.5, 0.17), "gear/plate_feet": Color(0.72, 0.5, 0.17)}},
		"head_model": ["res://assets/characters/warden/jackal_head.glb", Vector3(0, 0.07, 0.05), Vector3.ZERO, 0.5],
		"abilities": ["cleave", "sandstorm", "sacred_ward"],
	},
}


# The Mediterranean and the Unholy lands.
const WEST_EAST := {
	"crab": {
		"name": "Giant Crab", "types": ["Water", "Physical"], "resistance": 6, "tier": "trash", "hp": 240, "attack": 10, "defense": 15,
		"behavior": "defensive", "speed": 5.5, "swing": 2.4, "reach": 1.5, "radius": 0.6,
		"model": "creature:res://assets/creatures/crab.glb", "fallback": "res://assets/creatures/scorpion.glb",
		"group": Vector2i(1, 2), "abilities": ["hard_shell"],
	},
	"wind_spirit": {"dodge": 0.0, 
		"name": "Wind Spirit", "types": ["Air"], "resistance": 10, "tier": "trash", "hp": 160, "attack": 4, "magic": 11,
		"defense": 7, "behavior": "passive", "speed": 7.5, "swing": 2.2, "reach": 1.2, "radius": 0.45,
		"model": "creature:res://assets/creatures/windspirit.glb", "fallback": "res://assets/creatures/wisp.glb",
		"group": Vector2i(1, 2), "abilities": [], "ranged": 14.0, "element": "Air", "float": 1.5,
	},
	"corsair": {
		"name": "Corsair", "types": ["Physical", "Water"], "resistance": 8, "tier": "elite", "hp": 340, "attack": 14, "defense": 9,
		"behavior": "normal", "speed": 6.5, "swing": 1.9, "reach": 1.3, "radius": 0.4,
		"model": "humanoid:corsair", "scale": 1.0, "group": Vector2i(2, 3), "abilities": ["pistol_shot"],
		"mh_look": [
			{"mh": "male", "mh_skin": Color(0.72, 0.5, 0.36), "mh_pale": 0.4, "head_model": [PIRATE_HATS + "bicorne_black.glb", Vector3.ZERO, Vector3.ZERO, 1.0], "dress": {"gear/leather_coat": Color(0.24, 0.07, 0.07), "trousers": Color(0.12, 0.14, 0.2),
				"gear/sash": Color(0.62, 0.44, 0.14), "gear/leather_feet": Color(0.11, 0.08, 0.05), "hair_neat": Color(0.06, 0.045, 0.035), "beard_chin": Color(0.06, 0.045, 0.035)}},
			{"mh": "male", "mh_skin": Color(0.72, 0.5, 0.36), "mh_pale": 0.4, "head_model": [PIRATE_HATS + "tricorne_black.glb", Vector3.ZERO, Vector3.ZERO, 1.0], "dress": {"gear/leather_coat": [Color(0.08, 0.12, 0.2), 2, Color(0.6, 0.45, 0.16)], "trousers": Color(0.4, 0.36, 0.28),
				"gear/sash": Color(0.5, 0.06, 0.05), "gear/leather_feet": Color(0.1, 0.07, 0.05), "hair_long": Color(0.06, 0.045, 0.035), "beard_full": Color(0.06, 0.045, 0.035)}},
		],
		"weapon": "cutlass", "crit": 0.1,
	},
	# The crew of a ship run aground on a beach (PirateShip): sashes, cocked hats and cutlasses, no two
	# dressed alike; their captain in a long coat and a three-cornered hat, a pistol in his belt.
	"pirate": {
		"name": "Pirate", "types": ["Physical", "Water"], "resistance": 7, "tier": "trash", "hp": 230, "attack": 10, "defense": 9,
		"behavior": "aggressive", "speed": 6.5, "swing": 1.9, "reach": 1.4, "radius": 0.4,
		"model": "humanoid:pirate", "scale": 1.0, "group": Vector2i(2, 3), "abilities": [], "weapon": "cutlass", "crit": 0.1,
		"mh_look": [
			{"mh": "male", "head_model": [PIRATE_HATS + "bicorne_black.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
				"dress": {"shirt": Color(0.72, 0.66, 0.55), "trousers": Color(0.2, 0.17, 0.14), "gear/sash": Color(0.5, 0.06, 0.05),
				"shoes": Color(0.1, 0.07, 0.05), "hair_long": Color(0.1, 0.07, 0.05), "beard_full": Color(0.1, 0.07, 0.05)}},
			{"mh": "male", "head_model": [PIRATE_HATS + "tricorne_brown.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
				"dress": {"shirt": Color(0.72, 0.66, 0.55), "gear/leather_chest": Color(0.2, 0.12, 0.07), "trousers": Color(0.36, 0.1, 0.08),
				"gear/sash": Color(0.12, 0.11, 0.11), "gear/leather_feet": Color(0.13, 0.09, 0.06), "hair_long": Color(0.12, 0.08, 0.05), "beard_short": Color(0.12, 0.08, 0.05)}},
			{"mh": "male", "head_model": [PIRATE_HATS + "tricorne_black.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
				"dress": {"shirt": Color(0.36, 0.07, 0.06), "trousers": Color(0.4, 0.35, 0.27), "gear/sash": Color(0.62, 0.48, 0.18),
				"shoes": Color(0.1, 0.07, 0.05), "hair_neat": Color(0.42, 0.2, 0.08), "beard_chin": Color(0.42, 0.2, 0.08)}},
			{"mh": "male", "head_model": [PIRATE_HATS + "tricorne_brown.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
				"dress": {"shirt": Color(0.14, 0.2, 0.3), "trousers": Color(0.26, 0.22, 0.17), "gear/sash": Color(0.55, 0.5, 0.42),
				"gear/leather_feet": Color(0.11, 0.08, 0.06), "hair_long": Color(0.3, 0.17, 0.07), "beard_full": Color(0.3, 0.17, 0.07)}},
			{"mh": "male", "head_model": [PIRATE_HATS + "bicorne_red.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
				"dress": {"shirt": Color(0.6, 0.56, 0.48), "gear/leather_chest": Color(0.1, 0.075, 0.06), "trousers": Color(0.13, 0.15, 0.2),
				"gear/sash": Color(0.45, 0.07, 0.06), "shoes": Color(0.1, 0.07, 0.05), "hair_long": Color(0.2, 0.18, 0.16), "beard_short": Color(0.2, 0.18, 0.16)}},
			{"mh": "male", "head_model": [PIRATE_HATS + "bicorne_black.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
				"dress": {"shirt": Color(0.1, 0.09, 0.09), "trousers": Color(0.44, 0.38, 0.3), "gear/sash": Color(0.5, 0.06, 0.05),
				"gear/leather_feet": Color(0.12, 0.08, 0.05), "gear/leather_hands": Color(0.12, 0.08, 0.05), "hair_neat": Color(0.08, 0.06, 0.05), "beard_chin": Color(0.08, 0.06, 0.05)}},
		],
	},
	"pirate_captain": {
		"name": "Pirate Captain", "types": ["Physical", "Water"], "resistance": 9, "tier": "elite", "hp": 340, "attack": 14, "defense": 10,
		"behavior": "aggressive", "speed": 6.5, "swing": 1.9, "reach": 1.4, "radius": 0.4,
		"model": "humanoid:pirate", "scale": 1.04, "group": Vector2i(1, 1), "abilities": ["pistol_shot", "cleave"], "weapon": "cutlass", "crit": 0.15,
		"head_model": ["res://assets/characters/pirate/tricorne.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
		"mh_look": {"mh": "male", "dress": {"gear/leather_coat": [Color(0.3, 0.035, 0.04), 2, Color(0.62, 0.45, 0.16)], "gear/sash": Color(0.1, 0.09, 0.09),
			"trousers": Color(0.09, 0.08, 0.08), "gear/leather_feet": Color(0.08, 0.06, 0.05), "gear/leather_hands": Color(0.08, 0.06, 0.05),
			"beard_full": Color(0.045, 0.035, 0.03), "hair_long": Color(0.045, 0.035, 0.03)}},
	},
	"hoplite": {
		"name": "Hoplite", "types": ["Physical", "Holy"], "resistance": 9, "tier": "elite", "hp": 380, "attack": 13, "defense": 15,
		"behavior": "normal", "speed": 5.5, "swing": 2.2, "reach": 1.6, "radius": 0.4,
		"model": "humanoid:hoplite", "scale": 1.0, "group": Vector2i(2, 3), "abilities": ["shield_wall", "cleave"],
		"mh_look": {"mh": "male", "mh_skin": Color(0.74, 0.54, 0.4), "mh_pale": 0.35, "dress": {"shirt": Color(0.34, 0.06, 0.05), "trousers": Color(0.28, 0.06, 0.05), "gear/plate_chest": [Color(0.5, 0.35, 0.18), 1, Color(0.8, 0.62, 0.3)],
			"gear/plate_skirt": Color(0.4, 0.28, 0.14), "gear/plate_legs": Color(0.47, 0.33, 0.17), "gear/belt_plate": Color(0.5, 0.33, 0.14), "gear/leather_hands": Color(0.2, 0.12, 0.07), "gear/leather_feet": Color(0.22, 0.13, 0.07), "gear/plate_head_barbute": Color(0.5, 0.35, 0.18)}},
		"weapon": "spear", "shield": true,
	},
	# One of the Mediterranean's champion kinds (ZoneTypes "champions"): a one-eyed giant three times a man's
	# height (a generated model, rigged as a biped: tools/build_creatures.sh) who brings a club
	# down on whoever stands before him and stamps the ground (Thunder Clap). Only ever a champion.
	"cyclops": {
		"name": "Cyclops", "types": ["Physical"], "resistance": 10, "tier": "elite", "hp": 520, "attack": 17, "defense": 13,
		"behavior": "normal", "speed": 5.0, "swing": 3.0, "reach": 3.2, "radius": 1.2, "dodge": 0.0,
		"model": "creature:res://assets/creatures/cyclops.glb", "fallback": "res://assets/creatures/bear.glb",
		"group": Vector2i(1, 1), "abilities": ["troll_smash", "thunder_clap"],
		"hits": "club",         # (the club is part of his rigged model: tools/build_creatures.sh)
	},
	"dire_wolf": {
		"name": "Dire Wolf", "types": ["Dark", "Physical"], "resistance": 8, "tier": "trash", "hp": 232, "attack": 10, "defense": 10,
		"behavior": "aggressive", "speed": 7.5, "swing": 2.0, "reach": 1.5, "radius": 0.55,
		"model": "creature:res://assets/creatures/direwolf.glb", "fallback": "res://assets/creatures/wolf.glb",
		"group": Vector2i(2, 3), "abilities": ["howl", "savage_bite"],
	},
	"bat_swarm": {
		"name": "Bat Swarm", "types": ["Dark"], "resistance": 8, "tier": "trash", "hp": 160, "attack": 9, "defense": 7,
		"behavior": "aggressive", "speed": 8.0, "swing": 1.6, "reach": 1.3, "radius": 0.5,
		"model": "creature:res://assets/creatures/bats.glb", "fallback": "res://assets/creatures/wisp.glb",
		"group": Vector2i(1, 2), "abilities": [], "float": 1.6, "flying": true, "swarm": true,
	},
	# The cult: Acolytes cast from afar, Zealots close in with a burning mace.
	"cultist": {
		"name": "Cultist Acolyte", "types": ["Dark", "Fire"], "resistance": 11, "tier": "elite", "hp": 320, "attack": 8, "magic": 14,
		"defense": 8, "behavior": "normal", "speed": 6.0, "swing": 2.2, "reach": 1.2, "radius": 0.4,
		"model": "humanoid:cultist", "scale": 1.0, "group": Vector2i(2, 3), "abilities": ["dark_pact"], "ranged": 14.0,
		"mh_look": {"mh": "male", "mh_skin": Color(0.78, 0.74, 0.76), "mh_eyes": Color(0.95, 0.15, 0.1), "dress": {"trousers": Color(0.05, 0.04, 0.045), "gear/cloth_robe": [Color(0.06, 0.045, 0.055), 3, Color(0.45, 0.03, 0.03)],
			"gear/cloth_mantle": Color(0.2, 0.025, 0.025), "gear/cloth_head": Color(0.06, 0.045, 0.055), "gear/sash": Color(0.22, 0.025, 0.025), "gear/cloth_hands": Color(0.05, 0.04, 0.045), "shoes": Color(0.05, 0.04, 0.035)}},
		"element": "Dark", "weapon": "dagger", "faction": "cult",
	},
	"cultist_zealot": {
		"name": "Cultist Zealot", "types": ["Dark", "Fire"], "resistance": 10, "tier": "elite", "hp": 380, "attack": 13, "magic": 8,
		"defense": 11, "behavior": "normal", "speed": 6.6, "swing": 2.0, "reach": 1.4, "radius": 0.45,
		"model": "humanoid:cultist", "scale": 1.05, "group": Vector2i(2, 3), "abilities": ["dark_pact", "fire_brand"],
		"mh_look": {"mh": "male", "mh_skin": Color(0.78, 0.74, 0.76), "mh_eyes": Color(0.95, 0.15, 0.1), "dress": {"trousers": Color(0.05, 0.04, 0.045), "gear/leather_coat": [Color(0.07, 0.05, 0.055), 1, Color(0.35, 0.3, 0.28)],
			"gear/cloth_mantle": Color(0.2, 0.025, 0.025), "gear/cloth_head": Color(0.2, 0.025, 0.025), "gear/sash": Color(0.22, 0.025, 0.025), "gear/leather_hands": Color(0.06, 0.045, 0.045), "gear/leather_feet": Color(0.06, 0.045, 0.04)}},
		"weapon": "mace", "faction": "cult",
	},
	"vampire": {
		"name": "Vampire", "types": ["Dark"], "resistance": 11, "tier": "elite", "hp": 400, "attack": 14, "magic": 12,
		"defense": 10, "behavior": "normal", "speed": 7.0, "swing": 1.8, "reach": 1.3, "radius": 0.4,
		"model": "humanoid:vampire", "scale": 1.0, "group": Vector2i(1, 2), "abilities": ["life_drain", "mesmerize"],
		# Slicked black hair, a red waistcoat over a black shirt, pale as death.
		"mh_look": {"mh": "male", "mh_skin": Color(0.78, 0.74, 0.74), "mh_eyes": Color(1.0, 0.45, 0.42), "dress": {"shirt": Color(0.05, 0.045, 0.05),
			"gear/leather_chest": Color(0.24, 0.02, 0.03), "trousers": Color(0.045, 0.04, 0.045), "gear/belt": Color(0.03, 0.03, 0.03),
			"gear/leather_hands": Color(0.04, 0.035, 0.04), "shoes": Color(0.04, 0.035, 0.035), "hair_slick": Color(0.03, 0.028, 0.03)}},
	},
	# The Mausoleum (design/dungeons.md) and its big graveyard: the walking dead, and the
	# vampire lords in the tombs below.
	"zombie": {
		"name": "Zombie", "types": ["Physical", "Dark"], "resistance": 7, "tier": "trash", "hp": 300, "attack": 11, "defense": 10,
		"behavior": "normal", "speed": 4.6, "swing": 2.6, "reach": 1.3, "radius": 0.42, "dodge": 0.0,
		"model": "humanoid:zombie", "scale": 1.0, "group": Vector2i(1, 3), "tatter": 0.6, "skin": Color(0.42, 0.48, 0.36),
		"mh_look": [
			{"mh": "corpse", "mh_eyes": Color(0.72, 0.74, 0.6), "mh_white": Color(0.72, 0.66, 0.5), "mh_skin": Color(0.5, 0.55, 0.42), "mh_pale": 0.25, "dress": {"rag_trousers": Color(0.2, 0.16, 0.12), "rag_shirt": Color(0.42, 0.37, 0.28), "belt_rope": Color(0.28, 0.21, 0.13), "horn_claws": Color(0.2, 0.16, 0.11), "hair_strands": Color(0.12, 0.1, 0.08)}},
			{"mh": "corpse", "mh_eyes": Color(0.72, 0.74, 0.6), "mh_white": Color(0.72, 0.66, 0.5), "mh_skin": Color(0.46, 0.47, 0.46), "mh_pale": 0.4, "dress": {"rag_trousers": Color(0.15, 0.17, 0.2), "rag_shirt": Color(0.27, 0.2, 0.14), "belt_rope": Color(0.28, 0.21, 0.13), "horn_claws": Color(0.2, 0.16, 0.11)}},
			{"mh": "corpse", "mh_eyes": Color(0.72, 0.74, 0.6), "mh_white": Color(0.72, 0.66, 0.5), "mh_skin": Color(0.5, 0.48, 0.36), "mh_pale": 0.4, "dress": {"rag_trousers": Color(0.24, 0.2, 0.14), "rag_shirt": Color(0.26, 0.28, 0.23), "belt_rope": Color(0.28, 0.21, 0.13), "horn_claws": Color(0.2, 0.16, 0.11), "hair_strands": Color(0.4, 0.37, 0.32)}},
		],
		"abilities": ["infected_bite"],
	},
	"ghoul": {
		"name": "Ghoul", "types": ["Physical", "Dark"], "resistance": 8, "tier": "trash", "hp": 230, "attack": 12, "defense": 8,
		"behavior": "aggressive", "speed": 7.6, "swing": 1.6, "reach": 1.2, "radius": 0.38,
		"model": "humanoid:ghoul", "scale": 0.96, "build": Vector3(0.88, 1.0, 0.9), "group": Vector2i(1, 2), "tatter": 0.8,
		"mh_look": {"mh": "corpse", "mh_eyes": Color(1.0, 0.7, 0.15), "mh_white": Color(0.42, 0.12, 0.08), "mh_skin": Color(0.62, 0.62, 0.6), "mh_pale": 0.55, "dress": {"rag_trousers": Color(0.12, 0.11, 0.1), "belt_rope": Color(0.28, 0.21, 0.13), "horn_claws": Color(0.2, 0.16, 0.11)}},
		"skin": Color(0.5, 0.54, 0.46), "abilities": ["savage_bite"],
	},
	"vampire_lord": {
		"name": "Vampire Lord", "types": ["Dark"], "resistance": 13, "tier": "elite", "hp": 440, "attack": 15, "magic": 15,
		"defense": 12, "behavior": "normal", "speed": 7.2, "swing": 1.8, "reach": 1.4, "radius": 0.45,
		"model": "humanoid:vampirelord", "scale": 1.06, "group": Vector2i(1, 1), "abilities": ["life_drain", "mesmerize", "dark_pact"],
		# Long white hair, a black tooled coat trimmed red, a red cape over the shoulders.
		"mh_look": {"mh": "male", "mh_skin": Color(0.8, 0.78, 0.8), "mh_eyes": Color(1.0, 0.35, 0.32), "dress": {"gear/leather_coat": [Color(0.05, 0.045, 0.05), 2, Color(0.45, 0.04, 0.05)],
			"gear/cloth_mantle": Color(0.36, 0.03, 0.04), "trousers": Color(0.045, 0.04, 0.045), "gear/sash": Color(0.4, 0.035, 0.045),
			"gear/leather_hands": Color(0.04, 0.035, 0.04), "gear/leather_feet": Color(0.05, 0.04, 0.04), "hair_long": Color(0.86, 0.86, 0.84)}},
	},
}


# The Undead lands' own (the other face of the east, zone_types "undead"); the zombies and
# ghouls of the Mausoleum walk there too.
const UNDEAD := {
	# A caster in tattered black and sickly green, a hood over a pale bald head: drains life from
	# afar and raises skeletons out of the ground round the hero (Raise Dead, two at a time).
	"necromancer": {
		"name": "Necromancer", "types": ["Dark"], "resistance": 12, "tier": "elite", "hp": 330, "attack": 7, "magic": 15,
		"defense": 8, "behavior": "normal", "speed": 6.0, "swing": 2.3, "reach": 1.2, "radius": 0.4,
		"model": "humanoid:necromancer", "scale": 1.0, "group": Vector2i(1, 2), "abilities": ["raise_dead", "life_drain"],
		"ranged": 15.0, "element": "Dark", "weapon": "dagger",
		"spell_k": 1.25, "boss_mana": 2.0,       # (his spells hit with his rank's weight and a quarter more; a boss has 30)
		"boss_damage": 2.0, "boss_raise": 2,     # (as a dungeon boss: twice the damage, four skeletons at a time, twelve in all)
		"mh_look": {"mh": "male", "mh_skin": Color(0.66, 0.68, 0.6), "mh_eyes": Color(0.55, 1.0, 0.4), "dress": {
			"gear/cloth_robe": [Color(0.05, 0.05, 0.045), 1, Color(0.25, 0.36, 0.1)], "gear/cloth_mantle": Color(0.12, 0.16, 0.06),
			"gear/cloth_head": Color(0.05, 0.05, 0.045), "gear/sash": Color(0.3, 0.4, 0.12), "trousers": Color(0.05, 0.05, 0.05),
			"gear/cloth_hands": Color(0.06, 0.06, 0.05), "shoes": Color(0.04, 0.035, 0.03)}},
	},
	# What the necromancers raise, and what walks the land: bare bones (BoneBody on the base
	# body's rig, the body hidden), a skull worn over the head, a sword and a shield.
	"skeleton": {
		"name": "Skeleton Warrior", "types": ["Physical", "Dark"], "resistance": 7, "tier": "trash", "hp": 240, "attack": 11, "defense": 9,
		"behavior": "normal", "speed": 6.2, "swing": 2.0, "reach": 1.3, "radius": 0.38, "dodge": 0.0,
		"model": "humanoid:skeleton", "scale": 1.0, "group": Vector2i(2, 3), "bones": true,
		"weapon": "sword", "shield": true,
		"head_model": ["res://assets/characters/skeleton/skull_head.glb", Vector3(0, 0.02, 0.01), Vector3.ZERO, 0.27],
		"abilities": ["cleave"],
	},
	# A fallen knight in black rusted plate, a tattered cape; grey as the grave; a black kite
	# shield with a skull on it.
	"death_knight": {
		"name": "Death Knight", "types": ["Physical", "Dark"], "resistance": 12, "tier": "elite", "hp": 420, "attack": 15, "magic": 10,
		"defense": 15, "behavior": "normal", "speed": 6.2, "swing": 2.3, "reach": 1.5, "radius": 0.45, "dodge": 0.0,
		"model": "humanoid:deathknight", "scale": 1.08, "group": Vector2i(1, 1), "weapon": "sword",
		"shield": "res://assets/weapons/kite_shield_skull.glb",
		"abilities": ["cleave", "dark_pact", "infected_bite"],
		"boss_abilities": ["death_and_decay"],          # (the Necropolis's death knight bosses)
		"mh_look": {"mh": "male", "mh_skin": Color(0.55, 0.57, 0.54), "mh_eyes": Color(0.5, 1.0, 0.45), "dress": {"shirt": Color(0.05, 0.05, 0.05),
			"gear/plate_chest": Color(0.3, 0.27, 0.24), "gear/plate_shoulders": Color(0.27, 0.25, 0.22), "gear/plate_arms": Color(0.27, 0.25, 0.22),
			"gear/plate_legs": Color(0.27, 0.25, 0.22), "gear/plate_skirt": Color(0.27, 0.25, 0.22), "gear/plate_hands": Color(0.22, 0.2, 0.18),
			"gear/plate_feet": Color(0.22, 0.2, 0.18), "gear/belt_plate": Color(0.2, 0.28, 0.08), "gear/cloth_mantle": Color(0.14, 0.2, 0.07),
			"gear/plate_head_visor": Color(0.27, 0.25, 0.22), "trousers": Color(0.05, 0.05, 0.05)}},
	},
	# The Necropolis's lord (design/dungeons.md): a giant dead king in old plate, a crowned skull
	# for a head, a sword. Warded while his necromancers live (Dungeon._ward_king).
	"undead_king": {
		"name": "Undead King", "types": ["Physical", "Dark"], "resistance": 14, "tier": "elite", "hp": 500, "attack": 16, "magic": 12,
		"defense": 15, "behavior": "normal", "speed": 6.0, "swing": 2.4, "reach": 1.8, "radius": 0.55, "dodge": 0.0,
		"model": "humanoid:deathknight", "scale": 1.35, "group": Vector2i(1, 1),
		"weapon": "sword",
		"head_model": ["res://assets/characters/skeleton/king_skull.glb", Vector3(0, 0.05, 0.01), Vector3.ZERO, 0.34],
		"abilities": ["cleave", "troll_smash", "dark_pact"],
		# Old tarnished plate trimmed with gold, a faded royal purple mantle and sash; the
		# skin bone-pale where it shows, the crowned skull over the head.
		"mh_look": {"mh": "male", "mh_skin": Color(0.74, 0.7, 0.6), "mh_eyes": Color(0.5, 1.0, 0.4), "dress": {"shirt": Color(0.05, 0.05, 0.05),
			"gear/plate_chest": [Color(0.34, 0.33, 0.31), 1, Color(0.62, 0.48, 0.18)], "gear/plate_shoulders": [Color(0.34, 0.33, 0.31), 1, Color(0.62, 0.48, 0.18)],
			"gear/plate_arms": Color(0.34, 0.33, 0.31), "gear/plate_legs": Color(0.34, 0.33, 0.31),
			"gear/plate_skirt": [Color(0.34, 0.33, 0.31), 1, Color(0.62, 0.48, 0.18)], "gear/plate_hands": Color(0.28, 0.27, 0.25),
			"gear/plate_feet": Color(0.28, 0.27, 0.25), "gear/belt_plate": Color(0.55, 0.42, 0.16), "gear/cloth_mantle": Color(0.22, 0.07, 0.24),
			"gear/sash": Color(0.26, 0.08, 0.28), "trousers": Color(0.05, 0.05, 0.05)}},
	},
	# Stitched together from the dead: huge, slow, a smash and a rotting bite.
	"abomination": {
		"name": "Abomination", "types": ["Physical", "Dark"], "resistance": 7, "tier": "elite", "hp": 480, "attack": 16, "defense": 12,
		"behavior": "normal", "speed": 4.6, "swing": 2.9, "reach": 1.9, "radius": 0.65, "dodge": 0.0,
		"model": "humanoid:abomination", "scale": 1.55, "build": Vector3(1.12, 1.0, 1.1), "group": Vector2i(1, 1), "weapon": "cleaver",
		"mh_look": {"mh": "brute", "mh_eyes": Color(0.78, 0.72, 0.4), "mh_white": Color(0.72, 0.62, 0.45), "mh_skin": Color(0.55, 0.52, 0.42), "mh_pale": 0.12, "dress": {"rag_trousers": Color(0.17, 0.14, 0.11), "hide_apron": Color(0.24, 0.13, 0.09),
			"belt_rope": Color(0.3, 0.22, 0.13), "wrap_arms": Color(0.36, 0.3, 0.22), "belt_stitches": Color(0.05, 0.04, 0.035)}},
		"tint": Color(0.62, 0.68, 0.55), "abilities": ["troll_smash", "infected_bite"],
	},
}


# The Frozen Halls' and the Sunken Palace's own (design/dungeons.md).
const HALLS := {
	# A shaggy white snow beast, bigger than a man (tools/pipeline/mh_kinds.py).
	"yeti": {
		"name": "Yeti", "types": ["Physical", "Ice"], "resistance": 8, "tier": "trash", "hp": 300, "attack": 12, "defense": 11,
		"behavior": "normal", "speed": 6.4, "swing": 2.4, "reach": 1.5, "radius": 0.5, "dodge": 0.0,
		"model": "humanoid:yeti", "scale": 1.25, "group": Vector2i(1, 2),
		"mh_look": {"mh": "yeti", "mh_eyes": Color(0.35, 0.75, 1.0), "mh_white": Color(0.62, 0.62, 0.62), "dress": {"horn_teeth": Color(0.88, 0.84, 0.72), "horn_claws": Color(0.13, 0.13, 0.15),
			"fur_coat": Color(0.62, 0.65, 0.69), "fur_beard": Color(0.68, 0.71, 0.75)}},
		"abilities": ["berserk"],
	},
	# The Frozen Halls' bosses: a giant in bearskin and iron on his ice throne; icicles fall where
	# he points (step out from under them), and whoever stands still near him freezes.
	"frost_jarl": {
		"name": "Frost Giant Jarl", "types": ["Physical", "Ice"], "resistance": 13, "tier": "elite", "hp": 460, "attack": 16, "magic": 12,
		"defense": 15, "behavior": "normal", "speed": 6.0, "swing": 2.6, "reach": 1.9, "radius": 0.55, "dodge": 0.0,
		"model": "humanoid:jarl", "scale": 1.3, "group": Vector2i(1, 1), "weapon": "axe",
		"mh_look": {"mh": "male", "mh_skin": Color(0.62, 0.76, 0.9), "mh_pale": 0.9, "mh_eyes": Color(0.35, 0.8, 1.0), "dress": {"gear/mail_chest": Color(0.42, 0.48, 0.55), "trousers": Color(0.1, 0.13, 0.19), 
			"gear/leather_mantle": [Color(0.46, 0.38, 0.3), 0, Color.BLACK, 12], "gear/belt_outer": Color(0.12, 0.09, 0.07), "gear/mail_hands": Color(0.36, 0.41, 0.47), "gear/leather_feet": Color(0.16, 0.13, 0.11), "hair_long": Color(0.8, 0.86, 0.92), "beard_full": Color(0.8, 0.86, 0.92)}},
		"abilities": ["avalanche", "deep_chill", "cleave"],
	},
	# The Sunken Palace's bosses: a fire genie, smoke and flame from the waist down; he rings the
	# hero in fire with one way out. Each of his chamber's lamps lit weakens him (PalaceDecor).
	"efreet": {
		"name": "Efreet", "types": ["Fire", "Dark"], "resistance": 13, "tier": "elite", "hp": 440, "attack": 15, "magic": 16,
		"defense": 13, "behavior": "normal", "speed": 6.6, "swing": 2.2, "reach": 1.7, "radius": 0.5, "dodge": 0.0,
		"model": "humanoid:efreet", "scale": 1.3, "group": Vector2i(1, 1), "fire_body": true,
		"mh_look": {"mh": "male", "mh_skin": Color(0.62, 0.13, 0.05), "mh_pale": 0.9, "mh_eyes": Color(1.0, 0.75, 0.15), "mh_white": Color(1.0, 0.6, 0.2), "dress": {"trousers": [Color(0.12, 0.05, 0.05), 3, Color(0.75, 0.5, 0.15)], "gear/sash": Color(0.7, 0.42, 0.1),
			"gear/plate_shoulders": Color(0.72, 0.5, 0.18), "gear/plate_hands": Color(0.66, 0.45, 0.16), "gear/plate_feet": Color(0.66, 0.45, 0.16), "hair_knot": Color(0.05, 0.02, 0.015), "beard_chin": Color(0.05, 0.02, 0.015)}},
		"abilities": ["ring_of_fire", "fire_brand"],
	},
	# The desert's lamp (GoldenLamp, design/quests.md): a blue djinn out of it, a spirit from the
	# waist down (a wisp of blue smoke for legs: Enemy._djinn_body), hovering, a dark beard and
	# topknot, a gold sash; sand whirls round him.
	"djinn": {
		"name": "Djinn", "types": ["Air", "Arcane"], "resistance": 12, "tier": "elite", "hp": 560, "attack": 15, "magic": 15,
		"defense": 12, "behavior": "aggressive", "speed": 6.8, "swing": 2.2, "reach": 1.7, "radius": 0.5, "dodge": 0.0,
		"model": "humanoid:djinn", "scale": 1.25, "group": Vector2i(1, 1), "djinn": true,
		"mh_look": {"mh": "male", "mh_skin": Color(0.32, 0.55, 1.0), "mh_eyes": Color(1.0, 0.85, 0.3), "dress": {
			"gear/sash": Color(0.85, 0.65, 0.22),
			"beard_full": Color(0.05, 0.07, 0.2), "hair_knot": Color(0.05, 0.07, 0.2)}},
		"abilities": ["sandstorm"],
	},
	# The Labyrinth's: a marble hoplite come to life. It moves only while the hero isn't looking
	# (Enemy._statue_process); idle, it stands like the statue it looks like.
	"living_statue": {
		"name": "Living Statue", "types": ["Physical", "Holy"], "resistance": 10, "tier": "trash", "hp": 330, "attack": 13, "defense": 17,
		"behavior": "normal", "speed": 7.2, "swing": 2.4, "reach": 1.6, "radius": 0.42, "dodge": 0.0,
		"model": "humanoid:statue", "scale": 1.05, "group": Vector2i(1, 2), "weapon": "spear", "shield": true,
		"mh_look": {"mh": "male", "mh_skin": Color(0.86, 0.85, 0.82), "mh_pale": 1.0, "mh_eyes": Color(0.72, 0.71, 0.68), "mh_white": Color(0.78, 0.77, 0.74), "dress": {"trousers": Color(0.72, 0.71, 0.68), "shirt": Color(0.72, 0.71, 0.68), "gear/leather_chest": Color(0.72, 0.71, 0.68), "gear/belt": Color(0.72, 0.71, 0.68),
			"gear/leather_hands": Color(0.72, 0.71, 0.68), "gear/leather_feet": Color(0.72, 0.71, 0.68), "hair_crop": Color(0.72, 0.71, 0.68), "beard_short": Color(0.72, 0.71, 0.68)}},
		"statue": true, "abilities": ["cleave"],
	},
	# The Labyrinth's bosses: a man-bull with a bull's head worn over the body's; his Bull Rush
	# throws the hero aside, and leaves him dazed when it ends in a column or a wall.
	"minotaur": {
		"name": "Minotaur", "types": ["Physical", "Dark"], "resistance": 13, "tier": "elite", "hp": 480, "attack": 17,
		"defense": 14, "behavior": "normal", "speed": 6.4, "swing": 2.6, "reach": 1.9, "radius": 0.6, "dodge": 0.0,
		"model": "humanoid:minotaur", "scale": 1.45, "build": Vector3(1.22, 1.0, 1.18), "group": Vector2i(1, 1), "weapon": "axe",
		"mh_look": {"mh": "male", "mh_skin": Color(0.33, 0.19, 0.12), "mh_pale": 0.9, "dress": {"trousers": Color(0.14, 0.09, 0.06), "gear/leather_mantle": [Color(0.14, 0.09, 0.07), 0, Color.BLACK, 12], "gear/belt_plate": Color(0.5, 0.34, 0.14),
			"gear/leather_hands": [Color(0.16, 0.1, 0.06), 1, Color(0.6, 0.42, 0.18)], "gear/leather_feet": Color(0.12, 0.08, 0.05)}},
		"head_model": ["res://assets/characters/minotaur/bull_head.glb", Vector3(0, 0.1, 0.06), Vector3.ZERO, 0.72],
		"abilities": ["bull_rush", "cleave"],
	},
}


# The grassland's rare beasts (Spawner._spawn_rare): a gryphon now and then, at champion
# strength, striking with its beak; and very rarely a dragon, a boss far above the land's level
# (level_add) and twice a boss's health (hp_k), best gone round. Each dragon breathes its own
# element (breath: a cone in front, DragonBreath) and has spells of its colour; it bites or rakes
# with a foreclaw from the outside in (the rig's attack clips, CreatureAnim picks one). Its radius
# keeps a fighter where the clips are aimed (tools/pipeline/creature_rig.py: strike, a third of its
# length ahead of its middle, ~6 m at a boss's size): out in front of its forelegs, under its jaws.
const BEASTS := {
	"gryphon": {
		"name": "Gryphon", "types": ["Physical", "Air"], "resistance": 10, "tier": "elite", "hp": 480, "attack": 17, "defense": 12,
		"behavior": "normal", "speed": 8.0, "swing": 2.4, "reach": 2.6, "radius": 1.1,
		"model": "creature:res://assets/creatures/gryphon.glb", "fallback": "res://assets/creatures/bear.glb",
		"group": Vector2i(1, 1), "abilities": ["beak_strike"],
	},
	# (one to a desert zone, a boss with a life of its own: Sandworm)
	"sandworm": {
		"name": "Sandworm", "types": ["Physical", "Nature"], "resistance": 14, "tier": "elite", "hp": 290, "attack": 17,
		"defense": 15, "behavior": "aggressive", "speed": 10.5, "swing": 2.6, "reach": 6.0, "radius": 2.1, "dodge": 0.0,
		"model": "worm", "group": Vector2i(1, 1), "worm": true, "hits": "bite", "loner": true, "abilities": [], "drop_least": "rare",
	},
	"dragon_red": {
		"name": "Red Dragon", "types": ["Fire", "Physical"], "resistance": 16, "tier": "elite", "hp": 1000, "attack": 24, "magic": 24,
		"defense": 18, "behavior": "normal", "speed": 7.5, "swing": 3.2, "reach": 5.5, "radius": 3.4, "dodge": 0.0,
		"model": "creature:res://assets/creatures/dragon_red.glb", "fallback": "res://assets/creatures/bear.glb",
		"group": Vector2i(1, 1), "dragon": true, "breath": "Fire", "level_add": 8, "hp_k": 2.0,
		"abilities": ["dragon_breath", "meteor_rain"],
	},
	"dragon_green": {
		"name": "Green Dragon", "types": ["Nature", "Physical"], "resistance": 16, "tier": "elite", "hp": 1000, "attack": 24, "magic": 24,
		"defense": 18, "behavior": "normal", "speed": 7.5, "swing": 3.2, "reach": 5.5, "radius": 3.4, "dodge": 0.0,
		"model": "creature:res://assets/creatures/dragon_green.glb", "fallback": "res://assets/creatures/bear.glb",
		"group": Vector2i(1, 1), "dragon": true, "breath": "Nature", "level_add": 8, "hp_k": 2.0,
		"abilities": ["dragon_breath", "toxic_cloud"],
	},
	"dragon_gold": {
		"name": "Golden Dragon", "types": ["Holy", "Physical"], "resistance": 16, "tier": "elite", "hp": 1000, "attack": 24, "magic": 24,
		"defense": 18, "behavior": "normal", "speed": 7.5, "swing": 3.2, "reach": 5.5, "radius": 3.4, "dodge": 0.0,
		"model": "creature:res://assets/creatures/dragon_gold.glb", "fallback": "res://assets/creatures/bear.glb",
		"group": Vector2i(1, 1), "dragon": true, "breath": "Holy", "level_add": 8, "hp_k": 2.0,
		"abilities": ["dragon_breath", "searing_light", "golden_renewal"],
	},
	"dragon_black": {
		"name": "Black Dragon", "types": ["Dark", "Physical"], "resistance": 16, "tier": "elite", "hp": 1000, "attack": 24, "magic": 24,
		"defense": 18, "behavior": "normal", "speed": 7.5, "swing": 3.2, "reach": 5.5, "radius": 3.4, "dodge": 0.0,
		"model": "creature:res://assets/creatures/dragon_black.glb", "fallback": "res://assets/creatures/bear.glb",
		"group": Vector2i(1, 1), "dragon": true, "breath": "Dark", "level_add": 8, "hp_k": 2.0,
		"abilities": ["dragon_breath", "terrify", "life_drain"],
	},
	"dragon_blue": {
		"name": "Blue Dragon", "types": ["Ice", "Physical"], "resistance": 16, "tier": "elite", "hp": 1000, "attack": 24, "magic": 24,
		"defense": 18, "behavior": "normal", "speed": 7.5, "swing": 3.2, "reach": 5.5, "radius": 3.4, "dodge": 0.0,
		"model": "creature:res://assets/creatures/dragon_blue.glb", "fallback": "res://assets/creatures/bear.glb",
		"group": Vector2i(1, 1), "dragon": true, "breath": "Ice", "level_add": 8, "hp_k": 2.0,
		"abilities": ["dragon_breath", "frost_nova"],
	},
}
const DRAGONS := ["dragon_red", "dragon_green", "dragon_gold", "dragon_black", "dragon_blue"]


# The dungeons' end bosses (design/dungeons.md; Dungeon.KINDS "king"): each in the boss chamber
# furthest from the hall, warded while the dungeon's other bosses live (Dungeon._ward_king), as
# the Undead King in the Necropolis. A crown of their own (Crown), and one thing each the hero
# has to answer: adds to cut down, a ground spell to leave, a charge to sidestep.
const KINGS := {
	# The Goblin Lair's: the biggest goblin of all, a crude bronze crown on his big head; he
	# bellows for the horde (goblins come running in), stamps and rages.
	"goblin_king": {
		"name": "Goblin King", "types": ["Physical", "Dark"], "resistance": 12, "tier": "elite", "hp": 500, "attack": 16, "defense": 13,
		"behavior": "normal", "speed": 6.4, "swing": 2.4, "reach": 1.6, "radius": 0.55, "dodge": 0.0,
		"model": "humanoid:goblin", "scale": 1.08, "build": Vector3(1.28, 1.0, 1.28), "group": Vector2i(1, 1),
		"mh_look": {"mh": "goblin", "mh_eyes": Color(0.95, 0.72, 0.1), "mh_white": Color(0.93, 0.84, 0.42), "mh_skin": Color(0.44, 0.56, 0.20), "mh_pale": 0.5, "dress": {"horn_teeth": Color(0.82, 0.74, 0.54), "horn_claws": Color(0.30, 0.25, 0.18),
			"rag_cloak": Color(0.40, 0.045, 0.04), "fur_collar": Color(0.52, 0.47, 0.40), "hide_loin": Color(0.30, 0.20, 0.12), "belt_rope": Color(0.22, 0.14, 0.08),
			"wrap_arms": Color(0.24, 0.15, 0.09), "wrap_legs": Color(0.28, 0.19, 0.12)}},
		"weapon": "axe", "abilities": ["summon", "berserk", "thunder_clap"],
		"summon": {"kind": "goblin", "name": "Call the Horde", "color": Color(0.85, 0.7, 0.35), "rise": false},
		"crown": {"metal": Color(0.62, 0.45, 0.22), "rough": 0.6, "gem": Color(0.3, 0.9, 0.2), "points": 5, "r": 0.134, "h": 0.045, "spike": 0.075, "tilt": 2.0, "at": Vector3(0, 0.136, 0.018)},
	},
	# The Mausoleum's: the vampires' king, taller than his lords, in black and gold under a
	# crimson mantle, a dark gold crown set with rubies; his Blood Moon drains whoever stands in
	# it and heals him by as much.
	"vampire_king": {
		"name": "Vampire King", "types": ["Dark"], "resistance": 14, "tier": "elite", "hp": 500, "attack": 16, "magic": 16,
		"defense": 13, "behavior": "normal", "speed": 7.2, "swing": 1.8, "reach": 1.6, "radius": 0.5,
		"model": "humanoid:vampirelord", "scale": 1.3, "group": Vector2i(1, 1), "abilities": ["blood_moon", "life_drain", "mesmerize"],
		"crown": {"metal": Color(0.55, 0.4, 0.14), "gem": Color(0.85, 0.02, 0.08), "points": 7, "r": 0.118, "h": 0.04, "spike": 0.075, "at": Vector3(0, 0.112, 0.0)},
		"mh_look": {"mh": "male", "mh_skin": Color(0.84, 0.82, 0.86), "mh_eyes": Color(1.0, 0.2, 0.2), "dress": {"gear/leather_coat": [Color(0.03, 0.025, 0.03), 2, Color(0.6, 0.45, 0.15)],
			"gear/cloth_mantle": Color(0.42, 0.0, 0.05), "trousers": Color(0.03, 0.025, 0.03), "gear/sash": Color(0.5, 0.38, 0.12),
			"gear/leather_hands": Color(0.03, 0.025, 0.03), "gear/leather_feet": Color(0.04, 0.03, 0.03), "hair_long": Color(0.08, 0.07, 0.08)}},
	},
	# The Pyramid Tomb's: the pharaoh the pyramid was built for, risen in gold-trimmed wrappings
	# behind his golden death mask; scarabs pour up out of the sand at his word.
	"pharaoh": {
		"name": "Pharaoh", "types": ["Dark", "Holy"], "resistance": 14, "tier": "elite", "hp": 500, "attack": 15, "magic": 16,
		"defense": 14, "behavior": "normal", "speed": 5.4, "swing": 2.4, "reach": 1.6, "radius": 0.5, "dodge": 0.0,
		"model": "humanoid:mummy", "scale": 1.35, "group": Vector2i(1, 1), "tint": Color(0.95, 0.82, 0.5),
		"mh_look": {"mh": "male", "mh_skin": Color(0.3, 0.23, 0.16), "mh_pale": 0.95, "mh_eyes": Color(1.0, 0.7, 0.2), "mh_white": Color(0.35, 0.22, 0.1), "dress": {"trousers": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/cloth_chest": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/cloth_hands": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/leather_feet": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/leather_head": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/belt_plate": Color(0.72, 0.5, 0.17), "gear/cloth_mantle": Color(0.1, 0.16, 0.36)}},
		"head_model": ["res://assets/props/tomb/mask.glb", Vector3(0, 0.08, 0.03), Vector3.ZERO, 0.3], "head_metal": true,
		"abilities": ["summon", "ancient_curse", "sun_strike", "wrap"],
		"summon": {"kind": "scarab", "name": "Plague of Scarabs", "color": Color(0.95, 0.78, 0.4), "rise": true},
	},
	# The Frozen Halls': the jarls' king, the biggest giant, crowned in ice; his Blizzard freezes
	# the ground round the hero (it bites and slows), and icicles fall where he points.
	"frost_king": {
		"name": "Frost Giant King", "types": ["Physical", "Ice"], "resistance": 14, "tier": "elite", "hp": 520, "attack": 17, "magic": 13,
		"defense": 15, "behavior": "normal", "speed": 6.0, "swing": 2.7, "reach": 2.1, "radius": 0.6, "dodge": 0.0,
		"model": "humanoid:jarl", "scale": 1.6, "group": Vector2i(1, 1), "weapon": "axe",
		"mh_look": {"mh": "male", "mh_skin": Color(0.62, 0.76, 0.9), "mh_pale": 0.9, "mh_eyes": Color(0.35, 0.8, 1.0), "dress": {"shirt": Color(0.1, 0.13, 0.19), "gear/plate_chest": [Color(0.4, 0.46, 0.53), 1, Color(0.72, 0.82, 0.92)], "gear/plate_skirt": Color(0.4, 0.46, 0.53), "trousers": Color(0.1, 0.13, 0.19), 
			"gear/leather_mantle": [Color(0.46, 0.38, 0.3), 0, Color.BLACK, 12], "gear/belt_plate": Color(0.12, 0.09, 0.07), "gear/mail_hands": Color(0.36, 0.41, 0.47), "gear/plate_feet": Color(0.16, 0.13, 0.11), "hair_long": Color(0.8, 0.86, 0.92), "beard_full": Color(0.8, 0.86, 0.92)}},
		"abilities": ["blizzard", "avalanche", "cleave"],
		"crown": {"metal": Color(0.86, 0.9, 0.96), "rough": 0.45, "gem": Color(0.35, 0.78, 1.0), "points": 7, "r": 0.15, "h": 0.05, "spike": 0.12, "at": Vector3(0, 0.1, 0.005), "tilt": 4.0},     # (silver and ice-blue stones: the ice one was lost against his halls)
	},
	# The Sunken Palace's: the djinn's sultan, a towering efreet in a gold crown set with
	# sapphires; he rings the hero in fire, rains fire from above and calls his bound spirits.
	"djinn_sultan": {
		"name": "Djinn Sultan", "types": ["Fire", "Dark"], "resistance": 14, "tier": "elite", "hp": 480, "attack": 15, "magic": 17,
		"defense": 13, "behavior": "normal", "speed": 6.6, "swing": 2.2, "reach": 1.9, "radius": 0.55, "dodge": 0.0,
		"model": "humanoid:efreet", "scale": 1.6, "group": Vector2i(1, 1), "fire_body": true,
		"mh_look": {"mh": "male", "mh_skin": Color(0.62, 0.13, 0.05), "mh_pale": 0.9, "mh_eyes": Color(1.0, 0.75, 0.15), "mh_white": Color(1.0, 0.6, 0.2), "dress": {"trousers": [Color(0.3, 0.05, 0.1), 3, Color(0.75, 0.5, 0.15)], "gear/sash": Color(0.7, 0.42, 0.1),
			"gear/plate_shoulders": Color(0.72, 0.5, 0.18), "gear/plate_hands": Color(0.66, 0.45, 0.16), "gear/plate_feet": Color(0.66, 0.45, 0.16), "hair_long": Color(0.05, 0.02, 0.015), "beard_full": Color(0.05, 0.02, 0.015)}},
		"abilities": ["ring_of_fire", "summon", "fire_brand"],
		"summon": {"kind": "ember_spirit", "name": "Bound Spirits", "color": Color(1.0, 0.55, 0.2), "rise": false},
		"crown": {"metal": Color(0.9, 0.7, 0.28), "gem": Color(0.15, 0.35, 1.0), "points": 6, "r": 0.115, "h": 0.045, "spike": 0.07, "at": Vector3(0, 0.1, 0.005)},
	},
	# The Labyrinth's: the first and greatest of the minotaurs, a gold crown between his horns;
	# his rush throws the hero aside, his stamp shakes the ground, his roar freezes in terror.
	"minotaur_king": {
		"name": "Minotaur King", "types": ["Physical", "Dark"], "resistance": 14, "tier": "elite", "hp": 540, "attack": 18,
		"defense": 15, "behavior": "normal", "speed": 6.4, "swing": 2.7, "reach": 2.1, "radius": 0.65, "dodge": 0.0,
		"model": "humanoid:minotaur", "scale": 1.7, "build": Vector3(1.25, 1.0, 1.2), "group": Vector2i(1, 1), "weapon": "axe",
		"mh_look": {"mh": "male", "mh_skin": Color(0.33, 0.19, 0.12), "mh_pale": 0.9, "dress": {"trousers": Color(0.14, 0.09, 0.06), "gear/cloth_mantle": Color(0.34, 0.04, 0.04), "gear/belt_plate": Color(0.5, 0.34, 0.14),
			"gear/leather_hands": [Color(0.16, 0.1, 0.06), 1, Color(0.6, 0.42, 0.18)], "gear/leather_feet": Color(0.12, 0.08, 0.05)}},
		"head_model": ["res://assets/characters/minotaur/bull_head.glb", Vector3(0, 0.1, 0.06), Vector3.ZERO, 0.72],
		"abilities": ["bull_rush", "thunder_clap", "terrify", "cleave"],
		"crown": {"metal": Color(0.85, 0.65, 0.25), "gem": Color(0.8, 0.05, 0.05), "points": 6, "r": 0.13, "h": 0.045, "spike": 0.07, "at": Vector3(0, 0.25, 0.0)},
	},
}


const TABARD := Color(0.42, 0.07, 0.07)        ## the baron's colour
const MAIL := Color(0.4, 0.39, 0.38)
const PLATE := Color(0.46, 0.46, 0.47)
## The villains' own people of the zones' stories (Stories): the baron's army, the outlaws. They come
## only where a story calls for them.
const ARMIES := {
	"foot_soldier": {
		"name": "Foot Soldier", "types": ["Physical"], "resistance": 8, "tier": "trash", "hp": 250, "attack": 10, "defense": 13,
		"behavior": "normal", "speed": 6.0, "swing": 2.0, "reach": 1.4, "radius": 0.4,
		"model": "humanoid:bandit", "scale": 1.0, "group": Vector2i(2, 4), "weapon": "sword", "shield": true, "faction": "army",
		"abilities": ["shield_wall"],
		"mh_look": [
			{"mh": "male", "dress": {"gear/mail_chest": MAIL, "gear/cloth_mantle": TABARD, "gear/belt": Color(0.16, 0.09, 0.05), "trousers": Color(0.2, 0.17, 0.14), "gear/leather_hands": Color(0.2, 0.13, 0.08),
				"gear/leather_feet": Color(0.18, 0.11, 0.06), "gear/plate_head_kettle": PLATE, "beard_short": Color(0.2, 0.12, 0.07)}},
			{"mh": "male", "dress": {"gear/mail_chest": MAIL, "gear/sash": TABARD, "gear/mail_legs": MAIL, "gear/leather_hands": Color(0.2, 0.13, 0.08),
				"gear/leather_feet": Color(0.18, 0.11, 0.06), "gear/plate_head_nasal": PLATE, "beard_full": Color(0.34, 0.2, 0.1)}},
			{"mh": "male", "dress": {"gear/leather_coat": [Color(0.3, 0.2, 0.12), 1, Color(0.5, 0.45, 0.4)], "gear/cloth_mantle": TABARD, "gear/belt": Color(0.16, 0.09, 0.05), "trousers": Color(0.24, 0.2, 0.16),
				"gear/leather_hands": Color(0.2, 0.13, 0.08), "gear/leather_feet": Color(0.18, 0.11, 0.06), "gear/plate_head_kettle": PLATE}},
		],
	},
	"bowman": {
		"name": "Bowman", "types": ["Physical"], "resistance": 7, "tier": "trash", "hp": 190, "attack": 9, "defense": 8,
		"behavior": "normal", "speed": 6.2, "swing": 2.6, "reach": 1.3, "radius": 0.38, "ranged": 19.0, "spit": true, "bow": true,
		"model": "humanoid:bandit", "scale": 1.0, "group": Vector2i(2, 3), "faction": "army", "abilities": [],
		"mh_look": {"mh": "male", "dress": {"shirt": Color(0.34, 0.28, 0.2), "gear/leather_chest": Color(0.28, 0.17, 0.09), "gear/sash": TABARD, "trousers": Color(0.22, 0.19, 0.15),
			"gear/leather_hands": Color(0.2, 0.13, 0.08), "gear/leather_feet": Color(0.18, 0.11, 0.06), "gear/mail_head": MAIL}},
	},
	"knight": {
		"name": "Knight", "types": ["Physical"], "resistance": 11, "tier": "elite", "hp": 390, "attack": 14, "defense": 17,
		"behavior": "normal", "speed": 5.8, "swing": 2.3, "reach": 1.5, "radius": 0.45,
		"model": "humanoid:deathknight", "scale": 1.05, "group": Vector2i(1, 2), "weapon": "mace", "shield": true, "faction": "army",
		"abilities": ["cleave", "shield_wall"],
		"mh_look": {"mh": "male", "dress": {"gear/plate_chest": PLATE, "gear/plate_shoulders": PLATE, "gear/plate_arms": PLATE, "gear/plate_legs": PLATE, "gear/plate_skirt": PLATE,
			"gear/plate_hands": PLATE, "gear/plate_feet": PLATE, "gear/belt_plate": Color(0.3, 0.2, 0.1), "gear/cloth_mantle": TABARD, "gear/plate_head_visor": PLATE, "trousers": Color(0.12, 0.1, 0.1)}},
	},
	"baron": {
		"name": "Baron", "types": ["Physical"], "resistance": 13, "tier": "elite", "hp": 480, "attack": 16, "defense": 17,
		"behavior": "normal", "speed": 6.2, "swing": 2.3, "reach": 1.8, "radius": 0.5, "dodge": 0.05,
		"model": "humanoid:deathknight", "scale": 1.18, "group": Vector2i(1, 1), "weapon": "greatsword", "faction": "army",
		"abilities": ["cleave", "troll_smash", "shield_wall", "terrify"],
		"crown": {"metal": Color(0.8, 0.62, 0.25), "gem": Color(0.75, 0.04, 0.06), "points": 6, "r": 0.115, "h": 0.04, "spike": 0.045, "at": Vector3(0, 0.105, 0.0)},
		"mh_look": {"mh": "male", "dress": {"gear/plate_chest": [Color(0.2, 0.2, 0.22), 1, Color(0.7, 0.53, 0.2)], "gear/plate_shoulders": [Color(0.2, 0.2, 0.22), 1, Color(0.7, 0.53, 0.2)],
			"gear/plate_arms": Color(0.2, 0.2, 0.22), "gear/plate_legs": Color(0.2, 0.2, 0.22), "gear/plate_skirt": [Color(0.2, 0.2, 0.22), 1, Color(0.7, 0.53, 0.2)], "gear/plate_hands": Color(0.2, 0.2, 0.22),
			"gear/plate_feet": Color(0.2, 0.2, 0.22), "gear/belt_plate": Color(0.7, 0.53, 0.2), "gear/cloth_mantle": Color(0.5, 0.05, 0.06), "trousers": Color(0.1, 0.08, 0.08),
			"hair_long": Color(0.16, 0.1, 0.07), "beard_full": Color(0.16, 0.1, 0.07)}},
	},
	"outlaw": {
		"name": "Outlaw", "types": ["Physical"], "resistance": 7, "tier": "trash", "hp": 230, "attack": 11, "defense": 9,
		"behavior": "normal", "speed": 6.4, "swing": 1.9, "reach": 1.4, "radius": 0.38,
		"model": "humanoid:bandit", "scale": 1.0, "group": Vector2i(2, 3), "weapon": "axe", "faction": "outlaws", "abilities": [], "crit": 0.1,
		"mh_look": [
			{"mh": "male", "dress": {"shirt": Color(0.3, 0.36, 0.22), "gear/cloth_mantle": Color(0.17, 0.25, 0.13), "gear/cloth_head": Color(0.17, 0.25, 0.13), "trousers": Color(0.27, 0.21, 0.14), "gear/belt": Color(0.2, 0.12, 0.06),
				"gear/leather_feet": Color(0.24, 0.15, 0.08), "beard_full": Color(0.3, 0.17, 0.08)}},
			{"mh": "male", "dress": {"shirt": Color(0.5, 0.42, 0.3), "gear/leather_chest": Color(0.3, 0.2, 0.11), "trousers": Color(0.2, 0.24, 0.17), "gear/belt": Color(0.2, 0.12, 0.06),
				"gear/leather_feet": Color(0.24, 0.15, 0.08), "hair_messy": Color(0.36, 0.2, 0.09), "beard_short": Color(0.36, 0.2, 0.09)}},
			{"mh": "male", "dress": {"shirt": Color(0.42, 0.2, 0.13), "gear/leather_mantle": Color(0.3, 0.22, 0.14), "trousers": Color(0.27, 0.21, 0.14), "gear/sash": Color(0.2, 0.28, 0.15),
				"gear/leather_hands": Color(0.22, 0.14, 0.08), "gear/leather_feet": Color(0.24, 0.15, 0.08), "hair_ties": Color(0.14, 0.09, 0.06)}},
		],
	},
	"outlaw_archer": {
		"name": "Outlaw Archer", "types": ["Physical"], "resistance": 7, "tier": "trash", "hp": 180, "attack": 10, "defense": 7,
		"behavior": "normal", "speed": 6.4, "swing": 2.5, "reach": 1.3, "radius": 0.36, "ranged": 20.0, "spit": true, "bow": true,
		"model": "humanoid:bandit", "scale": 1.0, "group": Vector2i(2, 3), "faction": "outlaws", "abilities": [], "crit": 0.12,
		"mh_look": {"mh": "male", "dress": {"shirt": Color(0.24, 0.32, 0.17), "gear/leather_chest": Color(0.26, 0.18, 0.1), "gear/cloth_mantle": Color(0.2, 0.28, 0.14), "gear/hunter_head": Color(0.18, 0.26, 0.13), "trousers": Color(0.25, 0.2, 0.14),
			"gear/leather_hands": Color(0.22, 0.14, 0.08), "gear/leather_feet": Color(0.24, 0.15, 0.08)}},
	},
	"steward": {
		"name": "Steward", "types": ["Physical", "Dark"], "resistance": 10, "tier": "elite", "hp": 330, "attack": 13, "defense": 10,
		"behavior": "normal", "speed": 6.4, "swing": 1.8, "reach": 1.3, "radius": 0.38, "crit": 0.2,
		"model": "humanoid:bandit", "scale": 1.0, "group": Vector2i(1, 1), "weapon": "dagger", "faction": "outlaws", "abilities": ["poisoned_blade"],
		"mh_look": {"mh": "male", "dress": {"gear/ornate_robe": [Color(0.13, 0.11, 0.16), 0, Color(0.6, 0.46, 0.18)], "trousers": Color(0.1, 0.09, 0.12), "gear/belt": Color(0.6, 0.46, 0.18), "gear/cloth_cap": Color(0.13, 0.11, 0.16),
			"shoes": Color(0.08, 0.06, 0.05), "beard_chin": Color(0.12, 0.09, 0.07)}},
	},
	"outlaw_captain": {
		"name": "Outlaw Captain", "types": ["Physical"], "resistance": 12, "tier": "elite", "hp": 470, "attack": 16, "defense": 13,
		"behavior": "normal", "speed": 6.8, "swing": 2.0, "reach": 1.7, "radius": 0.46, "crit": 0.12,
		"model": "humanoid:bandit", "scale": 1.14, "group": Vector2i(1, 1), "weapon": "axe", "faction": "outlaws", "abilities": ["cleave", "howl", "bull_rush"],
		"mh_look": {"mh": "male", "dress": {"gear/leather_coat": [Color(0.22, 0.14, 0.08), 2, Color(0.55, 0.42, 0.2)], "gear/leather_mantle": Color(0.34, 0.26, 0.17), "trousers": Color(0.18, 0.15, 0.11),
			"gear/belt_plate": Color(0.5, 0.4, 0.2), "gear/leather_hands": Color(0.18, 0.11, 0.06), "gear/leather_feet": Color(0.18, 0.11, 0.06), "hair_wild": Color(0.45, 0.2, 0.08), "beard_full": Color(0.45, 0.2, 0.08)}},
	},
}


# The villains of the other lands' stories and their people (Stories, world/tales/): they come only
# where a story calls for them.
const SKIN_D := Color(0.62, 0.42, 0.28)        ## the deserts' people
const IRON_N := Color(0.34, 0.36, 0.4)
const BRONZE := Color(0.5, 0.35, 0.17)
const GOLD := Color(0.72, 0.54, 0.2)
const BLACK_P := Color(0.1, 0.095, 0.1)        ## blackened plate
const ICE_P := Color(0.52, 0.64, 0.76)
const TALES := {
	# --- the North: the blood feud, the endless winter
	"shield_warrior": {
		"name": "Shield Warrior", "types": ["Physical"], "resistance": 8, "tier": "trash", "hp": 260, "attack": 11, "defense": 14,
		"behavior": "normal", "speed": 6.0, "swing": 2.0, "reach": 1.4, "radius": 0.4,
		"model": "humanoid:berserker", "scale": 1.03, "group": Vector2i(2, 4), "weapon": "axe", "shield": true, "faction": "jarl", "abilities": ["shield_wall"],
		"mh_look": [
			{"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/mail_chest": IRON_N, "gear/leather_mantle": [Color(0.26, 0.2, 0.15), 0, Color.BLACK, 12], "gear/belt": Color(0.12, 0.08, 0.05), "trousers": Color(0.3, 0.08, 0.07),
				"gear/leather_hands": Color(0.17, 0.11, 0.07), "gear/leather_feet": Color(0.17, 0.12, 0.08), "gear/plate_head_nasal": IRON_N, "beard_full": Color(0.5, 0.28, 0.1)}},
			{"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/leather_chest": Color(0.25, 0.17, 0.11), "gear/mail_legs": IRON_N, "gear/sash": Color(0.42, 0.08, 0.06), "gear/leather_mantle": [Color(0.4, 0.34, 0.28), 0, Color.BLACK, 12],
				"gear/leather_hands": Color(0.17, 0.11, 0.07), "gear/leather_feet": Color(0.17, 0.12, 0.08), "gear/plate_head_nasal": IRON_N, "beard_full": Color(0.7, 0.55, 0.3)}},
		],
	},
	"raider_bowman": {
		"name": "Clan Bowman", "types": ["Physical", "Ice"], "resistance": 7, "tier": "trash", "hp": 190, "attack": 10, "defense": 8,
		"behavior": "normal", "speed": 6.2, "swing": 2.6, "reach": 1.3, "radius": 0.38, "ranged": 19.0, "spit": true, "bow": true,
		"model": "humanoid:berserker", "scale": 1.0, "group": Vector2i(2, 3), "faction": "jarl", "abilities": [],
		"mh_look": {"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/leather_chest": Color(0.28, 0.2, 0.13), "gear/leather_mantle": [Color(0.5, 0.44, 0.38), 0, Color.BLACK, 12], "gear/sash": Color(0.42, 0.08, 0.06), "trousers": Color(0.18, 0.16, 0.14),
			"gear/leather_hands": Color(0.17, 0.11, 0.07), "gear/leather_feet": Color(0.17, 0.12, 0.08), "hair_long": Color(0.66, 0.5, 0.28), "beard_short": Color(0.66, 0.5, 0.28)}},
	},
	"clan_champion": {
		"name": "Clan Champion", "types": ["Physical"], "resistance": 11, "tier": "elite", "hp": 420, "attack": 15, "defense": 13,
		"behavior": "normal", "speed": 6.4, "swing": 2.2, "reach": 1.7, "radius": 0.45,
		"model": "humanoid:berserker", "scale": 1.16, "group": Vector2i(1, 1), "weapon": "greatsword", "faction": "clan", "abilities": ["cleave", "berserk"],
		"mh_look": {"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/leather_mantle": [Color(0.62, 0.58, 0.52), 0, Color.BLACK, 12], "trousers": Color(0.1, 0.18, 0.3), "gear/belt_plate": GOLD,
			"gear/plate_hands": IRON_N, "gear/leather_feet": Color(0.17, 0.12, 0.08), "hair_mohawk": Color(0.1, 0.08, 0.07), "beard_full": Color(0.1, 0.08, 0.07)}},
	},
	"war_jarl": {
		"name": "Jarl", "types": ["Physical"], "resistance": 13, "tier": "elite", "hp": 490, "attack": 17, "defense": 15,
		"behavior": "normal", "speed": 6.4, "swing": 2.4, "reach": 1.9, "radius": 0.5, "dodge": 0.05,
		"model": "humanoid:berserker", "scale": 1.24, "group": Vector2i(1, 1), "weapon": "axe", "faction": "jarl", "abilities": ["cleave", "berserk", "troll_smash", "howl"],
		"mh_look": {"mh": "male", "mh_eyes": Color(0.6, 0.8, 0.95), "dress": {"gear/mail_chest": IRON_N, "gear/plate_shoulders": [IRON_N, 1, GOLD], "gear/leather_mantle": [Color(0.16, 0.12, 0.1), 0, Color.BLACK, 12], "gear/belt_plate": GOLD, "trousers": Color(0.3, 0.07, 0.06),
			"gear/mail_legs": IRON_N, "gear/plate_hands": IRON_N, "gear/plate_feet": IRON_N, "gear/plate_head_nasal": [IRON_N, 1, GOLD], "beard_full": Color(0.55, 0.14, 0.05), "hair_long": Color(0.55, 0.14, 0.05)}},
	},
	"frozen_warrior": {
		"name": "Frozen Warrior", "types": ["Physical", "Ice"], "resistance": 9, "tier": "trash", "hp": 270, "attack": 11, "defense": 14,
		"behavior": "normal", "speed": 5.0, "swing": 2.3, "reach": 1.4, "radius": 0.4, "dodge": 0.0,
		"model": "humanoid:jarl", "scale": 1.02, "group": Vector2i(2, 4), "weapon": "sword", "shield": true, "faction": "winter", "abilities": ["deep_chill"],
		"mh_look": {"mh": "male", "mh_skin": Color(0.66, 0.8, 0.92), "mh_pale": 0.95, "mh_eyes": Color(0.4, 0.9, 1.0), "mh_white": Color(0.6, 0.85, 1.0), "dress": {"gear/mail_chest": ICE_P, "trousers": Color(0.2, 0.26, 0.34), "gear/belt": Color(0.2, 0.22, 0.26),
			"gear/leather_hands": Color(0.28, 0.34, 0.42), "gear/leather_feet": Color(0.28, 0.34, 0.42), "gear/plate_head_nasal": ICE_P, "beard_full": Color(0.84, 0.9, 0.96)}},
	},
	"frost_witch": {
		"name": "Frost Witch", "types": ["Ice", "Dark"], "resistance": 14, "tier": "elite", "hp": 430, "attack": 11, "magic": 17, "defense": 11,
		"behavior": "normal", "speed": 6.4, "swing": 2.3, "reach": 1.4, "radius": 0.42, "ranged": 15.0, "element": "Ice",
		"model": "humanoid:mage", "scale": 1.14, "group": Vector2i(1, 1), "weapon": "staff", "faction": "winter", "abilities": ["blizzard", "frost_nova", "deep_chill"], "boss_mana": 3.0,
		"crown": {"metal": Color(0.8, 0.9, 1.0), "rough": 0.25, "gem": Color(0.3, 0.8, 1.0), "points": 9, "r": 0.112, "h": 0.03, "spike": 0.16, "at": Vector3(0, 0.1, 0.0)},
		"mh_look": {"mh": "female", "mh_skin": Color(0.78, 0.86, 0.95), "mh_pale": 0.9, "mh_eyes": Color(0.3, 0.9, 1.0), "dress": {"gear/ornate_robe": [Color(0.24, 0.42, 0.6), 0, Color(0.85, 0.93, 1.0)], "trousers": Color(0.14, 0.2, 0.3), "gear/cloth_mantle": Color(0.82, 0.9, 0.97),
			"gear/sash": Color(0.75, 0.85, 0.95), "gear/cloth_hands": Color(0.3, 0.45, 0.6), "shoes": Color(0.2, 0.28, 0.38), "hair_long": Color(0.9, 0.95, 1.0)}},
	},
	"barrow_king": {
		"name": "Barrow King", "types": ["Physical", "Ice"], "resistance": 14, "tier": "elite", "hp": 300, "attack": 15, "magic": 12, "defense": 14,
		"behavior": "normal", "speed": 5.4, "swing": 2.5, "reach": 1.8, "radius": 0.5, "dodge": 0.0,
		"model": "humanoid:deathknight", "scale": 1.28, "group": Vector2i(1, 1), "weapon": "greatsword", "faction": "winter", "abilities": ["cleave", "deep_chill"],
		"head_model": ["res://assets/characters/skeleton/king_skull.glb", Vector3(0, 0.05, 0.01), Vector3.ZERO, 0.34],
		"mh_look": {"mh": "male", "mh_skin": Color(0.66, 0.78, 0.88), "mh_eyes": Color(0.4, 0.9, 1.0), "dress": {"shirt": Color(0.1, 0.12, 0.16), "gear/plate_chest": [ICE_P, 1, GOLD], "gear/plate_shoulders": [ICE_P, 1, GOLD], "gear/plate_arms": ICE_P, "gear/plate_legs": ICE_P,
			"gear/plate_skirt": ICE_P, "gear/plate_hands": ICE_P, "gear/plate_feet": ICE_P, "gear/belt_plate": GOLD, "gear/leather_mantle": [Color(0.5, 0.55, 0.62), 0, Color.BLACK, 12], "trousers": Color(0.1, 0.12, 0.16)}},
	},
	# --- the Desert: the emir's water, the master of the djinn
	"spearman": {
		"name": "Emir's Spearman", "types": ["Physical"], "resistance": 8, "tier": "trash", "hp": 250, "attack": 11, "defense": 13,
		"behavior": "normal", "speed": 6.0, "swing": 2.1, "reach": 1.6, "radius": 0.4,
		"model": "humanoid:nomad", "scale": 1.0, "group": Vector2i(2, 4), "weapon": "spear", "shield": true, "faction": "emir", "abilities": ["shield_wall"],
		"mh_look": [
			{"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.55, "mh_eyes": Color(0.25, 0.14, 0.06), "dress": {"gear/scale_chest": [Color(0.5, 0.42, 0.28), 1, GOLD], "gear/sash": Color(0.08, 0.34, 0.36), "trousers": Color(0.7, 0.64, 0.52), "gear/leather_hands": Color(0.24, 0.14, 0.08),
				"gear/leather_feet": Color(0.24, 0.14, 0.08), "gear/plate_head_nasal": Color(0.5, 0.44, 0.34), "beard_short": Color(0.04, 0.03, 0.025)}},
			{"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.55, "mh_eyes": Color(0.25, 0.14, 0.06), "dress": {"gear/cloth_chest": Color(0.72, 0.66, 0.54), "gear/mail_chest": Color(0.44, 0.4, 0.34), "gear/sash": Color(0.08, 0.34, 0.36), "trousers": Color(0.1, 0.3, 0.32),
				"gear/leather_feet": Color(0.24, 0.14, 0.08), "gear/cloth_head": Color(0.08, 0.34, 0.36), "beard_full": Color(0.04, 0.03, 0.025)}},
		],
	},
	"desert_archer": {
		"name": "Emir's Archer", "types": ["Physical"], "resistance": 7, "tier": "trash", "hp": 185, "attack": 10, "defense": 8,
		"behavior": "normal", "speed": 6.3, "swing": 2.5, "reach": 1.3, "radius": 0.38, "ranged": 20.0, "spit": true, "bow": true,
		"model": "humanoid:nomad", "scale": 1.0, "group": Vector2i(2, 3), "faction": "emir", "abilities": [],
		"mh_look": {"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.55, "mh_eyes": Color(0.25, 0.14, 0.06), "dress": {"gear/cloth_chest": Color(0.72, 0.66, 0.54), "gear/leather_chest": Color(0.3, 0.18, 0.1), "gear/sash": Color(0.08, 0.34, 0.36), "trousers": Color(0.66, 0.6, 0.48),
			"gear/leather_hands": Color(0.24, 0.14, 0.08), "gear/leather_feet": Color(0.24, 0.14, 0.08), "gear/cloth_head": Color(0.74, 0.7, 0.6), "beard_short": Color(0.04, 0.03, 0.025)}},
	},
	"emir": {
		"name": "Emir", "types": ["Physical", "Fire"], "resistance": 13, "tier": "elite", "hp": 470, "attack": 16, "defense": 14,
		"behavior": "normal", "speed": 6.8, "swing": 1.9, "reach": 1.7, "radius": 0.48, "crit": 0.12,
		"model": "humanoid:nomad", "scale": 1.16, "group": Vector2i(1, 1), "weapon": "scimitar", "faction": "emir", "abilities": ["cleave", "fire_brand", "sandstorm"],
		"crown": {"metal": Color(0.9, 0.7, 0.28), "gem": Color(0.1, 0.6, 0.6), "points": 5, "r": 0.13, "h": 0.05, "spike": 0.05, "at": Vector3(0, 0.1, 0.0)},
		"mh_look": {"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.55, "mh_eyes": Color(0.25, 0.14, 0.06), "dress": {"gear/ornate_robe": [Color(0.07, 0.3, 0.33), 0, GOLD], "gear/scale_chest": [GOLD, 1, Color(0.07, 0.3, 0.33)], "gear/plate_shoulders": GOLD, "trousers": Color(0.72, 0.66, 0.54), "gear/sash": Color(0.5, 0.08, 0.05),
			"gear/leather_hands": Color(0.24, 0.14, 0.08), "gear/leather_feet": Color(0.24, 0.14, 0.08), "hair_neat": Color(0.04, 0.03, 0.025), "beard_full": Color(0.04, 0.03, 0.025)}},
	},
	"apprentice": {
		"name": "Sorcerer's Apprentice", "types": ["Arcane", "Fire"], "resistance": 11, "tier": "trash", "hp": 190, "attack": 6, "magic": 12, "defense": 7,
		"behavior": "normal", "speed": 6.0, "swing": 2.4, "reach": 1.2, "radius": 0.38, "ranged": 15.0, "element": "Arcane",
		"model": "humanoid:mage", "scale": 0.99, "group": Vector2i(2, 3), "weapon": "staff", "faction": "brass", "abilities": [],
		"mh_look": {"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.55, "mh_eyes": Color(0.25, 0.14, 0.06), "dress": {"gear/cloth_robe": [Color(0.3, 0.13, 0.36), 1, GOLD], "trousers": Color(0.2, 0.1, 0.24), "gear/sash": GOLD, "gear/cloth_head": Color(0.3, 0.13, 0.36), "shoes": Color(0.2, 0.12, 0.08), "beard_chin": Color(0.04, 0.03, 0.025)}},
	},
	"bound_djinn": {
		"name": "Bound Djinn", "types": ["Air", "Arcane"], "resistance": 11, "tier": "elite", "hp": 330, "attack": 13, "magic": 13, "defense": 10,
		"behavior": "normal", "speed": 6.8, "swing": 2.2, "reach": 1.5, "radius": 0.45, "dodge": 0.0,
		"model": "humanoid:djinn", "scale": 1.02, "group": Vector2i(1, 2), "djinn": true, "faction": "brass", "abilities": ["sandstorm"],
		"mh_look": {"mh": "male", "mh_skin": Color(0.85, 0.52, 0.2), "mh_eyes": Color(1.0, 0.9, 0.5), "dress": {"gear/sash": Color(0.5, 0.1, 0.4), "gear/plate_hands": GOLD, "hair_knot": Color(0.12, 0.05, 0.03), "beard_chin": Color(0.12, 0.05, 0.03)}},
	},
	"sorcerer": {
		"name": "Sorcerer", "types": ["Arcane", "Fire"], "resistance": 14, "tier": "elite", "hp": 440, "attack": 11, "magic": 17, "defense": 11,
		"behavior": "normal", "speed": 6.2, "swing": 2.2, "reach": 1.4, "radius": 0.45, "ranged": 16.0, "element": "Fire", "boss_mana": 3.0,
		"model": "humanoid:mage", "scale": 1.16, "group": Vector2i(1, 1), "weapon": "staff", "faction": "brass", "abilities": ["ring_of_fire", "summon", "terrify"],
		"summon": {"kind": "ember_spirit", "name": "Open the Lamps", "color": Color(1.0, 0.7, 0.3), "rise": false},
		"mh_look": {"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.55, "mh_eyes": Color(1.0, 0.75, 0.2), "dress": {"gear/ornate_robe": [Color(0.22, 0.06, 0.28), 0, GOLD], "gear/cloth_mantle": Color(0.4, 0.08, 0.1), "gear/plate_shoulders": GOLD, "trousers": Color(0.14, 0.06, 0.18), "gear/sash": GOLD,
			"gear/cloth_head": Color(0.22, 0.06, 0.28), "gear/cloth_hands": Color(0.22, 0.06, 0.28), "shoes": Color(0.2, 0.12, 0.08), "beard_full": Color(0.3, 0.29, 0.28)}},
	},
	# --- the Ancient Desert: the pharaoh wakes, the serpent's temple
	"grave_robber": {
		"name": "Grave Robber", "types": ["Physical"], "resistance": 7, "tier": "trash", "hp": 230, "attack": 11, "defense": 9,
		"behavior": "normal", "speed": 6.5, "swing": 1.8, "reach": 1.3, "radius": 0.38, "crit": 0.1,
		"model": "humanoid:nomad", "scale": 1.0, "group": Vector2i(2, 4), "weapon": "dagger", "faction": "robbers", "abilities": [],
		"mh_look": [
			{"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.5, "dress": {"shirt": Color(0.5, 0.42, 0.3), "trousers": Color(0.36, 0.28, 0.2), "gear/sash": Color(0.3, 0.16, 0.1), "gear/cloth_head": Color(0.24, 0.2, 0.17), "gear/leather_feet": Color(0.24, 0.15, 0.08)}},
			{"mh": "male", "mh_skin": SKIN_D, "mh_pale": 0.5, "dress": {"gear/cloth_chest": Color(0.3, 0.22, 0.15), "trousers": Color(0.55, 0.47, 0.35), "gear/belt": Color(0.2, 0.12, 0.07), "gear/leather_hands": Color(0.24, 0.15, 0.08), "gear/leather_feet": Color(0.24, 0.15, 0.08), "hair_messy": Color(0.05, 0.04, 0.03), "beard_short": Color(0.05, 0.04, 0.03)}},
		],
	},
	"tomb_soldier": {
		"name": "Tomb Soldier", "types": ["Physical", "Dark"], "resistance": 8, "tier": "trash", "hp": 250, "attack": 11, "defense": 12,
		"behavior": "normal", "speed": 5.8, "swing": 2.1, "reach": 1.6, "radius": 0.38, "dodge": 0.0,
		"model": "humanoid:skeleton", "scale": 1.02, "group": Vector2i(2, 4), "bones": true, "weapon": "spear", "shield": true, "faction": "pharaoh",
		"head_model": ["res://assets/characters/skeleton/skull_head.glb", Vector3(0, 0.02, 0.01), Vector3.ZERO, 0.27], "abilities": ["shield_wall"],
	},
	"risen_pharaoh": {
		"name": "Pharaoh", "types": ["Dark", "Holy"], "resistance": 14, "tier": "elite", "hp": 490, "attack": 15, "magic": 16, "defense": 14,
		"behavior": "normal", "speed": 5.6, "swing": 2.4, "reach": 1.6, "radius": 0.5, "dodge": 0.0,
		"model": "humanoid:mummy", "scale": 1.3, "group": Vector2i(1, 1), "faction": "pharaoh",
		"mh_look": {"mh": "male", "mh_skin": Color(0.3, 0.23, 0.16), "mh_pale": 0.95, "mh_eyes": Color(1.0, 0.7, 0.2), "mh_white": Color(0.35, 0.22, 0.1), "dress": {"trousers": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/cloth_chest": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/cloth_hands": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0],
			"gear/leather_feet": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/leather_head": [Color(0.66, 0.57, 0.41), 6, Color.BLACK, 0], "gear/belt_plate": GOLD, "gear/plate_shoulders": [GOLD, 1, Color(0.1, 0.16, 0.36)], "gear/cloth_mantle": Color(0.34, 0.06, 0.06)}},
		"head_model": ["res://assets/props/tomb/mask.glb", Vector3(0, 0.08, 0.03), Vector3.ZERO, 0.3], "head_metal": true,
		"abilities": ["summon", "ancient_curse", "sun_strike"],
		"summon": {"kind": "scarab", "name": "Plague of Scarabs", "color": Color(0.95, 0.78, 0.4), "rise": true},
	},
	"masked_priest": {
		"name": "Masked Priest", "types": ["Dark", "Nature"], "resistance": 11, "tier": "trash", "hp": 190, "attack": 6, "magic": 12, "defense": 7,
		"behavior": "normal", "speed": 5.8, "swing": 2.4, "reach": 1.2, "radius": 0.38, "ranged": 15.0, "element": "Nature",
		"model": "humanoid:priest", "scale": 1.0, "group": Vector2i(2, 3), "weapon": "staff", "faction": "serpent", "abilities": [],
		"head_model": ["res://assets/characters/warden/jackal_head.glb", Vector3(0, 0.07, 0.05), Vector3.ZERO, 0.44],
		"mh_look": {"mh": "male", "mh_skin": Color(0.5, 0.33, 0.22), "mh_pale": 0.6, "dress": {"gear/cloth_robe": [Color(0.1, 0.24, 0.14), 1, GOLD], "trousers": Color(0.7, 0.66, 0.55), "gear/sash": GOLD, "gear/cloth_mantle": Color(0.06, 0.16, 0.1), "shoes": Color(0.3, 0.2, 0.1)}},
	},
	"temple_guard": {
		"name": "Temple Guard", "types": ["Physical", "Nature"], "resistance": 9, "tier": "trash", "hp": 260, "attack": 11, "defense": 13,
		"behavior": "normal", "speed": 5.9, "swing": 2.1, "reach": 1.6, "radius": 0.4,
		"model": "humanoid:guardian", "scale": 1.05, "group": Vector2i(2, 4), "weapon": "spear", "shield": true, "faction": "serpent", "abilities": ["shield_wall"],
		"mh_look": {"mh": "male", "mh_skin": Color(0.5, 0.33, 0.22), "mh_pale": 0.6, "dress": {"trousers": Color(0.72, 0.68, 0.56), "gear/scale_chest": [Color(0.12, 0.3, 0.17), 1, GOLD], "gear/belt_plate": GOLD, "gear/leather_hands": Color(0.3, 0.2, 0.1), "gear/leather_feet": Color(0.3, 0.2, 0.1), "gear/cloth_head": Color(0.1, 0.26, 0.15)}},
	},
	"high_priest": {
		"name": "High Priest", "types": ["Dark", "Nature"], "resistance": 14, "tier": "elite", "hp": 430, "attack": 11, "magic": 16, "defense": 11,
		"behavior": "normal", "speed": 6.0, "swing": 2.3, "reach": 1.4, "radius": 0.45, "ranged": 15.0, "element": "Nature", "boss_mana": 3.0,
		"model": "humanoid:priest", "scale": 1.16, "group": Vector2i(1, 1), "weapon": "staff", "faction": "serpent", "abilities": ["ancient_curse", "summon", "toxic_cloud"],
		"summon": {"kind": "cobra", "name": "Children of the Serpent", "color": Color(0.5, 0.9, 0.4), "rise": true},
		"crown": {"metal": Color(0.9, 0.7, 0.28), "gem": Color(0.1, 0.8, 0.3), "points": 1, "r": 0.115, "h": 0.05, "spike": 0.13, "at": Vector3(0, 0.1, 0.0)},
		"mh_look": {"mh": "male", "mh_skin": Color(0.5, 0.33, 0.22), "mh_pale": 0.6, "mh_eyes": Color(0.6, 1.0, 0.3), "dress": {"gear/ornate_robe": [Color(0.86, 0.83, 0.74), 0, GOLD], "gear/scale_chest": [GOLD, 1, Color(0.1, 0.34, 0.18)], "gear/cloth_mantle": Color(0.08, 0.3, 0.16), "trousers": Color(0.76, 0.72, 0.62), "gear/sash": Color(0.08, 0.3, 0.16), "shoes": Color(0.3, 0.2, 0.1)}},
	},
	"great_serpent": {
		"name": "Great Serpent", "types": ["Nature", "Dark"], "resistance": 12, "tier": "elite", "hp": 380, "attack": 16, "magic": 12, "defense": 12,
		"behavior": "normal", "speed": 6.5, "swing": 2.3, "reach": 2.8, "radius": 1.1, "dodge": 0.0,
		"model": "creature:res://assets/creatures/cobra.glb", "fallback": "res://assets/creatures/sandsnake.glb", "scale": 2.7, "group": Vector2i(1, 1), "faction": "serpent", "abilities": ["venom_bite"],
	},
	# --- the Mediterranean: the corsair prince, the tyrant
	"corsair_archer": {
		"name": "Corsair Marksman", "types": ["Physical", "Water"], "resistance": 7, "tier": "trash", "hp": 185, "attack": 10, "defense": 8,
		"behavior": "normal", "speed": 6.3, "swing": 2.5, "reach": 1.3, "radius": 0.38, "ranged": 20.0, "spit": true, "bow": true,
		"model": "humanoid:corsair", "scale": 1.0, "group": Vector2i(2, 3), "abilities": [],
		"mh_look": {"mh": "male", "mh_skin": Color(0.72, 0.5, 0.36), "mh_pale": 0.4, "dress": {"shirt": Color(0.66, 0.6, 0.5), "gear/leather_chest": Color(0.2, 0.12, 0.07), "gear/sash": Color(0.1, 0.28, 0.4), "trousers": Color(0.14, 0.16, 0.24), "gear/leather_feet": Color(0.11, 0.08, 0.05), "gear/cloth_head": Color(0.5, 0.06, 0.05), "beard_short": Color(0.06, 0.045, 0.035)}},
	},
	"corsair_prince": {
		"name": "Corsair Prince", "types": ["Physical", "Water"], "resistance": 13, "tier": "elite", "hp": 470, "attack": 16, "defense": 13,
		"behavior": "normal", "speed": 7.0, "swing": 1.8, "reach": 1.7, "radius": 0.46, "crit": 0.15,
		"model": "humanoid:pirate", "scale": 1.14, "group": Vector2i(1, 1), "weapon": "cutlass", "abilities": ["pistol_shot", "cleave", "summon"],
		"summon": {"kind": "pirate", "name": "All Hands!", "color": Color(0.6, 0.8, 1.0), "rise": false},
		"head_model": [PIRATE_HATS + "bicorne_red.glb", Vector3.ZERO, Vector3.ZERO, 1.0],
		"mh_look": {"mh": "male", "mh_skin": Color(0.72, 0.5, 0.36), "mh_pale": 0.4, "dress": {"gear/leather_coat": [Color(0.06, 0.14, 0.3), 2, Color(0.8, 0.62, 0.25)], "gear/sash": Color(0.55, 0.05, 0.05), "gear/plate_shoulders": GOLD, "trousers": Color(0.75, 0.7, 0.6), "gear/leather_feet": Color(0.08, 0.06, 0.05), "gear/leather_hands": Color(0.08, 0.06, 0.05),
			"beard_chin": Color(0.05, 0.04, 0.03), "hair_long": Color(0.05, 0.04, 0.03)}},
	},
	"tyrant_archer": {
		"name": "Tyrant's Archer", "types": ["Physical"], "resistance": 7, "tier": "trash", "hp": 190, "attack": 10, "defense": 9,
		"behavior": "normal", "speed": 6.0, "swing": 2.5, "reach": 1.3, "radius": 0.38, "ranged": 20.0, "spit": true, "bow": true,
		"model": "humanoid:hoplite", "scale": 1.0, "group": Vector2i(2, 3), "abilities": [],
		"mh_look": {"mh": "male", "mh_skin": Color(0.74, 0.54, 0.4), "mh_pale": 0.35, "dress": {"shirt": Color(0.72, 0.66, 0.54), "gear/leather_chest": Color(0.4, 0.26, 0.13), "gear/plate_skirt": BRONZE, "trousers": Color(0.6, 0.54, 0.44), "gear/leather_hands": Color(0.2, 0.12, 0.07), "gear/leather_feet": Color(0.22, 0.13, 0.07), "hair_crop": Color(0.16, 0.1, 0.06), "beard_short": Color(0.16, 0.1, 0.06)}},
	},
	"tyrant": {
		"name": "Tyrant", "types": ["Physical", "Holy"], "resistance": 13, "tier": "elite", "hp": 480, "attack": 16, "magic": 12, "defense": 16,
		"behavior": "normal", "speed": 6.2, "swing": 2.2, "reach": 1.9, "radius": 0.5,
		"model": "humanoid:hoplite", "scale": 1.18, "group": Vector2i(1, 1), "weapon": "spear", "shield": true, "abilities": ["cleave", "shield_wall", "terrify", "summon"],
		"summon": {"kind": "living_statue", "name": "My Garden, Awake!", "color": Color(0.95, 0.93, 0.85), "rise": true},
		"mh_look": {"mh": "male", "mh_skin": Color(0.74, 0.54, 0.4), "mh_pale": 0.35, "dress": {"shirt": Color(0.3, 0.05, 0.28), "trousers": Color(0.3, 0.05, 0.28), "gear/plate_chest": [GOLD, 1, Color(0.9, 0.8, 0.5)], "gear/plate_skirt": GOLD, "gear/plate_legs": GOLD, "gear/plate_hands": GOLD, "gear/belt_plate": GOLD, "gear/cloth_mantle": Color(0.34, 0.04, 0.32),
			"gear/leather_feet": Color(0.22, 0.13, 0.07), "gear/plate_head_barbute": [GOLD, 1, Color(0.9, 0.8, 0.5)]}},
	},
	# --- the Unholy lands: the blood count, the demon king
	"blood_servant": {
		"name": "Count's Servant", "types": ["Dark", "Physical"], "resistance": 8, "tier": "trash", "hp": 235, "attack": 11, "defense": 9,
		"behavior": "normal", "speed": 6.6, "swing": 1.8, "reach": 1.3, "radius": 0.38, "crit": 0.1,
		"model": "humanoid:vampire", "scale": 1.0, "group": Vector2i(2, 3), "weapon": "dagger", "faction": "count", "abilities": ["savage_bite"],
		"mh_look": [
			{"mh": "male", "mh_skin": Color(0.74, 0.72, 0.7), "mh_eyes": Color(0.9, 0.5, 0.45), "dress": {"shirt": Color(0.6, 0.57, 0.52), "gear/leather_chest": Color(0.07, 0.06, 0.07), "trousers": Color(0.07, 0.06, 0.07), "gear/sash": Color(0.3, 0.03, 0.04), "shoes": Color(0.04, 0.035, 0.035), "hair_slick": Color(0.2, 0.19, 0.18)}},
			{"mh": "female", "mh_skin": Color(0.78, 0.75, 0.74), "mh_eyes": Color(0.9, 0.5, 0.45), "dress": {"gear/cloth_robe": Color(0.08, 0.07, 0.08), "trousers": Color(0.07, 0.06, 0.07), "gear/sash": Color(0.3, 0.03, 0.04), "shoes": Color(0.04, 0.035, 0.035), "hair_long": Color(0.05, 0.045, 0.05)}},
		],
	},
	"gargoyle": {
		"name": "Gargoyle", "types": ["Physical", "Dark"], "resistance": 10, "tier": "elite", "hp": 330, "attack": 14, "defense": 17,
		"behavior": "normal", "speed": 7.0, "swing": 2.3, "reach": 1.5, "radius": 0.45, "dodge": 0.0,
		"model": "humanoid:statue", "scale": 1.12, "build": Vector3(1.12, 0.96, 1.15), "group": Vector2i(1, 2), "faction": "count", "statue": true, "abilities": ["savage_bite"],
		"mh_look": {"mh": "goblin", "mh_skin": Color(0.3, 0.3, 0.33), "mh_pale": 1.0, "mh_eyes": Color(1.0, 0.25, 0.1), "mh_white": Color(0.25, 0.25, 0.27), "dress": {"horn_teeth": Color(0.5, 0.5, 0.52), "horn_claws": Color(0.2, 0.2, 0.22), "hide_loin": Color(0.26, 0.26, 0.28)}},
	},
	"blood_count": {
		"name": "Count", "types": ["Dark"], "resistance": 14, "tier": "elite", "hp": 470, "attack": 15, "magic": 16, "defense": 13,
		"behavior": "normal", "speed": 7.2, "swing": 1.8, "reach": 1.5, "radius": 0.46,
		"model": "humanoid:vampirelord", "scale": 1.17, "group": Vector2i(1, 1), "faction": "count", "abilities": ["blood_moon", "life_drain", "summon"],
		"summon": {"kind": "bat_swarm", "name": "Guests of the Night", "color": Color(0.8, 0.1, 0.15), "rise": false},
		"mh_look": {"mh": "male", "mh_skin": Color(0.84, 0.82, 0.84), "mh_eyes": Color(1.0, 0.2, 0.2), "dress": {"gear/leather_coat": [Color(0.3, 0.02, 0.04), 2, Color(0.7, 0.55, 0.22)], "gear/cloth_mantle": Color(0.04, 0.03, 0.04), "trousers": Color(0.04, 0.03, 0.04), "gear/sash": Color(0.7, 0.55, 0.22),
			"gear/leather_hands": Color(0.8, 0.78, 0.74), "gear/leather_feet": Color(0.04, 0.03, 0.03), "hair_slick": Color(0.6, 0.6, 0.6), "beard_chin": Color(0.6, 0.6, 0.6)}},
	},
	"demon_warrior": {
		"name": "Demon Warrior", "types": ["Fire", "Physical"], "resistance": 10, "tier": "trash", "hp": 270, "attack": 12, "defense": 13,
		"behavior": "aggressive", "speed": 6.4, "swing": 2.1, "reach": 1.5, "radius": 0.42, "dodge": 0.0,
		"model": "humanoid:efreet", "scale": 1.1, "group": Vector2i(2, 3), "weapon": "axe", "faction": "demons", "abilities": ["fire_brand"],
		"crown": {"metal": Color(0.09, 0.07, 0.07), "rough": 0.7, "gem": Color(1.0, 0.3, 0.05), "points": 2, "r": 0.115, "h": 0.012, "spike": 0.24, "tilt": 20.0, "at": Vector3(0, 0.1, 0.01)},
		"mh_look": {"mh": "male", "mh_skin": Color(0.42, 0.06, 0.04), "mh_pale": 0.95, "mh_eyes": Color(1.0, 0.7, 0.1), "mh_white": Color(1.0, 0.45, 0.1), "dress": {"trousers": BLACK_P, "gear/plate_shoulders": BLACK_P, "gear/plate_skirt": BLACK_P, "gear/plate_legs": BLACK_P, "gear/plate_hands": BLACK_P, "gear/belt_plate": Color(0.3, 0.1, 0.05), "gear/plate_feet": BLACK_P}},
	},
	"hellhound": {
		"name": "Hellhound", "types": ["Fire", "Dark"], "resistance": 8, "tier": "trash", "hp": 230, "attack": 11, "defense": 10,
		"behavior": "aggressive", "speed": 7.8, "swing": 1.9, "reach": 1.5, "radius": 0.55,
		"model": "creature:res://assets/creatures/direwolf.glb", "fallback": "res://assets/creatures/wolf.glb", "tint": Color(1.0, 0.35, 0.25), "scale": 1.15, "group": Vector2i(2, 3), "faction": "demons", "abilities": ["fire_brand", "howl"],
	},
	"fire_imp": {
		"name": "Imp", "types": ["Fire"], "resistance": 9, "tier": "trash", "hp": 170, "attack": 6, "magic": 11, "defense": 7,
		"behavior": "normal", "speed": 6.8, "swing": 2.2, "reach": 1.2, "radius": 0.4, "ranged": 15.0, "element": "Fire",
		"model": "creature:res://assets/creatures/imp_b.glb", "fallback": "res://assets/creatures/wisp.glb", "group": Vector2i(2, 3), "faction": "demons", "abilities": [],
	},
	"demon_king": {
		"name": "Demon King", "types": ["Fire", "Dark"], "resistance": 14, "tier": "elite", "hp": 510, "attack": 17, "magic": 16, "defense": 15,
		"behavior": "normal", "speed": 6.4, "swing": 2.4, "reach": 2.1, "radius": 0.6, "dodge": 0.0,
		"model": "humanoid:efreet", "scale": 1.6, "build": Vector3(1.12, 1.0, 1.1), "group": Vector2i(1, 1), "weapon": "greatsword", "faction": "demons", "abilities": ["ring_of_fire", "troll_smash", "summon", "terrify"],
		"summon": {"kind": "fire_imp", "name": "Legion", "color": Color(1.0, 0.35, 0.1), "rise": true},
		"crown": {"metal": Color(0.07, 0.05, 0.05), "rough": 0.6, "gem": Color(1.0, 0.25, 0.02), "points": 4, "r": 0.12, "h": 0.03, "spike": 0.34, "tilt": 22.0, "at": Vector3(0, 0.1, 0.01)},
		"mh_look": {"mh": "male", "mh_skin": Color(0.32, 0.03, 0.03), "mh_pale": 0.95, "mh_eyes": Color(1.0, 0.8, 0.2), "mh_white": Color(1.0, 0.5, 0.1), "dress": {"trousers": BLACK_P, "gear/plate_chest": [BLACK_P, 1, Color(0.6, 0.16, 0.05)], "gear/plate_shoulders": [BLACK_P, 1, Color(0.6, 0.16, 0.05)], "gear/plate_arms": BLACK_P, "gear/plate_skirt": [BLACK_P, 1, Color(0.6, 0.16, 0.05)],
			"gear/plate_legs": BLACK_P, "gear/plate_hands": BLACK_P, "gear/plate_feet": BLACK_P, "gear/belt_plate": Color(0.6, 0.16, 0.05), "gear/cloth_mantle": Color(0.2, 0.02, 0.02)}},
	},
	# --- the Undead lands: the siege, the bone cathedral
	"skeleton_archer": {
		"name": "Skeleton Archer", "types": ["Physical", "Dark"], "resistance": 7, "tier": "trash", "hp": 180, "attack": 10, "defense": 7,
		"behavior": "normal", "speed": 6.0, "swing": 2.6, "reach": 1.3, "radius": 0.36, "dodge": 0.0, "ranged": 20.0, "spit": true, "bow": true,
		"model": "humanoid:skeleton", "scale": 1.0, "group": Vector2i(2, 3), "bones": true, "abilities": [],
		"head_model": ["res://assets/characters/skeleton/skull_head.glb", Vector3(0, 0.02, 0.01), Vector3.ZERO, 0.27],
	},
	"dead_king": {
		"name": "Dead King", "types": ["Physical", "Dark"], "resistance": 14, "tier": "elite", "hp": 500, "attack": 17, "magic": 12, "defense": 16,
		"behavior": "normal", "speed": 6.0, "swing": 2.4, "reach": 1.9, "radius": 0.55, "dodge": 0.0,
		"model": "humanoid:deathknight", "scale": 1.3, "group": Vector2i(1, 1), "weapon": "greatsword", "abilities": ["cleave", "troll_smash", "dark_pact", "terrify"],
		"head_model": ["res://assets/characters/skeleton/king_skull.glb", Vector3(0, 0.05, 0.01), Vector3.ZERO, 0.34],
		"mh_look": {"mh": "male", "mh_skin": Color(0.74, 0.7, 0.6), "mh_eyes": Color(0.5, 1.0, 0.4), "dress": {"shirt": Color(0.05, 0.05, 0.05), "gear/plate_chest": [BLACK_P, 1, GOLD], "gear/plate_shoulders": [BLACK_P, 1, GOLD], "gear/plate_arms": BLACK_P, "gear/plate_legs": BLACK_P, "gear/plate_skirt": [BLACK_P, 1, GOLD], "gear/plate_hands": BLACK_P,
			"gear/plate_feet": BLACK_P, "gear/belt_plate": GOLD, "gear/cloth_mantle": Color(0.08, 0.14, 0.34), "gear/sash": Color(0.08, 0.14, 0.34), "trousers": Color(0.05, 0.05, 0.05)}},
	},
	"lich": {
		"name": "Lich", "types": ["Dark", "Ice"], "resistance": 15, "tier": "elite", "hp": 450, "attack": 10, "magic": 18, "defense": 11,
		"behavior": "normal", "speed": 5.8, "swing": 2.3, "reach": 1.4, "radius": 0.45, "dodge": 0.0, "ranged": 16.0, "element": "Dark", "boss_mana": 3.0, "boss_raise": 2,
		"model": "humanoid:necromancer", "scale": 1.22, "group": Vector2i(1, 1), "weapon": "staff", "abilities": ["raise_dead", "life_drain", "frost_nova", "terrify"],
		"head_model": ["res://assets/characters/skeleton/king_skull.glb", Vector3(0, 0.05, 0.01), Vector3.ZERO, 0.32],
		"mh_look": {"mh": "male", "mh_skin": Color(0.74, 0.7, 0.6), "mh_pale": 0.95, "mh_eyes": Color(0.5, 1.0, 0.4), "dress": {"gear/ornate_robe": [Color(0.1, 0.07, 0.16), 0, Color(0.6, 0.52, 0.2)], "gear/cloth_mantle": Color(0.2, 0.06, 0.26), "gear/plate_shoulders": Color(0.7, 0.65, 0.5), "trousers": Color(0.05, 0.04, 0.07), "gear/sash": Color(0.35, 0.5, 0.15), "gear/cloth_hands": Color(0.1, 0.07, 0.16), "shoes": Color(0.04, 0.035, 0.03)}},
	},
}


## How hard a fight a kind is for a hero of its level, about in levels: 0.6 a boar (alone or two, they
## don't start it), 1.2 a bear, 2.6 a wolf pack (two to four that come by themselves).
static func toughness(kind: String) -> float:
	var d := get_kind(kind)
	var g: Vector2i = d.get("group", Vector2i.ONE)
	return (g.x + g.y) * 0.5 - 1.0 + {"aggressive": 0.8, "normal": 0.4}.get(String(d.get("behavior", "")), 0.0) \
		+ float(d.get("hp", 200)) * float(d.get("attack", 10)) / 2000.0 - 1.0


static func get_kind(kind: String) -> Dictionary:
	for d in [KINDS, NORTH, DESERT, ANCIENT, WEST_EAST, UNDEAD, HALLS, BEASTS, KINGS, ARMIES, TALES]:
		if d.has(kind):
			return d[kind]
	return KINDS.wolf


const AGGRO := {"aggressive": 20.0, "normal": 12.0, "passive": 6.0, "defensive": 0.0}
