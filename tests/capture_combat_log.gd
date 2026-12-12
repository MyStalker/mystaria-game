extends Node
## Screenshot of the combat log window with two namesake runts (numbered at combat start).
##   xvfb-run godot --path . res://tests/capture_combat_log.tscn -- --out=/tmp/combat_log.png

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://combat_log.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	var runts := f.spawn_test_scenario()
	var runt: EnemyActor = runts[0]
	var rc := runt.combatant.cell
	var stand := rc
	for d in Grid.NEIGHBORS_4:
		if not world.context.terrain.is_solid(rc - d):
			stand = rc - d
			world.rascal.global_position = Grid.cell_to_world(stand)
			world.rascal.aim_direction = Vector2(d)
			break
	# A namesake close by, aware, so it joins from the start.
	for d in [Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(1, 1), Vector2i(-1, 1)]:
		var cell: Vector2i = stand + d
		if not world.context.terrain.is_solid(cell) and cell != rc:
			f.spawn_enemy(f.enemy_def(&"runt"), cell, true)
			break
	world.camera.snap_to_target()
	for i in world.context.tools.tools.size():
		if world.context.tools.tools[i].def.id == &"sword":
			world.context.tools.select(i)
	f.dice_script = [14, 12, 6, 9, 15, 4, 11, 20, 13, 7, 18, 3]
	f.mouse_cell_override = rc
	f.start_swing()
	await _frames(60)
	f.end_turn_pressed()
	for i in 600:
		if f.is_player_turn() and not f.is_busy():
			break
		await get_tree().process_frame
	await _frames(10)
	# Rascal's turn: strike the wounded runt so the log shows a full attack line.
	f.encounter.attack(f.encounter.player(), runt.combatant, Encounter.QUICK_ATTACK)
	await _frames(30)
	print(f.hud.log_text())
	await _shot(out)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
