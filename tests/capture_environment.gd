extends Node
## Screenshots of the --environment-test scenario (needs a display; on Linux use xvfb-run):
## <out>_overworld.png (river, pool, puddles, ice, steam, smoke) and <out>_tactical.png (combat
## next to the runt inside the steam: movement preview over difficult water/ice, hit % with the
## steam penalty).
##   godot --path . res://tests/capture_environment.tscn -- --out=/tmp/env.png

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://environment.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	EnvironmentFeature.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var ef: EnvironmentFeature = get_tree().get_first_node_in_group(&"environment")
	var sc := ef.build_test_scenario()
	world.camera.snap_to_target()
	await _frames(30)
	await _shot(out.get_basename() + "_overworld.png")
	# Tactical: fight the runt from inside the steam.
	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	var runt: EnemyActor = f.actor_for(f.encounter.find(&"env_test_runt")) if f.encounter else null
	for a in f.enemies:
		if a.combatant.id == &"env_test_runt":
			runt = a
	var steam_c: Vector2i = sc.steam[0]
	runt.combatant.cell = steam_c + Vector2i(1, 0) if not world.context.terrain.is_solid(steam_c + Vector2i(1, 0)) else steam_c
	runt.snap_to_cell()
	world.rascal.global_position = Grid.cell_to_world(steam_c + Vector2i(-1, 0))
	world.camera.snap_to_target()
	for i in world.context.tools.tools.size():
		if world.context.tools.tools[i].def.id == &"sword":
			world.context.tools.select(i)
	f.dice_script = [14, 20, 1]
	world.rascal.aim_direction = Vector2.RIGHT
	f.mouse_cell_override = runt.combatant.cell
	f.start_swing()
	await _frames(60)
	if not f.in_combat:
		f.start_combat_from_enemy(runt)
		await _frames(30)
	f.select_action(Encounter.QUICK_ATTACK)
	f.highlight_combatant(runt.combatant)
	await _frames(20)
	await _shot(out.get_basename() + "_tactical.png")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
