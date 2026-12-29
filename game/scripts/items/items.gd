class_name Items
extends RefCounted
## Items, loot and prices (design/items.md, after Oldworld2's design/items.md). An item is a plain
## Dictionary so it saves as JSON:
##   {name, slot, kind, ilvl, rarity, stats: {damage, attack, defense, magic, resistance, hp, mana, crit},
##    count (potions only)}
## Gear changes the hero's numbers only; the look stays the class outfit for now.

const SLOTS := ["head", "chest", "legs", "hands", "feet", "main", "off", "ranged", "neck", "ring"]
const SLOT_NAMES := {"head": "Head", "chest": "Chest", "legs": "Legs", "hands": "Hands", "feet": "Feet",
	"main": "Main hand", "off": "Off hand", "ranged": "Ranged", "neck": "Neck", "ring": "Ring"}
const SLOT_MOD := {"chest": 1.0, "legs": 1.0, "main": 1.0, "head": 0.8, "hands": 0.6, "feet": 0.6,
	"off": 0.6, "ranged": 1.0, "neck": 0.45, "ring": 0.45}
## Ranged weapons (WEAPONS kinds) go in the ranged slot, beside the melee weapons; for now only
## the hunter's bow.
const RANGED := ["bow"]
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
const CLASS_ARMOR := {"warrior": "plate", "paladin": "plate", "hunter": "mail", "shaman": "leather",
	"rogue": "leather", "druid": "leather", "mage": "cloth", "warlock": "cloth", "priest": "cloth"}
## Defense and Resistance per point of budget by armor type (Resistance alike for all since 0.65).
const ARMOR_STATS := {"cloth": [0.5, 1.0], "leather": [0.8, 1.0], "mail": [0.95, 1.0], "plate": [1.15, 1.0]}
const ARMOR_NOUNS := {
	"plate": {"head": "Helm", "chest": "Breastplate", "legs": "Legplates", "hands": "Gauntlets", "feet": "Sabatons"},
	"mail": {"head": "Coif", "chest": "Hauberk", "legs": "Leggings", "hands": "Gloves", "feet": "Boots"},
	"leather": {"head": "Mask", "chest": "Jerkin", "legs": "Breeches", "hands": "Gloves", "feet": "Boots"},
	"cloth": {"head": "Hood", "chest": "Robe", "legs": "Trousers", "hands": "Handwraps", "feet": "Slippers"},
}
## What each class starts with, worn: plain common items (1 point of their stat) that are what
## the hero is seen wearing, the weapon in the hand, the casters' robe, the warrior's plate. They
## are replaced as better ones drop. [slot, kind, name, stat, (the class's own gear, CLASS_HEADS and CLASS_GEAR: its style)]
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
	"hunter": [["main", "axe", "Woodsman's Hatchet", "damage"], ["ranged", "bow", "Hunting Bow", "damage"],
		["chest", "leather", "Ranger's Jerkin", "defense"], ["legs", "leather", "Ranger's Breeches", "defense"],
		["hands", "leather", "Ranger's Gloves", "defense"], ["feet", "leather", "Ranger's Boots", "defense"]],
	"shaman": [["main", "mace", "Stone War Club", "damage"], ["off", "shield", "Painted Shield", "defense"],
		["head", "leather", "Feather Headdress", "defense", "headdress"],
		["chest", "leather", "War Shirt", "defense", ""], ["legs", "leather", "Fringed Leggings", "defense", ""],
		["hands", "leather", "Beaded Gauntlets", "defense", ""], ["feet", "leather", "Moccasins", "defense", ""]],
	"druid": [["main", "mace", "Grove Cudgel", "magic"], ["chest", "cloth", "Grove Robe", "resistance"],
		["legs", "cloth", "Grove Trousers", "resistance"], ["hands", "cloth", "Grove Handwraps", "resistance"],
		["feet", "cloth", "Grove Sandals", "resistance"]],
}


## A starting main-hand weapon's Damage set by hand (else the common item-level-1 value).
const STARTER_DAMAGE := {"warrior": 8}


## The class's starting items: slot -> item.
static func starter_kit(cls: String) -> Dictionary:
	var out := {}
	for e: Array in STARTER.get(cls, []):
		var st := {e[3]: 1}
		if e[0] == "main" or e[0] == "ranged":
			st = {"damage": weapon_damage_for(1, "common", e[1])}
			if e[0] == "main" and STARTER_DAMAGE.has(cls):
				st.damage = STARTER_DAMAGE[cls]
		elif e[1] in OFF_WEAPONS:
			st = {"damage": weapon_damage_for(1, "common", "dagger"), "attack": 1}
			if e[3] == "magic":
				st["magic"] = 1
		out[e[0]] = {"name": e[2], "slot": e[0], "kind": e[1], "ilvl": 1, "rarity": "common", "stats": st}
		if e.size() > 4:
			out[e[0]]["class"] = cls                     # the class's own gear from the start
			if e[4] != "":
				out[e[0]]["style"] = e[4]
		elif e[1] == "leather" and CLASS_LEATHER.has(cls):
			out[e[0]]["dye"] = CLASS_LEATHER[cls]          # the rogue starts in black
	return out


## A main-hand weapon in the off hand (an older save's shaman) made over into the off-hand
## weapon of its type: same level, Damage and enchantment. {} for anything without one.
static func as_offhand(item: Dictionary) -> Dictionary:
	for k: String in OFF_WEAPONS:
		if OFFHANDS[k].like == String(item.get("kind", "")):
			var out := make("off", int(item.ilvl), String(item.rarity), "", RandomNumberGenerator.new(), false, k)
			var stats: Dictionary = item.stats.duplicate()
			if not stats.has("attack") and out.stats.has("attack"):
				stats["attack"] = out.stats.attack
			out = item.duplicate(true)
			out.merge({"slot": "off", "kind": k, "stats": stats, "name": String(item.name).replace(WEAPONS[item.kind].noun, OFFHANDS[k].noun)}, true)
			return out
	return {}


static func two_handed(kind: String) -> bool:
	return int(WEAPONS.get(kind, {}).get("hands", 1)) == 2


## A staff from before it took both hands (saves up to version 3): the off hand's share added, as
## make() gives it now. The starting staffs carry nothing but their Damage: that only.
static func grow_staff(item: Dictionary) -> void:
	var st: Dictionary = item.get("stats", {})
	var ilvl := int(item.get("ilvl", 1))
	var rarity := String(item.get("rarity", "common"))
	var b := budget(ilvl, "main", rarity)
	var orb_b := budget(ilvl, "off", rarity)
	if st.has("damage"):
		st["damage"] = maxi(1, roundi(float(st.damage) * Rules.TWO_HANDED))
	if not st.has("magic"):
		return
	var own := {"magic": roundi(b * 2.2), "mana": roundi(b * 0.6 * float(STAT_SCALE.mana))}
	for k: String in st:
		if k != "damage":
			var extra := maxf(float(st[k]) - float(own.get(k, 0)), 0.0)         # (the suffix's part)
			st[k] = int(st[k]) + roundi(extra * orb_b / b)
	st["magic"] = int(st.magic) + roundi(orb_b * 1.5)


## A weapon's Damage for its item level, rarity and kind (Rules: WEAPON_BASE, TWO_HANDED).
static func weapon_damage_for(ilvl: int, rarity: String, kind: String) -> int:
	var d := Rules.weapon_ref(ilvl) * float(RARITY[rarity].mod) * (Rules.TWO_HANDED if two_handed(kind) else 1.0) * (Rules.RANGED_DAMAGE if kind in RANGED else Rules.MELEE_DAMAGE)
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
## off-hand); a staff has the stats of a one-handed caster weapon and an orb together.
## Off-hand kinds: shield (Defense), orb (Magic), the off-hand weapons (Attack).
const WEAPONS := {
	"greatsword": {"classes": ["warrior", "paladin", "hunter"], "stat": "attack", "noun": "Greatsword", "mat": "weapon", "hands": 2},
	"greataxe": {"classes": ["warrior"], "stat": "attack", "noun": "Greataxe", "mat": "weapon", "hands": 2},
	"maul": {"classes": ["warrior", "paladin"], "stat": "attack", "noun": "Maul", "mat": "weapon", "hands": 2},
	"sword": {"classes": ["warrior", "paladin", "rogue", "hunter"], "stat": "attack", "noun": "Sword", "mat": "weapon"},
	"axe": {"classes": ["warrior", "hunter", "shaman"], "stat": "attack", "noun": "Axe", "mat": "weapon"},
	"mace": {"classes": ["warrior", "paladin", "priest", "shaman", "druid"], "stat": "attack", "noun": "Mace", "mat": "weapon"},
	"dagger": {"classes": ["rogue", "warrior", "hunter", "mage", "warlock", "priest", "druid"], "stat": "attack", "noun": "Dagger", "mat": "weapon"},
	"staff": {"classes": ["mage", "warlock", "priest"], "stat": "magic", "noun": "Staff", "mat": "wood", "hands": 2},
	"bow": {"classes": ["hunter"], "stat": "attack", "noun": "Bow", "mat": "wood"},
}
const OFFHANDS := {
	"shield": {"classes": ["warrior", "paladin", "shaman"], "stat": "defense", "noun": "Shield", "mat": "weapon"},
	"orb": {"classes": ["mage", "warlock", "priest", "druid"], "stat": "magic", "noun": "Orb", "mat": "jewel"},
	"offdagger": {"classes": ["rogue", "warrior", "hunter"], "stat": "attack", "noun": "Parrying Dagger", "mat": "weapon", "like": "dagger"},
	"offsword": {"classes": ["rogue", "warrior", "hunter"], "stat": "attack", "noun": "Short Sword", "mat": "weapon", "like": "sword"},
	"offaxe": {"classes": ["warrior", "hunter", "shaman"], "stat": "attack", "noun": "Hand Axe", "mat": "weapon", "like": "axe"},
	"offmace": {"classes": ["warrior", "shaman"], "stat": "attack", "noun": "Cudgel", "mat": "weapon", "like": "mace"},
}
## Off-hand weapons (dual wield), one for each one-handed type ("like" in OFFHANDS); they go in
## the off hand only, main-hand weapons in the main hand only. Damage like a main-hand dagger of their level and rarity (the
## off hand's strikes), and half the usual off-hand Attack.
const OFF_WEAPONS := ["offdagger", "offsword", "offaxe", "offmace"]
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
		"text": "Melee: hits have a 20% chance to set the foe ablaze: {h} Fire damage at once, then Fire Brand, {n} Fire damage every 3 s for 9 s."},
	"lightning": {"orb": "Lightning Orb", "name": "Thundering", "color": Color(0.6, 0.85, 1.0),
		"text": "Melee: hits have a 20% chance to call down lightning ({n} Nature damage)."},
	"poison": {"orb": "Poison Orb", "name": "Venomous", "color": Color(0.45, 0.95, 0.3),
		"text": "Melee: hits have a 20% chance to add a stack of Venom ({n} Nature damage per stack every 3 s for 12 s, up to 5 stacks)."},
	"drain": {"orb": "Life Steal Orb", "name": "Vampiric", "color": Color(0.75, 0.15, 0.3),
		"text": "Melee: hits have a 20% chance to steal life: {n} Dark damage, and you are healed for as much."},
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
## and tick (4 ticks, up to 5 stacks; doubled to 0.4, it builds up slowly). All doubled in 0.32
## (procs hardly showed).
const ENCHANT_SCALE := {"lightning": 4.0, "drain": 2.66, "flame": 1.5, "flame_hit": 2.0, "poison": 0.8,
	"storm": 4.0, "shadow": 1.4, "frost": 3.0, "ember": 1.5, "ember_hit": 2.0}    # (Ember like Flame: points, not a share of health)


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
## The golden figure (GoldenFigure, a camp's find): a quest item, kept until the zone's merchant
## takes it back (Player.hand_in_figure); never equipped, sold or thrown away.
const QUEST_COLOR := Color(1.0, 0.8, 0.3)


## The golden lamp (GoldenLamp, its djinn's): a quest item, sold to a merchant for a high price
## (Player.sell_lamp); never equipped or thrown away.
static func golden_lamp(ilvl: int) -> Dictionary:
	return {"name": "Golden Lamp", "slot": "quest", "kind": "golden_lamp", "ilvl": ilvl, "rarity": "epic", "stats": {}}


static func golden_figure(ilvl: int, zone_key: String) -> Dictionary:
	return {"name": "Golden Figure", "slot": "quest", "kind": "golden_figure", "ilvl": ilvl, "rarity": "epic", "stats": {}, "zone": zone_key}


const POTION_HEAL := 0.35      ## of max HP
const POTION_DROP := 0.3          ## potions drop (kills, chests) at 30% of the first rates: 9% elite, 3.6% trash, 15% chests
const POTION_CD := 60.0


## Stat budget (items.md section 2), scaled so a full set adds about a third to the base stats.
static func budget(ilvl: int, slot: String, rarity: String) -> float:
	return (1.0 + 0.1 * (ilvl - 1)) * 1.25 * float(SLOT_MOD.get(slot, 0.5)) * float(RARITY[rarity].mod)


## The level a hero needs for an item: LEVELS_AHEAD under its item level, or its enchantment's where
## that is higher (so nobody can be sent things far too strong for him: Mail).
const LEVELS_AHEAD := 5


static func required_level(item: Dictionary) -> int:
	var lvl := int(item.get("ilvl", 1))
	if String(item.get("enchant", "")) != "":
		lvl = maxi(lvl, enchant_level(item))
	return maxi(1, lvl - LEVELS_AHEAD)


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
	var slots := SLOTS.filter(func(sl): return cls == "" or class_has_slot(cls, sl))
	var slot: String = slots[rng.randi() % slots.size()]
	return make(slot, ilvl, rarity, cls, rng)


## Class headgear (after the title paintings): head items of the class's own armor type that only
## drop for that class and only it can wear (CLASS_HEAD_CHANCE of its head drops). The look is
## Player.CLASS_HEAD_LOOKS (gear/<class>_head.glb and its second piece).
const CLASS_HEADS := {
	"warrior": "Visored Helm", "paladin": "Crested Helm", "mage": "Pointed Hat", "priest": "Cowl",
	"warlock": "Horned Hood", "rogue": "Shadow Cowl", "hunter": "Ranger's Hood", "shaman": "Spirit Band",
	"druid": "Antlered Wreath",
}
## A second one of the class's own (item "style" -> its name), found as often as the first.
const CLASS_HEADS_TOO := {"shaman": {"headdress": "Feather Headdress"}}
const CLASS_HEAD_CHANCE := 0.35
const CLASS_HEAD_TIERS := ["", "Fine ", "Exalted "]


## Armour of the class's own besides the headgear (slot -> name), found, gambled for and worn by
## it alone in the same way: the shaman's fringed buckskins and beadwork (Player.CLASS_GEAR_LOOKS).
const CLASS_GEAR := {"shaman": {"chest": "War Shirt", "legs": "Fringed Leggings", "hands": "Beaded Gauntlets", "feet": "Moccasins"}}


## The name of the class's own piece for a slot ("" none).
static func class_piece(cls: String, slot: String) -> String:
	return String(CLASS_HEADS.get(cls, "") if slot == "head" else CLASS_GEAR.get(cls, {}).get(slot, ""))


## One of the class's own headgear at random: its style ("" the first, CLASS_HEADS).
static func roll_class_head(cls: String, rng: RandomNumberGenerator) -> String:
	var too: Dictionary = CLASS_HEADS_TOO.get(cls, {})
	return "" if too.is_empty() or rng.randf() < 0.5 else String(too.keys()[rng.randi() % too.size()])


static func class_head_name(cls: String, style: String) -> String:
	return String(CLASS_HEADS_TOO.get(cls, {}).get(style, CLASS_HEADS.get(cls, "")))


## Makes a piece of class headgear this style of it, its name with it.
static func style_class_head(item: Dictionary, style: String) -> void:
	if item.slot != "head":
		return                         # (the other pieces of a class have one look)
	var cls := String(item["class"])
	item.name = String(item.name).replace(class_head_name(cls, String(item.get("style", ""))), class_head_name(cls, style))
	if style == "":
		item.erase("style")
	else:
		item["style"] = style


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


## The look of armour beyond its type (design: more variance): a chest's cut (CHEST_STYLES), a
## dye or a finish (item.dye: CLOTH_DYES, LEATHER_DYES, MAIL_FINISHES, PLATE_FINISHES) and a
## pattern in a second colour (item.pattern, PATTERNS; shaders/cloth.gdshaderinc). Found pieces
## come in any of them; a merchant's are plain, in the class's colours. The Tanner changes dyes.
## Without a style, a dye or a pattern (older items) a piece looks as it always did.
## [style, noun]: the first is the plain cut (ARMOR_NOUNS' noun).
const CHEST_STYLES := {
	"cloth": [["robe", "Robe"], ["mantled", "Mantled Robe"], ["sashed", "Sashed Robe"], ["embroidered", "Embroidered Robe"],
		["tunic", "Tunic"]],
	"leather": [["jerkin", "Jerkin"], ["brigandine", "Brigandine"], ["mantled", "Mantled Jerkin"]],
	"mail": [["scale", "Hauberk"], ["hauberk", "Hauberk"]],
	"plate": [["full", "Breastplate"], ["half", "Half-Plate"]],
}
## Cloth dyes: [cloth, trim (belt, sash, mantle, the pattern)].
const CLOTH_DYES := {
	"crimson": [Color(0.42, 0.07, 0.06), Color(0.66, 0.55, 0.3)], "royal blue": [Color(0.1, 0.15, 0.4), Color(0.7, 0.6, 0.35)],
	"moss": [Color(0.2, 0.28, 0.13), Color(0.42, 0.32, 0.18)], "ochre": [Color(0.58, 0.44, 0.15), Color(0.32, 0.2, 0.1)],
	"violet": [Color(0.28, 0.14, 0.36), Color(0.14, 0.08, 0.17)], "umber": [Color(0.33, 0.24, 0.16), Color(0.18, 0.13, 0.09)],
	"ash grey": [Color(0.4, 0.4, 0.38), Color(0.18, 0.17, 0.16)], "black": [Color(0.08, 0.075, 0.075), Color(0.45, 0.36, 0.22)],
	"teal": [Color(0.1, 0.3, 0.3), Color(0.74, 0.68, 0.5)], "wine": [Color(0.32, 0.08, 0.15), Color(0.62, 0.56, 0.42)],
	"ivory": [Color(0.8, 0.77, 0.68), Color(0.6, 0.48, 0.24)], "saffron": [Color(0.78, 0.5, 0.1), Color(0.42, 0.1, 0.06)],
}
## Mail finishes: [rings, scales].
const MAIL_FINISHES := {
	"iron": [Color(0.42, 0.41, 0.4), Color(0.58, 0.47, 0.3)], "bright": [Color(0.6, 0.6, 0.6), Color(0.62, 0.62, 0.6)],
	"blackened": [Color(0.16, 0.16, 0.16), Color(0.13, 0.12, 0.12)], "bronze": [Color(0.5, 0.38, 0.22), Color(0.6, 0.42, 0.2)],
	"red lacquer": [Color(0.38, 0.37, 0.36), Color(0.42, 0.08, 0.06)], "green lacquer": [Color(0.38, 0.37, 0.36), Color(0.12, 0.25, 0.14)],
}
## Plate finishes: the steel's colour.
const PLATE_FINISHES := {
	"steel": Color(0.52, 0.52, 0.51), "blackened": Color(0.16, 0.155, 0.15), "bronze": Color(0.56, 0.4, 0.2),
	"blued": Color(0.26, 0.31, 0.42), "gilded": Color(0.58, 0.46, 0.24), "russet": Color(0.36, 0.2, 0.12),
}
## Patterns by armour type (index = the shader's pattern; "" none).
const PATTERNS := {"cloth": ["", "striped", "checked", "bordered", "parti-coloured"], "leather": ["", "studded", "tooled"],
	"mail": ["", "banded"], "plate": ["", "gilt-edged", "etched"]}
const PATTERN_CHANCE := {"common": 0.1, "uncommon": 0.25, "rare": 0.45, "epic": 0.7}
const ARMOR_SLOTS := ["head", "chest", "legs", "hands", "feet"]


## The Tanner's invisible dye: the piece is worn (its stats count) but not shown, e.g. to go
## bareheaded in a helmet. Any other dye shows it again.
const INVISIBLE := "invisible"


## The dyes (or finishes) an armour type can take, by name; at the Tanner (`tanner`) the
## invisible dye too, last (found and starting pieces never come in it).
static func dyes_for(kind: String, tanner := false) -> Array:
	var out: Array = []
	match kind:
		"cloth":
			out = CLOTH_DYES.keys()
		"leather":
			out = LEATHER_DYES.keys()
		"mail":
			out = MAIL_FINISHES.keys()
		"plate":
			out = PLATE_FINISHES.keys()
	if tanner and not out.is_empty():
		out.append(INVISIBLE)
	return out


## What of `equipped` shows on the hero: all but the pieces in the invisible dye.
static func shown(equipped: Dictionary) -> Dictionary:
	var out := {}
	for slot in equipped:
		if String(equipped[slot].get("dye", "")) != INVISIBLE:
			out[slot] = equipped[slot]
	return out


## A dye's main colour (the Tanner's swatches).
static func dye_color(kind: String, dye: String) -> Color:
	if dye == INVISIBLE:
		return Color(0.85, 0.85, 0.85, 0.15)          # (a clear swatch)
	match kind:
		"cloth":
			return CLOTH_DYES[dye][0]
		"leather":
			return LEATHER_DYES[dye]
		"mail":
			return MAIL_FINISHES[dye][1] if dye.ends_with("lacquer") else MAIL_FINISHES[dye][0]
		"plate":
			return PLATE_FINISHES[dye]
	return Color.WHITE


## How a dye reads on an item ("Dyed crimson", "Blackened").
static func dye_text(kind: String, dye: String) -> String:
	if dye == INVISIBLE:
		return "Invisible (worn, not shown)"
	if kind == "mail" or kind == "plate":
		return {"iron": "Plain iron", "steel": "Bright steel", "bright": "Polished bright", "blued": "Blued steel",
			"gilded": "Gilded", "red lacquer": "Scales lacquered red", "green lacquer": "Scales lacquered green"}.get(dye, dye.capitalize())
	return "Dyed %s" % {"oxblood": "oxblood red", "forest": "forest green", "slate": "slate grey", "midnight": "midnight blue"}.get(dye, dye)


## A chest's cut (CHEST_STYLES), the plain one for older items.
static func chest_style(item: Dictionary) -> String:
	var styles: Array = CHEST_STYLES.get(String(item.get("kind", "")), [])
	if styles.is_empty():
		return ""
	return String(item.get("style", styles[0][0]))


## The chest item cut as `style`, its name's noun following it (a Robe made a Tunic).
static func restyle(item: Dictionary, style: String) -> void:
	var styles: Array = CHEST_STYLES.get(String(item.get("kind", "")), [])
	var noun := ""
	for st: Array in styles:
		if st[0] == style:
			noun = st[1]
	if noun == "":
		return
	item["style"] = style
	var nm := String(item.name)
	# Longest nouns first ("Mantled Robe" before "Robe").
	var nouns := styles.map(func(st): return String(st[1]))
	nouns.sort_custom(func(a, b): return a.length() > b.length())
	for n: String in nouns:
		if n in nm:
			item.name = nm.replace(n, noun)
			return


## The Tanner: what he can dye (armour, not the classes' own headgear), what it costs, and the
## dye put on (a cloth or leather hood's two colours follow it).
static func dyeable(item: Dictionary) -> bool:
	return String(item.get("slot", "")) in ARMOR_SLOTS and ARMOR_RANK.has(String(item.get("kind", "")))


## The classes' own gear dyes by what it is made of (a hunter's hood is cloth, though he
## wears it as mail); everything else by its armour type.
const CLASS_HEAD_DYE := {"warrior": "plate", "paladin": "plate", "mage": "cloth", "priest": "cloth", "warlock": "cloth",
	"rogue": "leather", "hunter": "cloth", "shaman": "leather", "druid": "cloth"}


static func dye_kind(item: Dictionary) -> String:
	if item.has("class"):
		return String(CLASS_HEAD_DYE.get(String(item["class"]), item.get("kind", "")))
	return String(item.get("kind", ""))


static func dye_cost(item: Dictionary) -> int:
	return maxi(25, roundi(int(item.ilvl) * 12 * float(SLOT_MOD.get(item.slot, 0.5))))


static func dye(item: Dictionary, name: String) -> void:
	item["dye"] = name
	var dk := dye_kind(item)
	if name == INVISIBLE:
		return                         # (its colours kept for when it is dyed again)
	if item.slot == "head" and not item.has("class") and (dk == "cloth" or dk == "leather"):
		var a := dye_color(dk, name)
		var b: Color = CLOTH_DYES[name][1] if dk == "cloth" else a.darkened(0.4)
		item["color"] = [a.to_html(false), b.to_html(false)]


## A cloth piece's second part, dyed on its own at the Tanner ("dye2", a cloth dye's main
## colour in place of the dye's second one): a robe's mantle or sash, handwraps' trim, a
## pattern's second colour. "" when nothing of a second colour shows.
static func second_part(item: Dictionary) -> String:
	if item.is_empty() or item.has("class") or not dyeable(item) or dye_kind(item) != "cloth":
		return ""
	match String(item.slot):
		"chest":
			match chest_style(item):
				"mantled":
					return "Mantle"
				"sashed":
					return "Sash"
				"embroidered":
					return "Embroidery"
		"hands":
			return "Trim"
		"feet":
			return ""                  # (shoes show no pattern)
	return "Pattern" if String(item.get("pattern", "")) != "" else ""


## A cloth robe's or tunic's belt, dyed on its own at the Tanner ("dye3"; till then the dye's
## second colour, darker); "" for anything without one (a sashed robe's sash is its second part).
## (Dyed with the mantle, it changed with it, unasked.)
static func belt_part(item: Dictionary) -> String:
	if item.is_empty() or item.has("class") or not dyeable(item) or dye_kind(item) != "cloth":
		return ""
	return "Belt" if String(item.slot) == "chest" and chest_style(item) != "sashed" else ""


## A piece's parts the Tanner dyes one at a time, [[key, label], ...]: its main part ("dye"), its
## second (second_part, "dye2"), a robe's belt (belt_part, "dye3"); most have just the one.
static func dye_parts(item: Dictionary) -> Array:
	var main := {"chest": "Robe", "hands": "Wraps"}.get(String(item.get("slot", "")), "Cloth") as String
	if chest_style(item) == "tunic":
		main = "Tunic"
	var parts := [["dye", main]]
	if second_part(item) != "":
		parts.append(["dye2", second_part(item)])
	if belt_part(item) != "":
		parts.append(["dye3", belt_part(item)])
	return parts


## A part's own dye's colour ("dye2" the second part, "dye3" the belt), or null (it shows as the
## main dye has it).
static func part_color(item: Dictionary, part: String) -> Variant:
	var d := String(item.get(part, ""))
	return CLOTH_DYES[d][0] if CLOTH_DYES.has(d) else null


## The item's pattern index for the shader (0: none).
static func pattern_index(item: Dictionary) -> int:
	return maxi(0, (PATTERNS.get(String(item.get("kind", "")), [""]) as Array).find(String(item.get("pattern", ""))))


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


## The crafters by the houses of a settlement (Settlement): who reforges what, and the looks a
## piece can be reforged to. Only looks of the same slot and armour type: a blacksmith makes a
## skirted legplate one with cuisses, never cloth of it, so what a class can wear stays as it was.
## The classes' own headgear and armour can be chosen by that class only, and made plain by anyone;
## a shaman's cloth is made over as the shaman's own leather as well (_from_cloth), its stats kept.
const CRAFTS := {"blacksmith": ["mail", "plate"], "leatherworker": ["leather"], "tailor": ["cloth"]}
## Plate helmets: [style, label, the MakeHuman gear piece]; older ones by their name (plate_helm).
const PLATE_HELMS := [["great", "Great Helm", "plate_head"], ["barbute", "Barbute", "plate_head_barbute"],
	["kettle", "Kettle Hat", "plate_head_kettle"], ["nasal", "Nasal Helm", "plate_head_nasal"],
	["winged", "Winged Helmet", "plate_head_winged"]]
## The first this many also stand for the helmets without a style (by their name: it stays as it was).
const PLATE_HELMS_BY_NAME := 4
const WINGED_CHANCE := 0.2             ## of the plate helmets found or sold
const CLOTH_HEADS := [["jellycap", "Cap"], ["hood", "Hood"]]
const PLATE_LEGS := [["skirted", "Skirted"], ["cuisses", "Cuisses"]]
## Labels where a cut's noun says too little (both mail cuts are Hauberks).
const LOOK_LABELS := {"scale": "Scale Hauberk", "hauberk": "Ring Hauberk", "full": "Full Plate", "robe": "Long Robe"}


## A cloth piece the leatherworker can make over as the class's own leather gear.
static func _from_cloth(item: Dictionary, cls: String) -> bool:
	return String(item.get("kind", "")) == "cloth" and not item.has("class") and CLASS_GEAR.has(cls) \
		and class_piece(cls, String(item.get("slot", ""))) != ""


## The class's own looks of `slot`: "own", or "own:<style>" for its second headgear.
static func _own_looks(slot: String, cls: String) -> Array:
	var out := [["own", class_piece(cls, slot)]]
	if slot == "head":
		for st: String in CLASS_HEADS_TOO.get(cls, {}):
			out.append(["own:" + st, String(CLASS_HEADS_TOO[cls][st])])
	return out


## The looks anyone's piece of this armour type and slot can have: [[style, label], ...].
static func _plain_looks(kind: String, slot: String) -> Array:
	match slot:
		"chest":
			return CHEST_STYLES[kind].map(func(st): return [st[0], LOOK_LABELS.get(st[0], st[1])])
		"head":
			match kind:
				"cloth":
					return CLOTH_HEADS
				"plate":
					return PLATE_HELMS.map(func(h): return [h[0], h[1]])
		"legs":
			if kind == "plate":
				return PLATE_LEGS
	return [["plain", String(ARMOR_NOUNS[kind][slot])]]


## The looks the crafter `trade` can give `item` for a hero of `cls`, [[style, label], ...]: all of its
## slot and armour type, the class's own gear for that class only ([] for nothing but the look it has).
static func looks(item: Dictionary, cls: String, trade: String) -> Array:
	if trade == "leatherworker" and _from_cloth(item, cls):
		return _own_looks(String(item.slot), cls)
	var kind := String(item.get("kind", ""))
	if not kind in CRAFTS.get(trade, []) or not dyeable(item):
		return []
	var slot := String(item.slot)
	var out := _plain_looks(kind, slot).duplicate()
	if CLASS_ARMOR.get(cls, "") == kind and class_piece(cls, slot) != "":
		out += _own_looks(slot, cls)
	return out if out.any(func(l): return l[0] != look(item, cls)) else []


## The look `item` has now for a hero of `cls` (one of looks()); "" for another class's own piece.
static func look(item: Dictionary, cls: String) -> String:
	var kind := String(item.get("kind", ""))
	var slot := String(item.get("slot", ""))
	if item.has("class"):
		if String(item["class"]) != cls:
			return ""
		return "own:" + String(item.style) if slot == "head" and item.has("style") else "own"
	match slot:
		"chest":
			return chest_style(item)
		"head":
			if kind == "cloth":
				return cloth_style(item)
			if kind == "plate":
				return String(PLATE_HELMS[plate_helm(item)][0])
		"legs":
			if kind == "plate":
				return String(item.get("style", "skirted"))
	return "plain"


## A plate helmet's index in PLATE_HELMS: its style, else (found before helmets had one) by name.
static func plate_helm(item: Dictionary) -> int:
	for i in PLATE_HELMS.size():
		if PLATE_HELMS[i][0] == String(item.get("style", "")):
			return i
	return absi(hash(String(item.get("name", "")))) % PLATE_HELMS_BY_NAME


## A plate helmet's name follows its style: a "Steel Winged Helmet of the Bear", else a "Steel Helm ...".
static func name_plate_helm(item: Dictionary) -> void:
	var nm := String(item.name).replace("Winged Helmet", "Helm")
	item.name = nm.replace("Helm", "Winged Helmet") if String(item.get("style", "")) == "winged" else nm


## A piece made the class's own ("own", "own:<style>"), or a class's own piece made a plain one of its
## armour type (one of _plain_looks); its "of the Boar" stays in the name.
static func _recut(item: Dictionary, look_id: String, cls: String) -> void:
	var tier := 0 if float(item.ilvl) < 8 else (1 if float(item.ilvl) < 16 else 2)
	var full := String(item.name)
	var suffix := full.substr(full.find(" of ")) if " of " in full else ""
	var slot := String(item.slot)
	for k: String in ["style", "pattern", "dye2", "dye3"]:       # (class gear has none)
		item.erase(k)
	if _from_cloth(item, cls) and look_id.begins_with("own") and CLASS_ARMOR[cls] == "leather":
		item.kind = "leather"
		item.erase("color")
	var kind := String(item.kind)
	if not look_id.begins_with("own"):
		item.erase("class")
		item.name = "%s %s%s" % [MATERIALS[kind][tier], ARMOR_NOUNS[kind][slot], suffix]
		if slot == "chest":
			restyle(item, look_id)
			if look_id == "brigandine":
				item["pattern"] = "studded"
		elif look_id != "plain":
			item["style"] = look_id
		if slot == "head":
			if kind == "plate":
				name_plate_helm(item)
			elif kind == "cloth" and look_id == "jellycap":
				item.name = String(item.name).replace("Hood", "Cap")
			if kind in ["cloth", "leather"] and not item.has("color"):
				item["color"] = DROP_CLOTH[absi(hash(full)) % DROP_CLOTH.size()]
	else:
		var st := look_id.get_slice(":", 1) if ":" in look_id else ""
		item["class"] = cls
		if st != "":
			item["style"] = st
		item.name = CLASS_HEAD_TIERS[tier] + (class_head_name(cls, st) if slot == "head" else class_piece(cls, slot)) + suffix
	if item.has("dye") and item.dye != INVISIBLE:
		if String(item.dye) in dyes_for(dye_kind(item), true):
			dye(item, String(item.dye))
		else:
			item.erase("dye")                  # (a colour this stuff can't take)


## Twice the Tanner's price: the piece is made over.
static func reforge_cost(item: Dictionary) -> int:
	return 2 * dye_cost(item)


## `item` made over in the look `style`; its stats, dye and pattern stay (a brigandine's rivets
## come and go with it). Its name follows the look where the name says it (a Robe made a Tunic,
## a Hood a Cap).
static func reforge(item: Dictionary, style: String, cls: String) -> void:
	if style.begins_with("own") or item.has("class"):
		_recut(item, style, cls)
		return
	match String(item.slot):
		"chest":
			var was := chest_style(item)
			restyle(item, style)
			if style == "brigandine":
				item["pattern"] = "studded"
			elif was == "brigandine" and String(item.get("pattern", "")) == "studded":
				item.erase("pattern")
		"head":
			item["style"] = style
			if String(item.kind) == "cloth":
				item.name = String(item.name).replace("Hood", "Cap") if style == "jellycap" else String(item.name).replace("Cap", "Hood")
			elif String(item.kind) == "plate":
				name_plate_helm(item)
		_:
			item["style"] = style


## A cloth or leather head item's colors as [Color, Color]; [] when it has none (cloth takes the
## robe's, leather is plain brown).
static func cloth_colors(item: Dictionary) -> Array:
	if item.is_empty() or item.get("slot", "") != "head" or not item.has("color"):
		return []
	var c2: Variant = part_color(item, "dye2")
	return [Color.html(String(item.color[0])), c2 if c2 != null else Color.html(String(item.color[1]))]


static func make(slot: String, ilvl: int, rarity: String, cls: String, rng: RandomNumberGenerator, shop := false, want_kind := "") -> Dictionary:
	var b := budget(ilvl, slot, rarity)
	var tier := 0 if ilvl < 8 else (1 if ilvl < 16 else 2)
	var stats := {}
	var kind := ""
	var name := ""
	var own := false                       # the class's own piece (class_piece)
	var bonus_share := 0.0 if rarity == "common" else 0.45
	var main_b := b * (1.0 - bonus_share)
	match slot:
		"main", "ranged":
			var kinds := WEAPONS.keys().filter(func(k): return cls in WEAPONS[k].classes and (k in RANGED) == (slot == "ranged"))
			if cls == "" or kinds.is_empty():
				kinds = WEAPONS.keys().filter(func(k): return (k in RANGED) == (slot == "ranged"))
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
			if kind == "staff":
				# Both hands: what the orb of its level and rarity would add, and its share of the suffix.
				var orb_b := budget(ilvl, "off", rarity)
				_add(stats, "magic", orb_b * 1.5)
				b += orb_b
			name = "%s %s" % [MATERIALS[w.mat][tier], w.noun]
		"off":
			var kinds := OFFHANDS.keys().filter(func(k): return cls in OFFHANDS[k].classes)
			if cls == "" or kinds.is_empty():
				kinds = OFFHANDS.keys()
			kind = kinds[rng.randi() % kinds.size()]
			if "shield" in kinds and rng.randf() < 0.5:
				kind = "shield"                # (half of them shields, however many weapons there are)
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
			# The class's own headgear or armour, some of the time it is of the class's armour type
			# (found only: never at a merchant).
			if cls != "" and not shop and armor == CLASS_ARMOR.get(cls, "") and class_piece(cls, slot) != "" \
					and rng.randf() < CLASS_HEAD_CHANCE:
				own = true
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
	if own:
		item["class"] = cls
		var suffix_part := String(name).substr(String(name).find(" of ")) if " of " in name else ""
		item.name = CLASS_HEAD_TIERS[tier] + class_piece(cls, slot) + suffix_part
		if rng.randf() < 0.5:
			var cds := dyes_for(dye_kind(item))
			item["dye"] = String(cds[rng.randi() % cds.size()])        # (half of them in another colour)
		if slot == "head":
			style_class_head(item, roll_class_head(cls, rng))
		return item
	if slot == "head" and kind == "cloth":
		item["style"] = "jellycap" if rng.randf() < 0.75 else "hood"
		if item.style == "jellycap":
			item.name = String(item.name).replace("Hood", "Cap")
	if slot == "head" and kind == "plate" and rng.randf() < WINGED_CHANCE:
		item["style"] = "winged"
		name_plate_helm(item)
	if slot == "legs" and kind == "plate":
		# Half of them without the plate skirt: cuisses up to the hips (Player.mh_dress).
		item["style"] = "cuisses" if rng.randf() < 0.5 else "skirted"
	if kind == "leather" and slot in LEATHER_SLOTS:
		item["dye"] = roll_dye(cls, shop, rng)
	if slot in ARMOR_SLOTS and ARMOR_RANK.has(kind):
		# Found pieces vary: the chest's cut, a dye or finish (two in three), a pattern (more often
		# the better the piece). A merchant's are plain.
		if slot == "chest":
			var styles: Array = CHEST_STYLES[kind]
			restyle(item, String(styles[rng.randi() % styles.size()][0]))
		if not shop:
			if (kind != "leather" or slot == "head") and rng.randf() < 0.67:
				var ds := dyes_for(kind)
				item["dye"] = String(ds[rng.randi() % ds.size()])
			if rng.randf() < float(PATTERN_CHANCE.get(rarity, 0.1)) and not (slot == "head" and kind == "mail"):      # (a coif has no scales to band)
				var ps: Array = PATTERNS[kind]
				item["pattern"] = String(ps[1 + rng.randi() % (ps.size() - 1)])
		if String(item.get("style", "")) == "brigandine":
			item["pattern"] = "studded"            # (a brigandine is riveted)
	if slot == "head" and (kind == "cloth" or kind == "leather"):
		# Dyed: in the buyer's class colors at a merchant, any colors when found.
		item["color"] = CLASS_CLOTH[cls] if shop and CLASS_CLOTH.has(cls) else DROP_CLOTH[rng.randi() % DROP_CLOTH.size()]
		if item.has("dye"):
			dye(item, String(item.dye))          # (its colours follow the dye it was found in)
	return item


static func _add(stats: Dictionary, stat: String, points: float) -> void:
	var v := points * float(STAT_SCALE[stat])
	stats[stat] = int(stats.get(stat, 0)) + maxi(1, roundi(v))


## Armour heavier than the class wears (CLASS_ARMOR).
static func too_heavy(item: Dictionary, cls: String) -> bool:
	var kind := String(item.get("kind", ""))
	return ARMOR_RANK.has(kind) and int(ARMOR_RANK[kind]) > int(ARMOR_RANK[CLASS_ARMOR[cls]])


## Can this class use the item? Returns "" or the reason.
static func problem(item: Dictionary, cls: String, level: int) -> String:
	if item.slot == "potion" or item.slot == "quest":
		return ""
	if level < required_level(item):
		return "Requires level %d (you are %d)" % [required_level(item), level]        # ("(you are": red in the tooltip, Tip.BLOCKED)
	if item.slot == "orb":
		return ""
	var kind: String = item.kind
	if item.has("class") and String(item["class"]) != cls:
		return "%s only" % String(item["class"]).capitalize()
	if too_heavy(item, cls):
		return "%s can't wear %s" % [cls.capitalize(), kind]
	if (item.slot == "main" or item.slot == "ranged") and WEAPONS.has(kind) and not (cls in WEAPONS[kind].classes):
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
const GAMBLE_SLOTS := ["main", "off", "ranged", "chest", "legs", "head", "hands", "feet", "neck", "ring"]


## Whether the class can use anything in `slot` (no ranged weapon for most yet).
static func class_has_slot(cls: String, slot: String) -> bool:
	if slot == "ranged":
		return RANGED.any(func(k): return cls in WEAPONS[k].classes)
	return true


## A base item to gamble on: its plain name, slot, kind and level, nothing more known.
static func gamble_base(slot: String, ilvl: int, cls: String, rng: RandomNumberGenerator) -> Dictionary:
	if class_piece(cls, slot) != "" and CLASS_ARMOR.has(cls) and rng.randf() < 0.4:
		# The class's own headgear or armour, by name (a Pointed Hat for a mage): gambled for itself.
		var tier := 0 if ilvl < 8 else (1 if ilvl < 16 else 2)
		var own := {"name": CLASS_HEAD_TIERS[tier] + class_piece(cls, slot), "slot": slot, "kind": CLASS_ARMOR[cls], "ilvl": ilvl,
			"rarity": "common", "stats": {}, "gamble": true, "class_head": true, "class": cls}
		if slot == "head":
			style_class_head(own, roll_class_head(cls, rng))
		own.erase("class")
		return own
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
	if want_class and it.has("class"):
		style_class_head(it, String(base.get("style", "")))      # (the one offered)
	elif base.slot == "chest" and base.has("style"):
		restyle(it, String(base.style))           # the cut gambled on
		if base.style == "brigandine":
			it["pattern"] = "studded"
	elif base.slot == "head" and base.kind == "plate":
		if base.has("style"):
			it["style"] = base.style             # (the winged one, or not)
		else:
			it.erase("style")
		name_plate_helm(it)
	elif base.has("style") and it.has("style") and it.style != base.style:
		# The piece gambled on, not another of its kind (a cap stays a cap).
		it.style = base.style
		it.name = String(it.name).replace("Hood", "Cap") if base.style == "jellycap" else String(it.name).replace("Cap", "Hood")
	return it


static func buy_price(item: Dictionary, level: int) -> int:
	if item.slot == "potion":
		return 4 + 2 * level
	return sell_price(item) * 4


static func color(item: Dictionary) -> Color:
	if item.get("slot", "") == "quest":
		return QUEST_COLOR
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


## Where an item goes, as shown: a two-handed weapon as "Two-handed" (both hands), not "Main hand".
static func slot_name(item: Dictionary) -> String:
	if item.slot == "main" and two_handed(String(item.get("kind", ""))):
		return "Two-handed"
	return String(SLOT_NAMES.get(item.slot, ""))      # (none for a potion or a quest thing: an error here cut the selling list short)


static func kind_name(item: Dictionary) -> String:
	var kind := String(item.get("kind", ""))
	return String(OFFHANDS[kind].like if kind in OFF_WEAPONS else kind).capitalize()


## Tooltip text: name, slot and kind, stats, level requirement, price.
static func describe(item: Dictionary, cls: String, level: int) -> String:
	var lines := [item.name]
	if item.get("gamble", false):
		lines.append("%s  %s  (item level %d)" % [slot_name(item), kind_name(item), int(item.ilvl)])
		lines.append("A gamble: what it is comes out only once bought.")
		lines.append("Common %d%%   Uncommon %d%%   Rare %d%%   Epic %d%%" % GAMBLE_ODDS)
		var p := problem(item, cls, level)
		if p != "":
			lines.append(p)
		return "\n".join(lines)
	if item.slot == "quest":
		lines.append("Quest item")
		if item.has("text"):
			lines.append(String(item.text))
		elif String(item.get("kind", "")) == "golden_lamp":
			lines.append("An old oil lamp of solid gold, its djinn gone. A merchant would pay a fortune for it.")
		else:
			lines.append("A little man of solid gold, lying as if asleep. Somebody must know what it is worth.")
		return "\n".join(lines)
	if item.slot == "potion":
		lines.append("Restores %d%% health (cooldown %d s). Key G." % [roundi(POTION_HEAL * 100), roundi(POTION_CD)])
		lines.append("x%d" % int(item.get("count", 1)))
		return "\n".join(lines)
	if item.slot == "orb":
		lines.append("Enchantment  (item level %d)" % int(item.ilvl))
		lines.append("Use: enchants your main-hand weapon, or a hunter's bow (replacing its enchantment).")
		lines.append(enchant_text(item.kind, int(item.ilvl)))
		if problem(item, cls, level) != "":
			lines.append(problem(item, cls, level))
		lines.append("Sells for %s" % money_text(sell_price(item)))
		return "\n".join(lines)
	lines.append("%s  %s  (item level %d)" % [slot_name(item), kind_name(item), int(item.ilvl)])
	if item.has("class") and String(item["class"]) == cls:
		lines.append("%s only" % cls.capitalize())     # (another class: problem() says so)
	if not item.stats.has("damage") and ((item.slot == "main" or item.slot == "ranged") and WEAPONS.has(item.kind) or item.kind in OFF_WEAPONS):
		lines.append("%d Damage" % weapon_damage(item))
	for k in STAT_NAMES:
		if k == "damage" and item.stats.has(k):
			lines.append("%d Damage" % int(item.stats[k]))
		elif item.stats.has(k):
			lines.append("+%d %s" % [int(item.stats[k]), STAT_NAMES[k]] if k != "crit" else "+%d%s" % [int(item.stats[k]), STAT_NAMES[k]])
	if item.has("dye"):
		lines.append(dye_text(dye_kind(item), String(item.dye)))
	for p: Array in dye_parts(item):
		if p[0] != "dye" and item.has(p[0]):
			lines.append("%s %s" % [p[1], dye_text("cloth", String(item[p[0]])).to_lower()])
	if String(item.get("pattern", "")) != "" and String(item.get("style", "")) != "brigandine":
		lines.append(String(item.pattern).capitalize())
	if ENCHANTS.has(String(item.get("enchant", ""))):
		var en: Dictionary = ENCHANTS[item.enchant]
		lines.append("Enchanted: %s (level %d). %s" % [String(en.orb).trim_suffix(" Orb"), enchant_level(item), enchant_text(item.enchant, enchant_level(item))])
	var p := problem(item, cls, level)
	if required_level(item) > 1 and not p.begins_with("Requires"):
		lines.append("Requires level %d" % required_level(item))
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
