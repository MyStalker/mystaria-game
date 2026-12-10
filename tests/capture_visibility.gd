extends Node
## Walks Rascal through the sandbox, then saves screenshots of the fog/minimap. Needs a display:
##   xvfb-run godot --path . res://tests/capture_visibility.tscn -- --out=/tmp/vis

func _ready() -> void:
	var out := "/tmp/vis"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	var rascal: Rascal = get_tree().get_first_node_in_group(&"player")
	var cam: FollowCamera = get_viewport().get_camera_2d()
	# Out of the start room, down into the big hall, then back toward the door.
	for step in [[Vector2(1, 0), 30], [Vector2(1, 0.2), 25], [Vector2(0.3, 1), 70], [Vector2(1, 0), 60], [Vector2(-1, -0.4), 50]]:
		rascal.move_intent_override = step[0]
		for i in step[1]:
			await get_tree().physics_frame
	rascal.move_intent_override = Vector2.ZERO
	await _shot(out + "_play.png")
	cam.step_zoom(-3)
	await _shot(out + "_zoomed_out.png")
	DebugFlags.set_flag(&"line_of_sight", true)
	await _shot(out + "_f3.png")
	DebugFlags.set_flag(&"line_of_sight", false)
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
