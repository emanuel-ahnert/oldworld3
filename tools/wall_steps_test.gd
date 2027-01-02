## Walks a body the hero's size up every way onto the walls of many towns and castles, and over onto the walk:
##   godot --headless --path game -s ../tools/wall_steps_test.gd -- [castles] [towns]
extends SceneTree


class Flat extends Terrain:
	func height_at(_x: float, _z: float) -> float:
		return 0.0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var lands: Array = Fortress.STONE.keys()
	var ok := 0
	var bad := 0
	var none := 0
	var lots := 0                      # (the yards' buildings, all together)
	for i in int(a[0]) if a.size() > 0 else 40:
		var land: String = lands[i % lands.size()]
		var p := Castle.plan(i + 1, land, Vector2(0, 1), i % 2 == 0)
		p.moat_out = 78.0
		var c := Castle.new()
		root.add_child(c)
		c.build(Flat.new(), p, 0.5)
		lots += c.things.size()
		none += 1 if c.ups.is_empty() else 0
		if c.ups.is_empty():
			print("NO WAY UP castle %d %s %s walls %.1f" % [i + 1, land, p.outline, p.h])
		for u in c.ups:
			if await _walk(c, u, float(p.h), "castle %d %s %s" % [i + 1, land, p.outline]): ok += 1
			else: bad += 1
		c.free()
	for i in int(a[1]) if a.size() > 1 else 20:
		var n := Node3D.new()
		root.add_child(n)
		var k := StoneKit.new(i)
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var dirs := []
		for q in rng.randi_range(2, 4):
			dirs.append(Vector2.from_angle(q * 1.5 + rng.randf() * 0.5))
		var o := {"wall": "field", "trim": "ashlar", "roof": "slate", "h": 6.2, "thick": 1.9, "round": i % 2 == 0, "tr": 2.7, "th": 3.2, "spires": 0.3, "steps": 4, "gate_w": 7.0}
		o.pts = Fortress.round_outline(rng, TownWorks.WALL_R, 15, dirs, 15.0)
		o.gates = dirs.map(func(d): return Fortress.gate_on(o.pts, d, 11.0))
		Fortress.ring(k, o)
		k.finish(n, TownHouse.LAND_OF["grassland"], 0.3)
		if (o.get("ups", []) as Array).size() < 4:
			print("only %d ways up, town %d" % [(o.get("ups", []) as Array).size(), i])
		for u in o.get("ups", []):
			if await _walk(n, u, 6.2, "town %d" % i): ok += 1
			else: bad += 1
		n.free()
	print("WALLSTEPS up %d, stuck %d, castles without steps %d; buildings in the yards %d" % [ok, bad, none, lots])
	quit()


func _walk(on: Node3D, u: Dictionary, h: float, what: String) -> bool:
	var b := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	b.add_child(cs)
	on.add_child(b)
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	gs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gs)
	on.add_child(ground)
	var dir := Fortress._v3(u.dir)
	var out := Fortress._v3(u.out)
	b.position = Fortress._v3(u.foot) - dir * 0.35 - out * 2.5 + Vector3.UP * 0.1       # (from the yard)
	await physics_frame
	var goals := [Fortress._v3(u.foot) - dir * 0.35, Fortress._v3(u.foot) + dir * (float(u.run) + 1.0), Fortress._v3(u.foot) + dir * (float(u.run) + 1.0) + out * 1.6, Fortress._v3(u.foot) + dir * 1.0 + out * 1.6]
	var at := 0
	for f in 900:
		var to: Vector3 = goals[at] - b.position
		to.y = 0
		if to.length() < 0.15:
			at += 1
			if at == goals.size():
				break
			continue
		var v := to.normalized() * 6.0
		b.velocity = Vector3(v.x, b.velocity.y - 0.4 if not b.is_on_floor() else -0.5, v.z)
		b.move_and_slide()
	var good := at == goals.size() and absf(b.position.y - h) < 0.3
	if not good:
		print("STUCK %s: goal %d, at height %.1f of %.1f, %s from the foot %s, against %s" % [what, at, b.position.y, h, (b.position - Fortress._v3(u.foot)).snapped(Vector3.ONE * 0.1), u,
			range(b.get_slide_collision_count()).map(func(i): return [b.get_slide_collision(i).get_position().snapped(Vector3.ONE * 0.1), b.get_slide_collision(i).get_normal().snapped(Vector3.ONE * 0.1)])])
	b.free()
	ground.free()
	return good
