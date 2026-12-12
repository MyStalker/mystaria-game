extends Node
## Screenshots for the four-way facing placeholders (needs a display; on Linux use xvfb-run):
##   <out>_gallery.png  every character in all four facings, labelled with its asset IDs
##   <out>_world.png    Rascal in a cave with an enemy on each side, all turned toward him
##   <out>_hub.png      the start area: Mel turned toward Rascal, Dame Vespera at her post
##   xvfb-run godot --path . res://tests/capture_facing.tscn -- --out=/tmp/facing

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }


class Gallery:
	extends Node2D
	const CELL := Vector2(78, 70)

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(-20, -40, 120 + CELL.x * 4, 60 + CELL.y * CharacterSprites.CHARACTERS.size()), Color("2b2f2a"))
		for j in FacingDir.ALL.size():
			draw_string(font, Vector2(110 + j * CELL.x, -16), FacingDir.NAMES[j], HORIZONTAL_ALIGNMENT_CENTER, CELL.x - 20, 11, Color("d8d0b8"))
		for i in CharacterSprites.CHARACTERS.size():
			var c: StringName = CharacterSprites.CHARACTERS[i]
			var y := 52.0 + i * CELL.y
			draw_string(font, Vector2(-12, y - 14), String(c), HORIZONTAL_ALIGNMENT_LEFT, 110, 11, Color("efe6d2"))
			for j in FacingDir.ALL.size():
				var feet := Vector2(140 + j * CELL.x, y)
				# Kharak (2 tiles) is drawn by smaller Scaled nodes so the rows line up.
				if c != &"kharak":
					CharacterSprites.draw_character(self, c, FacingDir.ALL[j], feet)


class Scaled:
	extends Node2D
	var character: StringName
	var dir := 0

	func _draw() -> void:
		CharacterSprites.draw_character(self, character, dir, Vector2.ZERO)


func _ready() -> void:
	var out := "/tmp/facing"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	CombatFeature.natural_spawns = false
	await _gallery(out + "_gallery.png")
	await _world(out + "_world.png")
	await _hub(out + "_hub.png")
	get_tree().quit()


func _gallery(path: String) -> void:
	var root := Node2D.new()
	add_child(root)
	var g := Gallery.new()
	root.add_child(g)
	var kharak_row := CharacterSprites.CHARACTERS.find(&"kharak")
	for j in FacingDir.ALL.size():
		var s := Scaled.new()
		s.character = &"kharak"
		s.dir = FacingDir.ALL[j]
		s.scale = Vector2.ONE * 0.62
		s.position = Vector2(140 + j * Gallery.CELL.x, 52.0 + kharak_row * Gallery.CELL.y)
		root.add_child(s)
	var cam := Camera2D.new()
	cam.zoom = Vector2.ONE * 2.0
	cam.position = Vector2(190, 230)
	root.add_child(cam)
	cam.make_current()
	await _frames(4)
	await _shot(path)
	root.queue_free()
	await _frames(2)


func _world(path: String) -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	var rows := PackedStringArray()
	for y in 16:
		rows.append("#".repeat(26) if y == 0 or y == 15 else "#" + ".".repeat(24) + "#")
	var map := TerrainMap.from_rows(rows, LEGEND)
	map.metadata["spawn_cell"] = Vector2i(12, 8)
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	var enemies := [
		f.spawn_enemy(f.enemy_def(&"runt"), Vector2i(12, 5)),
		f.spawn_enemy(f.enemy_def(&"miner"), Vector2i(9, 8)),
		f.spawn_enemy(f.enemy_def(&"hunter"), Vector2i(15, 8)),
		f.spawn_enemy(f.enemy_def(&"kharak"), Vector2i(12, 10), false, &"kharak_tunnel"),
	]
	world.rascal.move_intent_override = Vector2.RIGHT
	await _frames(3)
	world.rascal.move_intent_override = Vector2.ZERO
	world.rascal.input_enabled = false
	world.camera.snap_to_target()
	for a: EnemyActor in enemies:
		a.stun_time = 99.0
	for i in 6:
		for a: EnemyActor in enemies:
			a.face_toward(world.rascal.global_position)
		await _frames(1)
	await _shot(path)
	world.queue_free()
	await _frames(2)


func _hub(path: String) -> void:
	ShopFeature.reset_persistent()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	var world: World = main.world
	var shop := world.features.get_node(^"Shop") as ShopFeature
	# Rascal just right of Mel (who turns to him); Vespera is out of range and faces down.
	world.rascal.global_position = shop.stall.global_position + ShopStall.NPC_FEET + Vector2(Grid.TILE_SIZE * 2.5, -4)
	world.rascal.input_enabled = false
	world.camera.snap_to_target()
	await _frames(12)
	await _shot(path)
	main.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
