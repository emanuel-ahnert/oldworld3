class_name StoryTest
extends RefCounted
## Test (--story-test): plays the start zone's whole story by itself, as the hero would but with
## blows that kill at once and steps that carry him anywhere, to see that no step can be stuck.
## Prints each step, its quest and its reward; then the zone after it; then quits.
##   --story-drop     every step is dropped once in the middle (as on leaving the zone) and asked for again
##   --story-at N     begins at step N (the steps before it done)
##   --story-to N     stops at step N, standing at its place (for a picture)

static var _last := ""
static var _since := 0
static var _dropped := {}
static var _end := -1
static var _xp := 0
static var _levels := []


static func tick(m: Node, frame: int) -> void:
	var p: Player = World.player
	if p == null or frame < 90 or frame % 3 != 0:
		return
	p.stats.hp = p.stats.max_hp
	if p.stats.dead:
		return
	if World.dungeon:
		if frame % 30 == 0:
			print("STORYTEST f%d in the dungeon at %s, combat %s, king %d of %s" % [frame, p.global_position.snapped(Vector3.ONE), p.stats.in_combat(), World.dungeon.king_index(), World.dungeon.bosses.map(func(b): return "gone" if not is_instance_valid(b) else "dead" if b.stats.dead else str(b.stats.hp))])
		for b in World.dungeon.bosses:
			if is_instance_valid(b) and not b.stats.dead and int(b.get_meta("boss_index", -1)) == World.dungeon.king_index():
				_put(p, b.global_position + Vector3(1.5, 0.3, 0))
				if b.stats.immune_until <= Combatant.now():
					_slay(p, b)
				for e in World.enemies:                   # (he is shielded while his guard stands)
					if is_instance_valid(e) and e != b and not e.stats.dead:
						_slay(p, e)
				return
		if not p.stats.in_combat() and frame % 60 == 0:
			World.dungeon.leave()
		return
	var z := World.zones.zone_at(p.global_position)
	if z == null or z.tale == null:
		print("STORYTEST no story here: %s %s" % [z.zone_name if z else "?", z.story if z else ""])
		m.get_tree().quit()
		return
	var t := z.tale
	var s := p.quests.story_of(z)
	if m.args.has("story-at") and not _dropped.has("at"):
		_dropped["at"] = true
		s.step = int(m.args["story-at"])
		s.done = int(s.step) >= t.data.steps.size()
	if p.bag.size() > 14:
		p.bag = p.bag.filter(func(it): return String(it.get("slot", "")) == "quest")      # (sold: full bags hold back a reward)
	var q := p.quests.find_quest("story")
	var state := "%s %s %s/%s" % [s.step, q.get("title", "-"), q.get("have", ""), q.get("need", "")]
	if state != _last:
		_last = state
		_since = frame
		print("STORYTEST f%d level %d (%d xp): %s  | %s" % [frame, p.stats.level, p.xp, state, q.get("hint", "") if int(q.get("have", 0)) < int(q.get("need", 1)) else q.get("done_hint", "")])
	if frame - _since > 2400:
		print("STORYTEST STUCK at %s, hero %s, goal %s, giver %s, in combat %s, dead %s, bags %d; about: %s" % [state, p.global_position.snapped(Vector3.ONE), q.get("goal"),
			t.giver.global_position.snapped(Vector3.ONE), p.stats.in_combat(), p.stats.dead, p.bag.size(), World.enemies.filter(func(e): return is_instance_valid(e) and not e.stats.dead and (e.state == Enemy.State.CHASE or e.global_position.distance_to(p.global_position) < 40.0)).map(func(e): return "%s %s %d m %s" % [e.kind, Enemy.State.keys()[e.state], e.global_position.distance_to(p.global_position), e.quest_tag])])
		m.get_tree().quit()
		return
	if s.done:
		if _end < 0:
			_end = frame
			p.global_position.y += 0.1
		if m.args.has("story-see"):                    # (stays to look at the last step's place, M beside it: a picture of the end)
			var at: Vector3 = t.places[-1].pos + z.position
			var how := String(m.args["story-see"])
			var off := Vector3(how.to_float(), 0, 0)
			if how == "fountain":
				at = z.settlement.to_global(Vector3(1.0, 0, 9.5))
				off = Vector3(3, 0, 11)
			elif how == "lord" or how == "stone":      # (the villain's castle: its yard, before its gate)
				var c: Castle = z.strongholds.values().filter(func(h): return h is Castle)[0]
				var g: Dictionary = c.gates[0]
				at = c.to_global(c.lord_at + Vector3(sin(c.lord_yaw), 0, cos(c.lord_yaw)) * 5.0) if how == "lord" else c.to_global(g.at)
				off = (g.out as Vector3) * 13.0 if how == "stone" else Vector3(cos(c.lord_yaw), 0, -sin(c.lord_yaw)) * 8.0
			elif how == "gate":
				var g: Dictionary = z.settlement.castle.gates[0]
				at = z.settlement.castle.to_global(g.at)
				off = (g.out as Vector3) * 17.0
			if _end > 0:
				_end = 0
				_put(p, at + off)
			p.rotation.y = atan2(p.global_position.x - at.x, p.global_position.z - at.z)
			return
		if frame - _end > 120:
			var kinds := {}
			for e in z.enemies:
				if is_instance_valid(e):
					kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
			print("STORYTEST DONE in %d frames, level %d; %s is %s; enemies left %s; sealed %s; quests %s" % [frame, p.stats.level, z.zone_name,
				"finished" if p.quests.story_done(Quests.key_of(z.cell)) else "NOT finished", kinds, z.works.get_children().filter(func(n): return n is DungeonEntrance and n.sealed).size(),
				p.quests.active.map(func(x): return "%s %d/%d" % [x.title, x.have, x.need])])
			m.get_tree().quit()
		return
	for e: Enemy in World.enemies.duplicate():
		if is_instance_valid(e) and not e.stats.dead and e.state == Enemy.State.CHASE and e.quest_tag == "":
			_slay(p, e)
	if q.is_empty() or int(q.have) >= int(q.need):
		if p.stats.in_combat():
			return
		if p.global_position.distance_to(t.giver.global_position) > 2.5:
			_put(p, t.giver.global_position + Vector3(0, 0.3, 1.8))
		return
	var i := int(q.step)
	if m.args.has("story-to") and i == int(m.args["story-to"]):
		if not _dropped.has("there"):
			_dropped["there"] = true
			var near: Vector3 = Vector3(float(q.goal[0]), 0, float(q.goal[1]))
			_put(p, near + Vector3(float(m.args.get("story-off", 9.0)), 0, 0))
		p.rotation.y = atan2(p.global_position.x - float(q.goal[0]), p.global_position.z - float(q.goal[1]))
		return
	if m.args.has("story-drop") and not _dropped.has(i) and (int(q.have) > 0 or int(q.need) == 1):
		_dropped[i] = true
		p.quests.active.erase(q)
		p.quests_changed.emit()
		print("STORYTEST dropped step %d" % i)
		return
	# Whoever is his by the step's tag, one by one.
	for e: Enemy in World.enemies.duplicate():
		if is_instance_valid(e) and not e.stats.dead and e.quest_tag != "" and e.quest_tag == t._tag(i):
			_put(p, e.global_position + Vector3(1.5, 0.3, 0))
			_slay(p, e)
			return
	match String(q.do):
		"kill":
			for e: Enemy in z.enemies:
				if is_instance_valid(e) and not e.stats.dead and e.kind == q.kind:
					_put(p, e.global_position + Vector3(1.5, 0.3, 0))
					_slay(p, e)
					return
		"burn", "free", "fetch":
			if p.stats.in_combat():
				return
			for n in t._nodes:
				if (n is StoryWorks.Cage and not n.opened) or (n is StoryWorks.Stores and not n.burnt) or n is StoryWorks.Thing:
					_put(p, n.global_position + (Vector3.ZERO if n is StoryWorks.Thing else Vector3(0, 0, 2.4)))
					return
			_go(p, q)
		_:
			if t._npc and is_instance_valid(t._npc):
				_put(p, t._npc.global_position + Vector3(0, 0.3, 1.8))
			else:
				_go(p, q)


static func _go(p: Player, q: Dictionary) -> void:
	var at := Vector3(float(q.goal[0]), 0, float(q.goal[1]))
	if Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > 1.5:
		if String(q.do) == "boss" and World.zones.zone_at(p.global_position).tale.places[int(q.step)].has("dungeon"):
			for n in World.zones.zone_at(p.global_position).works.get_children():
				if n is DungeonEntrance and n.index == 0:
					at = n.to_global(n.mouth)
					_put(p, at)
					return
		_put(p, at)


static func _put(p: Player, at: Vector3) -> void:
	if World.dungeon == null:
		at.y = World.height_at(at.x, at.z) + 0.3
	p.global_position = at
	p.velocity = Vector3.ZERO


static func _slay(p: Player, e: Enemy) -> void:
	if not e._prepared:                            # (twice, and a second body of it stayed standing)
		e.prepare()
	e.stats.take_damage(e.stats.hp * 50 + 1000, false, p.stats)
