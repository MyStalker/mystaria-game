extends Node
## Three screenshots in a generated cave: a cave-in warning, a braced tunnel (<out>_support.png)
## and the danger symbol (<out>_danger.png). Needs a display; on Linux
## use xvfb-run). Digs two tunnels off the first room: one braced by a support, one left to cave in.
##   godot --path . res://tests/capture_structure.tscn -- --out=/tmp/structure.png [--debug] [--seed=N]

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://structure.png"
	var debug := false
	var seed := 12345
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--debug":
			debug = true
		elif arg.begins_with("--seed="):
			seed = arg.trim_prefix("--seed=").to_int()
	var map := CaveGenerator.generate(seed)
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	var feature: StructureFeature = world.features.get_node(^"Structure")
	var spawn: Vector2i = map.metadata["spawn_cell"]
	# Find two directions from open ground near spawn with 6 diggable tiles in a row.
	var tunnels: Array = []
	for r in range(1, 6):
		for d in Grid.NEIGHBORS_4:
			for off in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var start: Vector2i = spawn + d * r + off
				if map.is_solid(start) or not map.is_solid(start + d):
					continue
				var ok := true
				for k in range(1, 8):
					var c: Vector2i = start + d * k
					if not map.get_terrain(c).excavatable or not map.is_solid(c + Vector2i(d.y, d.x)) or not map.is_solid(c - Vector2i(d.y, d.x)):
						ok = false
				if ok and tunnels.filter(func(t: Array) -> bool: return t[1] == d).is_empty():
					tunnels.append([start, d])
	if tunnels.size() < 2:
		print("No room for two tunnels near spawn in seed %d" % seed)
		get_tree().quit(1)
		return
	# Tunnel A: 3 dug, a support, 3 more (all stable).
	var a_start: Vector2i = tunnels[0][0]
	var a_dir: Vector2i = tunnels[0][1]
	for k in range(1, 7):
		map.set_terrain(a_start + a_dir * k, &"floor")
		if k == 3:
			feature.system.place_support(a_start + a_dir * 3)
	# Tunnel B: 5 dug with no support: tiles 4 and 5 start to fall.
	var b_start: Vector2i = tunnels[1][0]
	var b_dir: Vector2i = tunnels[1][1]
	for k in range(1, 6):
		map.set_terrain(b_start + b_dir * k, &"floor")
	feature.system.refresh()
	world.rascal.global_position = Grid.cell_to_world(b_start + b_dir * 2)
	world.camera.snap_to_target()
	if debug:
		DebugFlags.set_flag(&"stability", true)
	for i in 70:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	# Second shot beside the braced tunnel.
	world.rascal.global_position = Grid.cell_to_world(a_start + a_dir * 2)
	world.camera.snap_to_target()
	for i in 20:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.get_basename() + "_support.png")
	# Third shot: the danger symbol when Rascal tries to take down the load-bearing support.
	world.rascal.global_position = Grid.cell_to_world(a_start + a_dir * 4)
	world.camera.snap_to_target()
	feature.act_on(a_start + a_dir * 3)
	for i in 12:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.get_basename() + "_danger.png")
	print("Saved %s (seed %d, zones %d, supports %d)" % [out, seed, feature.system.zones.size(), feature.system.support_cells().size()])
	Audio.silence_and_quit()
