extends Node
## Screenshots of the v05 painted dock (Morrie's checkpoints 1-2), for comparing with
## art_source/hud_v05_reference/Mystaria_Painted_HUD_Soft_Edges_v05.png and the pip board:
##   <out>_explore.png        exploration: Tools / Wakecraft chips with F1 / F2, rows, Flow, Keys
##   <out>_combat.png         combat: pool pips, cost rows under icons, Cancel, End Turn box
##   <out>_pip_affordable.png Full Attack hovered with 2 actions and the attack free
##   <out>_pip_short.png      Double Dash hovered with 1 action left (one red diamond)
##   <out>_pip_attacked.png   Quick Attack hovered after attacking (red sunburst)
##   <out>_focus.png          keyboard focus on a slot (static focus look, same preview)
##   <out>_scrolled.png       rows 3-4 scrolled into view, a long rebound End Turn key
##   godot --path . --rendering-driver opengl3 res://tests/capture_hud_v05.tscn -- \
##       --out=/tmp/v05 [--size=1280x720] [--ui=1.5] [--reduced]

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://v05"
	var ui := 1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg.begins_with("--ui="):
			ui = arg.trim_prefix("--ui=").to_float()
		elif arg == "--reduced":
			AccessibilitySettings.persist = false
			AccessibilitySettings.set_reduced_effects(true)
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
	var bar: HudHotbar = ctx.hud.hotbar
	ctx.inventory.add(Defs.item(&"trail_bread"), 3)
	ctx.inventory.add(Defs.item(&"healing_draught"), 2)
	bar.layout.place_item(&"tools", 12, &"trail_bread")
	bar.layout.place_item(&"combat", 12, &"healing_draught")
	await _frames(30)
	ctx.hud.show_hint("Tools repaired", 30.0)
	await _frames(5)
	await _shot(base + "_explore.png")
	ctx.hud.show_hint("")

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
	for i in 900:
		if f.in_combat and f.is_player_turn() and not f.is_busy():
			break
		await get_tree().process_frame
	await _frames(60)
	await _shot(base + "_combat.png")

	var me := f.encounter.player()
	var tip: Control = null
	# 01 affordable: Full Attack with both actions and the attack free.
	me.actions_left = 2
	me.offensive_used = false
	tip = await _hover(bar, &"full_attack")
	await _shot(base + "_pip_affordable.png")
	_unhover(bar, &"full_attack", tip)
	# 02 one action short: Double Dash with one action left.
	me.actions_left = 1
	tip = await _hover(bar, &"double_dash")
	await _shot(base + "_pip_short.png")
	_unhover(bar, &"double_dash", tip)
	# 03 attack already used: Quick Attack.
	me.actions_left = 2
	me.offensive_used = true
	tip = await _hover(bar, &"quick_attack")
	await _shot(base + "_pip_attacked.png")
	_unhover(bar, &"quick_attack", tip)
	me.offensive_used = false
	# Keyboard focus.
	var di := bar.layout.find(&"combat", &"action", &"dash")
	bar.slots[di].grab_focus()
	await _frames(4)
	await _shot(base + "_focus.png")
	bar.slots[di].release_focus()
	# Scrolled rows and a long rebound End Turn key.
	bar.keybinds.add(&"end_turn", KEY_ENTER | KEY_MASK_SHIFT)
	bar.keybinds.binds[&"end_turn"] = [int(KEY_KP_ENTER | KEY_MASK_SHIFT | KEY_MASK_CTRL), int(KEY_SPACE)]
	bar.set_scroll(2)
	await _frames(20)
	await _shot(base + "_scrolled.png")
	AccessibilitySettings.reset()
	get_tree().quit()


func _hover(bar: HudHotbar, id: StringName) -> Control:
	var i := bar.layout.find(&"combat", &"action", id)
	bar.hover_slot(i)
	bar.slots[i].preview_state = &"hover"
	await _frames(3)
	var tip := _show_tooltip(bar.slots[i])
	await _frames(3)
	return tip


func _unhover(bar: HudHotbar, id: StringName, tip: Control) -> void:
	var i := bar.layout.find(&"combat", &"action", id)
	bar.slots[i].preview_state = &""
	bar.hover_slot(-1)
	if tip != null:
		tip.queue_free()


func _show_tooltip(slot: UiHotbarSlot) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"TooltipPanel"
	panel.add_child(slot._make_custom_tooltip(slot.tooltip_text))
	var hud_root: Control = (get_tree().get_root().find_child("NativeUi", true, false) as Control)
	hud_root.add_child(panel)
	panel.reset_size()
	var r := slot.get_global_rect()
	var inv := hud_root.get_global_transform().affine_inverse()
	var top := inv * r.position
	panel.position = Vector2(top.x, top.y - panel.get_combined_minimum_size().y - 90)
	return panel


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
