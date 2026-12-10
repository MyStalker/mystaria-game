extends Node
## Opens a surface mining area, mines part of a node and runs a prospector scan, then saves
## screenshots. Needs a display:
##   xvfb-run godot --path . res://tests/capture_surface.tscn -- --out=/tmp/surface [--seed=N]

func _ready() -> void:
	var out := "/tmp/surface"
	var seed := 12345
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seed="):
			seed = arg.trim_prefix("--seed=").to_int()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	for i in 5:
		await get_tree().process_frame
	await _shot(out + "_start_sign.png")

	main.start_surface(seed)
	await get_tree().physics_frame
	var world: World = main.world
	var rascal := world.rascal
	await _shot(out + "_arrival.png")

	# Stand beside the nearest coal node and crack it.
	var map := world.context.terrain
	var spawn: Vector2i = map.metadata["spawn_cell"]
	var target := Vector2i(-1, -1)
	var stand := Vector2i(-1, -1)
	var best := INF
	for i in map.metadata["nodes"].size():
		if map.metadata["node_terrain"][i] != &"coal_node":
			continue
		for c: Vector2i in map.metadata["nodes"][i]:
			for off in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				var s: Vector2i = c + off
				if not map.is_solid(s) and Vector2(s - spawn).length() < best:
					best = Vector2(s - spawn).length()
					target = c
					stand = s
	rascal.global_position = Grid.cell_to_world(stand)
	world.camera.snap_to_target()
	var mining := world.features.get_node(^"Mining") as MiningFeature
	mining.direction_override = Vector2(target - stand)
	var pick := mining.selected_pickaxe()
	for i in 3:
		mining.swing(pick)
		for f in 3:
			await get_tree().physics_frame
	mining.direction_override = null
	for f in 10:
		await get_tree().process_frame
	await _shot(out + "_cracked_node.png")

	# Prospector scan: arrow toward the nearest node and its ore symbol.
	world.context.tools.select(1)
	var prospector := world.features.get_node(^"Prospector")
	prospector.scan()
	for f in 40:
		await get_tree().process_frame
	await _shot(out + "_prospector.png")

	world.camera.step_zoom(-3)
	for f in 30:
		await get_tree().process_frame
	await _shot(out + "_zoomed_out.png")
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
