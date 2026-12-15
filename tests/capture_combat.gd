extends Node
## Screenshots of the --combat-test scenario in tactical mode (needs a display; on Linux use
## xvfb-run): <out>_move.png (movement preview), <out>_target.png (Quick Attack targeting with hit
## %), <out>_enemy.png (after the runt's turn: log, floating damage), <out>_inspect_self.png
## (the R1 inspect panel on Rascal with exact values, Flow Mode toggled on). The _target shots
## show the panel on a hovered runt (condition words, no numbers).
##   godot --path . res://tests/capture_combat.tscn -- --out=/tmp/combat.png

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://combat.png"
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
	# Stand next to the runt and swing.
	var rc := runt.combatant.cell
	for d in Grid.NEIGHBORS_4:
		if not world.context.terrain.is_solid(rc - d):
			world.rascal.global_position = Grid.cell_to_world(rc - d)
			world.rascal.aim_direction = Vector2(d)
			break
	world.camera.snap_to_target()
	for i in world.context.tools.tools.size():
		if world.context.tools.tools[i].def.id == &"sword":
			world.context.tools.select(i)
	f.dice_script = [14, 12, 6]
	f.mouse_cell_override = rc
	f.start_swing()
	await _frames(60)
	var me := f.encounter.player()
	var reach := f.encounter.reachable_cells(me).keys()
	reach.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - me.cell).length() > Vector2(b - me.cell).length())
	f.mouse_cell_override = reach[0]
	await _frames(20)
	await _shot(out.get_basename() + "_move.png")
	f.mouse_cell_override = rc
	f.select_action(Encounter.QUICK_ATTACK)
	f.context.hud.hotbar.hover_cost = 1
	f.highlight_combatant(runt.combatant)
	await _frames(20)
	await _shot(out.get_basename() + "_target.png")
	f.context.hud.hotbar.hover_cost = 0
	f.selected_action = &""
	f.highlight_combatant(null)
	f.end_turn_pressed()
	for i in 400:
		if f.is_player_turn() and not f.is_busy():
			break
		await get_tree().process_frame
	await _frames(10)
	await _shot(out.get_basename() + "_enemy.png")
	f.select_action(Encounter.FULL_ATTACK)
	f.context.hud.hotbar.hover_cost = 2
	f.highlight_combatant(runt.combatant)
	await _frames(10)
	await _shot(out.get_basename() + "_target.png")
	f.selected_action = &""
	f.context.hud.hotbar.hover_cost = 0
	f.highlight_combatant(f.encounter.player())
	FlowMode.state().set_enabled(true)
	await _frames(10)
	await _shot(out.get_basename() + "_inspect_self.png")
	FlowMode.reset()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
