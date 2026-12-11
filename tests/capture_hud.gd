extends Node
## Screenshots of the hub, the cave HUD, the inventory window and the debug panel. Needs a display
## (on Linux: xvfb-run).
##   godot --path . res://tests/capture_hud.tscn -- --out=/tmp/hud [--seed=N]
## Saves <out>_hub.png, _cave.png, _prospect.png, _warning.png, _pack.png, _debug_actions.png,
## _debug_overlays.png, _debug_balance.png and _surface.png.

var out := "user://hud"


func _ready() -> void:
	var seed := 12345
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seed="):
			seed = arg.trim_prefix("--seed=").to_int()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(30)
	await _shot("hub")

	# Hub: stand at the anvil so a prompt and highlight show.
	var hub: HubFeature = main.world.features.get_node(^"Hub")
	main.world.rascal.global_position = hub.station(&"repair").global_position + Vector2(0, 20)
	await _frames(20)
	await _shot("hub_station")

	main.start_expedition(seed)
	await _frames(10)
	var world: World = main.world
	var ctx := world.context
	var mining: MiningFeature = world.features.get_node(^"Mining")
	# Mine the nearest ore so the pack shows something, and wear the pickaxe a little.
	var ore := _nearest_mineral(ctx.terrain, Grid.world_to_cell(world.rascal.global_position))
	var excavation := mining.excavation
	var pick := ctx.tools.selected()
	for cell: Vector2i in ore:
		while ctx.terrain.is_solid(cell):
			var r := Excavation.StrikeResult.new()
			ctx.terrain.set_damage(cell, 0.0)
			var def := ctx.terrain.get_terrain(cell)
			ctx.terrain.set_terrain(cell, def.broken_into)
			ctx.inventory.add(def.drop_item, def.drop_quantity)
			MiningFeature.persistent_xp += def.mining_xp
			r.status = Excavation.Status.BROKE
	mining._show_xp()
	pick.durability = 131
	var stats: Node = get_tree().get_first_node_in_group(&"player_stats")
	stats.stats.debug_set(&"food", 62.0)
	stats.stats.debug_set(&"water", 24.0)
	stats.stats.debug_set(&"health", 70.0)
	stats.stats.debug_set(&"sprint", 9.0)
	mining.direction_override = Vector2.LEFT
	await _frames(30)
	await _shot("cave")

	# Prospector reading.
	ctx.tools.select(1)
	var prospector: Node = world.features.get_node(^"Prospector")
	await _frames(5)
	var next_ore := _nearest_mineral(ctx.terrain, Grid.world_to_cell(world.rascal.global_position))
	if not next_ore.is_empty():
		# Stand a few tiles from the next vein, on open ground, and scan toward it.
		prospector.scan((Grid.cell_to_world(next_ore[0]) - world.rascal.global_position).normalized())
	await _frames(25)
	await _shot("prospect")
	ctx.tools.select(0)

	# Structural warning: dig an unsupported tunnel under Rascal.
	var structure: StructureFeature = world.features.get_node(^"Structure")
	var tunnel := _find_tunnel(ctx.terrain, Grid.world_to_cell(world.rascal.global_position))
	if not tunnel.is_empty():
		for k in range(1, 6):
			ctx.terrain.set_terrain(tunnel[0] + tunnel[1] * k, &"floor")
		structure.system.refresh()
		world.rascal.global_position = Grid.cell_to_world(tunnel[0] + tunnel[1] * 4)
		world.camera.snap_to_target()
		await _frames(40)
		await _shot("warning")
		world.rascal.global_position = Grid.cell_to_world(tunnel[0])
		world.camera.snap_to_target()

	# Inventory window with something in the Shimmer.
	ctx.inventory.move_stack_to(ctx.inventory.shimmer, 0)
	ctx.hud.inventory_window.visible = true
	await _frames(10)
	await _shot("pack")
	ctx.hud.inventory_window.visible = false

	main.debug_panel.open()
	var tabs: TabContainer = main.debug_panel.find_children("*", "TabContainer", true, false)[0]
	for i in 3:
		tabs.current_tab = i
		await _frames(10)
		await _shot(["debug_actions", "debug_overlays", "debug_balance"][i])
	main.debug_panel.close()

	main.start_surface(seed)
	await _frames(40)
	await _shot("surface")
	print("Saved screenshots to %s_*.png" % out)
	Audio.silence_and_quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(suffix: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, suffix])


## Cells of the mineral cluster nearest to `from` (up to 9 cells).
func _nearest_mineral(map: TerrainMap, from: Vector2i) -> Array:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in map.size.y:
		for x in map.size.x:
			var c := Vector2i(x, y)
			if map.get_terrain(c).mineral and Vector2(c - from).length() < best_d:
				best_d = Vector2(c - from).length()
				best = c
	if best.x < 0:
		return []
	var out_cells: Array = [best]
	var i := 0
	while i < out_cells.size() and out_cells.size() < 9:
		for n: Vector2i in Grid.NEIGHBORS_4:
			var c: Vector2i = out_cells[i] + n
			if map.get_terrain(c).mineral and not out_cells.has(c):
				out_cells.append(c)
		i += 1
	return out_cells


## [open start cell, direction] with 7 diggable tiles in a row walled on both sides, near `from`.
func _find_tunnel(map: TerrainMap, from: Vector2i) -> Array:
	for r in range(1, 8):
		for d: Vector2i in Grid.NEIGHBORS_4:
			for off in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var start: Vector2i = from + d * r + off
				if map.is_solid(start) or not map.is_solid(start + d):
					continue
				var ok := true
				for k in range(1, 8):
					var c: Vector2i = start + d * k
					var side := Vector2i(d.y, d.x)
					if not map.get_terrain(c).excavatable or not map.is_solid(c + side) or not map.is_solid(c - side):
						ok = false
				if ok:
					return [start, d]
	return []
