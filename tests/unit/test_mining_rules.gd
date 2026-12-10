extends TestCase
## Excavation rules without a World: strike counts, damage stages, persistence, drops, reach,
## line of reach, durability, repair and the work-cost hook.

const LEGEND := {
	".": &"floor", ",": &"soft_earth", "#": &"stone", "H": &"hard_rock",
	"$": &"copper_ore_rock", "r": &"rubble", "B": &"bedrock",
}
const CONFIG := preload("res://features/mining/mining_config.tres")


class FakeStats:
	extends Node
	var allow := true
	var requested: Array[float] = []

	func try_spend_work(units: float) -> bool:
		requested.append(units)
		return allow


func _map(rows: Array) -> TerrainMap:
	return TerrainMap.from_rows(PackedStringArray(rows), LEGEND)


func _pickaxe() -> ToolInstance:
	return ToolInstance.new(Defs.item(&"basic_pickaxe"))


func _custom_tool(power: float, durability: int, reach: float = 1.0) -> ToolInstance:
	var def := ToolDef.new()
	def.id = &"test_pick"
	def.mining_power = power
	def.max_durability = durability
	def.reach_tiles = reach
	return ToolInstance.new(def)


func _at(cell: Vector2i) -> Vector2:
	return Grid.cell_to_world(cell)


func test_strike_counts_and_damage_stages() -> void:
	var expected := {
		&"soft_earth": [2, 4],
		&"stone": [1, 2, 3, 4],
		&"copper_ore_rock": [1, 1, 2, 2, 3, 4],
		&"hard_rock": [1, 1, 2, 2, 2, 3, 3, 4],
	}
	for id: StringName in expected:
		var map := _map(["...", "...", "..."])
		map.set_terrain(Vector2i(2, 1), id)
		var ex := Excavation.new(map, Inventory.new(), CONFIG)
		var stages: Array = []
		for i in 20:
			var r := ex.strike(Vector2i(2, 1), _pickaxe(), _at(Vector2i(1, 1)))
			stages.append(r.stage)
			if r.status == Excavation.Status.BROKE:
				break
		check_eq(stages, expected[id], "%s strikes and stages" % id)
		check(not map.is_solid(Vector2i(2, 1)), "%s broken into floor" % id)
		check_eq(map.get_damage(Vector2i(2, 1)), 0.0, "%s damage cleared" % id)


func test_stage_for_ratio() -> void:
	check_eq(Excavation.stage_for_ratio(0.0), Excavation.Stage.UNDAMAGED, "no damage")
	check_eq(Excavation.stage_for_ratio(0.01), Excavation.Stage.LIGHT, "any damage is light")
	check_eq(Excavation.stage_for_ratio(1.0 / 3.0), Excavation.Stage.LIGHT, "a third is light")
	check_eq(Excavation.stage_for_ratio(0.5), Excavation.Stage.HEAVY, "half is heavy")
	check_eq(Excavation.stage_for_ratio(0.8), Excavation.Stage.NEARLY, "most is nearly destroyed")
	check_eq(Excavation.stage_for_ratio(1.0), Excavation.Stage.BROKEN, "full is broken")


func test_partial_damage_persists() -> void:
	var map := _map(["....", ".#..", "..#.", "...."])
	var ex := Excavation.new(map, Inventory.new(), CONFIG)
	var pick := _pickaxe()
	var a := Vector2i(1, 1)
	var b := Vector2i(2, 2)
	var from := _at(Vector2i(2, 1))
	ex.strike(a, pick, from)
	ex.strike(a, pick, from)
	check_eq(map.get_damage(a), 2.0, "two strikes recorded")
	ex.strike(b, pick, from)
	check_eq(map.get_damage(a), 2.0, "damage kept while mining elsewhere")
	check_eq(Excavation.damage_stage(map, a), Excavation.Stage.HEAVY, "stage kept")
	check_eq(ex.strike(a, pick, from).status, Excavation.Status.HIT, "third strike")
	check_eq(ex.strike(a, pick, from).status, Excavation.Status.BROKE, "fourth strike breaks stone")


func test_ore_awarded_only_on_break() -> void:
	var map := _map(["...", "..$", "..r", "..#"])
	var inv := Inventory.new()
	var ex := Excavation.new(map, inv, CONFIG)
	var ore := Defs.item(&"copper_ore")
	var collected: Array = []
	var cb := func(id: StringName, qty: int, _p: Vector2) -> void: collected.append([id, qty])
	Events.item_collected.connect(cb)
	var pick := _pickaxe()
	for i in 5:
		ex.strike(Vector2i(2, 1), pick, _at(Vector2i(1, 1)))
	check_eq(inv.count(ore), 0, "no ore before the tile breaks")
	var r := ex.strike(Vector2i(2, 1), pick, _at(Vector2i(1, 1)))
	check_eq(r.status, Excavation.Status.BROKE, "sixth strike breaks ore rock")
	check_eq(inv.count(ore), 1, "one ore awarded on break")
	check_eq(r.collected, 1, "result reports collection")
	check_eq(ex.xp_total, Defs.terrain(&"copper_ore_rock").mining_xp, "mining xp counted")
	# Rubble and stone yield nothing.
	for i in 2:
		ex.strike(Vector2i(2, 2), pick, _at(Vector2i(1, 2)))
	check(not map.is_solid(Vector2i(2, 2)), "rubble broken")
	for i in 4:
		ex.strike(Vector2i(2, 3), pick, _at(Vector2i(1, 3)))
	check(not map.is_solid(Vector2i(2, 3)), "stone broken")
	Events.item_collected.disconnect(cb)
	check_eq(collected, [[&"copper_ore", 1]], "item_collected only for the ore")
	check_eq(inv.count(ore), 1, "rubble and stone gave no ore")


func test_inventory_full_reports_overflow() -> void:
	var map := _map(["...", "..$"])
	var inv := Inventory.new(1)
	inv.add(Defs.item(&"wooden_support"), 1)
	var ex := Excavation.new(map, inv, CONFIG)
	var r: Excavation.StrikeResult
	for i in 6:
		r = ex.strike(Vector2i(2, 1), _pickaxe(), _at(Vector2i(1, 1)))
	check_eq(r.status, Excavation.Status.BROKE, "broke")
	check_eq(r.collected, 0, "nothing collected")
	check_eq(r.overflow, 1, "one ore reported as overflow for the caller to drop")


func test_targets_and_reach() -> void:
	var map := _map([
		".....",
		"..#..",
		".#$#.",
		"..#B.",
	])
	var from := _at(Vector2i(1, 1))
	check_eq(Excavation.check_target(map, from, Vector2i(0, 0), 1.0), Excavation.Status.NOT_SOLID, "open floor")
	check_eq(Excavation.check_target(map, from, Vector2i(2, 1), 1.0), Excavation.Status.HIT, "adjacent wall")
	check_eq(Excavation.check_target(map, from, Vector2i(1, 2), 1.0), Excavation.Status.HIT, "wall below")
	check_eq(Excavation.check_target(map, _at(Vector2i(4, 3)), Vector2i(3, 3), 1.0), Excavation.Status.UNBREAKABLE, "bedrock")
	check_eq(Excavation.check_target(map, from, Vector2i(-1, 1), 1.0), Excavation.Status.UNBREAKABLE, "outside the map")
	check_eq(Excavation.check_target(map, _at(Vector2i(0, 0)), Vector2i(2, 1), 1.0), Excavation.Status.OUT_OF_REACH, "too far")
	# Ore at (2,2) is enclosed: diagonal from (1,1) is pinched by (2,1) and (1,2).
	check_eq(Excavation.check_target(map, from, Vector2i(2, 2), 1.0), Excavation.Status.BLOCKED, "no mining through a corner pinch")
	# Long reach still cannot pass through a wall.
	check_eq(Excavation.check_target(map, _at(Vector2i(2, 0)), Vector2i(2, 2), 3.0), Excavation.Status.BLOCKED, "no mining through a wall")
	# Opening one side of the corner allows the diagonal.
	map.set_terrain(Vector2i(1, 2), &"floor")
	check_eq(Excavation.check_target(map, from, Vector2i(2, 2), 1.0), Excavation.Status.HIT, "diagonal around one open corner")
	# Opening the wall allows the straight line.
	map.set_terrain(Vector2i(2, 1), &"floor")
	check_eq(Excavation.check_target(map, _at(Vector2i(2, 0)), Vector2i(2, 2), 3.0), Excavation.Status.HIT, "clear straight line")


func test_off_centre_position_uses_real_line() -> void:
	# Rascal stands near the right edge of his cell: the wall cell two to the right is still
	# behind the adjacent wall.
	var map := _map(["....", ".##.", "...."])
	var from := _at(Vector2i(0, 1)) + Vector2(14, 0)
	check_eq(Excavation.check_target(map, from, Vector2i(1, 1), 1.0), Excavation.Status.HIT, "adjacent wall")
	check_eq(Excavation.check_target(map, from, Vector2i(2, 1), 1.0), Excavation.Status.OUT_OF_REACH, "wall behind wall is out of reach")
	check_eq(Excavation.check_target(map, from, Vector2i(2, 1), 2.0), Excavation.Status.BLOCKED, "and blocked even with long reach")


func test_diagonal_face_is_reachable_when_line_clips_a_corner() -> void:
	# Rascal stands just above the centre of (2,2). The line to the centre of (1,1) clips the
	# solid corner of (2,1), but the face of (1,1) above the open (1,2) is in plain view.
	var map := _map(["....", ".##.", "....", "...."])
	var from := _at(Vector2i(2, 2)) + Vector2(0, -2)
	check_eq(Excavation.check_target(map, from, Vector2i(1, 1), 1.0), Excavation.Status.HIT, "visible diagonal face")
	# Close the open side and it becomes a pinch.
	map.set_terrain(Vector2i(1, 2), &"stone")
	check_eq(Excavation.check_target(map, from, Vector2i(1, 1), 1.0), Excavation.Status.BLOCKED, "pinched diagonal")


func test_reach_is_measured_to_the_nearest_edge() -> void:
	var from := Vector2(48, 48)  # centre of (1,1)
	check_near(Excavation.edge_distance(from, Vector2i(2, 1)), 16.0, 0.01, "adjacent face")
	check_near(Excavation.edge_distance(from, Vector2i(3, 1)), 48.0, 0.01, "two cells away")
	check_near(Excavation.edge_distance(from, Vector2i(1, 1)), 0.0, 0.01, "inside")


func test_directional_targeting() -> void:
	var map := _map([
		"#######",
		"#.....#",
		"#.....#",
		"#..#..B",
		"#######",
	])
	var reach := 1.0
	var c := func(cell: Vector2i) -> Vector2: return _at(cell)
	check_eq(Excavation.find_target(map, c.call(Vector2i(2, 3)), Vector2.RIGHT, reach), Vector2i(3, 3), "wall to the right")
	check_eq(Excavation.find_target(map, c.call(Vector2i(2, 3)), Vector2(1, 0.3), reach), Vector2i(3, 3), "mouse need not be over the tile")
	check_eq(Excavation.find_target(map, c.call(Vector2i(2, 2)), Vector2.UP, reach), null, "wall two cells up is out of reach")
	check_eq(Excavation.find_target(map, c.call(Vector2i(2, 1)), Vector2.UP, reach), Vector2i(2, 0), "wall above")
	check_eq(Excavation.find_target(map, c.call(Vector2i(3, 2)), Vector2.LEFT, reach), null, "open ground: no target")
	check_eq(Excavation.find_target(map, c.call(Vector2i(3, 2)), Vector2.ZERO, reach), null, "no direction: no target")
	check_eq(Excavation.find_target(map, c.call(Vector2i(5, 3)), Vector2.RIGHT, reach), Vector2i(6, 3), "bedrock is returned")
	check_eq(Excavation.check_target(map, c.call(Vector2i(5, 3)), Vector2i(6, 3), reach), Excavation.Status.UNBREAKABLE, "and refused")
	# Exactly into a corner between two walls: the ray takes a wall beside the corner, never the
	# cell beyond it.
	var corner: Variant = Excavation.find_target(map, c.call(Vector2i(1, 1)), Vector2(-1, -1), reach)
	check(corner == Vector2i(0, 1) or corner == Vector2i(1, 0), "corner ray hits a wall beside the corner (%s)" % str(corner))
	# Rascal standing off-centre, close to a wall: still digs the adjacent tile.
	check_eq(Excavation.find_target(map, c.call(Vector2i(4, 2)) + Vector2(-14, 10), Vector2.LEFT, reach), null, "open to the left")
	check_eq(Excavation.find_target(map, c.call(Vector2i(4, 3)) + Vector2(-14, 0), Vector2.LEFT, reach), Vector2i(3, 3), "adjacent while hugging the wall")
	# Every target found is a valid strike target when it is breakable.
	var pick := _pickaxe()
	for dir in [Vector2.RIGHT, Vector2.UP, Vector2(1, -1), Vector2(-0.3, 1)]:
		var from: Vector2 = c.call(Vector2i(4, 3)) + Vector2(-3, 2)
		var t: Variant = Excavation.find_target(map, from, dir, pick.def.reach_tiles)
		if t != null and map.get_terrain(t).excavatable:
			check_eq(Excavation.check_target(map, from, t, pick.def.reach_tiles), Excavation.Status.HIT, "found target %s is strikeable" % str(t))


func test_refused_strikes_change_nothing() -> void:
	var map := _map([".....", "..#.#"])
	var ex := Excavation.new(map, Inventory.new(), CONFIG)
	var pick := _pickaxe()
	var from := _at(Vector2i(1, 1))
	for cell in [Vector2i(0, 0), Vector2i(4, 1), Vector2i(-1, 0)]:
		var r := ex.strike(cell, pick, from)
		check(not r.landed(), "refused %s" % cell)
	check_eq(pick.durability, pick.def.max_durability, "no durability used")
	check_eq(map.get_damage(Vector2i(4, 1)), 0.0, "far wall undamaged")
	check_eq(ex.strike(Vector2i(2, 1), null, from).status, Excavation.Status.NO_TOOL, "no tool")


func test_durability_exhaustion_and_repair() -> void:
	var map := _map(["...", "..H"])
	var ex := Excavation.new(map, Inventory.new(), CONFIG)
	var pick := _custom_tool(1.0, 3)
	var exhausted: Array = []
	var repaired: Array = []
	var on_ex := func(id: StringName) -> void: exhausted.append(id)
	var on_rep := func(id: StringName) -> void: repaired.append(id)
	Events.tool_exhausted.connect(on_ex)
	Events.tool_repaired.connect(on_rep)
	var from := _at(Vector2i(1, 1))
	for i in 3:
		check_eq(ex.strike(Vector2i(2, 1), pick, from).status, Excavation.Status.HIT, "strike %d lands" % (i + 1))
		check_eq(pick.durability, 2 - i, "durability after strike %d" % (i + 1))
	check(not pick.is_usable(), "exhausted at zero")
	var r := ex.strike(Vector2i(2, 1), pick, from)
	check_eq(r.status, Excavation.Status.TOOL_EXHAUSTED, "exhausted tool refuses")
	check_eq(map.get_damage(Vector2i(2, 1)), 3.0, "no damage from exhausted tool")
	check_eq(pick.durability, 0, "not below zero")
	check(pick.def != null, "tool still exists")
	Excavation.repair(pick)
	check_eq(pick.durability, 3, "repaired to full")
	check_eq(ex.strike(Vector2i(2, 1), pick, from).status, Excavation.Status.HIT, "usable after repair")
	Events.tool_exhausted.disconnect(on_ex)
	Events.tool_repaired.disconnect(on_rep)
	check_eq(exhausted, [&"test_pick"], "tool_exhausted emitted once")
	check_eq(repaired, [&"test_pick"], "tool_repaired emitted")


func test_tool_stats_are_data_driven() -> void:
	var map := _map(["...", "..#", "..H", "..#"])
	var ex := Excavation.new(map, Inventory.new(), CONFIG)
	var strong := _custom_tool(2.0, 50)
	var counts := []
	for cell in [Vector2i(2, 1), Vector2i(2, 2)]:
		var n := 0
		while map.is_solid(cell) and n < 20:
			ex.strike(cell, strong, _at(Vector2i(1, cell.y)))
			n += 1
		counts.append(n)
	check_eq(counts, [2, 4], "power 2: stone 2 strikes, hard rock 4")
	var odd := _custom_tool(3.0, 50)
	var n2 := 0
	while map.is_solid(Vector2i(2, 3)) and n2 < 20:
		ex.strike(Vector2i(2, 3), odd, _at(Vector2i(1, 3)))
		n2 += 1
	check_eq(n2, Defs.terrain(&"stone").strikes_needed(3.0), "matches TerrainDef.strikes_needed")
	check_eq(strong.durability, 44, "durability per landed strike")


func test_work_hook() -> void:
	var map := _map(["...", "..#"])
	var ex := Excavation.new(map, Inventory.new(), CONFIG)
	var pick := _pickaxe()
	var from := _at(Vector2i(1, 1))
	check_eq(ex.strike(Vector2i(2, 1), pick, from).status, Excavation.Status.HIT, "work available without survival")
	var stats := FakeStats.new()
	add_child(stats)
	stats.add_to_group(&"player_stats")
	stats.allow = false
	var r := ex.strike(Vector2i(2, 1), pick, from)
	check_eq(r.status, Excavation.Status.NO_WORK, "survival can refuse work")
	check_eq(map.get_damage(Vector2i(2, 1)), 1.0, "no damage when refused")
	check_eq(pick.durability, pick.def.max_durability - 1, "no durability when refused")
	stats.allow = true
	check_eq(ex.strike(Vector2i(2, 1), pick, from).status, Excavation.Status.HIT, "allowed again")
	check_eq(stats.requested, [CONFIG.work_per_strike, CONFIG.work_per_strike], "asked for work per strike")
	# Out-of-reach swings never ask for work.
	ex.strike(Vector2i(0, 0), pick, from)
	check_eq(stats.requested.size(), 2, "refused targets cost no work")
	stats.queue_free()


func test_strike_events() -> void:
	var map := _map(["...", "..#"])
	var ex := Excavation.new(map, Inventory.new(), CONFIG)
	var struck: Array = []
	var broken: Array = []
	var on_struck := func(c: Vector2i, cat: StringName, stage: int) -> void: struck.append([c, cat, stage])
	var on_broken := func(c: Vector2i, id: StringName) -> void: broken.append([c, id, map.is_solid(c)])
	Events.tile_struck.connect(on_struck)
	Events.tile_broken.connect(on_broken)
	for i in 4:
		ex.strike(Vector2i(2, 1), _pickaxe(), _at(Vector2i(1, 1)))
	Events.tile_struck.disconnect(on_struck)
	Events.tile_broken.disconnect(on_broken)
	var c := Vector2i(2, 1)
	check_eq(struck, [[c, &"stone", 1], [c, &"stone", 2], [c, &"stone", 3], [c, &"stone", 4]], "tile_struck stages")
	check_eq(broken, [[c, &"stone", false]], "tile_broken once, after the cell opened")
