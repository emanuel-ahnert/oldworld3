class_name HeroNames
extends RefCounted
## Made-up names for a new hero, by class: the title screen's suggestion. Most are put together
## from two parts (Brannoc, Aldric), some with a byname after them (Hakon Oakshield). A shaman's
## are whole words, as many Native American names read in English: Grey Elk, Walks With Wolves,
## Runs at Dawn. Men's names only, as long as the heroes are men.

const MAX := 16                  ## letters: what the title screen lets one type

## class -> "a": first parts, "b": second parts, "by": bynames, "often": how often there is one.
const PARTS := {
	"warrior": {        # northern, hard
		"a": ["Bran", "Gar", "Hal", "Thor", "Sig", "Ulf", "Rag", "Bjorn", "Har", "Gun", "Orm", "Stein", "Hroth", "Ro", "Tor", "Ket", "Ing", "Brand", "As", "Ey"],
		"b": ["noc", "vald", "mund", "gar", "ulf", "ric", "brand", "stan", "olf", "rik", "vard", "grim", "bert", "mar", "stein", "leif"],
		"by": ["Ironarm", "Oakshield", "Redbeard", "Hardhand", "Axebreaker", "Stonefist", "Bearheart", "Longstride", "the Bold", "the Stout", "the Scarred"], "often": 0.35},
	"paladin": {        # knights of the old romances
		"a": ["Al", "Au", "God", "Ber", "Gau", "Rai", "Theo", "Per", "Lam", "Ed", "Wil", "Leo", "Ans", "Ger", "Bald", "Ro"],
		"b": ["dric", "bert", "frey", "win", "mond", "nard", "hard", "bald", "land", "mund", "helm", "ward", "fric", "ric"],
		"by": ["the Just", "the True", "the Devout", "Dawnward", "Brightoak", "Lightward", "Goldhelm", "Truehand"], "often": 0.35},
	"mage": {           # learned, half Latin and Greek
		"a": ["Al", "Cas", "Cor", "Oct", "Sev", "Vel", "Mar", "Zeph", "Hel", "Aur", "Ign", "Ort", "Pal", "Lys", "Thal", "Quin", "Bal"],
		"b": ["arion", "ius", "anor", "emon", "ander", "orin", "erius", "enor", "imus", "athar", "elius", "ion", "azar"],
		"by": ["the Wise", "the Sage", "the Grey", "Starglass", "Frostquill", "Emberhand", "Inkfinger", "Runewise"], "often": 0.3},
	"priest": {         # monks and saints, whole names
		"a": ["Anselm", "Benedict", "Clement", "Cuthbert", "Dominic", "Aidan", "Oswald", "Gregor", "Laurence", "Hilary", "Ambrose", "Silvan",
			"Augustin", "Finnian", "Colman", "Wilfrid", "Bede", "Alcuin", "Columban", "Bernard", "Godric", "Martin", "Leander", "Isidor",
			"Eligius", "Remigius", "Basil", "Cyprian", "Jerome", "Anton", "Kilian", "Lambert", "Matthias", "Norbert", "Osmund", "Paulin",
			"Severin", "Tobias", "Urban", "Valentin"],
		"b": [""],
		"by": ["the Meek", "the Kind", "the Pious", "Candle", "Almsgiver", "Psalter", "Whitecowl"], "often": 0.45},
	"rogue": {          # short street names, mostly with a nickname
		"a": ["Jack", "Finn", "Wat", "Kit", "Rafe", "Nix", "Dob", "Corwin", "Ned", "Silas", "Tam", "Jory", "Robin", "Garret", "Milo", "Perrin", "Sly", "Hob", "Dirk", "Lorcan"],
		"b": [""],
		"by": ["Quickknife", "Lightfoot", "Nightwick", "Sparrow", "Shade", "Coldpenny", "Threefinger", "Locke", "Hush", "Crow", "Cutpurse", "Marsh", "Ratcatcher", "Softstep", "Lackland", "Thorn"], "often": 0.75},
	"warlock": {        # dark and hissing
		"a": ["Mal", "Mor", "Xar", "Vor", "Zar", "Az", "Drae", "Kor", "Nec", "Bael", "Skar", "Ul", "Vex", "Ghar", "Thul", "Sar", "Nyx"],
		"b": ["akar", "gash", "ozar", "eth", "ithar", "oth", "goth", "ius", "zul", "azar", "driss", "oron", "ek", "akh", "vyr"],
		"by": ["the Pale", "the Hollow", "the Damned", "Ashmouth", "Gravesong", "Blackflame", "Soulbinder", "Duskbane"], "often": 0.3},
	"hunter": {         # woodsmen
		"a": ["Al", "Cad", "Bram", "Rowan", "Hawk", "Ash", "Fen", "Hun", "Row", "Ald", "Wulf", "Ew", "Col", "Bri", "Heath", "Lin"],
		"b": ["den", "ric", "wyn", "ley", "ton", "wood", "win", "stan", "field", "ward"],
		"by": ["Longbow", "Hartsbane", "Foxglove", "Swiftarrow", "Greenwood", "Wolfeye", "Briar", "Fletcher", "Trackfinder", "Underbough"], "often": 0.4},
	"druid": {          # Welsh and Irish
		"a": ["Bran", "Cad", "Tal", "Gwyd", "Cer", "Mael", "Fion", "Con", "Llew", "Ow", "Art", "Tier", "Dub", "Ruad", "Eog", "Cath"],
		"b": ["wyn", "ion", "an", "gan", "ach", "or", "ain", "fael", "oc", "nan", "bach", "mor"],
		"by": ["Oakroot", "Mossbeard", "Rowanstaff", "Stagheart", "Greenmantle", "Fernwalker", "Grovekin"], "often": 0.3},
}

## The shaman's: what he is like and a being or a thing of the land ("Grey Elk")...
const NATURE := ["Grey", "White", "Red", "Black", "Blue", "Yellow", "Tall", "Swift", "Quiet", "Lone", "Old", "Young", "Strong",
	"Running", "Standing", "Rising", "Singing", "Dancing", "Leaping", "Waking", "Laughing", "Painted", "Spotted", "Iron", "Two", "Many"]
const BEASTS := ["Elk", "Bear", "Wolf", "Hawk", "Eagle", "Raven", "Crow", "Owl", "Otter", "Badger", "Fox", "Bison", "Heron", "Crane", "Beaver", "Antelope", "Turtle", "Horse"]
const LAND := ["Cloud", "River", "Thunder", "Stone", "Cedar", "Smoke", "Wind", "Moon", "Star", "Feather", "Arrow", "Pine", "Mountain", "Rain"]
## ... which of the first don't go with a thing of the land (a Leaping Pine), and what more than one is called.
const BEAST_ONLY := ["Young", "Running", "Leaping", "Waking", "Spotted"]
const PLURAL := {"Wolf": "Wolves", "Elk": "Elk", "Bison": "Bison", "Antelope": "Antelope", "Fox": "Foxes", "Thunder": "Thunders", "Smoke": "Smokes"}
## ... or what he does.
const DEEDS := ["Walks With %s", "Runs With %s", "Speaks To %s", "Sings To %s", "Dreams Of %s", "Follows %s", "Calls %s"]
const DEEDS_WHOLE := ["Runs At Dawn", "Walks In Rain", "Sees Far", "Stands Alone", "Hears Thunder", "Walks At Night", "Calls The Rain", "Wakes The Fire",
	"Rides The Wind", "Sleeps In Snow", "Knows The Way", "Carries Fire", "Listens Long", "Touches Clouds", "Looks To Stars", "Holds The Storm"]
## Well-known men of history, not for a made-up hero.
const REAL := ["Red Cloud", "Black Elk", "Standing Bear", "Lone Wolf", "Black Hawk", "Spotted Elk", "Two Moons", "White Bear",
	"White Cloud", "White Eagle", "Red Hawk", "Yellow Wolf", "Yellow Bear", "Running Antelope", "Red Thunder", "Iron Cloud", "Black Fox", "Young Bear", "Two Crows",
	"Iron Hawk", "White Horse", "Many Horses", "Yellow Horse", "Red Horse", "Red Crow", "Blue Horse", "Black Bear", "Tall Bear"]


## Another name for a hero of `cls` than `not_this` (the same again looked like a dead button).
static func roll(cls: String, not_this := "") -> String:
	while true:
		var n := _shaman() if cls == "shaman" else _parts(PARTS.get(cls, PARTS.warrior))
		if n != not_this and n.length() <= MAX and not n in REAL:
			return n
	return ""


static func _parts(p: Dictionary) -> String:
	var a: String = _of(p.a)
	var b: String = _of(p.b)
	while b.begins_with(a.to_lower()):         # (no Baldbald)
		b = _of(p.b)
	if b != "" and a.right(1).to_lower() == b.left(1):
		b = b.substr(1)
	return a + b + (" " + _of(p.by) if randf() < float(p.often) else "")


static func _shaman() -> String:
	var r := randf()
	if r < 0.15:
		return _of(DEEDS_WHOLE)
	if r < 0.35:
		return _of(DEEDS) % _many(_of(BEASTS))
	var how := _of(NATURE)
	var what := _of(BEASTS if how in BEAST_ONLY or randf() < 0.6 else LAND)
	return "%s %s" % [how, _many(what) if how in ["Two", "Many"] else what]


static func _many(what: String) -> String:
	return String(PLURAL.get(what, what + "s"))


static func _of(list: Array) -> String:
	return String(list[randi() % list.size()])
