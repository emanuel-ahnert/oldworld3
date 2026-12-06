class_name Items
extends RefCounted
## Items, loot and prices (design/items.md, after Oldworld2's design/items.md). An item is a plain
## Dictionary so it saves as JSON:
##   {name, slot, kind, ilvl, rarity, stats: {damage, attack, defense, magic, resistance, hp, mana, crit},
##    count (potions only)}
## Gear changes the hero's numbers only; the look stays the class outfit for now.

const SLOTS := ["head", "chest", "legs", "hands", "feet", "main", "off", "neck", "ring"]
const SLOT_NAMES := {"head": "Head", "chest": "Chest", "legs": "Legs", "hands": "Hands", "feet": "Feet",
	"main": "Main hand", "off": "Off hand", "neck": "Neck", "ring": "Ring"}
const SLOT_MOD := {"chest": 1.0, "legs": 1.0, "main": 1.0, "head": 0.8, "hands": 0.6, "feet": 0.6,
	"off": 0.6, "neck": 0.45, "ring": 0.45}
const BAG_SIZE := 20

const RARITY := {
	"common": {"mod": 1.0, "color": Color(0.92, 0.92, 0.92), "price": 5, "bonus": 0},
	"uncommon": {"mod": 1.2, "color": Color(0.3, 0.95, 0.3), "price": 12, "bonus": 1},
	"rare": {"mod": 1.45, "color": Color(0.3, 0.55, 1.0), "price": 30, "bonus": 2},
	"epic": {"mod": 1.75, "color": Color(0.75, 0.35, 1.0), "price": 75, "bonus": 3},
}
## Rarity odds per source (common, uncommon, rare, epic), items.md section 7.
const SHOP_DAMAGE := 0.8          ## a merchant's weapons hit 20% softer than found ones of their level
const ODDS := {"trash": [80, 18, 2, 0], "elite": [55, 35, 9, 1], "champion": [0, 60, 34, 6], "shop": [100, 0, 0, 0]}

## Armor types: a class wears its own and lighter ones.
const ARMOR_RANK := {"cloth": 0, "leather": 1, "mail": 2, "plate": 3}
const CLASS_ARMOR := {"warrior": "plate", "paladin": "plate", "hunter": "mail", "shaman": "mail",
	"rogue": "leather", "druid": "leather", "mage": "cloth", "warlock": "cloth", "priest": "cloth"}
## Defense and Resistance per point of budget by armor type (cloth protects against magic).
const ARMOR_STATS := {"cloth": [0.5, 1.0], "leather": [0.8, 0.6], "mail": [0.95, 0.45], "plate": [1.15, 0.3]}
const ARMOR_NOUNS := {
	"plate": {"head": "Helm", "chest": "Breastplate", "legs": "Legplates", "hands": "Gauntlets", "feet": "Sabatons"},
	"mail": {"head": "Coif", "chest": "Hauberk", "legs": "Leggings", "hands": "Gloves", "feet": "Boots"},
	"leather": {"head": "Mask", "chest": "Jerkin", "legs": "Breeches", "hands": "Gloves", "feet": "Boots"},
	"cloth": {"head": "Hood", "chest": "Robe", "legs": "Trousers", "hands": "Handwraps", "feet": "Slippers"},
}
## What each class starts with, worn: plain common items (1 point of their stat) that are what
## the hero is seen wearing, the weapon in the hand, the casters' robe, the warrior's plate. They
## are replaced as better ones drop. [slot, kind, name, stat]
## The armor pieces are the class's outfit: without them the hero is in the plain shirt, cloth
## trousers and shoes under it (Player._show_weapons, Humanoid.set_pick).
const STARTER := {
	"warrior": [["main", "greatsword", "Worn Greatsword", "damage"], ["head", "plate", "Dented Helm", "defense"],
		["chest", "plate", "Squire's Breastplate", "defense"], ["legs", "plate", "Squire's Legplates", "defense"],
		["hands", "plate", "Squire's Gauntlets", "defense"], ["feet", "plate", "Squire's Sabatons", "defense"]],
	"mage": [["main", "staff", "Apprentice's Staff", "magic"], ["chest", "cloth", "Apprentice's Robe", "resistance"],
		["legs", "cloth", "Apprentice's Trousers", "resistance"], ["hands", "cloth", "Apprentice's Handwraps", "resistance"],
		["feet", "cloth", "Apprentice's Slippers", "resistance"]],
	"rogue": [["main", "dagger", "Rusty Dagger", "damage"], ["off", "offdagger", "Old Parrying Dagger", "attack"],
		["chest", "leather", "Worn Leather Jerkin", "defense"], ["legs", "leather", "Worn Leather Breeches", "defense"],
		["hands", "leather", "Worn Leather Gloves", "defense"], ["feet", "leather", "Soft Leather Boots", "defense"]],
	"priest": [["main", "mace", "Initiate's Mace", "magic"], ["chest", "cloth", "Initiate's Robe", "resistance"],
		["legs", "cloth", "Initiate's Trousers", "resistance"], ["hands", "cloth", "Initiate's Handwraps", "resistance"],
		["feet", "cloth", "Initiate's Sandals", "resistance"]],
	"paladin": [["main", "mace", "Squire's Mace", "damage"], ["off", "shield", "Squire's Shield", "defense"],
		["chest", "mail", "Novice's Tabard", "defense"], ["legs", "mail", "Novice's Chausses", "defense"],
		["hands", "mail", "Novice's Gloves", "defense"], ["feet", "mail", "Novice's Boots", "defense"]],
	"warlock": [["main", "staff", "Acolyte's Staff", "magic"], ["chest", "cloth", "Acolyte's Robe", "resistance"],
		["legs", "cloth", "Acolyte's Trousers", "resistance"], ["hands", "cloth", "Acolyte's Handwraps", "resistance"],
		["feet", "cloth", "Acolyte's Slippers", "resistance"]],
	"hunter": [["main", "bow", "Hunting Bow", "damage"],
		["chest", "leather", "Ranger's Jerkin", "defense"], ["legs", "leather", "Ranger's Breeches", "defense"],
		["hands", "leather", "Ranger's Gloves", "defense"], ["feet", "leather", "Ranger's Boots", "defense"]],
	"shaman": [["main", "mace", "Tribal Mace", "damage"], ["off", "shield", "Hide Shield", "defense"],
		["chest", "leather", "Hide Vest", "defense"], ["legs", "leather", "Hide Breeches", "defense"],
		["hands", "leather", "Hide Gloves", "defense"], ["feet", "leather", "Hide Boots", "defense"]],
	"druid": [["main", "staff", "Grove Staff", "magic"], ["chest", "cloth", "Grove Robe", "resistance"],
		["legs", "cloth", "Grove Trousers", "resistance"], ["hands", "cloth", "Grove Handwraps", "resistance"],
		["feet", "cloth", "Grove Sandals", "resistance"]],
}


## The class's starting items: slot -> item.
static func starter_kit(cls: String) -> Dictionary:
	var out := {}
	for e: Array in STARTER.get(cls, []):
		var st := {e[3]: 1}
		if e[0] == "main":
			st = {"damage": weapon_damage_for(1, "common", e[1])}
		elif e[1] in OFF_WEAPONS:
			st = {"damage": weapon_damage_for(1, "common", "dagger"), "attack": 1}
			if e[3] == "magic":
				st["magic"] = 1
		out[e[0]] = {"name": e[2], "slot": e[0], "kind": e[1], "ilvl": 1, "rarity": "common", "stats": st}
		if e[1] == "leather" and CLASS_LEATHER.has(cls):
			out[e[0]]["dye"] = CLASS_LEATHER[cls]          # the rogue starts in black
	return out


static func two_handed(kind: String) -> bool:
	return int(WEAPONS.get(kind, {}).get("hands", 1)) == 2


## A weapon's Damage for its item level, rarity and kind (Rules: WEAPON_BASE, TWO_HANDED).
static func weapon_damage_for(ilvl: int, rarity: String, kind: String) -> int:
	var d := Rules.weapon_ref(ilvl) * float(RARITY[rarity].mod) * (Rules.TWO_HANDED if two_handed(kind) else 1.0)
	return maxi(1, roundi(d))


## A weapon's Damage, main hand or an off-hand weapon (items from older saves have none:
## computed from it); 0 for anything else.
static func weapon_damage(item: Dictionary) -> int:
	var kind := String(item.get("kind", ""))
	if item.is_empty() or not (WEAPONS.has(kind) or kind in OFF_WEAPONS):
		return 0
	if item.get("stats", {}).has("damage"):
		return int(item.stats.damage)
	return weapon_damage_for(int(item.get("ilvl", 1)), String(item.get("rarity", "common")), "dagger" if kind in OFF_WEAPONS else kind)


## Materials by item level: 1-7, 8-15, 16+.
const MATERIALS := {
	"plate": ["Iron", "Steel", "Mithril"], "mail": ["Ringmail", "Chain", "Scale"],
	"leather": ["Hide", "Tanned", "Wyrmhide"], "cloth": ["Linen", "Wool", "Silk"],
	"weapon": ["Iron", "Steel", "Runed"], "wood": ["Ash", "Yew", "Heartwood"],
	"jewel": ["Copper", "Silver", "Gold"],
}

## Weapons: the classes that use them. Every weapon has Damage (weapon_damage_for, Rules
## WEAPON_*); caster weapons also Magic and some Mana. hands 2: two-handed (30% more damage, no
## off-hand). Off-hand kinds: shield (Defense), orb (Magic), dagger (Attack).
const WEAPONS := {
	"greatsword": {"classes": ["warrior", "paladin"], "stat": "attack", "noun": "Greatsword", "mat": "weapon", "hands": 2},
	"greataxe": {"classes": ["warrior", "shaman"], "stat": "attack", "noun": "Greataxe", "mat": "weapon", "hands": 2},
	"maul": {"classes": ["warrior", "paladin", "shaman"], "stat": "attack", "noun": "Maul", "mat": "weapon", "hands": 2},
	"sword": {"classes": ["warrior", "paladin", "rogue", "hunter"], "stat": "attack", "noun": "Sword", "mat": "weapon"},
	"axe": {"classes": ["warrior", "paladin", "hunter", "shaman"], "stat": "attack", "noun": "Axe", "mat": "weapon"},
	"mace": {"classes": ["warrior", "paladin", "priest", "shaman", "druid"], "stat": "attack", "noun": "Mace", "mat": "weapon"},
	"dagger": {"classes": ["rogue", "warrior", "hunter", "mage", "warlock", "priest", "druid"], "stat": "attack", "noun": "Dagger", "mat": "weapon"},
	"staff": {"classes": ["mage", "warlock", "priest", "druid", "shaman"], "stat": "magic", "noun": "Staff", "mat": "wood"},
	"bow": {"classes": ["hunter"], "stat": "attack", "noun": "Bow", "mat": "wood"},
}
const OFFHANDS := {
	"shield": {"classes": ["warrior", "paladin", "shaman"], "stat": "defense", "noun": "Shield", "mat": "weapon"},
	"orb": {"classes": ["mage", "warlock", "priest", "druid"], "stat": "magic", "noun": "Orb", "mat": "jewel"},
	"offdagger": {"classes": ["rogue"], "stat": "attack", "noun": "Parrying Dagger", "mat": "weapon"},
}
## Off-hand weapons (dual wield): Damage like a main-hand dagger of their level and rarity (the
## off hand's strikes), and half the usual off-hand Attack.
const OFF_WEAPONS := ["offdagger"]
## Which main-hand kinds hit with Magic: casters' weapons put their budget into Magic.
const CASTERS := ["mage", "warlock", "priest", "druid"]

## Suffixes for uncommon and better items: the bonus stats (items.md section 5).
const SUFFIXES := {
	"of the Bear": ["attack", "hp"], "of the Owl": ["magic", "mana"], "of the Fox": ["crit", "attack"],
	"of the Turtle": ["defense", "resistance"], "of the Serpent": ["magic", "crit"],
	"of the Boar": ["attack", "defense"], "of the Wolf": ["attack", "crit"], "of Vigor": ["hp", "mana"],
}
const SUFFIX_FITS := {
	"warrior": ["of the Bear", "of the Boar", "of the Turtle", "of the Wolf"],
	"paladin": ["of the Bear", "of the Boar", "of the Turtle", "of Vigor"],
	"rogue": ["of the Fox", "of the Wolf", "of the Bear"],
	"hunter": ["of the Fox", "of the Wolf", "of the Boar"],
	"mage": ["of the Owl", "of the Serpent", "of Vigor"],
	"warlock": ["of the Serpent", "of the Owl", "of Vigor"],
	"priest": ["of the Owl", "of Vigor", "of the Turtle"],
	"shaman": ["of the Serpent", "of the Boar", "of Vigor"],
	"druid": ["of the Owl", "of the Bear", "of Vigor"],
}
## How many points of a stat one point of budget buys.
const STAT_SCALE := {"attack": 1.0, "defense": 1.0, "magic": 1.0, "resistance": 1.0, "hp": 9.0, "mana": 8.0, "crit": 0.6}
const STAT_NAMES := {"damage": "Damage", "attack": "Attack", "defense": "Defense", "magic": "Magic", "resistance": "Resistance",
	"hp": "Health", "mana": "Mana", "crit": "% Crit"}

## Enchantments (design/items.md, 8): orbs from dungeon bosses' chests. Used from the bags, an
## orb enchants the main-hand weapon (for good, until another orb replaces it; item.enchant,
## at the orb's item level: item.enchant_lvl). Its hits may set the foe ablaze, strike it with
## lightning, poison it or steal its life, for fixed amounts set by that level (enchant_amount),
## so an orb from further out is stronger, like the weapons found there. {n} in the text: the
## amount.
const ENCHANTS := {
	# Melee (and bow) enchantments: on a hit.
	"flame": {"orb": "Flame Orb", "name": "Flaming", "color": Color(1.0, 0.55, 0.15),
		"text": "Melee: hits have a 50% chance to set the foe ablaze: {h} Fire damage at once, then Fire Brand, {n} Fire damage every 3 s for 9 s."},
	"lightning": {"orb": "Lightning Orb", "name": "Thundering", "color": Color(0.6, 0.85, 1.0),
		"text": "Melee: hits have a 50% chance to call down lightning ({n} Nature damage)."},
	"poison": {"orb": "Poison Orb", "name": "Venomous", "color": Color(0.45, 0.95, 0.3),
		"text": "Melee: hits have a 50% chance to add a stack of Venom ({n} Nature damage per stack every 3 s for 12 s, up to 5 stacks)."},
	"drain": {"orb": "Life Steal Orb", "name": "Vampiric", "color": Color(0.75, 0.15, 0.3),
		"text": "Melee: hits have a 50% chance to steal life: {n} Dark damage, and you are healed for as much."},
	# Caster enchantments ("cast"): on a spell cast at a target (Player._cast_enchant).
	"storm": {"orb": "Storm Orb", "name": "Stormcalling", "color": Color(0.7, 0.8, 1.0), "cast": true,
		"text": "Spells: casting a spell at a target has a 30% chance to strike it with lightning from your weapon ({n} Nature damage)."},
	"ember": {"orb": "Ember Orb", "name": "Smouldering", "color": Color(1.0, 0.45, 0.1), "cast": true,
		"text": "Spells: casting a spell at a target has a 30% chance to set it ablaze: {h} Fire damage at once, then {n} Fire damage every 3 s for 9 s."},
	"shadow": {"orb": "Shadow Orb", "name": "Shadowed", "color": Color(0.6, 0.3, 0.85), "cast": true,
		"text": "Spells: casting a spell at a target has a 30% chance to cast Vampiric Touch on it: {n} Dark damage every 3 s for 9 s, and you are healed for as much."},
	"frost": {"orb": "Frost Orb", "name": "Rimed", "color": Color(0.65, 0.9, 1.0), "cast": true,
		"text": "Spells: casting a spell at a target has a 30% chance to fire an icicle at it: {n} Ice damage, and it is slowed by 50% for 3 s."},
}
## Each enchantment's amount in reference weapon hits (Rules.weapon_ref: a common one-hander's
## Damage at the orb's level; a same-level swing with it does about three of these): Lightning
## a hit of 2; Life Steal two thirds of that (it heals as much); Flame a hit of 1 when it
## catches (flame_hit: its burn takes time to tell), then per tick (3 ticks); Venom per stack
## and tick (4 ticks, up to 5 stacks; doubled to 0.4, it builds up slowly).
const ENCHANT_SCALE := {"lightning": 2.0, "drain": 1.33, "flame": 0.75, "flame_hit": 1.0, "poison": 0.4,
	"storm": 2.0, "shadow": 0.7, "frost": 1.5, "ember": 0.75, "ember_hit": 1.0}    # (Ember like Flame: points, not a share of health)


static func enchant_amount(kind: String, lvl: int) -> int:
	return maxi(1, roundi(Rules.weapon_ref(lvl) * float(ENCHANT_SCALE.get(kind, 1.0))))


## The level a weapon's enchantment works at: the orb's (older saves: the weapon's).
static func enchant_level(item: Dictionary) -> int:
	return int(item.get("enchant_lvl", item.get("ilvl", 1)))


static func enchant_text(kind: String, lvl: int) -> String:
	return String(ENCHANTS[kind].text).format({"n": enchant_amount(kind, lvl), "h": enchant_amount(kind + "_hit", lvl)})


const ORB_CHANCE := 0.3          ## of a dungeon boss's chest


static func orb(kind: String, ilvl: int) -> Dictionary:
	return {"name": String(ENCHANTS[kind].orb), "slot": "orb", "kind": kind, "ilvl": ilvl, "rarity": "epic", "stats": {}}


const POTION := {"name": "Healing Potion", "slot": "potion", "kind": "potion", "ilvl": 1, "rarity": "common", "stats": {}, "count": 1}
const POTION_HEAL := 0.35      ## of max HP
const POTION_DROP := 0.3          ## potions drop (kills, chests) at 30% of the first rates: 9% elite, 3.6% trash, 15% chests
const POTION_CD := 60.0


## Stat budget (items.md section 2), scaled so a full set adds about a third to the base stats.
static func budget(ilvl: int, slot: String, rarity: String) -> float:
	return (1.0 + 0.1 * (ilvl - 1)) * 1.25 * float(SLOT_MOD.get(slot, 0.5)) * float(RARITY[rarity].mod)


static func required_level(item: Dictionary) -> int:
	return maxi(1, int(item.get("ilvl", 1)) - 2)


static func roll_rarity(source: String, rng: RandomNumberGenerator) -> String:
	var odds: Array = ODDS.get(source, ODDS.trash)
	var r := rng.randi_range(1, 100)
	var names := ["common", "uncommon", "rare", "epic"]
	for i in 4:
		r -= int(odds[i])
		if r <= 0:
			return names[i]
	return "common"


## A random piece of gear. cls: the class it should fit (null-string: any class).
static func generate(ilvl: int, rarity: String, cls: String, rng: RandomNumberGenerator) -> Dictionary:
	var slot: String = SLOTS[rng.randi() % SLOTS.size()]
	return make(slot, ilvl, rarity, cls, rng)


## Class headgear (after the title paintings): head items of the class's own armor type that only
## drop for that class and only it can wear (CLASS_HEAD_CHANCE of its head drops). The look is
## Player.CLASS_HEAD_LOOKS (gear/<class>_head.glb and its second piece).
const CLASS_HEADS := {
	"warrior": "Visored Helm", "paladin": "Crested Helm", "mage": "Pointed Hat", "priest": "Cowl",
	"warlock": "Horned Hood", "rogue": "Shadow Cowl", "hunter": "Ranger's Hood", "shaman": "Spirit Band",
	"druid": "Grove Cowl",
}
const CLASS_HEAD_CHANCE := 0.35
const CLASS_HEAD_TIERS := ["", "Fine ", "Exalted "]


## Cloth headwear: mostly jelly bag caps (the rest hoods), each in its own colors: [cloth, hem]
## as hex. At a merchant in the buyer's class colors, found ones in any of DROP_CLOTH.
const CLASS_CLOTH := {
	"mage": ["#21294f", "#a89970"], "priest": ["#c7c2b3", "#a88c4d"], "warlock": ["#470908", "#120c0c"],
	"druid": ["#384529", "#66523a"], "rogue": ["#211f1f", "#4d4033"], "hunter": ["#334520", "#664d2e"],
	"warrior": ["#5c1a14", "#3d2e1f"], "paladin": ["#c7c2b3", "#2e3d73"], "shaman": ["#1f3d4d", "#664d2e"],
}
const DROP_CLOTH := [["#7a1f17", "#3d2b1c"], ["#23386e", "#a89970"], ["#2f5222", "#5c4a30"], ["#a3842a", "#5c4021"],
	["#4f2a63", "#2a1a33"], ["#5c4330", "#33261b"], ["#6b6b66", "#33312e"], ["#1c1b1b", "#57452f"],
	["#1f5552", "#c7b58a"], ["#5e1f33", "#a89970"]]


## Leather dyes (item.dye on leather chest, legs, hands and feet; the head has its two colours):
## found ones any, a merchant's and the starting gear in the class's own (CLASS_LEATHER), black
## for the rogue. Leather without a dye (older items) shows in its wearer's class dye.
const LEATHER_DYES := {
	"brown": Color(0.36, 0.22, 0.12), "black": Color(0.075, 0.068, 0.062), "tan": Color(0.56, 0.4, 0.24),
	"oxblood": Color(0.24, 0.065, 0.055), "forest": Color(0.19, 0.24, 0.13), "slate": Color(0.25, 0.25, 0.24),
	"midnight": Color(0.07, 0.09, 0.17),
}
const CLASS_LEATHER := {"rogue": "black", "hunter": "forest", "shaman": "brown", "druid": "brown"}
const LEATHER_SLOTS := ["chest", "legs", "hands", "feet"]


## A leather item's colour on its wearer (class `cls`): its dye, else the class's.
static func leather_color(item: Dictionary, cls: String) -> Color:
	var dye := String(item.get("dye", CLASS_LEATHER.get(cls, "brown")))
	return LEATHER_DYES.get(dye, LEATHER_DYES.brown)


## A dye for a new leather item: the class's at a merchant; found, any (the rogue: black more
## often, his own colour).
static func roll_dye(cls: String, shop: bool, rng: RandomNumberGenerator) -> String:
	if shop and CLASS_LEATHER.has(cls):
		return String(CLASS_LEATHER[cls])
	if cls == "rogue" and rng.randf() < 0.35:
		return "black"
	var keys := LEATHER_DYES.keys()
	return String(keys[rng.randi() % keys.size()])


## A cloth head item's look: "jellycap" or "hood" ("" for anything else; old items by name).
static func cloth_style(item: Dictionary) -> String:
	if item.is_empty() or item.get("slot", "") != "head" or item.get("kind", "") != "cloth":
		return ""
	if item.has("style"):
		return String(item.style)
	return "hood" if hash(String(item.get("name", ""))) % 4 == 0 else "jellycap"


## A cloth or leather head item's colors as [Color, Color]; [] when it has none (cloth takes the
## robe's, leather is plain brown).
static func cloth_colors(item: Dictionary) -> Array:
	if item.is_empty() or item.get("slot", "") != "head" or not item.has("color"):
		return []
	return [Color.html(String(item.color[0])), Color.html(String(item.color[1]))]


static func make(slot: String, ilvl: int, rarity: String, cls: String, rng: RandomNumberGenerator, shop := false, want_kind := "") -> Dictionary:
	var b := budget(ilvl, slot, rarity)
	var tier := 0 if ilvl < 8 else (1 if ilvl < 16 else 2)
	var stats := {}
	var kind := ""
	var name := ""
	var bonus_share := 0.0 if rarity == "common" else 0.45
	var main_b := b * (1.0 - bonus_share)
	match slot:
		"main":
			var kinds := WEAPONS.keys().filter(func(k): return cls in WEAPONS[k].classes)
			if cls == "" or kinds.is_empty():
				kinds = WEAPONS.keys()
			kind = kinds[rng.randi() % kinds.size()]
			if WEAPONS.has(want_kind):
				kind = want_kind                      # (a gamble: the base it was offered as)
			var w: Dictionary = WEAPONS[kind]
			# Weapons are worth more than armor: they carry most of the damage.
			var stat: String = "magic" if (cls in CASTERS and kind in ["staff", "dagger", "mace"]) else String(w.stat)
			# Damage on every weapon; caster weapons also their spell stat (the whole budget, the
			# suffix on top: a better rarity never lowers it). Physical weapons carry no Attack:
			# their Damage is what makes them hit harder.
			stats["damage"] = weapon_damage_for(ilvl, rarity, kind)
			if shop:
				stats["damage"] = maxi(1, roundi(float(stats.damage) * SHOP_DAMAGE))
			if stat == "magic":
				_add(stats, "magic", b * 2.2)
				_add(stats, "mana", b * 0.6)
			name = "%s %s" % [MATERIALS[w.mat][tier], w.noun]
		"off":
			var kinds := OFFHANDS.keys().filter(func(k): return cls in OFFHANDS[k].classes)
			if cls == "" or kinds.is_empty():
				kinds = OFFHANDS.keys()
			kind = kinds[rng.randi() % kinds.size()]
			if OFFHANDS.has(want_kind):
				kind = want_kind
			var o: Dictionary = OFFHANDS[kind]
			if kind in OFF_WEAPONS:
				stats["damage"] = weapon_damage_for(ilvl, rarity, "dagger")
				if shop:
					stats["damage"] = maxi(1, roundi(float(stats.damage) * SHOP_DAMAGE))
				_add(stats, o.stat, b * 0.75)
			else:
				_add(stats, o.stat, b * 1.5)
			name = "%s %s" % [MATERIALS[o.mat][tier], o.noun]
		"neck", "ring":
			kind = "jewel"
			_add(stats, ["hp", "attack", "magic", "resistance"][rng.randi() % 4], main_b)
			name = "%s %s" % [MATERIALS.jewel[tier], "Pendant" if slot == "neck" else "Ring"]
		_:
			var armor: String = CLASS_ARMOR.get(cls, "") if cls != "" else ""
			if armor == "" or rng.randf() < 0.2:
				armor = ARMOR_RANK.keys()[rng.randi() % 4]
			if ARMOR_RANK.has(want_kind):
				armor = want_kind
			kind = armor
			_add(stats, "defense", main_b * ARMOR_STATS[armor][0])
			_add(stats, "resistance", main_b * ARMOR_STATS[armor][1])
			name = "%s %s" % [MATERIALS[armor][tier], ARMOR_NOUNS[armor][slot]]
	if rarity != "common":
		var fits: Array = SUFFIX_FITS.get(cls, SUFFIXES.keys())
		var suffix: String = fits[rng.randi() % fits.size()] if rng.randf() < 0.75 else SUFFIXES.keys()[rng.randi() % SUFFIXES.size()]
		var pair: Array = SUFFIXES[suffix]
		var n := mini(int(RARITY[rarity].bonus), 2)
		for i in n:
			_add(stats, pair[i], b * bonus_share / n)
		if rarity == "epic":
			_add(stats, "crit", b * 0.3)
		name += " " + suffix
	var item := {"name": name, "slot": slot, "kind": kind, "ilvl": ilvl, "rarity": rarity, "stats": stats}
	if slot == "head" and cls != "" and not shop and kind == CLASS_ARMOR.get(cls, "") and CLASS_HEADS.has(cls) \
			and rng.randf() < CLASS_HEAD_CHANCE:
		# The class's own headgear (found only: never at a merchant).
		item["class"] = cls
		var suffix_part := String(name).substr(String(name).find(" of ")) if " of " in name else ""
		item.name = CLASS_HEAD_TIERS[tier] + String(CLASS_HEADS[cls]) + suffix_part
		return item
	if slot == "head" and kind == "cloth":
		item["style"] = "jellycap" if rng.randf() < 0.75 else "hood"
		if item.style == "jellycap":
			item.name = String(item.name).replace("Hood", "Cap")
	if kind == "leather" and slot in LEATHER_SLOTS:
		item["dye"] = roll_dye(cls, shop, rng)
	if slot == "head" and (kind == "cloth" or kind == "leather"):
		# Dyed: in the buyer's class colors at a merchant, any colors when found.
		item["color"] = CLASS_CLOTH[cls] if shop and CLASS_CLOTH.has(cls) else DROP_CLOTH[rng.randi() % DROP_CLOTH.size()]
	return item


static func _add(stats: Dictionary, stat: String, points: float) -> void:
	var v := points * float(STAT_SCALE[stat])
	stats[stat] = int(stats.get(stat, 0)) + maxi(1, roundi(v))


## Can this class use the item? Returns "" or the reason.
static func problem(item: Dictionary, cls: String, level: int) -> String:
	if item.slot == "potion" or item.slot == "orb":
		return ""
	if level < required_level(item):
		return "Requires level %d" % required_level(item)
	var kind: String = item.kind
	if item.has("class") and String(item["class"]) != cls:
		return "%s only" % String(item["class"]).capitalize()
	if ARMOR_RANK.has(kind) and int(ARMOR_RANK[kind]) > int(ARMOR_RANK[CLASS_ARMOR[cls]]):
		return "%s can't wear %s" % [cls.capitalize(), kind]
	if item.slot == "main" and WEAPONS.has(kind) and not (cls in WEAPONS[kind].classes):
		return "%s can't use a %s" % [cls.capitalize(), kind]
	if item.slot == "off" and OFFHANDS.has(kind) and not (cls in OFFHANDS[kind].classes):
		return "%s can't use that" % cls.capitalize()
	return ""


## The sum of all equipped items' stats.
static func totals(equipped: Dictionary) -> Dictionary:
	var t := {}
	for slot in equipped:
		var it: Dictionary = equipped[slot]
		for k in it.get("stats", {}):
			t[k] = int(t.get(k, 0)) + int(it.stats[k])
	return t


static func sell_price(item: Dictionary) -> int:
	if item.slot == "potion":
		return 2
	if item.slot == "orb":
		return int(item.ilvl) * 60
	return maxi(1, roundi(int(item.ilvl) * int(RARITY[item.rarity].price) * float(SLOT_MOD.get(item.slot, 0.5))))


## The town wizard draws a weapon's enchantment back out into its orb (an orb of the weapon's
## item level), for EXTRACT_PER_LEVEL × that level, never less than twice what the orb would
## sell for at a merchant (so extracting and selling never pays).
const EXTRACT_PER_LEVEL := 150


static func extract_cost(item: Dictionary) -> int:
	var en := String(item.get("enchant", ""))
	if en == "":
		return 0
	var lvl := enchant_level(item)
	var orb_value := sell_price(orb(en, lvl))
	return maxi(lvl * EXTRACT_PER_LEVEL, 2 * orb_value)


## Gambling (the town's gambler, Diablo 2 style): base items offered at the hero's level; bought,
## the item is made only then, its rarity rolled with GAMBLE_ODDS (common, uncommon, rare, epic),
## the same base (slot and kind). The price: GAMBLE_PRICE times what a rare item of that slot
## and level sells for, whatever comes out.
const GAMBLE_ODDS := [35, 40, 20, 5]
const GAMBLE_PRICE := 12
const GAMBLE_SLOTS := ["main", "off", "chest", "legs", "head", "hands", "feet", "neck", "ring"]


## A base item to gamble on: its plain name, slot, kind and level, nothing more known.
static func gamble_base(slot: String, ilvl: int, cls: String, rng: RandomNumberGenerator) -> Dictionary:
	if slot == "head" and CLASS_HEADS.has(cls) and CLASS_ARMOR.has(cls) and rng.randf() < 0.4:
		# The class's own headgear, by name (a Pointed Hat for a mage): gambled for itself.
		var tier := 0 if ilvl < 8 else (1 if ilvl < 16 else 2)
		return {"name": CLASS_HEAD_TIERS[tier] + String(CLASS_HEADS[cls]), "slot": slot, "kind": CLASS_ARMOR[cls], "ilvl": ilvl,
			"rarity": "common", "stats": {}, "gamble": true, "class_head": true}
	var it := make(slot, ilvl, "common", cls, rng, true)
	var base := {"name": it.name, "slot": slot, "kind": it.kind, "ilvl": ilvl, "rarity": "common", "stats": {}, "gamble": true}
	if it.has("style"):
		base["style"] = it.style            # the concrete piece: a cap, not just any cloth headgear
	return base


static func gamble_price(base: Dictionary) -> int:
	return GAMBLE_PRICE * sell_price({"slot": base.slot, "ilvl": base.ilvl, "rarity": "rare"})


## The gambled item: made now, rarity by GAMBLE_ODDS, the base's slot and kind.
static func gamble(base: Dictionary, cls: String, rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randi_range(1, 100)
	var names := ["common", "uncommon", "rare", "epic"]
	var rarity := "epic"
	for i in 4:
		r -= int(GAMBLE_ODDS[i])
		if r <= 0:
			rarity = names[i]
			break
	# Made until it is the piece offered: the class's headgear for one offered as such, never for
	# a plain one (made outside a shop, a head item becomes it a third of the time).
	var want_class := bool(base.get("class_head", false))
	var it := {}
	for k in 60:
		it = make(String(base.slot), int(base.ilvl), rarity, cls, rng, false, String(base.kind))
		if it.has("class") == want_class:
			break
	if base.has("style") and it.has("style") and it.style != base.style:
		# The piece gambled on, not another of its kind (a cap stays a cap).
		it.style = base.style
		it.name = String(it.name).replace("Hood", "Cap") if base.style == "jellycap" else String(it.name).replace("Cap", "Hood")
	return it


static func buy_price(item: Dictionary, level: int) -> int:
	if item.slot == "potion":
		return 4 + 2 * level
	return sell_price(item) * 4


static func color(item: Dictionary) -> Color:
	return RARITY.get(item.get("rarity", "common"), RARITY.common).color


## Money as WoW coins: 100 bronze = 1 silver, 100 silver = 1 gold.
static func money_text(bronze: int) -> String:
	var g := bronze / 10000
	var s := (bronze / 100) % 100
	var b := bronze % 100
	var parts := []
	if g > 0:
		parts.append("%dg" % g)
	if g > 0 or s > 0:
		parts.append("%ds" % s)
	parts.append("%db" % b)
	return " ".join(parts)


## Tooltip text: name, slot and kind, stats, level requirement, price.
static func describe(item: Dictionary, cls: String, level: int) -> String:
	var lines := [item.name]
	if item.get("gamble", false):
		lines.append("%s  (item level %d)" % [SLOT_NAMES[item.slot], int(item.ilvl)])
		lines.append("A gamble: what it is comes out only once bought.")
		lines.append("Common %d%%   Uncommon %d%%   Rare %d%%   Epic %d%%" % GAMBLE_ODDS)
		var p := problem(item, cls, level)
		if p != "":
			lines.append(p)
		return "\n".join(lines)
	if item.slot == "potion":
		lines.append("Restores %d%% health (cooldown %d s). Key G." % [roundi(POTION_HEAL * 100), roundi(POTION_CD)])
		lines.append("x%d" % int(item.get("count", 1)))
		return "\n".join(lines)
	if item.slot == "orb":
		lines.append("Enchantment  (item level %d)" % int(item.ilvl))
		lines.append("Use: enchants your main-hand weapon (replacing its enchantment).")
		lines.append(enchant_text(item.kind, int(item.ilvl)))
		lines.append("Sells for %s" % money_text(sell_price(item)))
		return "\n".join(lines)
	lines.append("%s  %s%s  (item level %d)" % [SLOT_NAMES[item.slot], String(item.kind).replace("offdagger", "dagger").capitalize(), "  (two-handed)" if two_handed(item.kind) else "", int(item.ilvl)])
	if item.has("class") and String(item["class"]) == cls:
		lines.append("%s only" % cls.capitalize())     # (another class: problem() says so)
	if not item.stats.has("damage") and (item.slot == "main" and WEAPONS.has(item.kind) or item.kind in OFF_WEAPONS):
		lines.append("%d Damage" % weapon_damage(item))
	for k in STAT_NAMES:
		if k == "damage" and item.stats.has(k):
			lines.append("%d Damage" % int(item.stats[k]))
		elif item.stats.has(k):
			lines.append("+%d %s" % [int(item.stats[k]), STAT_NAMES[k]] if k != "crit" else "+%d%s" % [int(item.stats[k]), STAT_NAMES[k]])
	if item.has("dye"):
		lines.append("Dyed %s" % {"oxblood": "oxblood red", "forest": "forest green", "slate": "slate grey", "midnight": "midnight blue"}.get(String(item.dye), String(item.dye)))
	if ENCHANTS.has(String(item.get("enchant", ""))):
		var en: Dictionary = ENCHANTS[item.enchant]
		lines.append("Enchanted: %s (level %d). %s" % [String(en.orb).trim_suffix(" Orb"), enchant_level(item), enchant_text(item.enchant, enchant_level(item))])
	var p := problem(item, cls, level)
	if p != "":
		lines.append(p)
	lines.append("Sells for %s" % money_text(sell_price(item)))
	return "\n".join(lines)


## Stat changes if `item` replaced `current` (for the tooltip): "+3 Attack, -2 Defense".
static func compare(item: Dictionary, current: Dictionary) -> String:
	var parts := []
	for k in STAT_NAMES:
		var d := int(item.get("stats", {}).get(k, 0)) - int(current.get("stats", {}).get(k, 0))
		if d != 0:
			parts.append("%+d %s" % [d, STAT_NAMES[k]] if k != "crit" else "%+d%s" % [d, STAT_NAMES[k]])
	return ", ".join(parts) if not parts.is_empty() else "no change"
