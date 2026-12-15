extends Node
## Screenshots of the v05 portraits, vitals and combatant bars (needs a display; on Linux use
## xvfb-run). --out is a filename prefix; --size=WxH sets the window; --ui-scale=1.5 the UI scale.
##   <out>_explore.png      top-left vitals plate (portrait, Health, Mana) and the food and water
##                          plate, no text on the bars
##   <out>_hover.png        the pointer on the Health bar: value centred, "Health" plate at the cursor
##   <out>_focus.png        keyboard focus on the Mana bar: value centred, plate beside the bar
##   <out>_combat.png       combat settled: food and water faded, initiative row with "Your turn",
##                          under-feet HP / Mana bars on Rascal and the runt (the far runt is in fog)
##   <out>_damage_frost.png Rascal and the runt hurt and building frost: injury fill risen, frost
##                          strips beside it, frost over the under-feet HP bars
##   <out>_heal.png         both healed part way: the injury fill fallen, the frost strips unchanged
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       res://tests/capture_hud_v05_portraits.tscn -- --out=/tmp/v05 [--size=1280x720] [--ui-scale=1.5]

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://v05"
	var ui_scale := 1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg.begins_with("--ui-scale="):
			ui_scale = arg.trim_prefix("--ui-scale=").to_float()
	AccessibilitySettings.persist = false
	AccessibilitySettings.set_ui_scale(ui_scale)
	HotbarState.persist = false
	HotbarState.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var ctx := world.context
	await _frames(30)
	var surv := get_tree().get_first_node_in_group(SurvivalFeature.GROUP) as SurvivalFeature
	surv.stats.debug_set(&"food", 62.0)
	surv.stats.debug_set(&"water", 48.0)
	await _frames(5)
	await _shot(out + "_explore.png")

	var vitals := surv.hud_panel
	var hb := vitals._bars[&"health"] as UiHudVitalBar
	var r := hb.get_global_rect()
	get_viewport().warp_mouse(get_viewport().get_screen_transform().affine_inverse() * (r.position + Vector2(r.size.x * 0.6, r.size.y * 0.5)))
	hb.set_pointer_over(true)
	await _frames(5)
	await _shot(out + "_hover.png")
	hb.set_pointer_over(false)
	var mb := vitals._bars[&"mana"] as UiHudVitalBar
	mb.grab_focus()
	await _frames(5)
	await _shot(out + "_focus.png")
	mb.release_focus()
	# Park the pointer over the empty top of the screen so later shots show the idle bars.
	get_viewport().warp_mouse(Vector2(get_window().size) * Vector2(0.5, 0.25))

	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	var runts := f.spawn_test_scenario()
	var runt: EnemyActor = runts[0]
	var rc := runt.combatant.cell
	for d in Grid.NEIGHBORS_4:
		if not ctx.terrain.is_solid(rc - d * 2) and not ctx.terrain.is_solid(rc - d):
			world.rascal.global_position = Grid.cell_to_world(rc - d * 2)
			world.rascal.aim_direction = Vector2(d)
			break
	world.camera.snap_to_target()
	f.start_combat_from_enemy(runt)
	for i in 600:
		if f.is_player_turn() and not f.is_busy() and vitals.combat_blend >= 1.0:
			break
		await get_tree().process_frame
	f.mouse_cell_override = f.encounter.player().cell
	await _frames(10)
	await _shot(out + "_combat.png")

	var me := f.encounter.player()
	me.pool.take_damage(roundi(me.pool.get_max_hp() * 0.4))
	runt.combatant.pool.take_damage(roundi(runt.combatant.pool.get_max_hp() * 0.6))
	runt.combatant.pool.spend_mp(5)
	me.statuses.put(StatusCatalog.FREEZE, 45, StatusSet.Severity.STANDARD, 1, 30, 60)
	runt.combatant.statuses.put(StatusCatalog.FREEZE, 20, StatusSet.Severity.NONE, 1, 30, 60)
	await _frames(15)
	await _shot(out + "_damage_frost.png")
	surv.stats.debug_set(&"health", surv.stats.health + surv.stats.max_health() * 0.25)
	runt.combatant.pool._set_hp(runt.combatant.pool.get_hp() + roundi(runt.combatant.pool.get_max_hp() * 0.3))
	await _frames(15)
	await _shot(out + "_heal.png")
	AccessibilitySettings.reset()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
