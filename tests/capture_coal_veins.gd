extends Node
## Coal vein shots for Morrie's coal vein rendering decision (2026-12-16), at normal gameplay zoom
## under Rascal's lantern. Needs a display (Linux: xvfb-run). Run:
##   godot --path . --resolution 1920x1080 res://tests/capture_coal_veins.tscn -- --out=/tmp/coal [--fixtures=<json>] [--d-scale]
## Fixtures (found by scanning seeds, or read back from --fixtures so before and after match):
##   repro_12345 / repro_777   Morrie's repro spots: seed 12345 near (16, 34), seed 777 near (53, 14)
##   transition                a coal face beside an earth wall face on the same row (stone to dirt)
##   corner                    a coal face at an outer corner (open floor beside the end of the wall)
##   vein / vein_mined         a run of at least four coal faces, then the same after mining one
##                             inner cell with the pickaxe
##   transition_no_ore         the transition with the ore layer hidden (bare wall, for seam lines)
## Writes <out>/<nn>_<fixture>.png, <out>/fixtures.json and <out>/capture_log.txt.

const SEED_SCAN := [12345, 777, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20,
		21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40]

var main: Node
var out := "user://coal"
var world: World
var art: Node
var vis: Node
var n := 0
var log_lines: PackedStringArray = []


func _ready() -> void:
	var fixtures_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--fixtures="):
			fixtures_path = arg.trim_prefix("--fixtures=")
	DirAccess.make_dir_recursive_absolute(out)
	CombatFeature.natural_spawns = false
	HotbarState.persist = false
	AccessibilitySettings.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	var fixtures := {}
	if fixtures_path != "":
		fixtures = JSON.parse_string(FileAccess.get_file_as_string(fixtures_path))
	else:
		fixtures = await _find_fixtures()
	var f := FileAccess.open("%s/fixtures.json" % out, FileAccess.WRITE)
	f.store_string(JSON.stringify(fixtures, " "))
	f.close()
	await _shoot_all(fixtures)
	var lf := FileAccess.open("%s/capture_log.txt" % out, FileAccess.WRITE)
	lf.store_string("\n".join(log_lines) + "\n")
	lf.close()
	get_tree().quit()


func _say(line: String) -> void:
	print(line)
	log_lines.append(line)


func _open(seed: int) -> void:
	main.start_expedition(seed)
	await get_tree().physics_frame
	await get_tree().process_frame
	world = main.world
	art = get_tree().get_first_node_in_group(&"cave_art")
	vis = get_tree().get_first_node_in_group(&"visibility")


func _cell_arr(c: Vector2i) -> Array:
	return [c.x, c.y]


func _find_fixtures() -> Dictionary:
	var fx := {
		"repro_12345": { "seed": 12345, "cell": [16, 34] },
		"repro_777": { "seed": 777, "cell": [53, 14] },
	}
	for seed in SEED_SCAN:
		if fx.has("transition") and fx.has("corner") and fx.has("vein"):
			break
		await _open(seed)
		var map := world.context.terrain
		for y in map.size.y:
			for x in map.size.x:
				var c := Vector2i(x, y)
				if not art.ore_faces.is_ore_face(c):
					continue
				# Room in front so Rascal can stand and the shot reads.
				if map.is_solid(c + Vector2i(0, 1)) or map.is_solid(c + Vector2i(0, 2)):
					continue
				if not fx.has("transition"):
					for d in [-1, 1]:
						var nb: Vector2i = c + Vector2i(d, 0)
						if art.walls.is_face(nb) and not art.ore_faces.is_ore_face(nb) \
								and art.walls.ground.class_at(nb) == CaveGroundView.CLASS_EARTH:
							fx["transition"] = { "seed": seed, "cell": _cell_arr(c), "side": d }
				if not fx.has("corner"):
					for d in [-1, 1]:
						if art.walls.ground.class_at(c + Vector2i(d, 0)) == CaveGroundView.CLASS_OPEN \
								and art.ore_faces.is_ore_face(c - Vector2i(d, 0)):
							fx["corner"] = { "seed": seed, "cell": _cell_arr(c), "side": d }
				if not fx.has("vein") and not art.ore_faces.is_ore_face(c - Vector2i(1, 0)):
					var k := 0
					while art.ore_faces.is_ore_face(c + Vector2i(k, 0)):
						k += 1
					if k >= 4:
						var ok := true
						for i in k:
							if map.is_solid(c + Vector2i(i, 1)):
								ok = false
						if ok:
							fx["vein"] = { "seed": seed, "cell": _cell_arr(c), "length": k }
	return fx


func _shoot_all(fx: Dictionary) -> void:
	var order := ["repro_12345", "repro_777", "transition", "corner", "vein"]
	for key in order:
		if not fx.has(key):
			_say("no fixture found for %s" % key)
			continue
		var e: Dictionary = fx[key]
		await _open(int(e.seed))
		var map := world.context.terrain
		var cell := Vector2i(int(e.cell[0]), int(e.cell[1]))
		var look := Grid.cell_to_world(cell)
		if key == "vein":
			look = Grid.cell_to_world(cell) + Vector2((int(e.length) - 1) * Grid.TILE_SIZE * 0.5, 0)
		var stand := Grid.world_to_cell(look) + Vector2i(0, 2)
		if map.is_solid(stand):
			stand = Grid.world_to_cell(look) + Vector2i(0, 1)
		_say("%s: seed %s cell %s terrain %s, Rascal at %s" % [key, e.seed, cell, map.get_terrain(cell).id, stand])
		_describe_row(map, cell)
		await _shoot(key, Grid.cell_to_world(stand) + Vector2(10, 0), look + Vector2(0, 24))
		if key == "transition":
			art.ore_faces.visible = false
			await _shoot("transition_no_ore", Grid.cell_to_world(stand) + Vector2(10, 0), look + Vector2(0, 24))
			art.ore_faces.visible = true
		if key == "vein":
			var target := cell + Vector2i(int(e.length) / 2, 0)
			var got := await _mine(target, target + Vector2i(0, 1))
			_say("vein: mined %s broke=%s coal %d -> %d, terrain now %s" % [target, got.broke, got.before, got.after, map.get_terrain(target).id])
			_describe_row(map, cell)
			await _shoot("vein_mined", Grid.cell_to_world(stand) + Vector2(10, 0), look + Vector2(0, 24))


func _describe_row(map: TerrainMap, cell: Vector2i) -> void:
	var s := ""
	for dx in range(-4, 6):
		var c := cell + Vector2i(dx, 0)
		var cls: int = art.walls.ground.class_at(c)
		var ch := "."
		if cls == CaveGroundView.CLASS_EARTH:
			ch = "e"
		elif cls == CaveGroundView.CLASS_STONE or cls == CaveGroundView.CLASS_HARD:
			ch = "s"
		elif cls == CaveGroundView.CLASS_ORE:
			ch = "C" if map.get_terrain(c).id == &"coal_ore_rock" else "o"
		elif cls != CaveGroundView.CLASS_OPEN:
			ch = "#"
		if art.walls.is_face(c):
			ch = ch.to_upper() if ch != "C" else "C"
		else:
			ch = ch.to_lower() if ch != "C" else "c"
		s += ch
	_say("  row %d x %d..%d: %s  (upper case = shows a face)" % [cell.y, cell.x - 4, cell.x + 5, s])


func _shoot(shot: String, pos: Vector2, at: Vector2) -> void:
	get_viewport().warp_mouse(Vector2(1910, 1070))
	world.camera.target = null
	world.rascal.global_position = pos
	world.camera.global_position = at
	world.camera.reset_smoothing()
	if vis != null:
		vis.refresh()
	for i in 12:
		await get_tree().physics_frame
	world.rascal.global_position = pos
	world.camera.global_position = at
	world.camera.reset_smoothing()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	n += 1
	var path := "%s/%02d_%s.png" % [out, n, shot]
	get_viewport().get_texture().get_image().save_png(path)
	world.camera.target = world.rascal
	_say("saved %s" % path)


func _mine(cell: Vector2i, stand: Vector2i) -> Dictionary:
	var mining := world.features.get_node(^"Mining") as MiningFeature
	var coal := Defs.item(&"coal")
	var before := world.context.inventory.count(coal)
	world.rascal.global_position = Grid.cell_to_world(stand)
	var broke := false
	for i in 60:
		var r := mining.excavation.strike(cell, mining.selected_pickaxe(), Grid.cell_to_world(stand))
		if r.status == Excavation.Status.BROKE:
			broke = true
			break
	await get_tree().process_frame
	return { "broke": broke, "before": before, "after": world.context.inventory.count(coal) }
