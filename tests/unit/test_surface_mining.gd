extends TestCase
## Surface mining area (section 12): generation rules, shared mining and prospector behaviour on
## surface nodes, and getting there and back.

const WORLD := preload("res://world/world.tscn")
const MAIN := preload("res://scenes/main.tscn")
const CONFIG := preload("res://data/config/surface_mining.tres")
const NODE_TERRAIN := [&"coal_node", &"trufula_root_node", &"iron_node", &"adamantite_node"]
const UNDERGROUND_OF := {
	&"coal_node": &"coal_ore_rock", &"trufula_root_node": &"trufula_root_rock",
	&"iron_node": &"iron_ore_rock", &"adamantite_node": &"adamantite_ore_rock",
}

const LEGEND := { ".": &"grass", "#": &"rock_outcrop", "S": &"grass", "c": &"coal_node", "o": &"iron_node" }
# Rascal (S) right beside a coal node; an iron node further off.
const FIELD := [
	"#############",
	"#...........#",
	"#..Sc.......#",
	"#...........#",
	"#.........o.#",
	"#############",
]
const SPAWN := Vector2i(3, 2)
const COAL := Vector2i(4, 2)

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	var map := TerrainMap.from_rows(PackedStringArray(FIELD), LEGEND)
	map.metadata["spawn_cell"] = SPAWN
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"surface")
	return world


func _cleanup() -> void:
	world.queue_free()
	await get_tree().process_frame


# --- Generation -----------------------------------------------------------------------------

func test_generation_is_reproducible() -> void:
	var a := SurfaceGenerator.generate(4242)
	var b := SurfaceGenerator.generate(4242)
	var c := SurfaceGenerator.generate(4243)
	var same := true
	var differs := false
	for y in a.size.y:
		for x in a.size.x:
			var cell := Vector2i(x, y)
			same = same and a.get_terrain_index(cell) == b.get_terrain_index(cell)
			differs = differs or a.get_terrain_index(cell) != c.get_terrain_index(cell)
	check(same, "same seed gives the same terrain")
	check_eq(a.metadata["trees"], b.metadata["trees"], "same seed gives the same trees")
	check(differs, "a different seed gives a different area")
	check_eq(a.metadata["seed"], 4242, "seed recorded in metadata")
	check_eq(a.size, CONFIG.area_size, "area size from the config")


func test_nodes_follow_the_config_rules() -> void:
	var rules := {}
	for r: SurfaceNodeRule in CONFIG.node_rules:
		rules[r.terrain_id] = r
	for seed in range(1, 16):
		var map := SurfaceGenerator.generate(seed)
		var spawn: Vector2i = map.metadata["spawn_cell"]
		var nodes: Array = map.metadata["nodes"]
		var kinds: Array = map.metadata["node_terrain"]
		var per_kind := {}
		var owner := {}
		for i in nodes.size():
			var rule: SurfaceNodeRule = rules[kinds[i]]
			per_kind[kinds[i]] = per_kind.get(kinds[i], 0) + 1
			var cells: Array = nodes[i]
			check(cells.size() >= rule.tiles_min and cells.size() <= rule.tiles_max,
					"seed %d: %s node size %d within %d-%d" % [seed, kinds[i], cells.size(), rule.tiles_min, rule.tiles_max])
			check(_connected(cells), "seed %d: node %d is one connected piece" % [seed, i])
			for c: Vector2i in cells:
				owner[c] = i
				check_eq(map.get_terrain(c).id, kinds[i], "seed %d: node cell has its terrain" % seed)
				var d := Vector2(c - spawn).length()
				check(d >= rule.min_tiles_from_arrival and d > CONFIG.arrival_clearing_tiles,
						"seed %d: %s node %.1f tiles from arrival" % [seed, kinds[i], d])
		for id in rules:
			var rule: SurfaceNodeRule = rules[id]
			var n: int = per_kind.get(id, 0)
			check(n >= rule.nodes_min and n <= rule.nodes_max, "seed %d: %d %s nodes within %d-%d" % [seed, n, id, rule.nodes_min, rule.nodes_max])
		# Nodes stay visibly apart.
		var g := CONFIG.node_gap_tiles
		for c: Vector2i in owner:
			for dy in range(-g, g + 1):
				for dx in range(-g, g + 1):
					var n := c + Vector2i(dx, dy)
					if owner.has(n) and owner[n] != owner[c]:
						failures.append("seed %d: nodes %d and %d closer than %d tiles" % [seed, owner[c], owner[n], g])
		# Only coal, Trufula root, iron and adamantite nodes are minable; nothing else can be dug (no tunnels).
		for y in map.size.y:
			for x in map.size.x:
				var t := map.get_terrain(Vector2i(x, y))
				if t.excavatable or t.mineral:
					check(t.id in NODE_TERRAIN, "seed %d: only node terrain is minable (found %s)" % [seed, t.id])
		check(_every_node_reachable(map), "seed %d: every node can be walked up to" % seed)


## The surface lists exactly the four approved materials, with iron on the same settings as
## Trufula root ("as rare as").
func test_surface_node_rules_match_the_approved_materials() -> void:
	var ids: Array[StringName] = []
	var by_id := {}
	for r: SurfaceNodeRule in CONFIG.node_rules:
		ids.append(r.terrain_id)
		by_id[r.terrain_id] = r
	check_eq(ids, NODE_TERRAIN as Array[StringName], "node rules")
	var t: SurfaceNodeRule = by_id[&"trufula_root_node"]
	var i: SurfaceNodeRule = by_id[&"iron_node"]
	check_eq([i.nodes_min, i.nodes_max, i.tiles_min, i.tiles_max, i.min_tiles_from_arrival, i.prefer_far],
			[t.nodes_min, t.nodes_max, t.tiles_min, t.tiles_max, t.min_tiles_from_arrival, t.prefer_far],
			"iron is as rare as Trufula root on the surface")
	var a: SurfaceNodeRule = by_id[&"adamantite_node"]
	check(a.nodes_max < t.nodes_min and a.tiles_max == 1, "adamantite is the rarest: fewer nodes, one tile each")
	check(a.min_tiles_from_arrival > t.min_tiles_from_arrival, "adamantite sits furthest out")


func test_surface_yields_less_than_underground() -> void:
	var surface := 0
	var cave := 0
	for seed in range(100, 108):
		surface += _mineral_tiles(SurfaceGenerator.generate(seed))
		cave += _mineral_tiles(CaveGenerator.generate(seed))
	check(surface > 0, "surface areas have ore")
	check(surface * 3 < cave, "surface has well under a third of the ore of a cave (%d vs %d over 8 seeds)" % [surface, cave])


func test_node_terrain_matches_underground_ore() -> void:
	var pick := Defs.item(&"basic_pickaxe") as ToolDef
	for id: StringName in UNDERGROUND_OF:
		var node := Defs.terrain(id)
		var ore := Defs.terrain(UNDERGROUND_OF[id])
		check_eq(node.strikes_needed(pick.mining_power), ore.strikes_needed(pick.mining_power), "%s takes as many strikes as %s" % [id, ore.id])
		check_eq(node.drop_item, ore.drop_item, "%s drops the same item" % id)
		check_eq(node.mining_xp, ore.mining_xp, "%s gives the same XP" % id)
		check(node.mineral and node.solid and node.excavatable, "%s is a solid prospectable mineral" % id)
		check_eq(node.broken_into, &"grass", "%s leaves grass" % id)
		check(node.texture != null, "%s has its placeholder art" % id)


# --- Playing on the surface -----------------------------------------------------------------

func test_mining_a_node_uses_the_shared_pickaxe_and_work_costs() -> void:
	_make_world()
	var mining := world.features.get_node(^"Mining") as MiningFeature
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	var map := world.context.terrain
	var pick := mining.selected_pickaxe()
	check(pick != null, "pickaxe selected")
	var durability := pick.durability
	var food := survival.stats.food
	var water := survival.stats.water

	# Directional: aim right, toward the node, with no cell override.
	mining.direction_override = Vector2.RIGHT
	check_eq(mining.target_cell(pick), COAL, "digging toward the mouse targets the node")
	mining.direction_override = Vector2.LEFT
	check_eq(mining.target_cell(pick), null, "aiming at open grass targets nothing")
	mining.direction_override = Vector2.RIGHT

	var needed := Defs.terrain(&"coal_node").strikes_needed(pick.def.mining_power)
	var stages: Array[int] = []
	for i in needed:
		var r := mining.swing(pick)
		stages.append(r.stage)
	check_eq(stages[-1], Excavation.Stage.BROKEN, "breaks on strike %d" % needed)
	var rising := true
	for i in range(1, stages.size()):
		rising = rising and stages[i] >= stages[i - 1]
	check(rising and stages[0] >= Excavation.Stage.LIGHT, "damage shows from the first strike and only grows %s" % str(stages))
	check(stages.has(Excavation.Stage.NEARLY), "node shows 'nearly destroyed' before breaking")
	check(not map.is_solid(COAL), "broken node is walkable")
	check_eq(map.get_terrain(COAL).id, &"grass", "broken node leaves grass")
	check_eq(world.context.inventory.count(Defs.item(&"coal")), 1, "coal went into the shared inventory")
	check_eq(pick.durability, durability - needed, "each strike wore the pickaxe")
	check(survival.stats.food < food and survival.stats.water < water, "mining spent food and water")
	await _cleanup()


func test_partial_damage_persists_and_exhausted_rascal_cannot_mine() -> void:
	_make_world()
	var mining := world.features.get_node(^"Mining") as MiningFeature
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	var pick := mining.selected_pickaxe()
	mining.direction_override = Vector2.RIGHT
	mining.swing(pick)
	mining.swing(pick)
	var damage := world.context.terrain.get_damage(COAL)
	check(damage > 0.0, "two strikes damaged the node")
	for stat in [&"food", &"water", &"mana"]:
		survival.stats.debug_set(stat, 0.0)
	var r := mining.swing(pick)
	check_eq(r.status, Excavation.Status.NO_WORK, "no food, water or mana: strike refused")
	check_eq(world.context.terrain.get_damage(COAL), damage, "damage kept, nothing added")
	await _cleanup()


func test_surface_prospector_points_to_nearest_node_without_distance() -> void:
	_make_world()
	var prospector := world.features.get_node(^"Prospector")
	check_eq(prospector.mode, ProspectorScan.Mode.SURFACE, "prospector in surface mode")
	world.context.tools.select(1)
	var heard := []
	var cb := func(positive: bool, dir: Vector2, strength: int) -> void: heard.append([positive, dir, strength])
	Events.prospect_reading.connect(cb)
	var reading: ProspectorScan.Reading = prospector.scan()
	Events.prospect_reading.disconnect(cb)
	check(reading != null and reading.positive, "a node is found")
	check(reading.direction.dot(Vector2.RIGHT) > 0.99, "arrow points at the nearest node (coal, to the right)")
	check_eq(reading.found, [&"coal_node"] as Array[StringName], "the coal symbol is shown")
	var text: String = prospector.hud_text(reading, ProspectorScan.Mode.SURFACE)
	check(not text.contains("tile") and not _has_digit(text), "HUD gives no distance: '%s'" % text)
	check(heard.size() == 1 and heard[0][2] == ProspectorScan.Strength.MODERATE, "reading announced at a fixed strength")
	await _cleanup()


func test_surface_world_loads_the_right_features() -> void:
	SurvivalFeature.reset_persistent_stats()
	var main: Node = MAIN.instantiate()
	add_child(main)
	await physics_frames(1)
	var started := []
	var cb := func(kind: StringName, seed: int) -> void: started.append([kind, seed])
	Events.expedition_started.connect(cb)
	main.start_surface(777)
	Events.expedition_started.disconnect(cb)
	await physics_frames(2)
	var w: World = main.world
	check_eq(w.context.kind, &"surface", "surface area opened")
	check_eq(started, [[&"surface", 777]], "expedition_started announced for the surface")
	for name in [&"Mining", &"Prospector", &"Survival", &"Surface"]:
		check(w.features.get_node_or_null(NodePath(name)) != null, "%s loaded on the surface" % name)
	for name in [&"Visibility", &"Expedition"]:
		check(w.features.get_node_or_null(NodePath(name)) == null, "%s not used on the surface" % name)
	var surface := w.features.get_node(^"Surface") as SurfaceFeature
	check_eq(surface.trees.size(), w.context.terrain.metadata["trees"].size(), "every tree placed")
	check(surface.sign_post != null and not surface.sign_in_range(), "signpost home placed, out of reach on arrival")
	main.queue_free()
	await get_tree().process_frame


func test_signposts_go_to_the_surface_and_back() -> void:
	SurvivalFeature.reset_persistent_stats()
	check(InputMap.has_action(&"debug_surface_area"), "F11 action defined")
	var main: Node = MAIN.instantiate()
	add_child(main)
	await physics_frames(2)
	var start: World = main.world
	var inventory := start.context.inventory
	var surface := start.features.get_node_or_null(^"Surface") as SurfaceFeature
	check(surface != null and surface.sign_post != null, "start area has a signpost to the surface")
	if surface == null or surface.sign_post == null:
		main.queue_free()
		return
	var bed := start.get_node_or_null(^"Props/HomeBed") as Node2D
	if bed != null:
		check(bed.global_position.distance_to(surface.sign_post.global_position) > (CONFIG.sign_use_range_tiles + 1.5) * Grid.TILE_SIZE,
				"signpost keeps clear of the home bed")
	start.rascal.global_position = surface.sign_post.global_position + Vector2(0, 8)
	check(surface.sign_in_range(), "standing at the signpost")
	surface.use_sign()
	await physics_frames(2)
	check_eq(main.world.context.kind, &"surface", "signpost opened the surface area")
	check(main.world.context.inventory == inventory, "inventory carried over")

	var there := main.world.features.get_node(^"Surface") as SurfaceFeature
	main.world.rascal.global_position = there.sign_post.global_position
	there.use_sign()
	await physics_frames(2)
	check_eq(main.world.context.kind, &"sandbox", "signpost home returns to the start area")
	check(main.world.context.inventory == inventory, "inventory carried back")
	main.queue_free()
	await get_tree().process_frame


func test_f11_opens_the_surface_from_anywhere() -> void:
	SurvivalFeature.reset_persistent_stats()
	var main: Node = MAIN.instantiate()
	add_child(main)
	await physics_frames(1)
	main.start_expedition(12345)
	await physics_frames(1)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F11
	key.pressed = true
	check(key.is_action_pressed(&"debug_surface_area"), "F11 is bound to debug_surface_area")
	var ev := InputEventAction.new()
	ev.action = &"debug_surface_area"
	ev.pressed = true
	main._unhandled_input(ev)
	await physics_frames(2)
	check_eq(main.world.context.kind, &"surface", "F11 left the cave for the surface area")
	main.queue_free()
	await get_tree().process_frame


func test_no_surface_feature_underground() -> void:
	SurvivalFeature.reset_persistent_stats()
	var main: Node = MAIN.instantiate()
	add_child(main)
	await physics_frames(1)
	main.start_expedition(12345)
	await physics_frames(2)
	check(main.world.features.get_node_or_null(^"Surface") == null, "no surface signpost in caves")
	main.queue_free()
	await get_tree().process_frame


# --- Helpers --------------------------------------------------------------------------------

func _mineral_tiles(map: TerrainMap) -> int:
	var n := 0
	for y in map.size.y:
		for x in map.size.x:
			if map.get_terrain(Vector2i(x, y)).mineral:
				n += 1
	return n


func _connected(cells: Array) -> bool:
	var set := {}
	for c in cells:
		set[c] = true
	var seen := {cells[0]: true}
	var queue := [cells[0]]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = c + off
			if set.has(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen.size() == cells.size()


func _every_node_reachable(map: TerrainMap) -> bool:
	var trees := {}
	for t in map.metadata["trees"]:
		trees[t] = true
	var spawn: Vector2i = map.metadata["spawn_cell"]
	var seen := {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = c + off
			if not seen.has(n) and map.in_bounds(n) and not map.is_solid(n) and not trees.has(n):
				seen[n] = true
				queue.append(n)
	if not seen.has(map.metadata["trailhead_cell"]):
		return false
	for cells: Array in map.metadata["nodes"]:
		var ok := false
		for c: Vector2i in cells:
			for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
				ok = ok or seen.has(c + off)
		if not ok:
			return false
	return true


static func _has_digit(s: String) -> bool:
	for ch in s:
		if ch >= "0" and ch <= "9":
			return true
	return false
