extends TestCase
## Wave 2 features working together: excavation pays survival work costs, broken walls open the
## visibility map, and a generated cave loads every feature with its sounds.

const WORLD := preload("res://world/world.tscn")
const MAIN := preload("res://scenes/main.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
# Rascal in a closed room; the cell behind WALL is only visible once WALL is broken.
const ROOM := [
	"###########",
	"#....#....#",
	"#...S#....#",
	"#....#....#",
	"###########",
]
const WALL := Vector2i(5, 2)
const BEHIND := Vector2i(8, 2)

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	var map := TerrainMap.from_rows(PackedStringArray(ROOM), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(4, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	world.queue_free()
	await get_tree().process_frame


func test_mining_spends_survival_work_and_opens_sight() -> void:
	_make_world()
	var mining := world.features.get_node(^"Mining") as MiningFeature
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	var vis := world.features.get_node(^"Visibility")
	check(survival != null and mining != null and vis != null, "mining, survival and visibility loaded")
	var food_before := survival.stats.food
	var water_before := survival.stats.water
	vis.refresh()
	check(not vis.is_cell_visible(BEHIND), "far side of the wall hidden before digging")

	var pick := mining.selected_pickaxe()
	mining.target_override = WALL
	for i in 4:
		mining.swing(pick)
	check(not world.context.terrain.is_solid(WALL), "four strikes break stone")
	check(survival.stats.food < food_before, "strikes spent food")
	check(survival.stats.water < water_before, "strikes spent water")

	vis.refresh()
	check(vis.is_cell_visible(BEHIND), "far side visible once the wall is gone")
	await _cleanup()


func test_exhausted_rascal_cannot_mine() -> void:
	_make_world()
	var mining := world.features.get_node(^"Mining") as MiningFeature
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	for stat in [&"food", &"water", &"mana"]:
		survival.stats.debug_set(stat, 0.0)
	var pick := mining.selected_pickaxe()
	var durability := pick.durability
	mining.target_override = WALL
	var result := mining.swing(pick)
	check_eq(result.status, Excavation.Status.NO_WORK, "strike refused without food, water or mana")
	check_eq(world.context.terrain.get_damage(WALL), 0.0, "wall undamaged")
	check_eq(pick.durability, durability, "no durability spent")
	await _cleanup()


func test_cave_expedition_loads_every_feature() -> void:
	SurvivalFeature.reset_persistent_stats()
	var main: Node = MAIN.instantiate()
	add_child(main)
	await physics_frames(1)
	main.start_expedition(12345)
	await physics_frames(2)
	var w: World = main.world
	check_eq(w.context.kind, &"underground", "underground expedition opened")
	for name in [&"Mining", &"Prospector", &"Survival", &"Visibility"]:
		check(w.features.get_node_or_null(NodePath(name)) != null, "%s loaded in the cave" % name)
	check_eq(Audio.current_ambience(), &"cave_ambience", "cave ambience selected")
	main.queue_free()
	await get_tree().process_frame


func test_every_mined_material_mines_like_ore() -> void:
	for pair in [[&"coal_ore_rock", &"coal"], [&"trufula_root_rock", &"trufula_root"], [&"iron_ore_rock", &"iron_ore"], [&"adamantite_ore_rock", &"adamantite_ore"]]:
		_make_world()
		world.context.terrain.set_terrain(WALL, pair[0])
		var mining := world.features.get_node(^"Mining") as MiningFeature
		var pick := mining.selected_pickaxe()
		mining.target_override = WALL
		var heard: Array[StringName] = []
		var cb := func(_c: Vector2i, cat: StringName, _s: int) -> void: heard.append(cat)
		Events.tile_struck.connect(cb)
		for i in 20:
			if not world.context.terrain.is_solid(WALL):
				break
			mining.swing(pick)
		Events.tile_struck.disconnect(cb)
		check(not world.context.terrain.is_solid(WALL), "%s breaks" % pair[0])
		check(heard.size() > 0 and heard[0] == &"ore", "%s strikes use the ore impact" % pair[0])
		check_eq(world.context.inventory.count(Defs.item(pair[1])), 1, "%s drops one %s" % [pair[0], pair[1]])
		await _cleanup()
