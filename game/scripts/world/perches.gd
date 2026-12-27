class_name Perches
extends RefCounted
## Where birds sit on the tree models: limbs thick and level enough, with room for the bird, seen from
## the ground; worked out beforehand from the models (tools/pipeline/perches.py: run it again when a tree
## changes). Three sets for each tree, by the bird's size: a vulture needs a stouter limb than a tit.

const FILE := "res://assets/nature/birds/perches.json"
const SIDES := 16              ## bits of `sides`: from where it can be seen, round from +z to +x
static var _all := {}          ## model -> {set -> [[Vector3 the feet's place, yaw, sides]]}, in the model's space


## The set for a bird `size` m long.
static func set_for(size: float) -> String:
	return "small" if size <= 0.42 else ("middle" if size <= 0.75 else "large")


## The perches of a tree model (its file's name): {set -> [[Vector3, yaw, sides]]}, {} for one without any.
## yaw: the way the bird faces there (0: -z), across the limb.
static func of(model: String) -> Dictionary:
	if _all.is_empty():
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if not got is Dictionary:
			push_error("no perches: %s" % FILE)
			got = {"": {}}
		for m: String in got:
			_all[m] = {}
			for s: String in got[m]:
				_all[m][s] = (got[m][s] as Array).map(func(p): return [Vector3(p[0], p[1], p[2]), float(p[3]), int(p[4])])
	return _all.get(model, {})


## Whether a bird on perch `p` of a tree placed by `tree` is seen by someone on the ground at `from` (in the
## same space), as far as its own leaves and limbs go.
static func seen_from(tree: Transform3D, p: Array, from: Vector3) -> bool:
	var d := tree.basis.inverse() * (from - tree * (p[0] as Vector3))
	return int(p[2]) >> posmod(roundi(atan2(d.x, d.z) / TAU * SIDES), SIDES) & 1 == 1


## The way a bird faces on perch `p` of a tree placed by `tree` (the yaw in the zone).
static func facing(tree: Transform3D, p: Array) -> float:
	var d := tree.basis * Vector3(-sin(p[1]), 0, -cos(p[1]))
	return atan2(-d.x, -d.z)
