extends Node
## The parts of the section 16 acceptance check that only show in drawn pixels. Needs a display
## (on Linux: xvfb-run -a -s "-screen 0 1280x720x24"), because headless Godot draws nothing.
##   godot --path . res://tests/acceptance_visual.tscn -- [--out=/tmp/visual] [--seed=N]
## Prints PASS/FAIL per check and exits 1 if any failed. With --out it also saves the frames it
## measured (<out>_seen.png, _remembered.png, _buried.png, _cracks_0..3.png).
##
## Checks: visible ground is in colour; remembered ground is monochrome (one tint, whatever the
## rock); never-seen ground and buried ore are black; each crack stage changes the tile.

var out := ""
var failures := 0
var main: Node


func _ready() -> void:
	var seed := 12345
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seed="):
			seed = arg.trim_prefix("--seed=").to_int()
	if DisplayServer.get_name() == "headless":
		print("FAIL  needs a display: run under xvfb-run")
		get_tree().quit(1)
		return
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	main.start_expedition(seed)
	await _frames(40)
	var world: World = main.world
	var map: TerrainMap = world.context.terrain
	var vis: Node = world.features.get_node(^"Visibility")
	var config: VisibilityConfig = vis.config
	var spawn: Vector2i = map.metadata["spawn_cell"]

	# 1. What he sees is in colour.
	var img := await _grab("seen")
	var seen_now: Array[Vector2i] = vis.vis.visible_cells()
	var colourful := 0
	var sampled := 0
	var seen_colour := {}  # cell -> colour while seen
	for c in seen_now:
		if not _on_screen(c):
			continue
		var px := _pixel(img, c)
		seen_colour[c] = px
		sampled += 1
		if px.s > 0.12 and px.v > 0.08:
			colourful += 1
	_check(sampled >= 30, "visible tiles on screen (%d)" % sampled)
	_check(colourful >= sampled / 3, "visible terrain is drawn in colour (%d of %d tiles clearly coloured)" % [colourful, sampled])

	# 2. Step out of the room: what he saw turns monochrome.
	var best := spawn
	var best_count := 0
	for c: Vector2i in map.metadata["main_path_cells"]:
		var dist := Vector2(c - spawn).length()
		if map.is_solid(c) or dist < 6.0 or dist > 16.0:
			continue
		var count := 0
		for s in seen_now:
			if absi(s.x - c.x) <= 8 and absi(s.y - c.y) <= 4 and not vis.vis.cell_visible_from(Vector2(c) + Vector2(0.5, 0.5), s):
				count += 1
		if count > best_count:
			best_count = count
			best = c
	world.rascal.global_position = Grid.cell_to_world(best)
	world.camera.snap_to_target()
	await _frames(40)
	img = await _grab("remembered")
	var tint := config.remembered_tint
	var remembered := 0
	var grey := 0
	var was_coloured_now_grey := 0
	for c in seen_now:
		if vis.vis.get_state(c) != VisibilityMap.REMEMBERED or not _on_screen(c):
			continue
		remembered += 1
		var px := _pixel(img, c)
		# Monochrome with the configured tint: the channels keep the tint's proportions.
		var b := maxf(px.b, 0.001)
		var is_grey := px.v < 0.03 or (absf(px.r / b - tint.r / tint.b) < 0.06 and absf(px.g / b - tint.g / tint.b) < 0.06)
		if is_grey:
			grey += 1
			if seen_colour.has(c) and (seen_colour[c] as Color).s > 0.2:
				was_coloured_now_grey += 1
	_check(remembered >= 8, "remembered tiles on screen after leaving the room (%d)" % remembered)
	_check(grey == remembered, "every remembered tile is monochrome (%d of %d)" % [grey, remembered])
	_check(was_coloured_now_grey >= 1, "tiles that were coloured while seen are grey once remembered (%d)" % was_coloured_now_grey)

	# 3. Never-seen ground is black, including buried ore right next to him.
	var black := 0
	var unseen := 0
	for y in range(-5, 6):
		for x in range(-9, 10):
			var c := Grid.world_to_cell(world.rascal.global_position) + Vector2i(x, y)
			if vis.is_cell_explored(c) or not _on_screen(c):
				continue
			unseen += 1
			if _pixel(img, c).v < 0.03:
				black += 1
	_check(unseen >= 20, "never-seen tiles on screen (%d)" % unseen)
	_check(black == unseen, "every never-seen tile is black (%d of %d)" % [black, unseen])

	var region := {}
	var queue: Array[Vector2i] = [spawn]
	region[spawn] = true
	var head := 0
	while head < queue.size() and region.size() < 6000:
		var c := queue[head]
		head += 1
		for n: Vector2i in Grid.NEIGHBORS_4:
			if not region.has(c + n) and map.in_bounds(c + n) and not map.is_solid(c + n):
				region[c + n] = true
				queue.append(c + n)
	var vein: Array = []
	var stand := spawn
	var near := INF
	for v: Array in map.metadata["veins"]:
		var exposed := false
		for c: Vector2i in v:
			for n: Vector2i in Grid.NEIGHBORS_8:
				if not map.is_solid(c + n):
					exposed = true
		if exposed:
			continue
		for open: Vector2i in region:
			var dist := Vector2(open - (v[0] as Vector2i)).length()
			if dist < near:
				near = dist
				vein = v
				stand = open
	if vein.is_empty():
		_check(false, "a buried vein to stand beside")
	else:
		world.rascal.global_position = Grid.cell_to_world(stand)
		world.camera.snap_to_target()
		await _frames(40)
		img = await _grab("buried")
		var on_screen := 0
		var dark := 0
		for c: Vector2i in vein:
			if _on_screen(c):
				on_screen += 1
				if _pixel(img, c).v < 0.03:
					dark += 1
		_check(on_screen >= 1, "buried ore tiles are within the screen, %.1f tiles away (%d tiles)" % [near, on_screen])
		_check(dark == on_screen, "buried ore is drawn black, not shown through the rock (%d of %d)" % [dark, on_screen])

	# 4. Each crack stage changes how the tile looks.
	main.open_practice_room()
	await _frames(20)
	world = main.world
	var mining: MiningFeature = world.features.get_node(^"Mining")
	var stone := Vector2i(16, 3)
	world.rascal.global_position = Grid.cell_to_world(Vector2i(14, 3))
	world.camera.snap_to_target()
	mining.target_override = stone
	var tiles: Array[Image] = []
	for stage in 4:
		await _frames(25)  # let impact particles and the flash fade
		img = await _grab("cracks_%d" % stage)
		tiles.append(_tile_image(img, stone))
		if stage < 3:
			world.rascal.global_position = Grid.cell_to_world(Vector2i(15, 3))
			await _frames(2)
			mining.swing(mining.selected_pickaxe())
			world.rascal.global_position = Grid.cell_to_world(Vector2i(14, 3))
	var darkness: Array[float] = []
	for t in tiles:
		darkness.append(_mean_value(t))
	for stage in range(1, 4):
		var changed := _changed_pixels(tiles[stage - 1], tiles[stage])
		_check(changed > 40, "stage %d looks different from stage %d (%d pixels changed)" % [stage, stage - 1, changed])
	_check(darkness[3] < darkness[0], "a nearly destroyed tile is visibly darker than an undamaged one (%.3f against %.3f)" % [darkness[3], darkness[0]])

	print("\n%s: %d visual check(s) failed" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	Audio.silence_and_quit(1 if failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	print("  %s  %s" % ["PASS" if condition else "FAIL", message])
	if not condition:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _grab(suffix: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if not out.is_empty():
		img.save_png("%s_%s.png" % [out, suffix])
	return img


func _screen(world_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world_pos


## True when the whole tile is on screen and clear of the HUD corners.
func _on_screen(cell: Vector2i) -> bool:
	var p := _screen(Grid.cell_to_world(cell))
	var size := get_viewport().get_visible_rect().size
	if p.x < 40 or p.y < 40 or p.x > size.x - 40 or p.y > size.y - 40:
		return false
	if (p.x < 380 and p.y < 150) or (p.x > size.x - 260 and p.y < 250) or p.y > size.y - 140:
		return false  # vitals, minimap, bottom bar
	# Not under Rascal or a prop drawn over the tile centre.
	return p.distance_to(_screen(main.world.rascal.global_position)) > 60.0


## Average colour of a few pixels around the tile's centre.
func _pixel(img: Image, cell: Vector2i) -> Color:
	var p := _screen(Grid.cell_to_world(cell))
	var sum := Vector3.ZERO
	var n := 0
	for dy in range(-6, 7, 3):
		for dx in range(-6, 7, 3):
			var c := img.get_pixel(clampi(int(p.x) + dx, 0, img.get_width() - 1), clampi(int(p.y) + dy, 0, img.get_height() - 1))
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	return Color(sum.x / n, sum.y / n, sum.z / n)


func _tile_image(img: Image, cell: Vector2i) -> Image:
	var top_left := _screen(Grid.cell_rect(cell).position)
	var bottom_right := _screen(Grid.cell_rect(cell).end)
	return img.get_region(Rect2i(Vector2i(top_left) + Vector2i(2, 2), Vector2i(bottom_right - top_left) - Vector2i(4, 4)))


func _changed_pixels(a: Image, b: Image) -> int:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.06:
				n += 1
	return n


func _mean_value(img: Image) -> float:
	var sum := 0.0
	for y in img.get_height():
		for x in img.get_width():
			sum += img.get_pixel(x, y).v
	return sum / (img.get_width() * img.get_height())
