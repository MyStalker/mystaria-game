extends Node
## Screenshots for the HUD notification placement (R4 toasts) and the prospector in combat:
##   <out>_quest_xp.png      a mining XP gain while the quest tracker shows under the minimap
##   <out>_pack_xp.png       the same gain with the pack window open
##   <out>_tutorial_xp.png   a gain and a level-up notice with a tutorial window open
##   <out>_combat_xp.png     combat started with the prospector out, then a combat XP gain
##   godot --path . --rendering-driver opengl3 res://tests/capture_toasts.tscn -- \
##       --out=/tmp/toasts [--size=1280x720] [--ui=1.5]
## --out is a filename prefix.

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://toasts"
	var ui := 1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg.begins_with("--ui="):
			ui = arg.trim_prefix("--ui=").to_float()
	var base := out.get_basename() if out.ends_with(".png") else out
	AccessibilitySettings.persist = false
	AccessibilitySettings.set_ui_scale(ui)
	HotbarState.persist = false
	HotbarState.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var ctx := world.context
	var hud := ctx.hud
	await _frames(20)
	if not hud.quest_tracker.visible:
		hud.quest_tracker.set_quest("Runts in the Old Workings",
				PackedStringArray(["0/3 delivered to Dame Vespera"]), "Ropes 2 · Captives 0 · Silver 0")
	await _frames(10)

	# 1. Mining XP while the quest tracker shows.
	MiningFeature.persistent_xp += 6
	await _wait(HudXpFeed.POLL_SECONDS + 0.4)
	await _shot(base + "_quest_xp.png")

	# 2. The pack window opens while the bar is up, then another gain.
	hud.inventory_window.visible = true
	MiningFeature.persistent_xp += 4
	await _wait(HudXpFeed.POLL_SECONDS + 0.4)
	await _shot(base + "_pack_xp.png")
	hud.inventory_window.visible = false
	await _frames(5)

	# 3. A tutorial window and a level-up notice with a gain.
	hud.show_tutorial("Prospecting", "Hold the prospector and [b]left click[/b] to listen for ore.")
	hud.level_up_notice.show_for(HeroSheet.get_persistent())
	MiningFeature.persistent_xp += 3
	await _wait(HudXpFeed.POLL_SECONDS + 0.4)
	await _shot(base + "_tutorial_xp.png")
	hud.hide_tutorial()
	hud.level_up_notice.hide()
	await _wait(HudXpFeed.HOLD_SECONDS + HudXpFeed.FADE_SECONDS + 0.2)

	# 4. Prospector out when a fight starts.
	for i in ctx.tools.tools.size():
		if ctx.tools.tools[i].def.id == &"prospector":
			ctx.tools.select(i)
	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	var runts := f.spawn_test_scenario()
	var runt: EnemyActor = runts[0]
	var rc := runt.combatant.cell
	for d in Grid.NEIGHBORS_4:
		if not ctx.terrain.is_solid(rc - d):
			world.rascal.global_position = Grid.cell_to_world(rc - d)
			world.rascal.aim_direction = Vector2(d)
			break
	world.camera.snap_to_target()
	await _frames(10)
	var prospector := get_tree().get_root().find_child("Prospector", true, false)
	if prospector != null and prospector.has_method("scan"):
		prospector.scan(Vector2(1, 0))
	await _frames(5)
	f.dice_script = [14, 12, 6]
	f.mouse_cell_override = rc
	# The runt walks into Rascal: an enemy-opened fight, with the prospector still in hand.
	f.start_combat_from_enemy(runt)
	for i in 900:
		if f.in_combat and f.is_player_turn() and not f.is_busy():
			break
		await get_tree().process_frame
	HeroSheet.get_persistent().progression.xp += 3
	await _wait(HudXpFeed.POLL_SECONDS + 0.4)
	await _shot(base + "_combat_xp.png")
	AccessibilitySettings.reset()
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
