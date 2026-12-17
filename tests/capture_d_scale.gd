extends Node
## D-scale demo shots for Morrie's D-scale integration brief (2026-12-15), at normal gameplay
## zoom under Rascal's lantern. Run once per spacing with the same fixtures, then compare:
##   godot --path . --resolution 1920x1080 res://tests/capture_d_scale.tscn -- --out=/tmp/d32 --spacing-off
##   godot --path . --resolution 1920x1080 res://tests/capture_d_scale.tscn -- --out=/tmp/d43 --fixtures=/tmp/d32/fixtures.json
## Needs a display (Linux: xvfb-run). Rascal and the runt (a static test character) use Morrie's
## D facings in both runs; only the cell spacing differs (see DScaleDemo).
## Shots:
##   straight_wall    a long straight wall face with floor in front
##   seam             a stone-to-earth wall with the D wide clean face as the join
##   spawn_12345 / spawn_777   the start of two seeds, lantern lit
##   front_of_wall / behind_wall   Rascal and the runt south of a one-cell wall (in front), then
##                    north of it (behind), by the same lantern
##   coal_exposed / coal_depleted   a coal vein, then the same after mining one cell
## Writes <out>/<nn>_<shot>.png, <out>/fixtures.json and <out>/capture_log.txt.

const SEED_SCAN := [12345, 777, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20,
		21, 22, 23, 24, 25, 26, 27, 28, 29, 30]
const ACTOR := preload("res://tests/d_scale_test_actor.gd")

var main: Node
var out := "user://d_scale"
var world: World
var art: Node
var vis: Node
var runt: Node2D
var n := 0
var log_lines: PackedStringArray = []


func _ready() -> void:
	var fixtures_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--fixtures="):
			fixtures_path = arg.trim_prefix("--fixtures=")
		elif arg == "--spacing-off":
			DScaleDemo.spacing_override = 0
	DirAccess.make_dir_recursive_absolute(out)
	CombatFeature.natural_spawns = false
	HotbarState.persist = false
	AccessibilitySettings.persist = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	_say("D art %s, D spacing %s (x%.3f: a cell shows as %.1f units)" % [DScaleDemo.art_on(), DScaleDemo.spacing_on(),
			DScaleDemo.SPACING if DScaleDemo.spacing_on() else 1.0,
			Grid.TILE_SIZE * (DScaleDemo.SPACING if DScaleDemo.spacing_on() else 1.0)])
	var fixtures := {}
	if fixtures_path != "":
		fixtures = JSON.parse_string(FileAccess.get_file_as_string(fixtures_path))
	else:
		fixtures = await _find_fixtures()
	var f := FileAccess.open("%s/fixtures.json" % out, FileAccess.WRITE)
	f.store_string(JSON.stringify(fixtures, " "))
	f.close()
	await _shoot_all(fixtures)
	var lf := FileAccess.open("%s/capture_log.txt" % out, FileAccess.WRITE)
	lf.store_string("\n".join(log_lines) + "\n")
	lf.close()
	get_tree().quit()


func _say(line: String) -> void:
	print(line)
	log_lines.append(line)


func _open(seed: int) -> void:
	if runt != null and is_instance_valid(runt):
		runt.queue_free()
		runt = null
	main.start_expedition(seed)
	await get_tree().physics_frame
	await get_tree().process_frame
	world = main.world
	art = get_tree().get_first_node_in_group(&"cave_art")
	vis = get_tree().get_first_node_in_group(&"visibility")


func _arr(c: Vector2i) -> Array:
	return [c.x, c.y]


func _cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


func _open_floor(map: TerrainMap, c: Vector2i) -> bool:
	return map.in_bounds(c) and not map.is_solid(c)


func _find_fixtures() -> Dictionary:
	var fx := {}
	for seed in SEED_SCAN:
		if fx.has("straight_wall") and fx.has("seam") and fx.has("thin_wall") and fx.has("coal"):
			break
		await _open(seed)
		var map := world.context.terrain
		var walls: CaveWallView = art.walls
		for y in range(1, map.size.y - 3):
			var x := 0
			while x < map.size.x:
				if not walls.is_face(Vector2i(x, y)):
					x += 1
					continue
				var x0 := x
				while x < map.size.x and walls.is_face(Vector2i(x, y)):
					x += 1
				var length := x - x0
				# Two rows of floor in front of the whole run, so the shot reads.
				var clear := true
				for k in range(x0, x):
					if not _open_floor(map, Vector2i(k, y + 1)) or not _open_floor(map, Vector2i(k, y + 2)):
						clear = false
				if not clear:
					continue
				var styles := []
				for k in range(x0, x):
					styles.append(walls.style_of(Vector2i(k, y)))
				if not fx.has("straight_wall") and length >= 7 and styles.count(styles[0]) == length:
					fx["straight_wall"] = { "seed": seed, "cell": _arr(Vector2i(x0 + length / 2, y)), "length": length }
				if not fx.has("seam"):
					var j := CaveWallView.JOIN_CELLS_EACH_SIDE
					for i in range(j, length - j + 1):
						var ok: bool = styles[i - 1] != styles[i]
						for k in range(i - j, i + j):
							if styles[k] != (styles[i - 1] if k < i else styles[i]):
								ok = false
						if ok:
							fx["seam"] = { "seed": seed, "cell": _arr(Vector2i(x0 + i, y)) }
							break
		# A wall one cell thick with floor on both sides (north: behind it, south: in front).
		if not fx.has("thin_wall"):
			for y in range(2, map.size.y - 3):
				for x in range(2, map.size.x - 3):
					var ok := true
					for dx in range(-1, 2):
						var c := Vector2i(x + dx, y)
						if not map.is_solid(c) or not walls.is_face(c):
							ok = false
						if not _open_floor(map, c + Vector2i(0, -1)) or not _open_floor(map, c + Vector2i(0, -2)):
							ok = false
						if not _open_floor(map, c + Vector2i(0, 1)) or not _open_floor(map, c + Vector2i(0, 2)):
							ok = false
					if ok:
						fx["thin_wall"] = { "seed": seed, "cell": _arr(Vector2i(x, y)) }
						break
				if fx.has("thin_wall"):
					break
		if not fx.has("coal"):
			for y in range(1, map.size.y - 3):
				for x in range(1, map.size.x - 5):
					var c := Vector2i(x, y)
					if art.ore_faces.is_ore_face(c - Vector2i(1, 0)) or not art.ore_faces.is_ore_face(c):
						continue
					var k := 0
					while art.ore_faces.is_ore_face(c + Vector2i(k, 0)):
						k += 1
					if k < 3:
						continue
					var ok := true
					for i in k:
						if not _open_floor(map, c + Vector2i(i, 1)) or not _open_floor(map, c + Vector2i(i, 2)):
							ok = false
					if ok:
						fx["coal"] = { "seed": seed, "cell": _arr(c), "length": k }
						break
				if fx.has("coal"):
					break
	return fx


func _shoot_all(fx: Dictionary) -> void:
	for key in ["straight_wall", "seam"]:
		if not fx.has(key):
			_say("no fixture found for %s" % key)
			continue
		await _open(int(fx[key].seed))
		var cell := _cell(fx[key].cell)
		_say("%s: seed %s cell %s" % [key, fx[key].seed, cell])
		await _shoot(key, Grid.cell_to_world(cell + Vector2i(1, 2)), Grid.cell_to_world(cell) + Vector2(0, 40))
	for seed in [12345, 777]:
		await _open(seed)
		var spawn: Vector2i = world.context.terrain.metadata.get("spawn_cell", Vector2i.ZERO)
		_say("spawn_%d: Rascal at the spawn %s" % [seed, spawn])
		await _shoot("spawn_%d" % seed, Grid.cell_to_world(spawn), Grid.cell_to_world(spawn))
	if fx.has("thin_wall"):
		await _open(int(fx.thin_wall.seed))
		var c := _cell(fx.thin_wall.cell)
		_say("thin wall: seed %s cell %s (floor north and south)" % [fx.thin_wall.seed, c])
		var at := Grid.cell_to_world(c)
		await _shoot("front_of_wall", Grid.cell_to_world(c + Vector2i(0, 1)), at, Grid.cell_to_world(c + Vector2i(1, 1)), FacingDir.UP)
		await _shoot("behind_wall", Grid.cell_to_world(c + Vector2i(0, -1)), at, Grid.cell_to_world(c + Vector2i(1, -1)), FacingDir.DOWN)
	else:
		_say("no fixture found for thin_wall")
	if fx.has("coal"):
		await _open(int(fx.coal.seed))
		var c := _cell(fx.coal.cell)
		var length := int(fx.coal.length)
		var look := Grid.cell_to_world(c) + Vector2((length - 1) * Grid.TILE_SIZE * 0.5, 40)
		var stand := Grid.cell_to_world(c + Vector2i(length / 2, 2))
		_say("coal: seed %s cell %s run of %d" % [fx.coal.seed, c, length])
		await _shoot("coal_exposed", stand, look)
		var target := c + Vector2i(length / 2, 0)
		var got := await _mine(target, target + Vector2i(0, 1))
		_say("coal: mined %s broke=%s coal %d -> %d" % [target, got.broke, got.before, got.after])
		await _shoot("coal_depleted", stand, look)
	else:
		_say("no fixture found for coal")


func _place_runt(pos: Vector2, facing: int) -> void:
	if runt == null or not is_instance_valid(runt):
		runt = Node2D.new()
		runt.set_script(ACTOR)
		runt.name = "DScaleRunt"
		world.get_node("Props").add_child(runt)
	runt.global_position = pos
	runt.set(&"facing", facing)
	runt.visible = true


func _shoot(shot: String, pos: Vector2, at: Vector2, runt_pos := Vector2.INF, facing := FacingDir.DOWN) -> void:
	if runt_pos != Vector2.INF:
		_place_runt(runt_pos, facing)
		world.rascal.visual.facing = facing
	elif runt != null and is_instance_valid(runt):
		runt.visible = false
	get_viewport().warp_mouse(Vector2(1910, 1070))
	var cam: FollowCamera = world.camera
	cam.target = null
	world.rascal.global_position = pos
	cam.global_position = at
	cam.reset_smoothing()
	if vis != null:
		vis.refresh()
	for i in 12:
		await get_tree().physics_frame
	world.rascal.global_position = pos
	cam.global_position = at
	cam.zoom = Vector2.ONE * cam.current_zoom_level()
	cam.reset_smoothing()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	n += 1
	var path := "%s/%02d_%s.png" % [out, n, shot]
	get_viewport().get_texture().get_image().save_png(path)
	cam.target = world.rascal
	_say("saved %s (camera zoom %.2f)" % [path, cam.zoom.x])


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
