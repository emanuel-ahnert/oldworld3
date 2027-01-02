class_name Stories
extends RefCounted
## The zones' main stories (design/stories.md): which story a zone has, and what each one is made
## of. A story is an entry in DATA; StoryWorks plays any of them, so a new one needs no code unless
## it has a kind of step that isn't there yet.
##
## An entry:
##   land, title     the zone type it belongs to, its name
##   sites           the settlements and castles: [{kind: village|town|castle, friendly, at: "hub" (the
##                   middle of the roads) | "far" (across the zone from it) | "side"}]; the first is the hub
##   person          whose name the zone bears ({title, names}); {}: the zone is named after no one
##   enemies         kind -> how many (x Spawner.GROUPS_PER groups), instead of the land's
##   followers       the kinds that serve the villain: gone for good once the story is over
##   farms, dungeons as in ZoneTypes, instead of the land's
##   side            the side quests it has (SideQuests), instead of all
##   giver           who tells it: [role, place on the hub's plaza]
##   steps           the main quests in order, see STEP KINDS in story_works.gd
##   ending          what the end does to the zone (StoryWorks._ending)
##   storm           0..1: the land's weather at this strength until the end
## A hostile castle's entry in `sites` may say how it looks (Castle.plan: stone, keep, spires, glow ..).
## The grassland's stories are here, the other lands' in world/tales/.

const DATA := {
	"frontier": {
		"land": "grassland", "title": "The Frontier",
		"sites": [{"kind": "village", "friendly": true, "at": "hub"}],
		"person": {},
		"enemies": {"wolf": 13, "boar": 11, "spider": 5, "bear": 4, "goblin": 13},
		"followers": ["goblin"], "champion": "goblin",
		"farms": 2, "dungeons": ["goblin_lair"],
		"side": ["hides", "bottle", "pig", "figure"],
		"giver": "Reeve",
		"intro": "The Goblin King holds the woods round %s.",
		"steps": [
			{"do": "kill", "kind": "boar", "need": 6, "at": 0.0, "title": "Boars in the barley",
				"ask": "Boars have rooted up half our barley since the new moon. They were never this bold before something drove them out of the woods. Thin them out, will you? They're right outside the village.",
				"hint": "slay boars near {town}",
				"thanks": "The barley may live after all. But boars don't leave good woods for nothing, and now I know why."},
			{"do": "defend", "place": "farm", "at": 0.2, "foes": "goblin", "waves": [3, 4, 4], "title": "The farm in the way",
				"ask": "Goblins! {Farm} saw them in the wheat at dusk, counting the windows. They will come today. Stand with them, please.",
				"hint": "stand by {farm}", "fight": "hold the farm",
				"thanks": "They held, because of you. That was no raid for food. Somebody sent them."},
			{"do": "find", "place": "wild", "at": 0.45, "foes": "goblin", "guards": 4, "who": "Scout", "title": "The scout who didn't come back",
				"ask": "I sent our scout, {who}, to see where they come from. That was two days ago. Look for {who}, out past the farms.",
				"hint": "look for {who}", "found": "You're not one of them... Thank the gods. They took people, alive, to a camp. And they have a king. Go, I can walk, I'll tell them myself.",
				"thanks": "{who} is home, and can't stop shaking. A king, then. And our people in his camps."},
			{"do": "free", "place": "camp", "at": 0.6, "foes": "goblin", "captives": 3, "title": "The goblins' cages",
				"ask": "Three of ours are in cages, {who} says. We have four pitchforks and an old bow. You have a good deal more than that.",
				"hint": "free the villagers", "freed": ["The door! Mind the one behind you!", "I thought nobody would come.", "Home. I want to go home."],
				"thanks": "All three, and not one of them hurt beyond mending. The village won't forget it."},
			{"do": "burn", "place": "camps", "at": 0.75, "foes": "goblin", "need": 3, "what": "stores", "title": "Fire in the stores",
				"ask": "He is laying in stores for a war: grain, hides, our grain. Burn it. A goblin with an empty belly follows nobody.",
				"hint": "burn the goblins' stores",
				"thanks": "We could see the smoke from here. Three of them! The children cheered."},
			{"do": "boss", "place": "dungeon", "at": 1.0, "title": "The king under the hill",
				"ask": "He has nothing left but his hole in the ground and what is in it with him. End it. Kill the Goblin King, and this is our valley.",
				"hint": "slay the Goblin King in the Goblin Lair",
				"thanks": "Dead? You're sure? ... Ring the bell! Somebody ring the bell! Take this. It was my grandfather's, and it has waited long enough for someone like you."},
		],
		"ending": ["lair_closed", "new_house"],
		"after": ["Not a goblin in weeks. I sleep with the window open.", "They're building a new house by the gate. First one in six years.",
			"The lair came down by itself, they say. Good riddance."],
		"finale": "The goblins are gone from {zone}",
	},
	"barons_war": {
		"land": "grassland", "title": "The Baron's War",
		"sites": [{"kind": "town", "friendly": true, "at": "hub"}, {"kind": "castle", "friendly": false, "at": "far"}],
		"person": {"title": "Baron", "names": ["Elon", "Gerrick", "Aldous", "Reinhold", "Ottomar", "Wulfram", "Casimir", "Hartwin", "Leopold", "Roderic", "Sigmund", "Volkard", "Gisbert", "Lothar", "Tancred", "Ulric"]},
		"enemies": {"wolf": 8, "boar": 8, "spider": 4, "bear": 4, "bandit": 7, "foot_soldier": 9},
		"followers": ["bandit", "foot_soldier", "bowman", "knight"], "champion": "bandit",
		"garrison": ["foot_soldier", "foot_soldier", "bowman", "knight", "foot_soldier", "bowman"],
		"farms": 2, "dungeons": ["goblin_lair"],
		"side": ["soldier", "caravan", "raid", "hides", "ore"],
		"giver": "Captain of the Watch",
		"steps": [
			{"do": "find", "place": "wild", "at": 0.15, "foes": "bandit", "guards": 2, "who": "Rider", "title": "The rider from the border",
				"ask": "I sent a rider to the border three days ago. {who} has never been late in nine years. Would you look? I can't spare a soul from the wall.",
				"hint": "look for {who}", "found": "Tell the captain... {villain} claims the town. All of it. He has an army. They chased me for two days so that nobody would say it.",
				"thanks": "So he's done asking. Nine years of letters about 'his' land, and now an army. Then we had better count our bread."},
			{"do": "fetch", "place": "wild", "at": 0.3, "what": "supplies", "need": 5, "foes": "bandit", "guards": 4, "title": "Somebody is paying the bandits",
				"ask": "Three wagons of grain, gone on the road. Bandits don't eat three wagons of grain. Bring back what you can find of it.",
				"hint": "gather the stolen supplies", "took": "That's the last of it. And every sack has the baron's seal on it already.",
				"thanks": "His seal? On our sacks? So he pays the bandits to starve us first. How tidy of him."},
			{"do": "scout", "place": "army", "at": 0.5, "foes": ["foot_soldier", "bowman"], "guards": 5, "near": 27.0, "title": "Count the tents",
				"ask": "My people say there's smoke, a lot of it, this side of his castle. I need to know how many tents. Don't be a hero. Count, and come back.",
				"hint": "find the baron's army camp", "seen": "Eight big tents, a banner, and timber for something large. That is no hunting party.",
				"thanks": "Eight tents of soldiers, and timber. Timber means engines. Our wall is good, but it isn't that good."},
			{"do": "burn", "place": "wild", "at": 0.65, "foes": ["foot_soldier", "foot_soldier", "knight"], "guards": 3, "need": 3, "what": "engines", "title": "Engines burn well",
				"ask": "He has three engines standing out there, and I have a wall that's two hundred years old. They're made of wood. I trust you see where I'm going with this.",
				"hint": "burn the siege engines",
				"thanks": "Three fires on the horizon, and the whole wall cheering. He'll come now, engines or not. He has to."},
			{"do": "defend", "place": "gate", "at": 0.75, "foes": ["foot_soldier", "bowman", "foot_soldier", "knight"], "waves": [4, 5, 5], "title": "Hold the gate",
				"ask": "They're coming up the road. This is it. Stand before the gate with my guards, and whatever happens, don't let them in.",
				"hint": "stand before the town's gate", "fight": "hold the gate",
				"thanks": "The gate stands! Did you see them run? He has nobody left but those in his castle. It's his turn to look over a wall."},
			{"do": "boss", "place": "castle", "at": 1.0, "lord": ["baron", "{villain}"], "title": "Knock at the baron's door", "says": "You dare? In MY house?",
				"ask": "One of his own gatekeepers has had enough and will leave the gate up for you. Go in, and make an end of {villain}. For the town.",
				"hint": "enter the castle and defeat {villain}",
				"thanks": "It's over? It's really over? Our banner goes up over that castle before nightfall. And this is for you, from every house in {town}."},
		],
		"ending": ["freed"],
		"during": ["They say the baron counts our chimneys from his tower.", "Bread's dearer every day. And we all know why.", "My son's on the wall tonight. He's sixteen."],
		"after": ["Our banner, on HIS castle. I go and look at it every morning.", "The watch rides all the way to the castle now.", "Bread's cheap again. I've eaten four loaves."],
		"finale": "The town's banner flies over the castle",
	},
	"outlaws": {
		"land": "grassland", "title": "The Outlaw Village",
		"sites": [{"kind": "castle", "friendly": true, "at": "hub"}, {"kind": "village", "friendly": true, "at": "side"}, {"kind": "village", "friendly": false, "at": "far"}],
		"person": {"title": "Lord", "names": ["Ansgar", "Berwick", "Corbin", "Desmond", "Everard", "Falk", "Godfrey", "Hadrian", "Ivain", "Lennard", "Merrick", "Osbert", "Peregrin", "Randal", "Tristram", "Warin"]},
		"enemies": {"wolf": 9, "boar": 9, "spider": 6, "bear": 5, "outlaw": 12},
		"followers": ["outlaw", "outlaw_archer", "steward"], "champion": "outlaw",
		"garrison": ["outlaw", "outlaw_archer", "outlaw"],
		"farms": 1, "dungeons": ["goblin_lair"],
		"side": ["kidnap", "figure", "pig", "hides"],
		"giver": "Lord's Marshal",
		"steps": [
			{"do": "fetch", "place": "wild", "at": 0.15, "what": "chest", "need": 1, "foes": ["outlaw", "outlaw_archer"], "guards": 4, "title": "The stolen tax chest",
				"ask": "Outlaws stopped the tax cart this morning and took the chest. {villain} is a patient man, but not about that. Bring it back.",
				"hint": "find the tax chest", "took": "Heavy. And there is a list inside: what each house paid. It is twice what the steward's sign at the gate says.",
				"thanks": "Here it is, and not a coin missing. Twice, you say? That can't be right. The steward does those sums himself."},
			{"do": "find", "place": "mine", "at": 0.35, "foes": ["outlaw", "outlaw_archer"], "guards": 4, "who": "Smith", "title": "A smith in the dark",
				"ask": "They have taken a smith, {who}, to the old mine, to make blades for them. Get {who} out before they have enough of them.",
				"hint": "free {who} at the old mine", "found": "Took me? They asked me nicely, the first time. Half of them are farmers. They lost their farms over the taxes. I'm still glad you came.",
				"thanks": "Farmers? With a smith who half agrees with them? I don't like where this is going."},
			{"do": "talk", "site": 1, "at": 0.3, "who": "Elder", "title": "A letter to the elder",
				"ask": "The lord wants this settled without a battle. Take his letter to {who}, the elder of {town2}. Half the outlaws are cousins of somebody there.",
				"hint": "take the letter to {who} in {town2}", "found": "The lord asks why? WHY? We paid the steward twice, every season, and whoever complained lost the roof over their head. Ask him about his second ledger!",
				"thanks": "A second ledger. The steward swore there was only one. Say nothing of this to anyone yet."},
			{"do": "fetch", "place": "wild", "at": 0.55, "what": "papers", "need": 4, "foes": "outlaw", "guards": 4, "title": "The second ledger",
				"ask": "The steward's clerk ran off with the second ledger, and the outlaws caught him. The pages must lie about where they shared out his things. I need them.",
				"hint": "gather the ledger's pages", "took": "Four pages, in the steward's own hand. Two columns: one for the lord, one for himself.",
				"thanks": "His own hand. The lord read it twice, and then he broke a chair. Where is the steward now? Gone since noon, they say."},
			{"do": "slay", "place": "road", "at": 0.7, "foes": ["steward", "bandit", "bandit", "bandit"], "title": "The steward leaves early",
				"ask": "He took the best horse and three hired blades, and he's making for the border with everybody's money. Catch him on the road!",
				"hint": "stop the steward on the road",
				"thanks": "Caught, and the money with him. It all goes back, every copper. The lord has had it cried in both villages."},
			{"do": "boss", "place": "village", "at": 1.0, "lord": ["outlaw_captain", "Red Maddoc"], "title": "The captain in the hall", "says": "No lord, no taxes, and no visitors!",
				"ask": "Most of the outlaws would go home now. Their captain won't let them: he likes being a king too much. He sits in the village's hall. Take it from him.",
				"hint": "defeat the outlaw captain in the village hall",
				"thanks": "Then it's finished. The villagers go home, the palisade comes down, and the lord keeps one ledger from now on. He asked me to give you this."},
		],
		"ending": ["freed"],
		"during": ["Taxes again! I paid on Tuesday!", "My brother went to the outlaws. He's no robber. He's hungry.", "Keep away from the far village, if you like your purse."],
		"after": ["We got it all back. To the last copper!", "My brother's home. He's thinner, but he's home.", "The new steward can count. It's wonderful."],
		"finale": "The villagers are back in their homes",
	},
}

## The stories of each land, in the order of their numbers (number(): 0 the frontier story, a
## starter zone's). A number a land has no story for yet: the zone stays as the land has it.
const LANDS := {
	"grassland": ["frontier", "barons_war", "outlaws"],
	"north": ["frontier_north", "blood_feud", "endless_winter"],
	"desert": ["frontier_desert", "emirs_water", "master_of_djinn"],
	"ancient": ["frontier_ancient", "pharaoh_wakes", "serpents_temple"],
	"mediterranean": ["frontier_med", "corsair_prince", "tyrants_statues"],
	"unholy": ["frontier_unholy", "blood_count", "demon_king"],
	"undead": ["frontier_undead", "the_siege", "bone_cathedral"],
}
const KINDS := 3                     ## numbers there are


## A zone's number, 0 .. KINDS - 1. From the world's seed and the zone's place alone (and where the
## hero's home is, whose number is 0), so it never depends on the order he visits them in. Two zones
## with a common border always have different ones: along a row, and along a column, the number
## changes by 1 or 2 at every step (_walk), never by 0 or 3.
static func number(cell: Vector2i, seed: int) -> int:
	var h := ZoneTypes.home
	return posmod(_walk(cell.x, seed, "x") - _walk(h.x, seed, "x") + _walk(cell.y, seed, "y") - _walk(h.y, seed, "y"), KINDS)


static func _walk(n: int, seed: int, axis: String) -> int:
	var at := 0
	for i in absi(n):
		var k := i if n > 0 else -i - 1            # (the step between k and k + 1)
		var by := 1 + absi(hash([seed, axis, k, "story"])) % (KINDS - 1)
		at += by if n > 0 else -by
	return at


static var force := ""               ## test (--story ID): every zone of its land has this one


## The story of the zone at `cell` ("": none).
static func of(cell: Vector2i, seed: int) -> String:
	var land := ZoneTypes.type_at(cell, seed)
	if force != "" and not data(force).is_empty() and data(force).land == land:
		return force
	if force == "none":
		return ""
	var all: Array = LANDS.get(land, [])
	var n := number(cell, seed)
	return String(all[n]) if n < all.size() else ""


static func data(id: String) -> Dictionary:
	for d: Dictionary in [DATA, TalesNorth.DATA, TalesDesert.DATA, TalesMed.DATA, TalesEast.DATA]:
		if d.has(id):
			return d[id]
	return {}


## What a zone of type `type` with story `id` is made of: the land's (ZoneTypes) with the story's own.
static func info(type: String, id: String) -> Dictionary:
	var base: Dictionary = ZoneTypes.TYPES[type]
	var d := data(id)
	if d.is_empty():
		return base
	var out := base.duplicate()
	for k in ["enemies", "farms", "dungeons", "graveyards", "harbor"]:
		if d.has(k):
			out[k] = d[k]
	if d.has("storm"):
		out["storm"] = d.storm          # (a weather that never ends: Weather)
	return out


## Whether the zone's side quest `what` is part of its story (all of them without one).
static func has_side(z: Zone, what: String) -> bool:
	var d := data(z.story)
	return d.is_empty() or what in d.get("side", [])


## The person the zone is named after: {title, name, full} ({}: no one).
## By its place in the grid, in steps that bring a name back only three zones away or more (two Barons
## Elon side by side would be one too many).
static func person(id: String, cell: Vector2i, world_seed: int) -> Dictionary:
	var p: Dictionary = data(id).get("person", {})
	if p.is_empty():
		return {}
	var names: Array = p.names
	var n: String = names[posmod(hash([world_seed, id]) + cell.x * 5 + cell.y * 7, names.size())]
	return {"title": String(p.title), "name": n, "full": "%s %s" % [p.title, n]}


## The XP of step `i` of story `id` in a zone of difficulty d, before Rules.XP_RATE: all steps
## together MAIN_SHARE of what the zone's ten levels take, each in proportion to its level.
const MAIN_SHARE := 0.4

static func step_xp(id: String, i: int, d: int, hero_level: int) -> int:
	var steps: Array = data(id).steps
	var total := 0.0
	for l in range(ZoneTypes.low(d), ZoneTypes.top(d) + 1):
		total += Rules.xp_to_next(l)
	var weights := 0.0
	for s: Dictionary in steps:
		weights += Rules.xp_to_next(step_level(s, d))
	var rate := Rules.XP_RATE * (Rules.XP_LATE if hero_level > Rules.XP_LATE_LEVEL else 1.0)
	return roundi(total * MAIN_SHARE * Rules.xp_to_next(step_level(steps[i], d)) / weights / rate)


## The level a step is made for: from its "at" (0 the zone's lowest .. 1 its highest).
static func step_level(s: Dictionary, d: int) -> int:
	return ZoneTypes.low(d) + roundi(float(s.at) * (ZoneTypes.LEVELS - 1))
