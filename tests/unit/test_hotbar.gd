extends TestCase
## The unified hotbar: keybinds (defaults on the number row, several keys per button, conflicts,
## Esc clears), the layout (rearranging, item buttons, tools kept in step with the belt), the HUD
## hotbar out of combat (Tools tab, keys select tools, items used from item buttons, hands) and
## in combat (Combat tab, item costs with and without the Shimmer, rebind mode).

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"############",
	"#..........#",
	"#..........#",
	"#..........#",
	"############",
]

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(2, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame


func _drag_of(item: ItemDef, inv: Inventory) -> ItemDragData:
	var i := -1
	for k in inv.capacity:
		if inv.slots[k] != null and inv.slots[k].item == item:
			i = k
	return ItemDragData.from_slot(&"pack", inv, i)


# --- Keybinds -----------------------------------------------------------------------------------

func test_default_keys_are_the_number_row_and_space() -> void:
	var k := Keybinds.new()
	for i in 10:
		check_eq(k.keys_for(Keybinds.slot_target(i)), [int(Keybinds.NUMBER_ROW[i])], "slot %d on its number key" % (i + 1))
	check(k.keys_for(Keybinds.slot_target(10)).is_empty(), "slot 11 starts unbound")
	check_eq(k.keys_for(&"end_turn"), [int(KEY_SPACE)], "End Turn on Space")
	check(k.conflicts().is_empty(), "no conflicts by default")
	check_eq(Keybinds.key_label(KEY_1), "1", "label of key 1")
	check_eq(Keybinds.key_label(KEY_Q | KEY_MASK_SHIFT), "Shift+Q", "label with a modifier")


func test_several_keys_conflicts_and_clearing() -> void:
	var k := Keybinds.new()
	var s3 := Keybinds.slot_target(2)
	check(k.add(s3, KEY_Q).is_empty(), "Q is free")
	check_eq(k.keys_for(s3), [int(KEY_3), int(KEY_Q)], "a button keeps every key")
	check_eq(k.short_label(s3), "3+1", "plate shows the first key and how many more")
	var others := k.add(Keybinds.slot_target(12), KEY_Q)
	check_eq(others, [s3] as Array[StringName], "binding Q again reports the button that has it")
	check(k.has_conflict(s3) and k.has_conflict(Keybinds.slot_target(12)), "both buttons marked")
	check(k.conflicts().has(int(KEY_Q)), "Q listed as bound twice")
	check_eq(k.targets_for(KEY_Q).size(), 2, "Q triggers two targets")
	check(k.add(s3, KEY_ESCAPE).is_empty() and not KEY_ESCAPE in k.keys_for(s3), "Escape can never be bound")
	k.clear(s3)
	check(k.keys_for(s3).is_empty(), "clearing removes every key of the button")
	check(not k.has_conflict(Keybinds.slot_target(12)), "the conflict is gone")
	var copy := Keybinds.new()
	copy.from_dict(k.to_dict())
	check_eq(copy.keys_for(Keybinds.slot_target(12)), [int(KEY_Q)], "keys survive saving")
	check(copy.keys_for(s3).is_empty(), "a cleared button stays cleared after loading")


func test_key_events_and_game_controls() -> void:
	var e := Keybinds.event_for(KEY_4 | KEY_MASK_SHIFT)
	check_eq(Keybinds.key_from_event(e), KEY_4 | KEY_MASK_SHIFT, "event round trip with Shift")
	var shift_only := InputEventKey.new()
	shift_only.physical_keycode = KEY_SHIFT
	shift_only.pressed = true
	check_eq(Keybinds.key_from_event(shift_only), -1, "a modifier on its own is not a key")
	check_eq(Keybinds.game_control_for(KEY_E), "Interact", "E is already the Interact control")
	check_eq(Keybinds.game_control_for(KEY_1), "", "the number row is free for the hotbar")


# --- Layout -------------------------------------------------------------------------------------

func test_layout_rearranges_items_and_keeps_actions() -> void:
	var l := HotbarLayout.new()
	check_eq(HotbarLayout.SIZE, 24, "two rows of twelve")
	check_eq(l.get_entry(&"combat", 0).id, &"quick_attack", "combat starts with every action in order")
	check(l.move(&"combat", 0, 15), "actions can be rearranged")
	check_eq(l.get_entry(&"combat", 15).id, &"quick_attack", "moved to the second row")
	check(l.get_entry(&"combat", 0) == null, "its old slot is empty")
	check(l.move(&"combat", 1, 15), "dropping on a full slot swaps")
	check_eq(l.get_entry(&"combat", 1).id, &"quick_attack", "swapped back")
	check(not l.remove(&"combat", 1), "an action can't be taken off the bar")
	check(l.place_item(&"combat", 1, &"trail_bread"), "item dropped on an action")
	check_eq(l.get_entry(&"combat", 1).kind, &"item", "item button made")
	check(l.find(&"combat", &"action", &"quick_attack") >= 0, "the displaced action moved to a free slot")
	check(l.place_item(&"combat", 20, &"trail_bread"), "the same item again moves its button")
	# R4 lantern: the Tools tab starts with the oil lantern's button, so two item ids in all.
	check_eq(l.item_ids().size(), 2, "one button per item")
	check(&"trail_bread" in l.item_ids() and &"oil_lantern" in l.item_ids(), "the bread and the lantern")
	check(l.remove(&"combat", 20), "item buttons can be taken off")
	var copy := HotbarLayout.new()
	copy.from_dict(l.to_dict())
	check_eq(copy.find(&"combat", &"action", &"quick_attack"), l.find(&"combat", &"action", &"quick_attack"), "layout survives saving")


func test_layout_follows_the_tool_belt() -> void:
	var l := HotbarLayout.new()
	l.sync_tools([&"basic_pickaxe", &"prospector", &"sword"])
	check_eq(l.get_entry(&"tools", 1).id, &"prospector", "tools fill the top row in belt order")
	# R4 lantern: slot 4 starts with the lantern's button; the third tool still takes slot 3.
	check_eq(l.get_entry(&"tools", HotbarLayout.DEFAULT_LANTERN_SLOT).id, &"oil_lantern", "the lantern starts in slot 4")
	l.move(&"tools", 1, 5)
	l.sync_tools([&"basic_pickaxe", &"sword"])
	check(l.find(&"tools", &"tool", &"prospector") < 0, "a stowed tool leaves the bar")
	l.sync_tools([&"basic_pickaxe", &"sword", &"prospector"])
	check_eq(l.find(&"tools", &"tool", &"prospector"), 1, "it comes back to the first free slot")
	check_eq(l.find(&"tools", &"tool", &"sword"), 2, "the others keep their places")


# --- In the world -------------------------------------------------------------------------------

func test_overworld_tools_tab_keys_and_hands() -> void:
	_make_world()
	await physics_frames(3)
	var bar := world.hud.hotbar
	var belt := world.context.tools
	check_eq(bar.current_tab(), &"tools", "out of combat the Tools tab shows")
	check(not bar.tab_buttons.has(&"combat"), "no Combat tab out of combat")
	check(bar.tab_buttons.has(&"wakecraft"), "Wakecraft tab ready")
	# v05 dock: a tab has DEFAULT_ROWS rows of twelve, two showing (was a fixed 24).
	check_eq(bar.slots.size(), bar.layout.slot_count(&"tools"), "one slot per place on the page")
	check_eq(bar.layout.row_count(&"tools"), HotbarLayout.DEFAULT_ROWS, "starts with the default rows")
	check_eq(bar.slot_text(1), belt.tools[1].def.display_name, "second tool in slot 2")
	check_eq(bar.press_key(KEY_2), "tool %s" % belt.tools[1].def.id, "key 2 takes it in hand")
	check_eq(belt.selected_index, 1, "selected")
	await get_tree().process_frame
	await get_tree().process_frame
	check(bar.main_hand.item == belt.tools[1].def, "the hands panel shows it")
	check(bar.off_hand.is_empty(), "off hand empty")
	# Rearrange: the pickaxe to slot 5, then key 5 takes it.
	bar.drop(4, bar.drag_from(0))
	check_eq(bar.slot_text(4).begins_with(belt.tools[0].def.display_name), true, "pickaxe moved to slot 5")
	bar.press_key(KEY_5)
	check_eq(belt.selected_index, 0, "key 5 now takes the pickaxe")
	# A real key press goes through the hotbar too.
	Input.parse_input_event(Keybinds.event_for(KEY_2))
	await get_tree().process_frame
	await get_tree().process_frame
	check_eq(belt.selected_index, 1, "pressing 2 on the keyboard selects")
	await _cleanup()


func test_item_buttons_from_the_pack() -> void:
	_make_world()
	await physics_frames(3)
	var bar := world.hud.hotbar
	var inv := world.context.inventory
	var bread := Defs.item(&"trail_bread")
	var ore := Defs.item(&"iron_ore")
	inv.add(bread, 2)
	inv.add(ore, 3)
	check(not bar.can_drop(12, _drag_of(ore, inv)), "ore can't go on the hotbar")
	var d := _drag_of(bread, inv)
	check(bar.can_drop(12, d), "food can")
	bar.drop(12, d)
	check_eq(bar.layout.get_entry(&"tools", 12), HotbarLayout.entry(&"item", &"trail_bread"), "item button made")
	check_eq(inv.count(bread), 2, "dragging made a button, nothing moved out of the pack")
	await get_tree().process_frame
	await get_tree().process_frame
	var slot := bar.slots[12]
	check(slot.item == bread and slot.count == 2, "the button reuses the item and shows the count")
	check(slot.retrieval, "from the pack: marked +1 action")
	check(slot.tooltip_text.contains("Restores 35 food"), "tooltip says what it does (%s)" % slot.tooltip_text)
	var stats: PlayerStats = get_tree().get_first_node_in_group(&"player_stats").stats
	stats.debug_set(&"food", 20.0)
	bar.press_key(KEY_MINUS)  # unbound: nothing happens
	check_eq(inv.count(bread), 2, "an unbound key does nothing")
	bar.activate(12)
	check_eq(stats.food, 55.0, "eating restores food")
	check_eq(inv.count(bread), 1, "one eaten")
	# Into the Shimmer: free to take out.
	var i := -1
	for k in inv.capacity:
		if inv.slots[k] != null and inv.slots[k].item == bread:
			i = k
	inv.move_stack_to(inv.shimmer, i)
	await get_tree().process_frame
	await get_tree().process_frame
	check(slot.from_shimmer and not slot.retrieval, "in the Shimmer: no extra action")
	bar.dropped_outside(12)
	check(bar.layout.get_entry(&"tools", 12) == null, "dragged off the bar: removed")
	bar.dropped_outside(0)
	check(bar.layout.get_entry(&"tools", 0) != null, "a tool dragged off stays")
	await _cleanup()


func test_rebind_mode_from_the_menu() -> void:
	_make_world()
	await physics_frames(3)
	var bar := world.hud.hotbar
	var keys := bar.keybinds
	bar.open_menu()
	check(bar.menu.visible, "Keys menu opens")
	(bar.menu.find_child("RebindButton", true, false) as Button).pressed.emit()
	check(not bar.menu.visible, "Rebind keys closes the menu")
	check(bar.rebind_mode and bar.banner.visible, "rebind mode with its banner")
	await get_tree().process_frame
	check(bar.slots[0].rebind_mode, "slots show the rebind outline")
	var status := bar.bind_hovered(KEY_Q)
	check(status.contains("Point at"), "nothing pointed at: asks to point first")
	bar.set_hover_target(Keybinds.slot_target(1))
	bar.bind_hovered(KEY_Q)
	bar.bind_hovered(KEY_F)
	check_eq(keys.keys_for(Keybinds.slot_target(1)), [int(KEY_2), int(KEY_Q), int(KEY_F)], "several keys on one button")
	bar.set_hover_target(Keybinds.slot_target(5))
	status = bar.bind_hovered(KEY_Q)
	check(status.contains("Warning"), "binding a used key warns (%s)" % status)
	check(bar.banner.find_child("Conflicts", true, false).text.contains("Q"), "the banner lists Q as bound twice")
	await get_tree().process_frame
	check(bar.slots[1].key_conflict and bar.slots[5].key_conflict, "both plates turn orange")
	check_eq(bar.activate(1), "rebinding", "buttons don't fire while rebinding")
	# Esc over a button clears it; Esc over nothing leaves.
	var esc := Keybinds.event_for(KEY_ESCAPE)
	bar.set_hover_target(Keybinds.slot_target(5))
	bar._input(esc)
	check(keys.keys_for(Keybinds.slot_target(5)).is_empty(), "Esc removed every key of the pointed-at button")
	check(bar.rebind_mode, "still rebinding")
	bar.set_hover_target(&"")
	bar._input(esc)
	check(not bar.rebind_mode and not bar.banner.visible, "Esc with nothing pointed at finishes")
	check_eq(bar.press_key(KEY_Q), "tool %s" % world.context.tools.tools[1].def.id, "the new key works")
	bar.reset_keys()
	check(keys.keys_for(Keybinds.slot_target(1)) == [int(KEY_2)], "Reset keys restores the defaults")
	await _cleanup()


func test_combat_tab_and_item_costs() -> void:
	_make_world()
	var feature := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var bar := world.hud.hotbar
	var inv := world.context.inventory
	var draught := Defs.item(&"healing_draught")
	var rope := Defs.item(&"rope")
	inv.add(draught, 2)
	bar.layout.place_item(&"combat", 12, &"healing_draught")
	feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(3, 2))
	var belt := world.context.tools
	for i in belt.tools.size():
		if belt.tools[i].def.id == &"sword":
			belt.select(i)
	feature.dice_script = [1, 20, 1]  # opening miss; Rascal acts first
	world.rascal.aim_direction = Vector2.RIGHT
	feature.mouse_cell_override = Vector2i(3, 2)
	feature.start_swing()
	await physics_frames(40)
	check(feature.in_combat, "combat started")
	for i in 600:
		if feature.is_player_turn() and not feature.is_busy():
			break
		await get_tree().physics_frame
	await get_tree().process_frame
	check_eq(bar.current_tab(), &"combat", "Combat tab open")
	check(bar.end_turn_button.is_visible_in_tree() and bar.cancel_button.is_visible_in_tree(), "End Turn and Cancel shown")
	var me := feature.encounter.player()
	me.actions_left = 2
	check_eq(feature.item_use_cost(draught), 2, "a potion from the pack costs 2 actions (+1 to take it out)")
	var stats: PlayerStats = get_tree().get_first_node_in_group(&"player_stats").stats
	stats.health = 50.0
	check_eq(bar.activate(12), "used", "pressing the item button uses it")
	check_eq(me.actions_left, 0, "both actions spent")
	check_eq(stats.health, 90.0, "healed 40")
	check_eq(inv.count(draught), 1, "one used")
	check(feature.hud.log_text().contains("from the pack"), "logged with the extra action")
	me.actions_left = 2
	var i := -1
	for k in inv.capacity:
		if inv.slots[k] != null and inv.slots[k].item == draught:
			i = k
	inv.move_stack_to(inv.shimmer, i)
	check_eq(feature.item_use_cost(draught), 1, "from the Shimmer it costs 1")
	bar.activate(12)
	check_eq(me.actions_left, 1, "one action spent")
	# Capture: a rope in the Shimmer saves the retrieval action.
	inv.add(rope, 1)
	check_eq(feature.action_cost(Encounter.CAPTURE), 2, "rope from the pack: 2 actions")
	inv.shimmer.add(rope, 1)
	check_eq(feature.action_cost(Encounter.CAPTURE), 1, "rope in the Shimmer: 1 action")
	# End Turn is a key target (Space by default).
	var round_before := feature.encounter.round_number
	check_eq(bar.press_key(KEY_SPACE), "end turn", "Space ends the turn")
	check(not feature.is_player_turn() or feature.encounter.round_number > round_before, "turn passed")
	await _cleanup()


func test_attacks_are_marked_and_the_log_never_covers_end_turn() -> void:
	_make_world()
	var feature := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var bar := world.hud.hotbar
	feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(3, 2))
	var belt := world.context.tools
	for i in belt.tools.size():
		if belt.tools[i].def.id == &"sword":
			belt.select(i)
	feature.dice_script = [1, 20, 1]
	world.rascal.aim_direction = Vector2.RIGHT
	feature.mouse_cell_override = Vector2i(3, 2)
	feature.start_swing()
	await physics_frames(40)
	for i in 600:
		if feature.is_player_turn() and not feature.is_busy():
			break
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var marked := 0
	for s in bar.slots:
		var e: Variant = bar.layout.get_entry(bar.current_tab(), s.index)
		var offensive: bool = e != null and e.kind == &"action" and e.id in Encounter.OFFENSIVE
		# v05: the attack shows as the sunburst at the end of the cost row under the icon (it
		# replaced the old corner mark).
		check_eq(s.pip_attack, offensive, "slot %d sunburst" % s.index)
		if offensive:
			check_eq(s.pips[s.pips.size() - 1], HotbarCost.FULL, "slot %d sunburst lit at rest" % s.index)
		if offensive:
			marked += 1
	check(marked >= 2, "quick and full attack marked (%d)" % marked)
	var log_rect: Rect2 = feature.hud.log_window().get_global_rect()
	check(not log_rect.intersects(bar.end_turn_button.get_global_rect()), "log clear of End Turn")
	check(not log_rect.intersects(bar.cancel_button.get_global_rect()), "log clear of Cancel")
	check(not log_rect.intersects(bar.frame.get_global_rect()), "log clear of the hotbar frame")
	await _cleanup()
