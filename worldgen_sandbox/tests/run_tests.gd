extends SceneTree
## godot --headless -s res://tests/run_tests.gd [-- --suite=levels|collapse|water|checker|gen]

const W := preload("res://sim/voxel_world.gd")
const Rules := preload("res://sim/move_rules.gd")
const Nav := preload("res://sim/nav.gd")
const Shots := preload("res://sim/projectiles.gd")
const Mining := preload("res://sim/mining.gd")
const Structure := preload("res://sim/structure.gd")
const Water := preload("res://sim/water.gd")
const Proofs := preload("res://gen/proof_layouts.gd")
const Rooms := preload("res://gen/room_templates.gd")
const Generator := preload("res://gen/world_generator.gd")
const Validator := preload("res://check/validator.gd")
const Walls := preload("res://view/wall_visuals.gd")

var checks := 0
var failures := 0
var current := ""


func _init() -> void:
	var suite := "all"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suite = a.trim_prefix("--suite=")
	var ran := 0
	for method in get_script().get_script_method_list():
		var n: String = method.name
		if n.begins_with("test_") and (suite == "all" or n.begins_with("test_%s_" % suite)):
			current = n
			call(n)
			ran += 1
	print("%s: %d tests, %d checks, %d failures" % [suite, ran, checks, failures])
	quit(1 if failures > 0 or ran == 0 else 0)


func ok(value: bool, what: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL %s: %s" % [current, what])


func eq(got: Variant, want: Variant, what: String) -> void:
	ok(got == want, "%s (got %s, want %s)" % [what, got, want])


func codes(m: Dictionary) -> Array:
	var out := []
	for f in Validator.check(m).findings:
		if not out.has(f.code):
			out.append(f.code)
	return out


func kinds(path: Dictionary) -> Array:
	return path.steps.map(func(s: Dictionary) -> StringName: return s.kind)


# --- Levels: town balcony and cave proof ------------------------------------------------------

func test_levels_town_under_and_over() -> void:
	var m := Proofs.town()
	var w: W = m.world
	eq(Validator.check(m).findings, [], "town has no findings")
	var under := Vector3i(5, 4, 1)
	var over := Vector3i(5, 4, 3)
	eq(w.floors(5, 4), [1, 3], "one column, two floors")
	# Straight through beneath the balcony, at street level the whole way.
	var street := Nav.path(w, Vector3i(2, 4, 1), Vector3i(8, 4, 1), Rules.player())
	ok(street.ok, "can walk under the balcony")
	eq(street.steps.size(), 7, "and it is a straight line")
	for s in street.steps:
		eq(s.cell.z, 1, "stays on the street")
	# Getting on top means using the stairs, even though it is the same tile.
	var up := Nav.path(w, under, over, Rules.player())
	ok(up.ok, "can reach the balcony")
	eq(kinds(up).count(&"stair"), 3, "by climbing both stairs")
	ok(up.steps.size() > 8, "not straight up through the deck")
	ok(Nav.path(w, over, under, Rules.player()).ok, "and back down")
	for s: Vector3i in Validator.stairs(w):
		w.set_v(s, W.AIR)
	ok(not Nav.path(w, under, over, Rules.player()).ok, "no stairs, no balcony")


func test_levels_projectiles() -> void:
	var m := Proofs.town()
	var w: W = m.world
	var t: Dictionary = m.targets
	var aim := Vector2(5.5, 4.5)
	eq(Shots.fire_level(w, Vector3i(1, 4, 1), aim, 12, t).id, "street dummy", "street shot hits the street dummy")
	eq(Shots.fire_level(w, Vector3i(8, 4, 3), aim, 12, t).id, "balcony dummy", "balcony shot hits the balcony dummy")
	var only_top := {Vector3i(5, 4, 3): "balcony dummy"}
	var only_street := {Vector3i(5, 4, 1): "street dummy"}
	ok(Shots.fire_level(w, Vector3i(1, 4, 1), aim, 12, only_top).hit != &"target", "street shot passes under the balcony dummy")
	ok(Shots.fire_level(w, Vector3i(8, 4, 3), aim, 12, only_street).hit != &"target", "balcony shot passes over the street dummy")
	var blocked := Shots.fire_at(w, Vector3i(5, 4, 1), Vector3i(5, 4, 3), 12, only_top)
	eq([blocked.hit, blocked.cell], [&"wall", Vector3i(5, 4, 2)], "the deck stops a shot straight up")
	eq(Shots.fire_at(w, Vector3i(5, 4, 3), Vector3i(5, 4, 1), 12, only_street).hit, &"wall", "and straight down")
	eq(Shots.fire_at(w, Vector3i(5, 8, 1), Vector3i(5, 5, 3), 12, {Vector3i(5, 5, 3): "edge"}).id, "edge", "an open angle from the street can hit someone at the balcony edge")


func test_levels_mining_targets() -> void:
	var m := Generator.generate(4)
	# A small pit: a deck over a trench with rock walls on both levels.
	var w := W.new(Vector3i(9, 7, 8), W.STONE)
	var Compiler := preload("res://gen/layout_compiler.gd")
	Compiler.seal(w, true, true)
	Compiler.stamp(w, {
		"floor": ["#########", "#########", "##22022##", "##22022##", "##22022##", "#########", "#########"],
		"deck": ["         ", "         ", "         ", "    =    ", "         ", "         ", "         "],
		"deck_level": 2}, Vector2i.ZERO, 1)
	var mining := Mining.new(w, Structure.new(w))
	var under := Vector3i(4, 3, 1)
	var over := Vector3i(4, 3, 3)
	eq(mining.target(under, Vector2i(3, 3)).cell, Vector3i(3, 3, 1), "under the bridge you mine the trench wall")
	ok(mining.target(under, Vector2i(3, 3)).ok, "and it is minable")
	eq(mining.target(over, Vector2i(3, 3)).reason, "nothing to mine on this level", "on the bridge the same tile is open floor")
	var roof := mining.target(under, Vector2i(4, 3), 1)
	eq([roof.ok, roof.cell], [false, Vector3i(4, 3, 2)], "a deck overhead is never mined by accident or on purpose")
	var side := mining.target(Vector3i(3, 3, 3), Vector2i(2, 3))
	ok(not side.ok, "open tile beside you is not a target")
	for n in 4:
		mining.strike(under, Vector2i(3, 3))
	eq(w.get_v(Vector3i(3, 3, 1)), W.AIR, "trench wall broke")
	eq(w.get_v(Vector3i(3, 3, 2)), W.STONE, "the floor above it did not")
	eq(w.get_v(Vector3i(4, 3, 2)), W.PLANK, "nor the bridge")
	ok(w.standable(Vector3i(3, 3, 3)), "still walkable on top")
	ok(not m.is_empty(), "generator still works alongside")


func test_levels_cave_stairs_and_jump() -> void:
	var m := Proofs.cave()
	var w: W = m.world
	var r := Validator.check(m)
	eq(r.findings, [], "cave has no findings")
	ok(r.stats.exit_needs_jump, "the exit needs the jump")
	var p := Nav.path(w, m.start, m.exit, Rules.player())
	eq(kinds(p).count(&"jump"), 1, "exactly one jump")
	ok(kinds(p).has(&"stair"), "and the stairs")
	eq(p.steps[-1].cell.z - p.steps[0].cell.z, 1, "ends one level up")
	ok(Nav.path(w, Vector3i(8, 6, 1), m.start, Rules.player()).ok, "you can climb out of the basin")


func test_levels_visual_height_is_separate() -> void:
	# Changing how tall walls are drawn must not be able to change the simulation.
	for dir in ["res://sim", "res://gen", "res://check"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				ok(not FileAccess.get_file_as_string(dir + "/" + f).contains("preload(\"res://view"), "%s does not load view code" % f)
	var m := Proofs.town()
	var before: String = m.world.digest()
	var route := Nav.path(m.world, m.start, Vector3i(5, 4, 3), Rules.player())
	var short := Walls.new()
	short.scale = 0.0
	var tall := Walls.new()
	tall.scale = 3.0
	ok(tall.pixels(W.BRICK, 20.0) > short.pixels(W.BRICK, 20.0), "drawn heights differ")
	eq(m.world.digest(), before, "terrain is untouched")
	eq(Nav.path(m.world, m.start, Vector3i(5, 4, 3), Rules.player()), route, "route is untouched")


# --- Water --------------------------------------------------------------------------------------

func test_water_collects_from_above() -> void:
	var m := Proofs.cave()
	var w: W = m.world
	for n in 30:
		w.water[w.idx(m.spring)] += 1
		Water.step(w)
	ok(Water.settle(w) >= 0, "water settles")
	eq(w.water_total(), 30, "no unit lost")
	var basin := 0
	for i in w.water.size():
		if w.water[i] > 0 and w.cell_of(i).z == 1:
			basin += w.water[i]
	eq(basin, 30, "all of it ends up on the basin level")
	eq(Water.step(w), 0, "and stays there")


func test_water_runs_off_a_bridge() -> void:
	var m := Proofs.town()
	var w: W = m.world
	var deck := Vector3i(5, 4, 3)
	w.water[w.idx(deck)] = 3
	Water.step(w)
	eq(w.water[w.idx(Vector3i(5, 4, 1))], 0, "water does not pass through the deck")
	ok(Water.settle(w) >= 0, "settles")
	eq(w.water_total(), 3, "conserved")
	eq(w.water[w.idx(deck)], 0, "deck drained over its edge")


# --- Collapse -----------------------------------------------------------------------------------

func _solid_room() -> W:
	var w := W.new(Vector3i(16, 12, 9), W.STONE)
	preload("res://gen/layout_compiler.gd").seal(w, true, true)
	return w


## An upper hall with its floor at level 4, over solid rock.
func _with_hall(w: W) -> void:
	for y in range(2, 10):
		for x in range(2, 14):
			for z in range(4, 7):
				w.set_v(Vector3i(x, y, z), W.AIR)
				w.natural[w.idx(Vector3i(x, y, z))] = 1


func test_collapse_floating_is_instant() -> void:
	var w := _solid_room()
	_with_hall(w)
	# A two-high pillar in the hall with a wide cap that doesn't reach the ceiling.
	for c: Vector3i in [Vector3i(6, 5, 4), Vector3i(6, 5, 5), Vector3i(5, 5, 5), Vector3i(7, 5, 5)]:
		w.set_v(c, W.STONE)
	var s := Structure.new(w)
	var mining := Mining.new(w, s)
	var before := w.matter_count()
	var events := []
	for n in 4:
		var hit := mining.strike(Vector3i(6, 4, 4), Vector2i(6, 5))
		ok(hit.ok, "pillar can be struck")
		if n < 3:
			eq(hit.events, [], "nothing falls while it still stands")
		events = hit.events
	eq(events.size(), 1, "the cap falls in the same strike that frees it")
	eq(events[0].kind, &"floating", "as a floating collapse")
	eq(events[0].blocks, 3, "all three blocks")
	ok(s.pending.is_empty(), "with no timer")
	for x in [5, 6, 7]:
		eq(w.get_v(Vector3i(x, 5, 4)), W.RUBBLE, "now rubble on the hall floor")
		eq(w.get_v(Vector3i(x, 5, 5)), W.AIR, "nothing left hanging")
		eq(events[0].lowered[Vector2i(x, 5)], 1, "its top dropped a level")
	eq(w.matter_count(), before - 1, "only the mined block is gone")


func test_collapse_attached_blocks_do_not_fall() -> void:
	var w := _solid_room()
	_with_hall(w)
	# A ledge sticking out of the hall wall: no block below it, but not floating.
	for x in [2, 3, 4]:
		w.set_v(Vector3i(x, 5, 5), W.STONE)
	var s := Structure.new(w)
	eq(s.remove_block(Vector3i(4, 5, 5)), [], "shortening a ledge drops nothing")
	eq(w.get_v(Vector3i(3, 5, 5)), W.STONE, "the rest still holds")
	var ev := s.remove_block(Vector3i(2, 5, 5))
	eq(ev.size(), 1, "cutting it at the wall does")
	eq(w.get_v(Vector3i(3, 5, 4)), W.RUBBLE, "and it lands on the floor")


func test_collapse_bridge_falls_when_cut_loose() -> void:
	var m := Proofs.town()
	var w: W = m.world
	var s := Structure.new(w)
	var ev := []
	# Cut the stairs and building away from the deck: it drops to the street at once.
	for c: Vector3i in [Vector3i(9, 4, 2), Vector3i(9, 4, 1)]:
		ev.append_array(s.remove_block(c))
	eq(w.get_v(Vector3i(5, 4, 2)), W.PLANK, "the building still carries it")
	for x in range(3, 9):
		ev.append_array(s.remove_block(Vector3i(x, 3, 2)))
	eq(ev.filter(func(e: Dictionary) -> bool: return e.blocks == 12).size(), 1, "all twelve planks fall together")
	eq(w.get_v(Vector3i(5, 4, 1)), W.RUBBLE, "onto the street")


## Digs a 9x1 tunnel at level 2 under the hall and returns the structure.
func _undermine(w: W) -> Structure:
	var s := Structure.new(w)
	# The tunnel's mouth is a natural passage.
	var mouth := Vector3i(2, 5, 2)
	w.set_v(mouth, W.AIR)
	w.natural[w.idx(mouth)] = 1
	for x in range(3, 9):
		eq(s.remove_block(Vector3i(x, 5, 2)), [], "digging alone drops nothing at once")
	return s


func test_collapse_small_one_lowers_ground_above() -> void:
	var w := _solid_room()
	_with_hall(w)
	w.water[w.idx(Vector3i(8, 5, 4))] = 2
	var s := _undermine(w)
	var before := w.matter_count()
	eq(s.dug[Vector3i(7, 5, 2)], 5, "fifth step from support is critical")
	eq(s.pending.size(), 3, "critical tiles and the joined unstable one are at risk")
	eq(s.tick(2.9), [], "V11's three-second warning holds")
	eq(w.floors(8, 5), [2, 4], "hall floor still at level 4")
	var ev := s.tick(0.2)
	eq(ev.size(), 1, "then the roof comes down")
	eq(ev[0].kind, &"roof", "as a roof collapse")
	for x in [6, 7, 8]:
		eq(ev[0].lowered.get(Vector2i(x, 5)), 1, "ground above sinks one level")
		eq(w.floors(x, 5), [3], "hall floor there is now level 3 and the tunnel is closed")
	for x in [3, 4, 5]:
		eq(w.floors(x, 5), [2, 4], "the supported stretch is unchanged")
	eq(w.floors(7, 4), [4], "and so is the hall beside it")
	eq(w.matter_count(), before, "ground moved, none vanished")
	eq(w.water_total(), 2, "water conserved")
	ok(Water.settle(w) >= 0, "water settles again")
	eq(w.water[w.idx(Vector3i(6, 5, 3))] + w.water[w.idx(Vector3i(7, 5, 3))] + w.water[w.idx(Vector3i(8, 5, 3))], 2, "in the new hollow")
	eq(w.settle_body(Vector3i(7, 5, 4)), Vector3i(7, 5, 3), "someone standing above drops with it")
	ok(w.standable(w.settle_body(Vector3i(7, 5, 2))), "someone underneath is pushed somewhere standable")
	eq(s.tick(10.0), [], "it doesn't set off another one")


func test_collapse_support_prevents_it() -> void:
	var w := _solid_room()
	_with_hall(w)
	var s := _undermine(w)
	ok(s.place_support(Vector3i(7, 5, 2)), "support goes up during the warning")
	ok(s.pending.is_empty(), "warning called off")
	eq(s.tick(10.0), [], "roof holds")
	var ev := s.remove_support(Vector3i(7, 5, 2))
	eq(ev.size(), 1, "pulling a load-bearing support drops it at once, as in V11")
	eq(w.floors(7, 5), [3], "ground lowered")


func test_collapse_solid_rock_fills_instead() -> void:
	var w := _solid_room()
	var s := _undermine(w)
	var ev := s.tick(3.1)
	eq(ev.size(), 1, "roof falls")
	ok(ev[0].lowered.is_empty(), "nothing above to lower")
	eq(w.get_v(Vector3i(8, 5, 2)), W.RUBBLE, "the hole fills with rubble")


func test_collapse_can_break_stairs_above() -> void:
	var m := Proofs.cave()
	var w: W = m.world
	var stair := Vector3i(1, 4, 2)
	eq(Validator.stair_problem(w, stair), "", "stair starts fine")
	# Same shift a roof collapse makes, one level down, under the stair only.
	w.set_v(stair, W.AIR)
	w.set_v(stair - W.UP, W.STAIR)
	w.stair_dir[w.idx(stair - W.UP)] = w.stair_dir[w.idx(stair)]
	ok(codes(m).has(&"broken_stairs"), "a sunk stair is reported")


# --- The checker must catch broken maps -----------------------------------------------------------

func test_checker_unreachable_exit() -> void:
	var m := Proofs.cave()
	for z in range(1, 7):
		for x in range(6, 8):
			for y in range(1, 4):
				m.world.set_v(Vector3i(x, y, z), W.STONE)
	eq(codes(m), [&"unreachable_exit"], "a walled-off exit")


func test_checker_jump_too_wide() -> void:
	var m := Proofs.cave()
	for y in range(1, 4):
		for z in range(1, 5):
			m.world.set_v(Vector3i(7, y, z), W.AIR)
	var r := Validator.check(m)
	var hits: Array = r.findings.filter(func(f: Dictionary) -> bool: return f.code == &"impossible_jump")
	eq(hits.size(), 1, "a two-tile gap is reported once")
	if hits.size() == 1:
		ok(hits[0].detail.contains("clears 2 tiles (player: 1)"), "with its size: %s" % hits[0].detail)
	var better := Rules.player()
	better.jump_gap = 2
	eq(Validator.check(m, better).findings, [], "a body that jumps two tiles has no problem")


func test_checker_ledge_too_high() -> void:
	var m := Proofs.cave()
	for s: Vector3i in Validator.stairs(m.world):
		if s.y == 4:
			m.world.set_v(s, W.AIR)
	var r := Validator.check(m)
	ok(r.findings.any(func(f: Dictionary) -> bool: return f.code == &"impossible_jump" and f.detail.contains("climbs")), "a missing stair becomes an impossible climb")


func test_checker_broken_stairs() -> void:
	var cases := {
		"nothing under the stair": [Vector3i(9, 4, 1), W.AIR],
		"no headroom above the stair": [Vector3i(9, 4, 3), W.BRICK],
		"the top leads nowhere": [Vector3i(8, 4, 2), W.AIR],
		"the foot leads nowhere": [Vector3i(10, 4, 1), W.AIR],
	}
	for why: String in cases:
		var m := Proofs.town()
		m.world.set_v(cases[why][0], cases[why][1])
		eq(Validator.stair_problem(m.world, Vector3i(9, 4, 2)), why, why)
		ok(codes(m).has(&"broken_stairs"), "reported: " + why)


func test_checker_trap_and_floating_and_water() -> void:
	var m := Proofs.cave()
	m.world.set_v(Vector3i(5, 5, 1), W.STONE)
	ok(codes(m).has(&"trap"), "a basin with no stair out is a trap")
	m = Proofs.town()
	m.world.set_v(Vector3i(12, 7, 4), W.STONE)
	ok(codes(m).has(&"floating_blocks"), "a block in mid-air")
	m = Proofs.cave()
	m.world.water[m.world.idx(m.spring)] = 3
	var total: int = m.world.water_total()
	ok(codes(m).has(&"unsettled_water"), "water left on a ledge")
	eq(m.world.water_total(), total, "checking does not move it")
	m = Proofs.cave()
	m.rooms.append({"id": &"x", "label": "Sealed", "anchor": Vector3i(12, 6, 1), "on_main": false})
	ok(codes(m).has(&"unreachable_room"), "a sealed room")


# --- Generator --------------------------------------------------------------------------------------

func test_gen_same_seed_same_map() -> void:
	var a := Generator.generate(7).world.digest() as String
	eq(Generator.generate(7).world.digest(), a, "same seed, same map")
	ok(Generator.generate(8).world.digest() != a, "another seed, another map")


func test_gen_route_loops_branches_rooms() -> void:
	for s in [1, 2, 3, 4]:
		var m := Generator.generate(s)
		ok(m.main.size() >= Generator.MAIN_MIN, "seed %d: main route length" % s)
		var count := func(k: StringName) -> int:
			return m.corridors.filter(func(c: Dictionary) -> bool: return c.kind == k).size()
		eq(count.call(&"main"), m.main.size() - 1, "seed %d: main route is one chain" % s)
		ok(count.call(&"loop") >= 1, "seed %d: has a loop" % s)
		ok(count.call(&"branch") >= 2, "seed %d: has branches" % s)
		var share: float = Validator.check(m).stats.main_share
		ok(roundi(m.main.size() * (1.0 - share)) <= Generator.LOOP_MAX_SKIP, "seed %d: loops don't gut the main route" % s)
		for id: StringName in Rooms.ids(&"signature"):
			eq(m.rooms.filter(func(r: Dictionary) -> bool: return r.id == id and r.on_main).size(), 1, "seed %d: %s" % [s, id])


func test_gen_templates_are_sound() -> void:
	for id: StringName in Rooms.ROOMS:
		for mirrored in [false, true]:
			var t := Rooms.get_room(id, mirrored)
			var lv: Dictionary = preload("res://gen/layout_compiler.gd").levels(t.floor)
			var w: int = t.floor[0].length()
			for row: String in t.floor + t.get("deck", []):
				eq(row.length(), w, "%s: row width" % id)
			var h: int = t.floor.size()
			for side: String in {"N": 0, "S": 0, "W": 0, "E": 0}:
				var a := Vector2i(t.ports[side], 0 if side == "N" else h - 1) if side in ["N", "S"] else Vector2i(0 if side == "W" else w - 1, t.ports[side])
				var b := a + (Vector2i(1, 0) if side in ["N", "S"] else Vector2i(0, 1))
				ok(lv.has(a) and lv.has(b) and lv[a] == lv[b], "%s mirrored=%s: %s port" % [id, mirrored, side])
