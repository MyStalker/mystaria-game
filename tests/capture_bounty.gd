extends Node
## Screenshots for Milestone 2 (needs a display; on Linux use xvfb-run):
##   <out>_enemies.png  runt, miner, hunter and Kharak placeholders, hunter arrow in flight
##   <out>_capture.png  tactical Capture targeting on an incapacitated runt
##   <out>_escort.png   captives following Rascal to Dame Vespera's post in the start area
##   <out>_vespera.png  talking to Vespera: the dialogue panel with the yellow "?" hand-over choice
##   <out>_vespera_report.png  her reply after the hand-over
##   godot --path . res://tests/capture_bounty.tscn -- --out=/tmp/bounty.png [--size=1920x1080]

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }


func _ready() -> void:
	var out := "user://bounty.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	CombatFeature.natural_spawns = false
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	var rows := PackedStringArray()
	for y in 14:
		rows.append("#".repeat(30) if y == 0 or y == 13 else "#" + ".".repeat(28) + "#")
	var map := TerrainMap.from_rows(rows, LEGEND)
	map.metadata["spawn_cell"] = Vector2i(8, 7)
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	world.camera.snap_to_target()
	# 1. Line-up and an arrow.
	f.spawn_enemy(f.enemy_def(&"runt"), Vector2i(11, 5))
	f.spawn_enemy(f.enemy_def(&"miner"), Vector2i(13, 5))
	f.spawn_enemy(f.enemy_def(&"kharak"), Vector2i(15, 4), false, &"kharak_tunnel")
	var hunter := f.spawn_enemy(f.enemy_def(&"hunter"), Vector2i(14, 9), true)
	hunter.shot_cooldown = 0.0
	world.rascal.move_intent_override = Vector2.UP
	await _frames(8)
	world.rascal.move_intent_override = Vector2.ZERO
	hunter.shot_cooldown = 99.0
	await _shot(out.get_basename() + "_enemies.png")
	world.queue_free()
	await _frames(2)

	# 2. Capture targeting in tactical combat.
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	f = get_tree().get_first_node_in_group(&"combat")
	world.camera.snap_to_target()
	var r1 := f.spawn_enemy(f.enemy_def(&"runt"), Vector2i(9, 7), true)
	var r2 := f.spawn_enemy(f.enemy_def(&"runt"), Vector2i(10, 8), true)
	f.dice_script = [20, 1, 1, 15]
	f.start_combat_from_enemy(r1)
	await _wait_turn(f)
	r1.combatant.pool.take_damage(40)
	f.encounter.attack(f.encounter.player(), r1.combatant, Encounter.QUICK_ATTACK)
	await _wait_turn(f)
	f.encounter.dice.script([1, 1, 1])
	f.end_turn_pressed()
	await _frames(2)
	await _wait_turn(f)
	f.select_action(Encounter.CAPTURE)
	f.context.hud.hotbar.hover_cost = 2
	f.mouse_cell_override = r1.combatant.cell
	await _frames(20)
	await _shot(out.get_basename() + "_capture.png")
	f.context.hud.hotbar.hover_cost = 0
	f.click_cell(r1.combatant.cell)
	f.encounter.finish(Encounter.Outcome.ENDED_MANUAL)
	r2.combatant.pool.take_damage(45)
	r2.combatant.state = Combatant.State.INCAPACITATED
	world.context.inventory.add(Defs.item(&"rope"), 1)
	world.rascal.global_position = Grid.cell_to_world(r2.combatant.cell + Vector2i(-1, 0))
	f.try_overworld_capture()
	var inv := world.context.inventory
	world.queue_free()
	await _frames(2)

	# 3. Home with the two captives, beside Vespera.
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox", inv)
	await _frames(2)
	var b: BountyFeature = get_tree().get_first_node_in_group(&"bounty")
	if b.post != null:
		world.rascal.global_position = b.post.global_position + Vector2(-60, 10)
		world.rascal.move_intent_override = Vector2.RIGHT
		await _frames(50)
		world.rascal.move_intent_override = Vector2.ZERO
		await _frames(20)
	world.camera.snap_to_target()
	await _frames(5)
	await _shot(out.get_basename() + "_escort.png")
	if b.post != null:
		b.talk_to_vespera()
		b.dialogue_runner.advance()
		await _frames(6)
		await _shot(out.get_basename() + "_vespera.png")
		b.dialogue_runner.choose(0)
		await _frames(6)
		await _shot(out.get_basename() + "_vespera_report.png")
	get_tree().quit()


func _wait_turn(f: CombatFeature) -> void:
	for i in 600:
		if f.is_player_turn() and not f.is_busy():
			return
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
