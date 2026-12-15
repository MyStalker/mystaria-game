extends Node
## Screenshots of status effects in tactical mode (needs a display; on Linux use xvfb-run):
## <out>_frost.png: one runt with standard frost, one frozen solid, Rascal with frost buildup on
## his HUD health bar. <out>_zoom.png: the same, camera zoomed in on the runts.
## <out>_stack.png: Rascal with several statuses at once (advanced frost, poisoned, and the
## placeholder icons for incapacitated and Shimmer Guard) to check stacking and labels.
##   godot --path . res://tests/capture_status.tscn -- --out=/tmp/status.png

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://status.png"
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
	for d in Grid.NEIGHBORS_4:
		if not world.context.terrain.is_solid(rc - d):
			world.rascal.global_position = Grid.cell_to_world(rc - d)
			world.rascal.aim_direction = Vector2(d)
			break
	world.camera.snap_to_target()
	for i in world.context.tools.tools.size():
		if world.context.tools.tools[i].def.id == &"sword":
			world.context.tools.select(i)
	# A low swing: hits without freezing solid, so the runt shows standard frost.
	f.dice_script = [14, 12, 6]
	f.mouse_cell_override = rc
	f.start_swing()
	await _frames(60)
	var enc := f.encounter
	for a: EnemyActor in runts:
		if not enc.combatants.has(a.combatant):
			enc.join(a.combatant)
	var others := runts.filter(func(a: EnemyActor) -> bool: return a != runt)
	# Runt 1 was frozen solid by the opening blow; show the other at standard frost next to it.
	if not others.is_empty():
		var o: EnemyActor = others[0]
		var free_cell := rc + (rc - Grid.world_to_cell(world.rascal.global_position))
		o.combatant.cell = free_cell
		o.snap_to_cell()
		enc.apply_status(o.combatant, StatusCatalog.FREEZE, 50)
	enc.apply_status(enc.player(), StatusCatalog.FREEZE, 90)
	await _frames(30)
	await _shot(out.get_basename() + "_frost.png")
	var st := (get_tree().get_first_node_in_group(SurvivalFeature.GROUP) as SurvivalFeature).stats.statuses
	st.put(StatusCatalog.FREEZE, 70, StatusSet.Severity.ADVANCED, 1, 30, 60)
	st.put(&"poisoned", 20, StatusSet.Severity.NONE, 1, 30, 60)
	st.put(&"incapacitated", 40, StatusSet.Severity.STANDARD, 1, 30, 60)
	st.put(&"shimmer_guard", 15, StatusSet.Severity.NONE, 1, 30, 60)
	await _frames(10)
	await _shot(out.get_basename() + "_stack.png")
	print(f.hud.log_text())
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
