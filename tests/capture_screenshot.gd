extends Node
## Boots the main scene, walks Rascal a little and saves a screenshot. Needs a display
## (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_screenshot.tscn -- --out=/tmp/shot.png [--debug]

func _ready() -> void:
	var out := "user://screenshot.png"
	var debug := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--debug":
			debug = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	var rascal: Rascal = get_tree().get_first_node_in_group(&"player")
	if debug:
		DebugFlags.set_flag(&"info_panel", true)
		DebugFlags.set_flag(&"grid", true)
	if rascal != null:
		rascal.move_intent_override = Vector2(1, 0.4)
		for i in 40:
			await get_tree().physics_frame
		rascal.move_intent_override = Vector2.ZERO
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out)
	get_tree().quit()
