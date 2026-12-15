extends Node
## Screenshots of the Flow Mode settings panel (N05; needs a display; on Linux use xvfb-run):
##   <out>_panel.png   the overworld with the panel open above the hotbar, at the defaults
##   <out>_combat.png  in a fight, Flow Mode on, mana limit off, enemy ambush ticked
##   godot --path . res://tests/capture_flow_mode.tscn -- --out=/tmp/flow.png [--size=1920x1080]

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://flow.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	FlowMode.persist = false
	FlowMode.reset()
	HotbarState.persist = false
	HotbarState.reset_persistent()
	CombatFeature.natural_spawns = false
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	world.camera.snap_to_target()
	var bar := world.context.hud.hotbar
	await _frames(20)
	bar.open_flow_panel()
	await _frames(10)
	await _shot(out.get_basename() + "_panel.png")
	bar.flow_panel.close()

	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	var runts := f.spawn_test_scenario()
	var rc: Vector2i = runts[0].combatant.cell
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
	var fm := FlowMode.state()
	fm.set_enabled(true)
	fm.set_mp_limit_on(false)
	fm.set_eligible(FlowMode.ENEMY_AMBUSH, true)
	fm.set_hp_limit(40)
	bar.open_flow_panel()
	await _frames(10)
	await _shot(out.get_basename() + "_combat.png")
	FlowMode.reset()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
