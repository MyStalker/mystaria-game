extends Node
## The shots for Morrie's cave lighting, generation and wall-ore pass, per seed. Needs a display
## (Linux: xvfb-run). Run:
##   godot --path . --resolution 1600x900 res://tests/capture_cave_lighting.tscn -- --seeds=12345,777 --out=/tmp/light
## Files <out>/<seed>_<nn>_<shot>.png:
##   ore_A_* / ore_B_*        the same coal face with the old boulder (A) and the face seam (B),
##                            neutral (no lights, plain ambient) and under Rascal's lantern
##   ore_B_mined              the same view after mining one vein cell with the pickaxe
##   lantern_off / _on        Rascal by the spawn, lantern shutter closed and open
##   torch_left / _right      Rascal and a runt on either side of the first wall torch
##   wall_blocks / wall_dug   the lantern beside a rock wall end, then the same cut dug out
##   route                    the whole cave unzoomed, every light on, route spawn to exit drawn
## Wandering enemies are off.

const SHOTS_ZOOM_INDEX := -1

var main: Node
var out := "user://cave_lighting"
var world: World
var lighting: Node
var vis: Node
var art: Node
var n := 0
var log_lines: PackedStringArray = []


func _ready() -> void:
	var seeds: Array[int] = [12345]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seeds="):
			seeds.clear()
			for s in arg.trim_prefix("--seeds=").split(","):
				seeds.append(s.to_int())
	DirAccess.make_dir_recursive_absolute(out)
	CombatFeature.natural_spawns = false
	HotbarState.persist = false
	AccessibilitySettings.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	for seed in seeds:
		await _seed(seed)
	var f := FileAccess.open("%s/capture_log.txt" % out, FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_tree().quit()


func _say(line: String) -> void:
	print(line)
	log_lines.append(line)


func _seed(seed: int) -> void:
	n = 0
	main.start_expedition(seed)
	await get_tree().physics_frame
	await get_tree().process_frame
	world = main.world
	lighting = get_tree().get_first_node_in_group(&"lighting")
	vis = get_tree().get_first_node_in_group(&"visibility")
	art = get_tree().get_first_node_in_group(&"cave_art")
	var map := world.context.terrain
	_say("seed %d: map %s, spawn %s, exit %s" % [seed, map.size, map.metadata.get("spawn_cell"), map.metadata.get("exit_cell")])

	# --- Ore A/B -------------------------------------------------------------------------
	var coal := _find_coal_face(map)
	if coal.x < 0:
		_say("seed %d: no exposed coal face found" % seed)
	else:
		var stand := coal + Vector2i(0, 2) if not map.is_solid(coal + Vector2i(0, 2)) else coal + Vector2i(0, 1)
		_say("seed %d: coal face %s (terrain %s; A draws the boulder sprite ore_coal, B the face seam ore_face_coal), Rascal at %s" % [seed, coal, map.get_terrain(coal).id, stand])
		for mode in ["A", "B"]:
			_set_classic_coal(mode == "A")
			for light in ["neutral", "lantern"]:
				_set_neutral(light == "neutral")
				await _shoot(seed, "ore_%s_%s" % [mode, light], Grid.cell_to_world(stand), Vector2(0, -24))
		_set_classic_coal(false)
		_set_neutral(false)
		var got := await _mine(coal, coal + Vector2i(0, 1))
		_say("seed %d: mined %s: broke=%s, coal in pack %d -> %d, terrain now %s" % [seed, coal, got.broke, got.before, got.after, map.get_terrain(coal).id])
		await _shoot(seed, "ore_B_mined", Grid.cell_to_world(stand), Vector2(0, -24))

	# --- Lantern off / on ----------------------------------------------------------------
	var spawn: Vector2i = map.metadata.get("spawn_cell", Vector2i.ZERO)
	world.context.tools.off_hand_lit = false
	world.context.tools.off_hand_changed.emit()
	await _shoot(seed, "lantern_off", Grid.cell_to_world(spawn))
	world.context.tools.off_hand_lit = true
	world.context.tools.off_hand_changed.emit()
	await _shoot(seed, "lantern_on", Grid.cell_to_world(spawn))

	# --- Rascal and a runt on both sides of the wall torch -------------------------------
	var torch: Node = null
	for l in get_tree().get_nodes_in_group(&"light_source"):
		if l is CaveLight and l.kind == &"wall_torch":
			torch = l
			break
	if torch != null:
		world.context.tools.off_hand_lit = false
		world.context.tools.off_hand_changed.emit()
		var tp: Vector2 = torch.light_origin()
		var combat := get_tree().get_first_node_in_group(&"combat") as CombatFeature
		var runt: EnemyActor = null
		for side in [-1, 1]:
			var r_pos := tp + Vector2(44 * side, 34)
			var e_cell := Grid.world_to_cell(tp + Vector2(-64 * side, 44))
			for d in [64, 48, 32]:
				e_cell = Grid.world_to_cell(tp + Vector2(-d * side, 44))
				if not map.is_solid(e_cell):
					break
			if combat != null and not map.is_solid(e_cell):
				if runt == null:
					runt = combat.spawn_enemy(combat.enemy_def(&"runt"), e_cell)
				else:
					runt.combatant.cell = e_cell
					runt.snap_to_cell()
			await _shoot(seed, "torch_%s" % ("left" if side < 0 else "right"), r_pos, Vector2.ZERO, tp + Vector2(0, 40))
			var shadows: ActorShadowLayer = lighting.shadows
			for c in shadows.last_cast:
				_say("seed %d: torch_%s shadow of %s: dir %s length %.0f alpha %.2f" % [seed, "left" if side < 0 else "right", c.caster.name, c.dir, c.length, c.alpha])
		if runt != null:
			runt.combatant.cell = Vector2i(1, 1)
			runt.snap_to_cell()
			runt.visible = false
		world.context.tools.off_hand_lit = true
		world.context.tools.off_hand_changed.emit()
	else:
		_say("seed %d: no wall torch" % seed)

	# --- A wall end blocking the lantern, then dug out ------------------------------------
	var cut := _find_wall_end(map)
	if cut.x >= 0:
		var stand2 := cut + Vector2i(-1, 0)
		_say("seed %d: wall end %s, Rascal at %s" % [seed, cut, stand2])
		await _shoot(seed, "wall_blocks", Grid.cell_to_world(stand2), Vector2(24, 0))
		var got2 := await _mine(cut, stand2)
		_say("seed %d: dug %s: broke=%s" % [seed, cut, got2.broke])
		await _shoot(seed, "wall_dug", Grid.cell_to_world(stand2), Vector2(24, 0))

	# --- Unzoomed route ---------------------------------------------------------------------
	await _route(seed, map)


## Rascal stands at `pos`; the camera looks at `pos + cam_offset`, or at `look` when given.
func _shoot(seed: int, shot: String, pos: Vector2, cam_offset := Vector2.ZERO, look := Vector2.INF) -> void:
	var at := (pos + cam_offset) if look == Vector2.INF else look
	world.camera.target = null
	world.rascal.global_position = pos
	world.camera.global_position = at
	world.camera.reset_smoothing()
	if vis != null:
		vis.refresh()
	for i in 10:
		await get_tree().physics_frame
	world.rascal.global_position = pos
	world.camera.global_position = at
	world.camera.reset_smoothing()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	n += 1
	var path := "%s/%d_%02d_%s.png" % [out, seed, n, shot]
	get_viewport().get_texture().get_image().save_png(path)
	world.camera.target = world.rascal
	_say("saved %s" % path)


## Neutral: no light at all and a plain ambient, sight by line of sight alone (what the old build
## showed). Off: the live lighting as played.
func _set_neutral(on: bool) -> void:
	for l in get_tree().get_nodes_in_group(&"light_source"):
		if l is CarriedLantern:
			world.context.tools.off_hand_lit = not on
			world.context.tools.off_hand_changed.emit()
		elif l.has_method("set_on"):
			l.set_on(not on)
	lighting.ambient.color = Color(0.92, 0.9, 0.95) if on else lighting.config.ambient
	vis.vis.light_filter = Callable() if on else Callable(lighting, &"is_cell_lit")
	lighting.update_now()


func _set_classic_coal(on: bool) -> void:
	art.walls.classic_coal = on
	art.ore_faces.visible = not on
	art.walls.queue_redraw()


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


## A coal cell showing its face, preferring a run of two or more with floor two cells south.
func _find_coal_face(map: TerrainMap) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := -1
	for y in map.size.y:
		for x in map.size.x:
			var c := Vector2i(x, y)
			if not art.ore_faces.is_ore_face(c):
				continue
			var score := 1
			for dx in [-2, -1, 1, 2]:
				if art.ore_faces.is_ore_face(c + Vector2i(dx, 0)):
					score += 2
				elif art.walls.is_face(c + Vector2i(dx, 0)):
					score += 1
			if not map.is_solid(c + Vector2i(0, 2)):
				score += 3
			if score > best_score:
				best_score = score
				best = c
	return best


## A rock cell ending a wall: open to its west, rock to its east, floor south of it (so the cut
## shows its face), with open floor round the corner for the light to fall into.
func _find_wall_end(map: TerrainMap) -> Vector2i:
	var spawn: Vector2i = map.metadata.get("spawn_cell", Vector2i.ZERO)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(2, map.size.y - 2):
		for x in range(2, map.size.x - 2):
			var c := Vector2i(x, y)
			if map.get_terrain(c).id != &"stone" and map.get_terrain(c).id != &"soft_earth":
				continue
			if map.is_solid(c + Vector2i(-1, 0)) or map.is_solid(c + Vector2i(-2, 0)):
				continue
			if map.is_solid(c + Vector2i(0, 1)) or map.is_solid(c + Vector2i(-1, 1)):
				continue
			if map.is_solid(c + Vector2i(1, -1)) and map.is_solid(c + Vector2i(1, 0)) and not map.is_solid(c + Vector2i(1, 1)):
				pass
			if not map.is_solid(c + Vector2i(1, 0)):
				continue
			var d := Vector2(c - spawn).length()
			if d < best_d:
				best_d = d
				best = c
	return best


func _route(seed: int, map: TerrainMap) -> void:
	var path: Array = map.metadata.get("main_path_cells", [])
	_set_neutral(false)
	for l in get_tree().get_nodes_in_group(&"light_source"):
		if l.has_method("set_on"):
			l.set_on(true)
	lighting.ambient.color = Color(0.92, 0.9, 0.95)
	var fog: Node = vis.fog
	fog.visible = false
	var line := Line2D.new()
	line.width = 6.0
	line.default_color = Color(1.0, 0.85, 0.2, 0.85)
	line.z_index = 20
	line.light_mask = 0
	for c in path:
		line.add_point(Grid.cell_to_world(c))
	world.add_child(line)
	var rect := Rect2(Vector2.ZERO, Vector2(map.size) * Grid.TILE_SIZE)
	var view := get_viewport().get_visible_rect().size
	var z := minf(view.x / rect.size.x, view.y / rect.size.y) * 0.98
	world.camera.target = null
	world.camera.set_physics_process(false)
	world.camera.global_position = rect.get_center()
	world.camera.zoom = Vector2(z, z)
	world.camera.reset_smoothing()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	n += 1
	var p := "%s/%d_%02d_route.png" % [out, seed, n]
	get_viewport().get_texture().get_image().save_png(p)
	_say("saved %s (route %d cells, spawn %s -> exit %s, joins drawn %d, blended switches %d, hard switches %d)" % [p, path.size(), map.metadata.get("spawn_cell"), map.metadata.get("exit_cell"), art.walls.joins_drawn, art.walls.crossfades, art.walls.hard_switches])
	line.queue_free()
	fog.visible = true
	world.camera.set_physics_process(true)
	world.camera.target = world.rascal
