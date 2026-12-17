extends Node
## Screenshots for the 2026-12-17 camera and shadow pass: the closest zoom (Rascal fills the
## screen), Ctrl look-around panned away, and a cast shadow thrown sideways at a wall with wall
## clipping off and on. Needs a display (Linux: xvfb-run).
##   godot --path . res://tests/capture_camera.tscn -- --seed=12345 --out=/tmp/cam
## Files: <out>/cam_close.png, cam_look.png, shadow_wall_off.png, shadow_wall_on.png.

var out := "user://cam"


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
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	main.start_expedition(seed)
	await get_tree().physics_frame
	var world: World = main.world
	var cam := world.camera
	await _frames(30)
	# Closest zoom.
	cam.zoom_to_closest()
	await _frames(90)
	await _shot("cam_close")
	# Look around: default zoom, Ctrl held with the mouse at the right edge.
	cam.step_zoom(-100)
	cam.step_zoom(cam.start_zoom_index)
	await _frames(90)
	var vp := cam.get_viewport_rect().size
	cam.mouse_override = Vector2(vp.x - 2.0, vp.y * 0.5)
	Input.action_press(&"camera_look")
	await _frames(40)
	await _shot("cam_look")
	Input.action_release(&"camera_look")
	cam.mouse_override = vp * 0.5
	await _frames(30)
	# A shadow thrown east at a wall: find floor with rock to the east and open floor to the west.
	var map := world.context.terrain
	var spot := Vector2i(-1, -1)
	var spawn: Vector2i = map.metadata.spawn_cell
	var best := INF
	for y in map.size.y:
		for x in range(3, map.size.x - 1):
			var c := Vector2i(x, y)
			if map.is_solid(c) or not map.is_solid(c + Vector2i(1, 0)):
				continue
			if map.is_solid(c + Vector2i(-1, 0)) or map.is_solid(c + Vector2i(-2, 0)) or map.is_solid(c + Vector2i(-3, 0)):
				continue
			var d := Vector2(c - spawn).length()
			if d < best:
				best = d
				spot = c
	if spot.x < 0:
		print("no wall spot found")
		get_tree().quit()
		return
	var lighting := get_tree().get_first_node_in_group(&"lighting")
	for n in get_tree().get_nodes_in_group(&"light_source"):
		if n is CarriedLantern:
			continue
		if n.has_method("set_on"):
			n.set_on(false)
		elif &"on" in n:
			n.on = false
	if lighting.toggle_lantern():
		lighting.toggle_lantern()  # his own lantern off: the lamp alone throws the shadow
	var lamp := PointLightSource.new(6.0, 28.0)
	lamp.position = Grid.cell_to_world(spot + Vector2i(-2, 0))
	world.add_child(lamp)
	world.rascal.global_position = Grid.cell_to_world(spot) + Vector2(4, 0)
	world.rascal.visual.facing = FacingDir.DOWN
	cam.step_zoom(2)
	cam.snap_to_target()
	await _frames(60)
	var shadows: ActorShadowLayer = lighting.shadows
	shadows.clip_to_walls = false
	await _frames(4)
	await _shot("shadow_wall_off")
	shadows.clip_to_walls = true
	await _frames(4)
	await _shot("shadow_wall_on")
	print("wall spot ", spot)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [out, name]
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
