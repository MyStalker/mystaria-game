extends Node
## Shots for Morrie's dirt-wall trim corners (CaveWallTrimView). Needs a display (xvfb-run):
##   godot --path . --resolution 1920x1080 res://tests/capture_dirt_corners.tscn -- --out=/tmp/corners [--seed=12345] [--trim-px=2.4]
## For one protruding bank (outer elbow) and one notch (inner elbow) near the spawn:
##   <kind>_before        the same view with the trim hidden
##   <kind>_lantern       Rascal two cells off, lantern lit, as played (default zoom)
##   <kind>_memory        the same spot seen, then left: grey memory with Rascal out of sight
## The log lists every corner found and where each shot looked. Wandering enemies are off.

var main: Node
var out := "user://dirt_corners"
var world: World
var art: Node
var vis: Node
var log_lines: PackedStringArray = []


func _ready() -> void:
	var seed := 12345
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seed="):
			seed = arg.trim_prefix("--seed=").to_int()
	DirAccess.make_dir_recursive_absolute(out)
	CombatFeature.natural_spawns = false
	HotbarState.persist = false
	AccessibilitySettings.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	main.start_expedition(seed)
	await get_tree().physics_frame
	await get_tree().process_frame
	world = main.world
	art = get_tree().get_first_node_in_group(&"cave_art")
	vis = get_tree().get_first_node_in_group(&"visibility")
	var trim: CaveWallTrimView = art.trim
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var map := world.context.terrain
	var spawn: Vector2i = map.metadata.get("spawn_cell", Vector2i.ZERO)
	_say("seed %d: %d lip edges, %d outer elbows, %d inner elbows, trim %.1f world px" % [seed, trim.edges_drawn, trim.outer_corners.size(), trim.inner_corners.size(), trim.lip_world_px])
	for kind in ["outer", "inner"]:
		var points: Array[Vector2i] = trim.outer_corners if kind == "outer" else trim.inner_corners
		var pick := _best(points, spawn, map, kind == "outer")
		if pick.is_empty():
			_say("%s: no corner with open floor to stand on" % kind)
			continue
		var p: Vector2i = pick.point
		var stand: Vector2i = pick.stand
		var look := Vector2(p) * Grid.TILE_SIZE
		_say("%s elbow at corner point %s (world %s), Rascal at %s" % [kind, p, look, stand])
		world.context.tools.off_hand_lit = true
		world.context.tools.off_hand_changed.emit()
		trim.visible = false
		await _shoot("%s_before" % kind, Grid.cell_to_world(stand), look)
		trim.visible = true
		await _shoot("%s_lantern" % kind, Grid.cell_to_world(stand), look)
		# Leave: the corner stays explored but falls out of sight.
		var away := _far_open(map, stand, p)
		await _shoot("%s_memory" % kind, Grid.cell_to_world(away), look)
		_say("%s memory: Rascal moved to %s" % [kind, away])
	var f := FileAccess.open("%s/capture_log.txt" % out, FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_tree().quit()


func _say(line: String) -> void:
	print(line)
	log_lines.append(line)


## The corner nearest the spawn with open floor two cells out from it (on the floor side).
func _best(points: Array[Vector2i], spawn: Vector2i, map: TerrainMap, outer: bool) -> Dictionary:
	var best := {}
	var best_d := INF
	for p in points:
		for q in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
			var cell: Vector2i = p + q
			if map.is_solid(cell):
				continue
			# Step one more cell away from the point, diagonally, if open: room to stand back.
			var out_dir := Vector2i(1 if q.x == 0 else -1, 1 if q.y == 0 else -1)
			var stand: Vector2i = cell + out_dir if not map.is_solid(cell + out_dir) else cell
			if outer and stand == cell:
				continue
			var d := Vector2(p - spawn).length()
			if d < best_d:
				best_d = d
				best = { "point": p, "stand": stand }
	return best


## An open cell 9 to 16 cells away (out of the lantern's reach), nearest that distance.
func _far_open(map: TerrainMap, from: Vector2i, p: Vector2i) -> Vector2i:
	var best := from
	var best_d := INF
	for y in map.size.y:
		for x in map.size.x:
			var c := Vector2i(x, y)
			if map.is_solid(c):
				continue
			var d := Vector2(c - p).length()
			if d >= 9.0 and d < best_d:
				best_d = d
				best = c
	return best


func _shoot(shot: String, pos: Vector2, look: Vector2) -> void:
	world.camera.target = null
	world.rascal.global_position = pos
	world.camera.global_position = look
	world.camera.reset_smoothing()
	if vis != null:
		vis.refresh()
	for i in 10:
		await get_tree().physics_frame
	world.rascal.global_position = pos
	world.camera.global_position = look
	world.camera.reset_smoothing()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [out, shot]
	get_viewport().get_texture().get_image().save_png(path)
	world.camera.target = world.rascal
	_say("saved %s" % path)
