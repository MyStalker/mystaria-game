extends Node
## Screenshots of the unified hotbar (needs a display; on Linux use xvfb-run):
##   <out>_overworld.png  Tools tab: tools, item buttons (+1 action pip, Shimmer mark), hands
##   <out>_tooltip.png    the item tooltip
##   <out>_combat.png     Combat tab in a fight: actions on 1-8, pips, Cancel, End Turn
##   <out>_rebind.png     rebind mode with a key bound twice (orange plates, warning banner)
##   <out>_menu.png       the Keys menu
##   <out>_drag.png       drag targets: a slot accepting a drop (gold) and one refusing (orange)
##   godot --path . res://tests/capture_hotbar.tscn -- --out=/tmp/hotbar.png

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://hotbar.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	HotbarState.persist = false
	HotbarState.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var ctx := world.context
	var bar := ctx.hud.hotbar
	var bread := Defs.item(&"trail_bread")
	var draught := Defs.item(&"healing_draught")
	var rope := Defs.item(&"rope")
	ctx.inventory.add(bread, 3)
	ctx.inventory.add(draught, 2)
	ctx.inventory.add(rope, 2)
	ctx.inventory.shimmer.add(draught, 1)
	bar.layout.place_item(&"tools", 12, &"trail_bread")
	bar.layout.place_item(&"tools", 13, &"healing_draught")
	bar.layout.place_item(&"combat", 12, &"healing_draught")
	bar.layout.place_item(&"combat", 13, &"trail_bread")
	bar.layout.place_item(&"combat", 14, &"rope")
	await _frames(30)
	await _shot(out.get_basename() + "_overworld.png")

	var tip: Control = await _show_tooltip(bar.slots[13])
	await _frames(5)
	await _shot(out.get_basename() + "_tooltip.png")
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
	await _frames(60)
	for i in 400:
		if f.is_player_turn() and not f.is_busy():
			break
		await get_tree().process_frame
	bar.hover_cost = 2
	await _frames(10)
	await _shot(out.get_basename() + "_combat.png")
	bar.hover_cost = 0

	var tip2: Control = await _show_tooltip(bar.slots[12])
	await _frames(5)
	await _shot(out.get_basename() + "_combat_tooltip.png")
	tip2.queue_free()

	bar.start_rebind()
	bar.set_hover_target(&"slot_2")
	bar.bind_hovered(KEY_Q)
	bar.set_hover_target(&"slot_12")
	bar.bind_hovered(KEY_Q)
	await _frames(10)
	await _shot(out.get_basename() + "_rebind.png")
	bar.stop_rebind()
	bar.open_menu()
	await _frames(10)
	await _shot(out.get_basename() + "_menu.png")
	bar.close_menu()
	bar.slots[15].drop_state = 1
	bar.slots[16].drop_state = -1
	bar.slots[15].queue_redraw()
	bar.slots[16].queue_redraw()
	await _frames(5)
	await _shot(out.get_basename() + "_drag.png")
	get_tree().quit()


## A tooltip like Godot's, placed above `slot` (real tooltips need a real mouse).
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
