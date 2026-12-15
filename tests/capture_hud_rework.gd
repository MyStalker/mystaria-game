extends Node
## Screenshots of the reworked HUD (needs a display; on Linux use xvfb-run):
##   <out>_explore.png    vitals bottom left, circular minimap, quest tracker under it, a prompt,
##                        a hint and the controls line above the hotbar (native message pills)
##   <out>_fade_mid.png   0.75 s into combat: food and water half faded, health and mana sliding down
##   <out>_combat.png     combat layout settled
##   <out>_tutorial.png   the capture tutorial window
##   <out>_pause.png      the pause menu (its settings: capture_settings)
##   <out>_tooltip.png    an item tooltip in the display face
##   <out>_prospector.png a prospector reading above the centred hotbar
##   <out>_alert.png      a top-centre structural warning (native alert pill)
##   godot --path . res://tests/capture_hud_rework.tscn -- --out=/tmp/hud.png [--size=1280x720]

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://hud.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	var base := out.get_basename()
	HotbarState.persist = false
	HotbarState.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var ctx := world.context
	ctx.inventory.add(Defs.item(&"trail_bread"), 3)
	ctx.inventory.add(Defs.item(&"healing_draught"), 2)
	ctx.hud.hotbar.layout.place_item(&"tools", 12, &"trail_bread")
	await _frames(30)
	var prompt := Label.new()
	prompt.text = "E: Leave the cave"
	ctx.hud.add_prompt(prompt)
	ctx.hud.show_hint("Tools repaired", 30.0)
	await _frames(5)
	await _shot(base + "_explore.png")
	prompt.visible = false
	ctx.hud.show_hint("")
	var alert := Label.new()
	alert.text = "CAVE-IN!  Get clear or brace it: 3.2 s"
	var alert_panel := PanelContainer.new()
	alert_panel.theme_type_variation = &"HudAlertPanel"
	alert.theme_type_variation = &"HudAlert"
	alert_panel.add_child(alert)
	ctx.hud.add_alert(alert_panel)
	await _frames(3)
	await _shot(base + "_alert.png")
	alert_panel.queue_free()

	# Prospector reading.
	for i in ctx.tools.tools.size():
		if ctx.tools.tools[i].def.tool_type == ToolDef.ToolType.PROSPECTOR:
			ctx.tools.select(i)
	var pf := get_tree().get_first_node_in_group(&"prospector")
	if pf == null:
		for n in get_tree().root.find_children("*", "", true, false):
			if n.has_method("selected_prospector"):
				pf = n
				break
	if pf != null:
		pf.scan(Vector2.RIGHT)
	await _frames(10)
	await _shot(base + "_prospector.png")

	var tip: Control = await _show_tooltip(ctx.hud.hotbar.slots[12])
	await _frames(5)
	await _shot(base + "_tooltip.png")
	tip.queue_free()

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
	for i in ctx.tools.tools.size():
		if ctx.tools.tools[i].def.id == &"sword":
			ctx.tools.select(i)
	f.dice_script = [14, 12, 6]
	f.mouse_cell_override = rc
	f.start_swing()
	var surv: SurvivalHud = (get_tree().get_first_node_in_group(SurvivalFeature.GROUP) as SurvivalFeature).hud_panel
	for i in 600:
		if surv.combat_layout:
			break
		await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 750:
		await get_tree().process_frame
	await _shot(base + "_fade_mid.png")
	for i in 400:
		if f.is_player_turn() and not f.is_busy() and surv.combat_blend >= 1.0:
			break
		await get_tree().process_frame
	await _shot(base + "_combat.png")

	var bounty := get_tree().get_first_node_in_group(&"bounty")
	if bounty != null:
		bounty.show_capture_tutorial()
	await _frames(5)
	await _shot(base + "_tutorial.png")
	ctx.hud.hide_tutorial()

	PauseMenu.open()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await _shot(base + "_pause.png")
	PauseMenu.close()
	get_tree().quit()


func _show_tooltip(slot: Control) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"TooltipPanel"
	panel.add_child(UiTooltip.build(slot.tooltip_text))
	var hud_root: Control = (get_tree().get_root().find_child("NativeUi", true, false) as Control)
	hud_root.add_child(panel)
	await get_tree().process_frame
	var r := slot.get_global_rect()
	panel.position = Vector2(r.position.x, r.position.y - panel.size.y - 8)
	return panel


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
