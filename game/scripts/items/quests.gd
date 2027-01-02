class_name Quests
extends RefCounted
## Notice-board quests (design/quests.md): every inn posts hunting quests for the kinds of enemy
## of its zone (each done once only; at most PER_ZONE open at once, topped up on each visit), and
## a bounty on the zone's champion (a named elite) while it has one. Reaching the inn takes them
## on; killing the enemies (anywhere) counts; coming back to the inn of that zone hands them in
## for XP, money and an item.

const PER_ZONE := 3
const PER_STORY_ZONE := 2          ## in a zone with a story of its own (Stories), and only where a village is: towns and castles have hunters of their own
## A town's quests open at once: TOWN_LOG in all, the board's and the townsfolk's (GIVEN) together,
## GIVEN_LOG of them the townsfolk's. What the hero comes upon out in the land (the farms, a dying
## soldier, a bottle, a figure...) doesn't count.
const TOWN_LOG := 5
const GIVEN_LOG := 2
const REACH := 2.0                 ## how far over the hero's level a town's quest may be (_ease) to be offered
const GIVEN := ["hides", "ore", "caravan", "kidnap", "pirates", "worm"]
const CHAMPION_TITLES := ["Bounty: %s", "Slay %s", "Wanted: %s", "The end of %s"]
const TITLES := [
	"Thin out the %s", "Bounty: %s", "Clear out the %s", "Trouble with %s", "Hunt the %s",
]

var active: Array = []            ## {zone: "x,z", zone_name, kind, name, title, need, have, level, round}
var rounds := {}                  ## "x,z" -> number of rounds handed in
var posted := false               ## the last visit_inn posted new quests
var closed := false               ## the last visit_inn's board had nothing (the hero outgrew the zone)
var champions := {}               ## "x,z" -> the last round a champion's bounty was posted in
var finished := {}                ## "x,z" -> the kinds whose hunt was handed in there (never posted again)
## "x,z" -> the champions whose bounty was handed in there before 0.34 ([name, x, z]); read only
## to carry them over into champion_gen.
var champions_slain := {}
## "x,z" -> {slot: bounties handed in for that champion's place}: after each a new champion (a
## new name, Spawner.champion_name) stands there, with a bounty of its own.
var champion_gen := {}
## Dungeons (design/dungeons.md), per zone "x,z": the round its lair is in (its layout, the
## bosses killed in it, its chests), the round its quest was offered for, the last one handed in.
var lairs := {}                   ## "x,z" -> {round, dead: [boss indices]}
var lair_offered := {}            ## "x,z" -> round
var lairs_done := {}              ## "x,z" -> round
## The farmers' quests (Farm): "x,z" -> the farms (indices in Zone.farms) whose quest was handed
## in (each farm asks once). Its quest in `active` has "farm" (the index) and "pig" (the name);
## it is handed in to the farmer, never at the inn.
var farms_done := {}
## The books found in the dungeons' libraries (BookShelf): "x,z:dungeon:round" -> true once its
## book was taken. Its quest in `active` has "book" (the title); it goes along everywhere (no
## zone: not dropped on leaving one) and is handed in to any town's wizard, never at the inn.
var books := {}
## The golden figures (GoldenFigure: one in a camp of each zone): "x,z" -> true once picked up.
## Its quest has "figure"; it goes along everywhere (the figure is in the bags) and is handed in
## to the merchant of its zone (Player.hand_in_figure).
var figures := {}
## The golden lamps (GoldenLamp: one out in the sand of each Desert zone): "x,z" -> "freed" once
## its djinn is beaten, "taken" once the lamp is picked up. Its quest has "lamp"; it goes along
## everywhere (the lamp is in the bags) and ends with selling it to a merchant (Player.sell_lamp).
var lamps := {}
## The side quests (SideQuests, design/quests.md): "type@x,z" (or "type@x,z:n") -> their state
## there ("done" once handed in; some keep a step on the way). Their quests in `active` have
## "find" (the type); "carry": they go along everywhere (an item in the bags), "goal": [x, z]
## the world place the minimap points to, "tag": the enemies they count (Enemy.quest_tag).
var finds := {}
## The main stories (Stories, StoryWorks): "x,z" -> {id, step: how many of its quests are done, done:
## the whole story}. The open one in `active` has "find": "story" and "step"; leaving the zone drops
## that one only, the steps before it stay done.
var stories := {}
const STORY_COLOR := Color(1.0, 0.84, 0.25)
const FIND_MONEY := {"bottle": 30, "soldier": 40, "idol": 90, "wrappings": 120, "hides": 45, "ore": 70,
	"caravan": 80, "raid": 70, "kidnap": 110, "pirates": 110, "worm": 140}
const LAMP_PRICE := 300          ## bronze per quest level the merchant pays for the lamp


## The colours of the quests: their arrows, marks and enemies' dots on the minimap and their titles
## in the tracker. A champion's bounty is always cyan, a dungeon's quest always orange; every other
## open quest (the hunts too) has one of COLORS to itself. Those are clear of the two and of the
## map's other colours: the mobs' red, orange-red and yellow, the town's cream, the hero's white,
## the green of a finished quest.
const CHAMPION_COLOR := Color(0.3, 0.92, 1.0)
const LAIR_COLOR := Color(1.0, 0.62, 0.15)
const COLORS: Array[Color] = [Color(1.0, 0.4, 0.8), Color(0.8, 1.0, 0.2), Color(0.66, 0.45, 1.0), Color(1.0, 0.62, 0.6),
	Color(0.38, 0.56, 1.0), Color(0.92, 0.8, 1.0), Color(0.7, 0.68, 0.36), Color(0.82, 0.3, 0.58)]


## Whether the minimap points the way to `q` now.
static func has_way(q: Dictionary) -> bool:
	if q.has("goal"):
		return int(q.have) < int(q.need) or q.get("goal_done", false)
	return (q.has("champion") or q.has("lair")) and int(q.have) < int(q.need)


## Whether `q` is shown in its colour: still to do, or with a way to go (a finished one is green).
static func has_color(q: Dictionary) -> bool:
	return int(q.have) < int(q.need) or has_way(q)


const NOTICES := [
	"Too many %s about, and no road safe from them. %d slain, and the pay is yours. Ask at the inn.",
	"Hunters wanted! The %s grow bolder every week. Bring down %d of them and come back for your pay.",
	"To whoever can hold a weapon: rid us of the %s. We pay for %d, and not for one less."]


## Who gave quest `q` and their words: [who, text] (the tracker's mouseover). The townsfolk's are kept with it
## (SideQuests.told); a board's quest has its notice; one from an older save, as much as is known.
static func words(q: Dictionary) -> Array:
	if q.has("said"):
		return [String(q.get("by", "")), String(q.said)]
	const BOARD := "On the notice board"
	if q.has("lair"):
		return [BOARD, "Something stirs in the %s, and it must be ended where it sleeps. Slay all that rule there: %d of them, they say." % [Dungeon.title(String(q.dungeon)), int(q.need)]]
	if q.has("champion"):
		return [BOARD, "Wanted, dead: %s. Too many have gone out after this one and not come home. Go well armed, or don't go. A bounty to whoever brings proof." % q.champion]
	if is_hunt(q):
		return [BOARD, NOTICES[absi(hash([q.zone, q.kind])) % NOTICES.size()] % [String(q.plural).to_lower(), int(q.need)]]
	if String(q.get("find", "")) == "story" and World.zones:
		for z: Zone in World.zones.zones.values():
			if z.tale and key_of(z.cell) == String(q.zone) and int(q.step) < z.tale.data.steps.size():
				return [z.tale.names.giver_name, z.tale.text(String(z.tale.data.steps[int(q.step)].ask), int(q.step))]
	return ["", String(q.get("hint", q.get("done_hint", "")))]


## The colour of `q` (one of `active`). One of COLORS is kept with it from the first time asked:
## the first one no other open quest has (more quests than colours: the least used).
func color_of(q: Dictionary) -> Color:
	if q.has("champion"):
		return CHAMPION_COLOR
	if q.has("lair"):
		return LAIR_COLOR
	if String(q.get("find", "")) == "story":
		return STORY_COLOR
	if not q.has("hue"):
		var used := []
		used.resize(COLORS.size())
		used.fill(0)
		for o: Dictionary in active:
			if o.has("hue") and has_color(o) and not o.has("champion") and not o.has("lair"):
				used[int(o.hue) % COLORS.size()] += 1
		q["hue"] = used.find(used.min())
	return COLORS[int(q.hue) % COLORS.size()]


static func key_of(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


## A zone's champion as its bounty names it: "x,z|name" (the zone it stands in by its home;
## two zones of a kind can draw the same name, and both were marked and counted).
static func champion_key(e: Enemy) -> String:
	return "%s|%s" % [key_of(Vector2i(roundi(e.home.x / Terrain.SIZE), roundi(e.home.z / Terrain.SIZE))), e.champion]


## The hero reached the inn of zone z: hand in finished quests, then take on the board's quests.
## Returns the finished quests (the caller gives the rewards).
## The quests of zone `key` done and waiting to be handed in at its inn.
func finished_at(key: String) -> Array:
	return active.filter(func(q): return q.zone == key and int(q.have) >= int(q.need) and not q.has("farm") and not q.has("figure") and not q.has("lamp") and not q.has("find"))


func visit_inn(z: Zone, hero_level := 0, room := 1 << 30) -> Array:
	var key := key_of(z.cell)
	posted = false
	closed = false                     # (any zone's board offers its quests, however far the hero has outgrown it)
	sync_lairs(z)
	# At most `room` handed in (each brings an item for the bags); the others stay finished, to
	# hand in once there is room (Player.visit_inn).
	var done := finished_at(key).slice(0, maxi(0, room))
	var champion_done := false
	for q in done:
		active.erase(q)
		if q.has("champion"):
			champion_done = true
			# The next champion in its place: a new name and bounty, up again soon (Enemy.respawn_soon).
			var slot := _slot_of(z, q)
			var g: Dictionary = champion_gen.get(key, {})
			g[str(slot)] = int(g.get(str(slot), 0)) + 1
			champion_gen[key] = g
		if q.has("lair"):
			lairs_done[key] = int(q.round)
		if not q.has("champion") and not q.has("lair"):
			var f: Array = finished.get(key, [])
			if not f.has(q.kind):
				f.append(q.kind)
			finished[key] = f
	if champion_done:
		for e in sync_champion(z):
			e.respawn_soon()
	if closed:
		return done                    # finished quests handed in, nothing new for an outgrown zone
	# The board's part of the town's plan (town_plan). A round (quest level +1) per PER_ZONE hunts
	# handed in.
	if done.any(is_hunt):
		rounds[key] = maxi(int(rounds.get(key, 0)), (finished.get(key, []) as Array).size() / PER_ZONE)
	# The champion's bounty handed in: the lair's quest is to be had (a new round once the last is
	# done), also on a later visit while it is still open (leaving the zone drops it).
	if champion_done and not z.dungeons.is_empty() and z.story == "":
		if int(lairs_done.get(key, -1)) >= lair_round(key):
			lairs[key] = {"round": lair_round(key) + 1, "dead": []}
		lair_offered[key] = lair_round(key)
	var plan := town_plan(z)
	if plan.lair:
		_post_lair(z)
	if plan.champion:
		_post_champion(z, int(rounds.get(key, 0)))
	_post(z, plan.hunts)
	posted = plan.lair or plan.champion or not (plan.hunts as Array).is_empty()
	return done


## The mark over zone z's notice board: "?" a quest to hand in there, "!" one that a visit would
## bring (visit_inn's own rules), "" neither.
func board_mark(z: Zone) -> String:
	var key := key_of(z.cell)
	if not finished_at(key).is_empty():
		return "?"
	var plan := town_plan(z)
	return "!" if plan.lair or plan.champion or not (plan.hunts as Array).is_empty() else ""


## What zone z's town has for the hero now: {"given": [the townsfolk's (GIVEN)], "hunts": [kinds],
## "champion": bool, "lair": bool}. Settled beforehand, the easiest first (_ease), only as many as he
## may have at once (TOWN_LOG, GIVEN_LOG, PER_ZONE) with those already open: whatever is offered can be
## taken, and taking one leaves the others on offer. What didn't get in isn't shown at all, and
## comes up when something is handed in.
func town_plan(z: Zone) -> Dictionary:
	var key := key_of(z.cell)
	var here: Array = active.filter(func(q): return q.zone == key)
	var on: Array = []                 # [ease, group, which]
	for t: String in SideQuests.offers(z, self):
		on.append([_ease(z, t), "given", t])
	var hunts: Array = here.filter(is_hunt).map(func(q): return q.kind)
	for k: String in _hunts_left(z, hunts):
		on.append([_ease(z, k), "hunts", k])
	if not here.any(func(q): return q.has("champion")) \
			and z.enemies.any(func(e): return is_instance_valid(e) and (e as Enemy).champion != "" and (e as Enemy).champion_slot >= 0):
		on.append([_ease(z, "champion"), "champion", ""])
	if z.story == "" and not z.dungeons.is_empty() and int(lair_offered.get(key, -1)) == lair_round(key) and not lairs_done.has(key) \
			and not here.any(func(q): return q.has("lair")):
		on.append([_ease(z, "lair"), "lair", ""])
	for i in on.size():
		# The level it takes (REACH): a bounty from a little under the champion's; the townsfolk's
		# with raiders or robbers to beat (all but the pelts) from a little later.
		on[i].append(float(on[i][0]) + (-2.0 if on[i][1] == "champion" else 2.0 if on[i][1] == "given" and on[i][2] != "hides" else 0.0))
		on[i][0] = float(on[i][0]) + i * 0.0001         # (equals keep their order)
	on.sort_custom(func(a, b): return a[0] < b[0])
	var most := PER_ZONE if z.story == "" else PER_STORY_ZONE if z.terrain.sites.any(func(s): return s.friendly and s.kind == "village") else 0
	var room := {"given": GIVEN_LOG - given_quests(key), "hunts": most - hunts.size(), "champion": 1, "lair": 1}
	var all := TOWN_LOG - town_quests(key)
	var plan := {"given": [], "hunts": [], "champion": false, "lair": false}
	var level := World.player.stats.level if World.player else 1 << 20
	for o: Array in on:
		if all <= 0:
			break
		# Nothing far over the hero's head yet; but never an empty-handed hero: the easiest there is.
		if o[1] != "lair" and float(o[3]) > level + REACH and all < TOWN_LOG:
			continue
		if int(room[o[1]]) <= 0:
			continue
		room[o[1]] -= 1
		all -= 1
		if plan[o[1]] is Array:
			plan[o[1]].append(o[2])
		else:
			plan[o[1]] = true
	return plan


## How hard a town's quest is, about in levels: a hunt by its kind (_hardness), the pelts a little over
## their beast's hunt, then the caravan, the pirates, the child and the mine with their raiders, the champion, the
## lair. Kept once known: the order must not change while its marks are up.
var _eases := {}

func _ease(z: Zone, what: String) -> float:
	var id := key_of(z.cell) + what
	if _eases.has(id):
		return _eases[id]
	var side: Dictionary = z.spawner.side if z.spawner else {}
	var at := func(k: String) -> float:             # (the level where that quest takes him)
		var n: Node3D = side.get(k)
		return float(z.level_at(n.position.x, n.position.z)) if is_instance_valid(n) else float(SideQuests.level_of(z))
	var top := float(ZoneTypes.top(z.difficulty))
	var e := 0.0
	match what:
		"hides": return _hardness(z, SideQuests.beast_of(z)) + 0.5
		"caravan": e = at.call("wreck") + 1.0
		"pirates": e = at.call("pirates") + 1.5
		"kidnap": e = at.call("kidnap") + 2.0
		"ore": e = at.call("mine") + 3.0
		"worm": e = top + 2.0
		"champion": e = _champion_level(z) + 4.0
		"lair": e = z.dungeon_level(0) + 5.0
		_:
			e = _hardness(z, what)
			if e >= 500.0:
				return e                       # (none about, or not there yet: asked again)
			if z.difficulty == 1 and what == ZoneTypes.EASY.get(z.type, ""):
				e = 1.0                        # (the single ones round the first town, for a new hero: Spawner._beginners)
	_eases[id] = e
	return e


## The kinds of zone z still to be hunted for its board but for those open (`open`), in the zone's
## own order. A hunt handed in is not posted again (only the champion's bounty comes back).
func _hunts_left(z: Zone, open: Array) -> Array:
	var key := key_of(z.cell)
	var kinds: Array = z.info.enemies.keys().filter(func(k): return not finished.get(key, []).has(k) and not open.has(k))
	if story_done(key):
		var gone: Array = Stories.data(z.story).get("followers", [])
		kinds = kinds.filter(func(k): return not gone.has(k))      # (the villain's people are no more)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, 31])
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	return kinds


## The open quests the townsfolk gave (GIVEN), of zone `key` only if given.
func given_quests(key := "") -> int:
	return active.filter(func(q): return String(q.get("find", "")) in GIVEN and (key == "" or q.zone == key)).size()


## The open quests from the towns (of zone `key` only if given): the boards' and the townsfolk's.
## The main story's step isn't one of them (it is no quest of `active`).
func town_quests(key := "") -> int:
	return active.filter(func(q): return (q.has("champion") or q.has("lair") or is_hunt(q)) and (key == "" or q.zone == key)).size() + given_quests(key)


## The lair quest's count of bosses set to the lair as it is built (`total`): a quest posted
## under an older layout kept its old count (3 bosses where the lair now had 2). Returns the
## quests that became complete by it.
func sync_lair(z: Zone, index: int, total: int) -> Array:
	var key := key_of(z.cell)
	var out := []
	for q in active:
		if q.zone == key and q.has("lair") and int(q.lair) == index and int(q.round) == lair_round(key):
			var was_done := int(q.have) >= int(q.need)
			q.need = total
			q.have = mini(lair_dead(key, int(q.round)).size(), total)
			if not was_done and int(q.have) >= int(q.need):
				out.append(q)
	return out


## The lair quests of zone z checked against its lairs' layouts (on entering the zone, at the inn).
## The zone's champions named for the bounties handed in on their places (champion_gen: a new
## champion after each). Returns the champions renamed.
func sync_champion(z: Zone) -> Array:
	var key := key_of(z.cell)
	var out := []
	var g: Dictionary = champion_gen.get(key, {})
	for e: Enemy in z.enemies:
		if not is_instance_valid(e) or e.champion == "" or e.champion_slot < 0:
			continue
		var n := Spawner.champion_name(z.type, z._seed, e.champion_slot, int(g.get(str(e.champion_slot), 0)))
		# The bounty out on its place names it (a place's champion only changes when its bounty
		# is handed in; the Mediterranean's were renamed as cyclopes in 0.40, and a bounty on
		# the old name could never be done).
		for q in active:
			if q.zone == key and q.has("champion") and _slot_of(z, q) == e.champion_slot and String(q.champion) != n:
				q.title = CHAMPION_TITLES[absi(hash([key, n])) % CHAMPION_TITLES.size()] % n
				q.champion = n
				q.plural = n
				q.kind = e.kind
		if n != e.champion:
			e.rename_champion(n)
			out.append(e)
	return out


func sync_lairs(z: Zone) -> Array:
	var out := []
	for i in z.dungeons.size():
		var total: int = Dungeon.plan_of(Dungeon.seed_of(z, i, lair_round(key_of(z.cell))), String(z.dungeons[i].kind), Dungeon.size_rank(z.difficulty)).bosses.size()
		out += sync_lair(z, i, total)
	return out


## The round of a zone's lair (0 until a quest round is done).
func lair_round(key: String) -> int:
	return int(lairs.get(key, {}).get("round", 0))


## The bosses killed in this round of the lair.
func lair_dead(key: String, round: int) -> Array:
	var l: Dictionary = lairs.get(key, {})
	return l.get("dead", []) if int(l.get("round", 0)) == round else []


func _post_lair(z: Zone) -> void:
	var key := key_of(z.cell)
	var r := lair_round(key)
	var spot: Dictionary = z.dungeons[0]
	var plan := Dungeon.plan_of(Dungeon.seed_of(z, 0, r), String(spot.kind), Dungeon.size_rank(z.difficulty))
	active.append({
		"zone": key, "zone_name": z.zone_name, "kind": "lair", "lair": 0, "dungeon": String(spot.kind),
		"title": "Clear the %s" % Dungeon.title(String(spot.kind)),
		"need": plan.bosses.size(), "have": lair_dead(key, r).size(), "level": z.dungeon_level(0) + 1, "round": r,
		"plural": "bosses",
	})


## A lair's boss died (Dungeon.boss_killed): remembered for the round, counted for its quest.
## Returns the quests that just became complete.
func lair_boss(z: Zone, boss: int, round: int, total: int) -> Array:
	var key := key_of(z.cell)
	if lair_round(key) != round:
		return []
	var l: Dictionary = lairs.get(key, {"round": round, "dead": []})
	var dead: Array = l.get("dead", [])
	if not dead.has(boss):
		dead.append(boss)
	l.dead = dead
	lairs[key] = l
	var out := []
	for q in active:
		if q.zone == key and q.has("lair") and int(q.round) == round:
			var was := int(q.have)
			q.have = mini(dead.size(), total)
			if was < int(q.need) and int(q.have) >= int(q.need):
				out.append(q)
	return out


## A hunting quest (one kind of enemy of the zone), not a bounty, lair, farm, book or figure.
static func is_hunt(q: Dictionary) -> bool:
	return not (q.has("champion") or q.has("lair") or q.has("farm") or q.has("book") or q.has("figure") or q.has("lamp") or q.has("find"))


const FEW := {"bear": 4}            ## hunts for fewer than the usual number (they are rare, deep in the woods)


## New hunts on the board, for `kinds` (town_plan).
func _post(z: Zone, kinds: Array) -> void:
	var key := key_of(z.cell)
	if not rounds.has(key):
		rounds[key] = 0
	var round := int(rounds[key])
	var rng := RandomNumberGenerator.new()
	var lo := ZoneTypes.low(z.difficulty)
	for k: String in kinds:
		rng.seed = hash([key, k, round])
		var d := EnemyData.get_kind(k)
		var elite: bool = d.tier != "trash"
		var plural := _plural(String(d.name))
		active.append({
			"zone": key, "zone_name": z.zone_name, "kind": k,
			"title": TITLES[rng.randi() % TITLES.size()] % plural,
			"need": int(FEW.get(k, rng.randi_range(3, 5) if elite else rng.randi_range(6, 10))),
			"have": 0, "level": clampi(roundi(_mean_level(z, k)) + 1, lo, ZoneTypes.top(z.difficulty)), "round": round, "plural": plural,
		})


## How hard a kind of enemy is in zone z, for the order of its hunts: the common kinds before
## the elites, then by the mean level they stand at there (champions and the like left out) and
## how hard a fight they are at the same level (EnemyData.toughness: a wolf pack or a lone boar).
## (To a tenth of a level: about the same counts as equal.)
static func _hardness(z: Zone, kind: String) -> float:
	var l := _mean_level(z, kind)
	return (2.0 if EnemyData.get_kind(kind).tier != "trash" else 0.0) + (l + EnemyData.toughness(kind) if l > 0.0 else 500.0)


## The level of the zone's easiest champion.
static func _champion_level(z: Zone) -> float:
	var best := float(ZoneTypes.top(z.difficulty))
	for e: Variant in z.enemies:
		if is_instance_valid(e) and (e as Enemy).champion != "" and (e as Enemy).champion_slot >= 0:
			best = minf(best, (e as Enemy).stats.level)
	return best


## The mean level a kind stands at in zone z: of the lower half of them, for the hero hunts where
## they are easiest first (0: none about).
static func _mean_level(z: Zone, kind: String) -> float:
	var levels: Array[int] = []
	for e: Variant in z.enemies:
		if is_instance_valid(e) and (e as Enemy).kind == kind and (e as Enemy).champion == "" and (e as Enemy).rank == "":
			levels.append((e as Enemy).stats.level)
	if levels.is_empty():
		return 0.0
	levels.sort()
	var half := levels.slice(0, ceili(levels.size() / 2.0))
	return snappedf(float(half.reduce(func(a, b): return a + b)) / half.size(), 0.1)


## The champions' bounties, one at a time: while none is open in the zone, one on the champion
## whose place has seen the fewest bounties handed in (the lower place first), so they go round
## the zone's champions; handed in, the next one (a new champion stands in that place meanwhile).
func _post_champion(z: Zone, round: int) -> bool:
	var key := key_of(z.cell)
	if active.any(func(q): return q.zone == key and q.has("champion")):
		return false
	var g: Dictionary = champion_gen.get(key, {})
	var best: Enemy = null
	var best_n := 1 << 30
	for e: Enemy in z.enemies:
		if not is_instance_valid(e) or e.champion == "" or e.champion_slot < 0:
			continue                 # (a dragon has a name but no place: no bounty on it)
		var slot := e.champion_slot
		var n := int(g.get(str(slot), 0)) * 16 + slot
		if n < best_n:
			best_n = n
			best = e
	if best == null:
		return false
	champions[key] = round
	active.append({
		"zone": key, "zone_name": z.zone_name, "kind": best.kind, "champion": best.champion, "slot": maxi(0, best.champion_slot),
		"title": CHAMPION_TITLES[absi(hash([key, best.champion])) % CHAMPION_TITLES.size()] % best.champion,
		"need": 1, "have": 0, "level": best.stats.level, "round": round, "plural": best.champion,
		"where": [snappedf(best.home.x, 0.1), snappedf(best.home.z, 0.1)],
	})
	return true


## The place (champion slot) a bounty's champion stands in: the quest's own (older ones: the
## champion of that name in the zone, else the first).
func _slot_of(z: Zone, q: Dictionary) -> int:
	if q.has("slot"):
		return int(q.slot)
	for e: Enemy in z.enemies:
		if is_instance_valid(e) and e.champion == String(q.champion):
			return maxi(0, e.champion_slot)
	return 0


static func _plural(n: String) -> String:
	if n.ends_with("f"):
		return n.substr(0, n.length() - 1) + "ves"
	if n.ends_with("s") or n.ends_with("x") or n.ends_with("ch") or n.ends_with("sh"):
		return n + "es"
	if n.ends_with("y") and not n.ends_with("ay") and not n.ends_with("ey"):
		return n.substr(0, n.length() - 1) + "ies"
	return n + "s"


## An enemy of this kind died to the hero (`champion`: its name if it was one; a champion's
## bounty counts only that champion, a hunt any of its kind). Returns the quests that just
## became complete.
func on_kill(kind: String, champion := "", zone_key := "") -> Array:
	var finished := []
	for q in active:
		if q.has("champion") and (q.champion != champion or q.zone != zone_key):
			continue
		if q.has("farm") or q.has("book") or q.has("figure") or q.has("lamp") or q.has("find"):
			continue                     # (one pig by name: farm_pig; a book: found)
		if q.kind == kind and int(q.have) < int(q.need):
			q.have = int(q.have) + 1
			if int(q.have) == int(q.need):
				finished.append(q)
	return finished


## A farm's quest (open or done, not yet handed in), {} if none.
func farm_quest(key: String, farm: int) -> Dictionary:
	for q in active:
		if q.has("farm") and q.zone == key and int(q.farm) == farm:
			return q
	return {}


func farm_done(key: String, farm: int) -> bool:
	return (farms_done.get(key, []) as Array).any(func(x): return int(x) == farm)      # (from JSON: floats)


## The farmer asks the hero to put down their pig `pig` (Farm): the quest taken on.
func take_farm(z: Zone, farm: int, farm_name: String, pig: String, level: int) -> Dictionary:
	var q := {"zone": key_of(z.cell), "zone_name": z.zone_name, "kind": "pig", "farm": farm, "pig": pig,
		"farm_name": farm_name, "title": "Help the farmer: %s" % pig, "need": 1, "have": 0, "level": level,
		"round": 0, "plural": pig}
	active.append(q)
	return q


## A farm's pig died to the hero: its quest done if it was the one. Returns the quest then, else {}.
func farm_pig(key: String, farm: int, pig: String) -> Dictionary:
	var q := farm_quest(key, farm)
	if q.is_empty() or int(q.have) >= int(q.need) or String(q.pig) != pig:
		return {}
	q.have = 1
	return q


## Handed in to the farmer.
func hand_in_farm(q: Dictionary) -> void:
	active.erase(q)
	var done: Array = farms_done.get(String(q.zone), [])
	if not farm_done(String(q.zone), int(q.farm)):
		done.append(int(q.farm))
	farms_done[String(q.zone)] = done


func book_taken(key: String) -> bool:
	return books.has(key)


## The hero took the book off a library's shelf: done at once, to bring to a wizard.
func take_book(key: String, title: String, level: int) -> Dictionary:
	books[key] = true
	var q := {"zone": "", "zone_name": "", "kind": "book", "book": title, "from": key,
		"title": "The book \"%s\"" % title, "need": 1, "have": 1, "level": level, "round": 0}
	active.append(q)
	return q


func figure_taken(key: String) -> bool:
	return figures.has(key)


## The hero picked up zone z's golden figure.
func take_figure(z: Zone, level: int) -> Dictionary:
	var key := key_of(z.cell)
	figures[key] = true
	var q := {"zone": key, "zone_name": z.zone_name, "kind": "figure", "figure": true,
		"title": "The golden figure", "need": 1, "have": 1, "level": level, "round": 0}
	active.append(q)
	return q


func find_state(type: String, key: String) -> String:
	return String(finds.get("%s@%s" % [type, key], ""))


func set_find(type: String, key: String, state: String) -> void:
	finds["%s@%s" % [type, key]] = state


## The open side quest of this type in zone `key` ("" any zone), {} if none.
func find_quest(type: String, key := "") -> Dictionary:
	for q in active:
		if String(q.get("find", "")) == type and (key == "" or q.zone == key):
			return q
	return {}


## A side quest taken on (SideQuests): `extra` merged into the record.
func take_find(type: String, z: Zone, title: String, level: int, extra := {}) -> Dictionary:
	var q := {"zone": key_of(z.cell), "zone_name": z.zone_name, "kind": "find_" + type, "find": type,
		"title": title, "need": 1, "have": 0, "level": level, "round": 0}
	q.merge(extra, true)
	active.append(q)
	return q


## Zone z's story as far as the hero is in it: {id, step, done} (made when first asked for; a story
## the zone no longer has starts over).
func story_of(z: Zone) -> Dictionary:
	if z == null or z.story == "":
		return {}
	var key := key_of(z.cell)
	var s: Dictionary = stories.get(key, {})
	if String(s.get("id", "")) != z.story:
		s = {"id": z.story, "step": 0, "done": false}
		stories[key] = s
	return s


func story_done(key: String) -> bool:
	return bool((stories.get(key, {}) as Dictionary).get("done", false))


func lamp_taken(key: String) -> bool:
	return String(lamps.get(key, "")) == "taken"


func lamp_freed(key: String) -> bool:
	return lamps.has(key)


## The hero picked up zone z's golden lamp (its djinn beaten).
func take_lamp(z: Zone, level: int) -> Dictionary:
	var key := key_of(z.cell)
	lamps[key] = "taken"
	var q := {"zone": key, "zone_name": z.zone_name, "kind": "lamp", "lamp": true,
		"title": "The golden lamp", "need": 1, "have": 1, "level": level, "round": 0}
	active.append(q)
	return q


func lamp_quest() -> Dictionary:
	for q in active:
		if q.has("lamp"):
			return q
	return {}


func figure_quest(key: String) -> Dictionary:
	for q in active:
		if q.has("figure") and q.zone == key:
			return q
	return {}


func book_quests() -> Array:
	return active.filter(func(q): return q.has("book"))


## Rewards of a finished quest: XP like five kills of its level (at most half a level), money,
## and an uncommon (15%: rare) item.
static func reward_xp(q: Dictionary, hero_level: int) -> int:
	var by_level := Rules.enemy_xp(int(q.level), hero_level, "trash") * 5
	if q.has("champion") or q.has("lair") or q.get("big", false):
		# A champion's bounty: three times as much, at most four fifths of a level.
		return maxi(15, mini(by_level * 3, Rules.xp_to_next(hero_level) * 4 / 5))
	return maxi(5, mini(by_level, Rules.xp_to_next(hero_level) / 2))


static func reward_money(q: Dictionary) -> int:
	if q.has("find"):
		return int(q.level) * int(FIND_MONEY.get(String(q.find), 40))
	if q.has("lamp"):
		return int(q.level) * LAMP_PRICE         # (sold, not handed in: a high price, no item)
	return int(q.level) * (100 if q.has("champion") or q.has("lair") else (50 if q.has("book") else (80 if q.has("figure") else 25)))


func to_save() -> Dictionary:
	return {"active": active, "rounds": rounds, "champions": champions, "finished": finished, "champions_slain": champions_slain, "champion_gen": champion_gen,
		"lairs": lairs, "lair_offered": lair_offered, "lairs_done": lairs_done, "farms_done": farms_done, "books": books, "figures": figures, "lamps": lamps, "finds": finds, "stories": stories}


func load_save(d: Dictionary) -> void:
	var a = d.get("active", [])
	active = a if a is Array else []
	for q: Dictionary in active:
		if is_hunt(q) and int(q.need) > int(FEW.get(q.kind, 1000)):      # (taken when it still asked for more)
			q.need = int(FEW[q.kind])
			q.have = mini(int(q.have), int(q.need))
	var r = d.get("rounds", {})
	rounds = r if r is Dictionary else {}
	var c = d.get("champions", {})
	champions = c if c is Dictionary else {}
	var f = d.get("finished", {})
	finished = f if f is Dictionary else {}
	var cs = d.get("champions_slain", {})
	champions_slain = cs if cs is Dictionary else {}
	var cg = d.get("champion_gen", {})
	champion_gen = cg if cg is Dictionary else {}
	# Saves from before several champions (0.34): the bounties handed in on the one champion count
	# for the first place (its next champion stands there, under a new name).
	for key in champions_slain:
		if not champion_gen.has(key) and champions_slain[key] is Array and not (champions_slain[key] as Array).is_empty():
			champion_gen[key] = {"0": (champions_slain[key] as Array).size()}
	var l = d.get("lairs", {})
	lairs = l if l is Dictionary else {}
	var lo = d.get("lair_offered", {})
	lair_offered = lo if lo is Dictionary else {}
	var ld = d.get("lairs_done", {})
	lairs_done = ld if ld is Dictionary else {}
	var fd = d.get("farms_done", {})
	farms_done = fd if fd is Dictionary else {}
	var bk = d.get("books", {})
	books = bk if bk is Dictionary else {}
	var fg = d.get("figures", {})
	figures = fg if fg is Dictionary else {}
	var lp = d.get("lamps", {})
	lamps = lp if lp is Dictionary else {}
	var sy = d.get("stories", {})
	stories = sy if sy is Dictionary else {}
	var fn = d.get("finds", {})
	finds = fn if fn is Dictionary else {}
