extends Node
## Screenshots of the painted cave at gameplay zoom: spawn and torch, the damp alcove pool, the
## mine corner and the exit, for one or more seeds. Needs a display (Linux: xvfb-run).
##   godot --path . res://tests/capture_cave_art.tscn -- --seeds=12345,777 --out=/tmp/cave [--classic-cave]
## Files: <out>/cave_<seed>_<landmark>.png. Wandering enemies are off; nothing else changes.

func _ready() -> void:
	var out := "user://cave"
	var seeds: Array[int] = [12345]
	var zoom_index := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seeds="):
			seeds.clear()
			for s in arg.trim_prefix("--seeds=").split(","):
				seeds.append(s.to_int())
		elif arg.begins_with("--zoom-index="):
			zoom_index = arg.trim_prefix("--zoom-index=").to_int()
	DirAccess.make_dir_recursive_absolute(out)
	CombatFeature.natural_spawns = false
	HotbarState.persist = false
	AccessibilitySettings.persist = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	for seed in seeds:
		main.start_expedition(seed)
		await get_tree().physics_frame
		await get_tree().process_frame
		var world: World = main.world
		if zoom_index >= 0:
			world.camera.set("_zoom_index", zoom_index)
			world.camera.zoom = Vector2.ONE * world.camera.current_zoom_level()
		var art := get_tree().get_first_node_in_group(&"cave_art")
		var marks: Dictionary = art.landmarks() if art != null else {
			"spawn": Grid.cell_to_world(world.context.terrain.metadata.spawn_cell),
			"exit": Grid.cell_to_world(world.context.terrain.metadata.exit_cell),
		}
		for key in ["spawn", "torch", "alcove", "pool", "mine", "exit"]:
			if not marks.has(key):
				print("seed %d: no %s" % [seed, key])
				continue
			var pos: Vector2 = marks[key]
			world.rascal.global_position = pos + (Vector2(0, 40) if key == "exit" else Vector2.ZERO)
			world.camera.snap_to_target()
			var vis := get_tree().get_first_node_in_group(&"visibility")
			if vis != null:
				vis.refresh()
			for i in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/cave_%d_%s.png" % [out, seed, key]
			get_viewport().get_texture().get_image().save_png(path)
			print("Saved ", path)
	get_tree().quit()
