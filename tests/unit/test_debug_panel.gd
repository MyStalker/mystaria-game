extends TestCase
## The test and debug panel (Assignment 001 section 15): closed and every overlay off by default,
## overlays as switches, test actions, and balance values that take effect at once. S12: native
## 1080p in plain developer styling, and the UI preview showing every overhaul component.

const MAIN := preload("res://scenes/main.tscn")

var main: Node
var panel: DebugPanel


func _boot() -> void:
	SurvivalFeature.reset_persistent_stats()
	main = MAIN.instantiate()
	add_child(main)
	await physics_frames(3)
	panel = main.debug_panel


func _cleanup() -> void:
	if panel != null:
		panel.reset_balance()
	for f in DebugFlags.FLAGS:
		DebugFlags.set_flag(f, false)
	if is_instance_valid(main):
		main.queue_free()
	for p in Audio.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D:
			p.stop()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _button(text: String) -> Button:
	for b: Button in panel.find_children("*", "Button", true, false):
		if b.text.begins_with(text):
			return b
	return null


func test_closed_and_every_overlay_off_by_default() -> void:
	await _boot()
	check(not panel.is_open(), "panel closed when the game starts")
	for f in DebugFlags.FLAGS:
		check(not DebugFlags.is_on(f), "%s off by default" % f)
	for entry in DebugPanel.OVERLAYS:
		check(DebugFlags.FLAGS.has(entry[0]), "%s is a real overlay flag" % entry[0])
		check(panel._flag_boxes.has(entry[0]) and not panel._flag_boxes[entry[0]].button_pressed, "%s switch shown and off" % entry[0])
	for f in DebugFlags.FLAGS:
		check(panel._flag_boxes.has(f), "every overlay flag has a switch (%s)" % f)
	# Nothing debug is drawn on the HUD until asked for.
	var hud: Hud = main.world.hud
	check(not hud._debug_label.visible and not hud._seed_label.visible, "no debug text on the HUD")
	await _cleanup()


func test_overlay_switches_and_keys_stay_in_step() -> void:
	await _boot()
	main.start_expedition(321)
	await physics_frames(3)
	panel.open()
	var w: World = main.world
	panel._flag_boxes[&"grid"].button_pressed = true
	check(DebugFlags.is_on(&"grid"), "the switch turns the grid on")
	check(w.get_node(^"Overlays/GridOverlay").visible, "grid overlay drawn")
	panel._flag_boxes[&"stability"].button_pressed = true
	check(w.features.get_node(^"Structure").debug_overlay.visible, "stability overlay drawn")
	panel._flag_boxes[&"seed"].button_pressed = true
	await get_tree().process_frame
	await get_tree().process_frame
	check(w.hud._seed_label.visible and w.hud._seed_label.text.contains("321"), "seed shown (%s)" % w.hud._seed_label.text)
	# The F key toggles the same flag and the switch follows.
	var ev := InputEventAction.new()
	ev.action = &"debug_hidden_ore"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	await physics_frames(2)
	check(DebugFlags.is_on(&"hidden_ore"), "F5 turns hidden ore on")
	check(panel._flag_boxes[&"hidden_ore"].button_pressed, "its switch follows the key")
	_button("Switch every overlay off").pressed.emit()
	for f in DebugFlags.FLAGS:
		check(not DebugFlags.is_on(f), "%s off again" % f)
	check(not w.get_node(^"Overlays/GridOverlay").visible, "grid overlay hidden again")
	await _cleanup()


func test_travel_and_seed_box() -> void:
	await _boot()
	panel.open()
	panel._seed_edit.text = "4242"
	panel.open_cave_from_seed_box()
	await physics_frames(3)
	check_eq(main.world.context.kind, &"underground", "seed box opens a cave")
	check_eq(main.world.context.terrain.metadata["seed"], 4242, "with exactly that seed")
	var first: PackedByteArray = var_to_bytes(main.world.context.terrain.metadata["veins"])
	_button("Hub").pressed.emit()
	await physics_frames(3)
	check_eq(main.world.context.kind, &"hub", "Hub button returns to the hub")
	panel.open_cave_from_seed_box()
	await physics_frames(3)
	check(var_to_bytes(main.world.context.terrain.metadata["veins"]) == first, "the same seed gives the same cave")
	_button("Surface").pressed.emit()
	await physics_frames(3)
	check_eq(main.world.context.kind, &"surface", "Surface button opens the surface area")
	_button("Practice room").pressed.emit()
	await physics_frames(3)
	check_eq(main.world.context.kind, &"sandbox", "Practice room button opens the practice room")
	panel._seed_edit.text = "not a number"
	panel.open_cave_from_seed_box()
	await physics_frames(2)
	check_eq(main.world.context.kind, &"sandbox", "a bad seed is refused")
	await _cleanup()


func test_rascal_and_pack_actions() -> void:
	await _boot()
	main.start_expedition(321)
	await physics_frames(3)
	panel.open()
	var ctx: WorldContext = main.world.context
	var survival := main.world.features.get_node(^"Survival") as SurvivalFeature
	var pick := ctx.tools.tools[0]
	_button("Wear out the pickaxe").pressed.emit()
	check_eq(pick.durability, 0, "pickaxe worn out")
	_button("Repair tools").pressed.emit()
	check_eq(pick.durability, pick.def.max_durability, "tools repaired")
	_button("Hurt Rascal").pressed.emit()
	check_near(survival.stats.health, survival.stats.config.max_health - 10.0, 0.01, "Rascal hurt by 10")
	survival.stats.debug_set(&"food", 3.0)
	_button("Restore all").pressed.emit()
	check_near(survival.stats.food, survival.stats.config.max_food, 0.01, "everything restored")
	check_near(survival.stats.health, survival.stats.config.max_health, 0.01, "health restored")
	var supports := Defs.item(&"wooden_support")
	var before := ctx.inventory.count(supports)
	_button("+5 supports").pressed.emit()
	check_eq(ctx.inventory.count(supports), before + 5, "five supports added")
	_button("Fill the pack").pressed.emit()
	check_eq(ctx.inventory.free_slots(), 0, "pack full")
	_button("Empty the pack").pressed.emit()
	check_eq(ctx.inventory.used_slots(), 0, "pack empty")
	var silver := ShopFeature.progress().silver
	_button("+1,000,000 silver").pressed.emit()
	check_near(ShopFeature.progress().silver, silver + 1000000.0, 0.001, "a million silver added")
	ShopFeature.progress().silver = silver
	await _cleanup()


func test_balance_values_apply_at_once_and_reset() -> void:
	await _boot()
	main.open_practice_room()
	await physics_frames(3)
	panel.open()
	check(panel.balance_rows.size() >= 30, "plenty of balance values exposed (%d)" % panel.balance_rows.size())
	var move: MovementConfig = load("res://data/config/rascal_movement.tres")
	var original := move.walk_speed_tiles
	var r: Rascal = main.world.rascal
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(30)
	check_near(r.velocity.length() / Grid.TILE_SIZE, original, 0.05, "walks at the configured speed")
	check(panel.set_balance(move, "walk_speed_tiles", original * 2.0), "walking speed has a box")
	await physics_frames(30)
	check_near(r.velocity.length() / Grid.TILE_SIZE, original * 2.0, 0.1, "the new walking speed applies at once")
	r.move_intent_override = Vector2.ZERO

	# Rock hardness: stone takes fewer strikes after lowering it.
	var stone := Defs.terrain(&"stone")
	var pick: ToolInstance = main.world.context.tools.tools[0]
	check_eq(stone.strikes_needed(pick.def.mining_power), 4, "stone takes 4 strikes")
	check(panel.set_balance(stone, "hardness", 2.0), "stone hardness has a box")
	check_eq(stone.strikes_needed(pick.def.mining_power), 2, "stone now takes 2 strikes")

	# Pack size applies to the pack Rascal carries.
	var pack_config: InventoryConfig = load("res://data/config/inventory.tres")
	check(panel.set_balance(pack_config, "pack_slots", 20), "pack slots have a box")
	check_eq(main.world.context.inventory.capacity, 20, "the carried pack grew")

	# Cave-in damage and the pickaxe.
	var structure: StructureConfig = load("res://data/config/structure.tres")
	check(panel.set_balance(structure, "collapse_damage", 15.0), "cave-in damage has a box")
	check_near(structure.collapse_damage, 15.0, 0.001, "cave-in damage changed")
	check(panel.set_balance(pick.def, "max_durability", 50), "pickaxe durability has a box")
	check_eq(typeof(pick.def.max_durability), TYPE_INT, "whole-number values stay whole numbers")

	panel.reset_balance()
	check_near(move.walk_speed_tiles, original, 0.0001, "reset restores walking speed")
	check_near(stone.hardness, 4.0, 0.0001, "reset restores stone")
	check_near(structure.collapse_damage, 70.0, 0.0001, "reset restores cave-in damage")
	check_eq(pick.def.max_durability, 200, "reset restores pickaxe durability")
	check_eq(main.world.context.inventory.capacity, 12, "reset restores the pack size")
	for row in panel.balance_rows:
		check_near(row.spin.value, float(row.object.get(row.property)), 0.0001, "%s box shows the real value" % row.property)
	await _cleanup()


func test_panel_is_native_1080p_in_plain_styling() -> void:
	await _boot()
	panel.open()
	await get_tree().process_frame
	var root := panel._root
	check_native_ui(root, "the F10 panel")
	check_near(root.size.x, UiTokens.DEV_PANEL_WIDTH, 0.5, "the panel is its native 1080p width")
	check(root.get_parent().theme == DevTheme.theme(), "it is styled by the plain developer theme")
	var painted := 0
	for n in root.find_children("*", "", true, false):
		# (ScrollContainer keeps empty scroll-hint TextureRects of its own; only drawn art counts.)
		if (n is TextureRect and (n as TextureRect).texture != null and (n as TextureRect).visible) or n is NinePatchRect:
			painted += 1
	check_eq(painted, 0, "no painted art in the developer panel")
	check(root.get_theme_stylebox("panel") is StyleBoxFlat, "a flat panel, not the watercolor frame")
	var b := _button("Restore all")
	check(b != null and b.get_theme_stylebox("normal") is StyleBoxFlat, "flat developer buttons")
	await _cleanup()


static func _classes(n: Node, out: Dictionary = {}) -> Dictionary:
	var s: Script = n.get_script()
	while s != null:
		if s.get_global_name() != &"":
			out[s.get_global_name()] = true
		s = s.get_base_script()
	for c in n.get_children():
		_classes(c, out)
	return out


func test_ui_preview_shows_the_overhaul_components() -> void:
	var preview := UiPreview.open_over(get_tree())
	await get_tree().process_frame
	await get_tree().process_frame
	var found := _classes(preview)
	for cls in [&"UiHotbarSlot", &"HudQuestTracker", &"HudTutorialWindow", &"UiXpBar", &"UiWeightBar",
			&"UiStatusOverlay", &"UiNineSlice", &"UiFilterBar", &"UiItemGrid", &"HomeStorageWindow",
			&"HomeBedPanel", &"HudHeroPage", &"HudProfessionsPage", &"UiDialoguePanel", &"UiDialogueChoice",
			&"UiDialoguePortrait", &"UiDialogueSymbol", &"UiCombatLog", &"FlowModePanel", &"CraftStepChip",
			&"CraftRecipeRow", &"CraftVitalsBar", &"UiItemSlot", &"UiResourceBar", &"UiActionSlot",
			&"UiInitiativePortrait"]:
		check(found.has(cls), "the preview shows a %s" % cls)
	check(preview.find_child("OverhaulCrafting", true, false) != null, "with the crafting skin section")
	var bed := preview.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is HomeBedPanel)
	check(not bed.is_empty() and bed[0].visible and not bed[0].sleep_button.disabled, "the bed panel has sample stats to preview")
	# The settings screen opens over the preview; Escape closes it first, then the preview.
	var settings := UiPreviewSections.open_settings(preview)
	await get_tree().process_frame
	check(settings != null and settings.is_visible_in_tree(), "the settings screen opens over the preview")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	preview._input(esc)
	await get_tree().process_frame
	check(not is_instance_valid(settings), "Escape closes the settings screen")
	check(is_instance_valid(preview) and preview.is_inside_tree(), "but not the preview")
	preview._input(esc)
	await get_tree().process_frame
	check(not is_instance_valid(preview), "a second Escape closes the preview")
