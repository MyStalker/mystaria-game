extends RefCounted
## The two small hand-made proofs of elevation.

const W := preload("res://sim/voxel_world.gd")
const Compiler := preload("res://gen/layout_compiler.gd")
const BASE := 1

## Shore (1) -> stair -> upper ledge (2) -> one-tile jump -> far ledge and exit (2).
## The spring on the upper ledge runs over the lip and collects in the basin (0).
const CAVE := {
	"floor": [
		"##############",
		"#222220222222#",
		"#222220222222#",
		"#222220222222#",
		"#^####0#######",
		"#1111<000000##",
		"#11110000000##",
		"#11110000000##",
		"##############"],
}
## Street (0), a balcony (2) along the building, and an outside stair up to it.
const TOWN := {
	"floor": [
		"00000000000000",
		"00BBBBBBBB0000",
		"00BBBBBBBB0000",
		"00BBBBBBBB0000",
		"000000000<<000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000"],
	"deck": [
		"              ",
		"              ",
		"              ",
		"              ",
		"   ======     ",
		"   ======     ",
		"              ",
		"              ",
		"              "],
	"deck_level": 2, "wall_levels": 5,
}


static func _finish(w: W, kind: String, start: Vector3i, exit: Vector3i, rooms: Array) -> Dictionary:
	return {
		"world": w, "kind": kind, "seed": 0, "start": start, "exit": exit, "rooms": rooms,
		"corridors": [], "main": [], "targets": {}, "spring": Vector3i(-1, -1, -1),
	}


static func cave() -> Dictionary:
	var w := W.new(Vector3i(14, 9, 8), W.STONE)
	Compiler.seal(w, true, true)
	Compiler.stamp(w, CAVE, Vector2i.ZERO, BASE)
	var out := _finish(w, "proof_cave", Vector3i(2, 6, BASE + 1), Vector3i(11, 2, BASE + 2), [
		{"id": &"basin", "label": "Basin", "anchor": Vector3i(8, 6, BASE), "on_main": true},
		{"id": &"upper", "label": "Upper ledge", "anchor": Vector3i(3, 2, BASE + 2), "on_main": true},
	])
	out.spring = Vector3i(3, 1, BASE + 2)
	return out


static func town() -> Dictionary:
	var w := W.new(Vector3i(14, 9, 8), W.STONE)
	w.vox.fill(W.AIR)
	w.natural.fill(1)
	Compiler.seal(w, false, false)
	Compiler.stamp(w, TOWN, Vector2i.ZERO, BASE, -1)
	var out := _finish(w, "proof_town", Vector3i(1, 5, BASE), Vector3i(13, 7, BASE), [
		{"id": &"under", "label": "Under the balcony", "anchor": Vector3i(5, 4, BASE), "on_main": true},
		{"id": &"balcony", "label": "Balcony", "anchor": Vector3i(5, 4, BASE + 2), "on_main": true},
	])
	# Two dummies in the same column, one on each level.
	out.targets = {Vector3i(5, 4, BASE): "street dummy", Vector3i(5, 4, BASE + 2): "balcony dummy"}
	return out
