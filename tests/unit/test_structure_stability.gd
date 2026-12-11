extends TestCase
## Supports and cave-ins, simulation only (StabilityMap, CaveInSystem): thresholds, natural
## passages, supports, telegraph and collapse, reinforcement, support removal, overlapping zones,
## collapses that block a passage, and the safe-tile search.

const CONFIG := preload("res://data/config/structure.tres")
const LEGEND := { ".": &"floor", "#": &"stone" }
# Natural corridor on row 1; a solid column below it to dig into (x = 5).
const SHAFT := [
	"###########",
	"#.........#",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
]
# Two natural corridors (rows 1 and 11) with ten rows of rock between them.
const BRIDGE := [
	"###########",
	"#.........#",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"#.........#",
	"###########",
]

var systems: Array[CaveInSystem] = []
var warnings: Array = []
var cancelled: Array = []
var happened: Array = []


func _listen() -> void:
	warnings.clear()
	cancelled.clear()
	happened.clear()
	Events.collapse_warning.connect(_on_warning)
	Events.collapse_cancelled.connect(_on_cancelled)
	Events.collapse_happened.connect(_on_happened)


func _unlisten() -> void:
	Events.collapse_warning.disconnect(_on_warning)
	Events.collapse_cancelled.disconnect(_on_cancelled)
	Events.collapse_happened.disconnect(_on_happened)


func _on_warning(cells: Array[Vector2i], seconds: float) -> void:
	warnings.append([cells.duplicate(), seconds])


func _on_cancelled(cells: Array[Vector2i]) -> void:
	cancelled.append(cells.duplicate())


func _on_happened(cells: Array[Vector2i]) -> void:
	happened.append(cells.duplicate())


## Sounds triggered through Events would still be playing when the runner quits (Godot reports
## leaked playbacks), so every test ends by stopping them.
func _silence() -> void:
	for sys in systems:
		sys.cancel_all()  # pending warnings would otherwise keep the rumble alive into later tests
	systems.clear()
	for p in Audio.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D:
			p.stop()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _system(rows: Array) -> CaveInSystem:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	var sys := CaveInSystem.new(map, CONFIG)
	systems.append(sys)
	return sys


## Digs the shaft below the corridor, rows 2 .. 1 + depth (depth 1 = the tile right below).
func _dig(sys: CaveInSystem, depths: Array) -> void:
	for d: int in depths:
		sys.terrain.set_terrain(Vector2i(5, 1 + d), &"floor")
	sys.refresh()


func _cell(depth: int) -> Vector2i:
	return Vector2i(5, 1 + depth)


func test_distance_thresholds() -> void:
	var sys := _system(SHAFT)
	_dig(sys, [1, 2, 3, 4])
	for d in [1, 2, 3, 4]:
		check_eq(sys.stability.distance(_cell(d)), d, "dug tile %d steps from the corridor" % d)
	for d in [1, 2, 3]:
		check_eq(sys.stability.level(_cell(d)), StabilityMap.Level.STABLE, "%d tiles out is stable" % d)
	check_eq(sys.stability.level(_cell(4)), StabilityMap.Level.UNSTABLE, "4 tiles out is unstable")
	check(sys.zones.is_empty(), "unstable alone starts no cave-in")
	_listen()
	_dig(sys, [5])
	_unlisten()
	check_eq(sys.stability.level(_cell(5)), StabilityMap.Level.CRITICAL, "5 tiles out is critical")
	check_eq(sys.zones.size(), 1, "critical tile starts a cave-in")
	var expected: Array[Vector2i] = [_cell(4), _cell(5)]
	check_eq(sys.zones[0].cells, expected, "the unstable tile joined to it comes down too")
	check_eq(warnings.size(), 1, "one collapse_warning")
	check_near(warnings[0][1], CONFIG.warning_seconds, 0.001, "warning lasts warning_seconds")
	check_near(CONFIG.warning_seconds, 3.0, 0.001, "about three seconds of warning")
	await _silence()


func test_natural_passages_are_stable() -> void:
	var sys := _system(SHAFT)
	for x in range(1, 10):
		check_eq(sys.stability.level(Vector2i(x, 1)), StabilityMap.Level.STABLE, "natural corridor tile %d stable" % x)
		check_eq(sys.stability.distance(Vector2i(x, 1)), 0, "natural corridor is an anchor")
	check_eq(sys.stability.level(Vector2i(5, 5)), StabilityMap.Level.SOLID, "rock has no stability level")
	# Generated caves list their natural cells in metadata.
	var cave := CaveGenerator.generate(4242)
	var csys := CaveInSystem.new(cave, CONFIG)
	systems.append(csys)
	var natural: Array = cave.metadata["natural_open_cells"]
	check(csys.stability.dug_cells().is_empty(), "a fresh cave has no dug tiles")
	check(csys.zones.is_empty(), "a fresh cave has no cave-ins")
	check(csys.stability.is_natural(natural[0]), "generated natural cells read from metadata")
	await _silence()


func test_support_braces_and_cancels_cave_in() -> void:
	var sys := _system(SHAFT)
	_dig(sys, [1, 2, 3, 4, 5])
	check_eq(sys.zones.size(), 1, "cave-in pending")
	var announced: Array[Vector2i] = sys.zones[0].announced.duplicate()
	_listen()
	sys.advance(1.0)
	check(sys.place_support(_cell(4)), "support placed on open ground")
	_unlisten()
	check(sys.zones.is_empty(), "support in time calls the cave-in off")
	check_eq(cancelled.size(), 1, "collapse_cancelled emitted")
	check(cancelled.size() == 1 and cancelled[0] == announced, "cancelled with the announced cells")
	check_eq(sys.stability.distance(_cell(5)), 1, "tile beside the support is 1 step away")
	sys.advance(5.0)
	check(not sys.terrain.is_solid(_cell(5)), "nothing collapsed")
	check(not sys.place_support(_cell(4)), "one support per tile")
	check(not sys.place_support(Vector2i(5, 9)), "no support inside rock")
	# A support extends the dig: 3 more tiles past it are stable.
	_dig(sys, [6, 7])
	check_eq(sys.stability.level(_cell(7)), StabilityMap.Level.STABLE, "3 tiles past the support is stable")
	_dig(sys, [8])
	check_eq(sys.stability.level(_cell(8)), StabilityMap.Level.UNSTABLE, "4 past the support is unstable")
	await _silence()


func test_collapse_after_warning_makes_rubble() -> void:
	var sys := _system(SHAFT)
	_dig(sys, [1, 2, 3, 4, 5])
	_listen()
	sys.advance(CONFIG.warning_seconds - 0.1)
	check(not sys.terrain.is_solid(_cell(5)), "still open just before the time is up")
	check(happened.is_empty(), "no collapse yet")
	sys.advance(0.2)
	_unlisten()
	for d in [4, 5]:
		check_eq(sys.terrain.get_terrain(_cell(d)).id, &"rubble", "tile %d became rubble" % d)
	check_eq(happened.size(), 1, "collapse_happened once")
	check(sys.zones.is_empty(), "zone resolved")
	var rubble := Defs.terrain(&"rubble")
	check(rubble.drop_item == null and not rubble.mineral, "rubble is resource-free")
	check(rubble.excavatable and rubble.hardness < Defs.terrain(&"stone").hardness, "rubble is soft and diggable")
	check_eq(sys.stability.level(_cell(3)), StabilityMap.Level.STABLE, "tile beside the rubble stays stable")
	# Digging the rubble out reopens the tunnel, with the same rules as before.
	sys.terrain.set_terrain(_cell(4), &"floor")
	sys.refresh()
	check_eq(sys.stability.level(_cell(4)), StabilityMap.Level.STABLE, "dug rubble is braced by the rubble beyond it")
	await _silence()


func test_partial_reinforcement_keeps_the_rest_falling() -> void:
	# Corridor, a shaft 1..5 (critical) and a side branch from tile 4 (unstable/critical).
	var sys := _system(SHAFT)
	_dig(sys, [1, 2, 3, 4])
	sys.terrain.set_terrain(Vector2i(6, 5), &"floor")  # beside tile 4: distance 4 (diag from 3)
	sys.terrain.set_terrain(Vector2i(7, 5), &"floor")  # distance 5: critical
	sys.terrain.set_terrain(Vector2i(4, 5), &"floor")
	sys.terrain.set_terrain(Vector2i(3, 5), &"floor")  # distance 5: critical
	sys.terrain.set_terrain(Vector2i(2, 5), &"floor")
	sys.terrain.set_terrain(Vector2i(1, 5), &"floor")
	sys.refresh()
	check_eq(sys.zones.size(), 1, "one joined cave-in")
	_listen()
	sys.advance(1.0)
	# Brace the right branch only.
	sys.place_support(Vector2i(7, 5))
	_unlisten()
	check_eq(sys.zones.size(), 1, "left branch still critical: cave-in continues")
	var z := sys.zones[0]
	check(not z.has(Vector2i(7, 5)) and not z.has(Vector2i(6, 5)), "braced tiles dropped from the cave-in")
	check(not z.has(_cell(4)) and not z.has(Vector2i(4, 5)), "tiles now within 3 of the support are spared")
	check(z.has(Vector2i(2, 5)) and z.has(Vector2i(1, 5)), "unbraced critical tiles still falling")
	check_near(z.time_left, CONFIG.warning_seconds - 1.0, 0.01, "keeps the time it had left")
	check(cancelled.size() == 1 and warnings.size() == 1, "old warning cancelled and the rest re-announced")
	await _silence()


func test_removing_a_support_starts_cave_in() -> void:
	var sys := _system(SHAFT)
	_dig(sys, [1, 2, 3])
	sys.place_support(_cell(3))
	_dig(sys, [4, 5, 6])
	check(sys.zones.is_empty(), "supported shaft is safe")
	check(not sys.removal_is_unsafe(_cell(6)) and sys.removal_is_unsafe(_cell(3)), "knows which support holds the roof")
	_listen()
	check(sys.remove_support(_cell(3)), "support taken down")
	_unlisten()
	check_eq(sys.zones.size(), 1, "taking it down starts a cave-in")
	check(sys.zones[0].has(_cell(6)) and sys.zones[0].has(_cell(5)), "the tiles it held are falling")
	check(not sys.zones[0].has(_cell(3)), "stable tiles are spared")
	check_eq(warnings.size(), 1, "with the usual warning")
	check(not sys.remove_support(_cell(3)), "can't take down what isn't there")
	await _silence()


func test_breaking_a_support_on_purpose_collapses_instantly() -> void:
	var sys := _system(SHAFT)
	_dig(sys, [1, 2, 3])
	sys.place_support(_cell(3))
	_dig(sys, [4, 5, 6])
	_listen()
	check(sys.remove_support(_cell(3), true), "support broken")
	_unlisten()
	check(warnings.is_empty(), "no warning")
	check(sys.zones.is_empty(), "nothing left pending")
	for d in [5, 6]:
		check_eq(sys.terrain.get_terrain(_cell(d)).id, &"rubble", "tile %d fell at once" % d)
	check_eq(happened.size(), 1, "collapse_happened emitted")
	check(cancelled.is_empty(), "no stray cancel")
	await _silence()


func test_overlapping_zones_each_get_full_warning() -> void:
	var sys := _system(SHAFT)
	_dig(sys, [1, 2, 3, 4, 5])
	var first := sys.zones[0]
	sys.advance(2.0)
	_dig(sys, [6])  # new critical ground beside a cave-in that is already falling
	check_eq(sys.zones.size(), 2, "a second cave-in")
	var second := sys.zones[1]
	check(not second.has(_cell(5)) and second.has(_cell(6)), "a tile belongs to only one cave-in")
	check_near(second.time_left, CONFIG.warning_seconds, 0.001, "new tiles get the whole warning")
	check_near(first.time_left, CONFIG.warning_seconds - 2.0, 0.001, "first keeps its own timer")
	sys.advance(1.1)
	check_eq(sys.terrain.get_terrain(_cell(5)).id, &"rubble", "first came down on time")
	check(not sys.terrain.is_solid(_cell(6)), "second still waiting")
	# The first cave-in's rubble now braces tile 6, so the second is called off.
	check(sys.zones.is_empty(), "rubble from the first braces the second: called off")
	check_eq(sys.stability.level(_cell(6)), StabilityMap.Level.STABLE, "tile beside the rubble is stable")
	sys.advance(CONFIG.warning_seconds)
	check(not sys.terrain.is_solid(_cell(6)), "tile 6 never collapsed")
	await _silence()


func test_collapse_blocking_a_passage_does_not_chain() -> void:
	var sys := _system(BRIDGE)
	for y in [2, 3, 4, 5, 10, 9, 8, 7]:
		sys.terrain.set_terrain(Vector2i(5, y), &"floor")
	sys.refresh()
	check(sys.zones.is_empty(), "both ends dug to 4 tiles: unstable, no cave-in")
	sys.terrain.set_terrain(Vector2i(5, 6), &"floor")  # breaks through: 5 tiles from both corridors
	sys.refresh()
	check_eq(sys.zones.size(), 1, "the middle starts to fall")
	sys.advance(CONFIG.warning_seconds + 0.1)
	for y in [5, 6, 7]:
		check_eq(sys.terrain.get_terrain(Vector2i(5, y)).id, &"rubble", "row %d blocked by rubble" % y)
	check(sys.zones.is_empty(), "no chain of cave-ins beyond the blockage")
	for y in [2, 3, 4, 8, 9, 10]:
		check_eq(sys.stability.level(Vector2i(5, y)), StabilityMap.Level.STABLE, "row %d stable after the collapse" % y)
	var near_side := {}
	for y in range(0, 5):
		for x in 11:
			near_side[Vector2i(x, y)] = true
	var walk: Variant = CaveInSystem.find_safe_cell(sys.terrain, Vector2i(5, 4), near_side, 30)
	check(walk == null, "open ground no longer reaches the far side through the rubble")
	await _silence()


func test_safe_cell_search_follows_open_ground() -> void:
	# Pocket P (x=1) is next to the far room through a one-tile wall, but only reachable the long way.
	var rows := [
		"#######",
		"#.#...#",
		"#.#...#",
		"#.....#",
		"#######",
	]
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	var avoid := { Vector2i(1, 1): true, Vector2i(1, 2): true }
	var safe: Variant = CaveInSystem.find_safe_cell(map, Vector2i(1, 1), avoid, 10)
	check_eq(safe, Vector2i(1, 3), "nearest along open ground, not through the wall to (3, 1)")
	var explored := func(c: Vector2i) -> bool: return c.x <= 2
	avoid[Vector2i(1, 3)] = true
	safe = CaveInSystem.find_safe_cell(map, Vector2i(1, 1), avoid, 10, explored)
	check_eq(safe, Vector2i(2, 3), "never into unexplored ground")
	var none: Variant = CaveInSystem.find_safe_cell(map, Vector2i(1, 1), avoid, 10, func(c: Vector2i) -> bool: return c.x == 1)
	check(none == null, "null when nowhere explored and safe")
	var sealed := TerrainMap.from_rows(PackedStringArray(["###", "#.#", "###"]), LEGEND)
	check(CaveInSystem.find_safe_cell(sealed, Vector2i(1, 1), { Vector2i(1, 1): true }, 10) == null, "null when sealed in")
	await _silence()


func test_diagonal_cracks_do_not_carry_stability() -> void:
	# Tile T touches the corridor only diagonally through a crack between two solid tiles.
	var rows := [
		"#####",
		"#.###",
		"##.##",
		"#####",
	]
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	map.set_terrain(Vector2i(2, 2), &"stone")
	var sys := CaveInSystem.new(map, CONFIG)
	systems.append(sys)
	map.set_terrain(Vector2i(2, 2), &"floor")
	sys.refresh()
	check_eq(sys.stability.distance(Vector2i(2, 2)), StabilityMap.UNREACHABLE, "no bracing through a diagonal crack")
	await _silence()
