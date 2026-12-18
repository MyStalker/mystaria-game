extends RefCounted
## Mining strikes. The target always comes from the miner's own level plus an explicit up/down
## choice, never from "whatever block is drawn under the cursor".

const W := preload("res://sim/voxel_world.gd")
const Shots := preload("res://sim/projectiles.gd")
const Structure := preload("res://sim/structure.gd")
const REACH := 1.6

var world: W
var structure: Structure
var damage := {}


func _init(p_world: W, p_structure: Structure) -> void:
	world = p_world
	structure = p_structure


## dz: 0 = the wall in front, -1 = the floor there, 1 = the ceiling there.
## Returns {ok, cell, reason}.
func target(miner: Vector3i, aim: Vector2i, dz: int = 0) -> Dictionary:
	var cell := Vector3i(aim.x, aim.y, miner.z + dz)
	var fail := {"ok": false, "cell": cell, "reason": ""}
	if absi(dz) > 1 or not world.in_bounds(cell):
		fail.reason = "outside the map"
		return fail
	if Vector2(aim - Vector2i(miner.x, miner.y)).length() > REACH:
		fail.reason = "out of reach"
		return fail
	if world.is_open(cell):
		fail.reason = "nothing to mine on this level"
		return fail
	var front := Vector3i(aim.x, aim.y, miner.z)
	if front != miner:
		var ray := Shots.fire_at(world, miner, front, 3.0, {front: true})
		var seen: bool = ray.cell == front and (ray.hit == &"target" or dz == 0)
		if not seen:
			fail.reason = "blocked"
			return fail
	if W.HARDNESS[world.get_v(cell)] == 0:
		fail.reason = "%s can't be mined" % W.NAMES[world.get_v(cell)]
		return fail
	return {"ok": true, "cell": cell, "reason": ""}


## One strike: {ok, cell, broke, reason, events}.
func strike(miner: Vector3i, aim: Vector2i, dz: int = 0, power: float = 1.0) -> Dictionary:
	var t := target(miner, aim, dz)
	var out := {"ok": t.ok, "cell": t.cell, "broke": false, "reason": t.reason, "events": []}
	if not t.ok:
		return out
	var cell: Vector3i = t.cell
	damage[cell] = float(damage.get(cell, 0.0)) + power
	if damage[cell] >= W.HARDNESS[world.get_v(cell)]:
		out.broke = true
		out.events = structure.remove_block(cell)
		damage.erase(cell)
		for ev in out.events:
			for c: Vector3i in ev.changed:
				damage.erase(c)
	return out
