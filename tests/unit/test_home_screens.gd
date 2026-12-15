extends TestCase
## Home screens over the attic (N04): the bed panel (preview of survival's home rest, Sleep calls
## it) and home storage (the pack beside the workshop rack, moved with the inventory's own
## operations; carried tools stay in the pack).


class FakeSurvival extends Node:
	var stats: PlayerStats
	var rest_message := ""
	var rests := 0

	func rest_at_home() -> void:
		stats.home_rest()
		rests += 1
		rest_message = "Slept at home."


func _survival() -> FakeSurvival:
	var s := FakeSurvival.new()
	s.stats = PlayerStats.new(SurvivalFeature.DEFAULT_CONFIG)
	add_child(s)
	return s


func test_rest_preview_matches_the_rest() -> void:
	var stats := PlayerStats.new(SurvivalFeature.DEFAULT_CONFIG)
	for hp in [1.0, stats.config.max_health * 0.3, stats.config.max_health * 0.9]:
		stats.health = hp
		stats.mana = 2.0
		stats.sprint_reserve = 0.0
		stats.shimmer = 0.0
		var p := stats.home_rest_preview()
		check_eq(stats.health, hp, "the preview changes nothing")
		stats.home_rest()
		check_near(p.health, stats.health, 0.001, "health preview at %.0f" % hp)
		check_near(p.mana, stats.mana, 0.001, "mana preview")
		check_near(p.sprint, stats.sprint_reserve, 0.001, "sprint preview")
		check_near(p.shimmer, stats.shimmer, 0.001, "Shimmer preview")


func test_bed_panel_previews_and_sleeps() -> void:
	var s := _survival()
	s.stats.health = 10.0
	s.stats.mana = 5.0
	var panel := HomeBedPanel.new()
	add_child(panel)
	panel.open(s)
	var mx := roundi(s.stats.config.max_health)
	check_eq(panel.rows[&"health"][0].text, "10 / %d" % mx, "health now")
	var after := ceili(s.stats.home_rest_preview().health - 0.0001)
	check_eq(panel.rows[&"health"][1].text, "%d / %d" % [after, mx], "health after sleeping")
	check_eq(panel.rows[&"mana"][1].text, "%d / %d" % [roundi(s.stats.config.max_mana), roundi(s.stats.config.max_mana)], "mana full after")
	check(panel.find_child("Note", true, false).text.contains("not restored"), "says food and water are not restored")
	check(not panel.result_label.visible, "no result before sleeping")
	panel.sleep_button.pressed.emit()
	check_eq(s.rests, 1, "Sleep calls the survival feature's home rest")
	check(panel.result_label.visible and panel.result_label.text == "Slept at home.", "shows the rest message")
	check_eq(panel.rows[&"health"][0].text, "%d / %d" % [after, mx], "the preview follows the new values")
	check(panel.find_child("SaveButton", true, false) == null, "no Save without a save system")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	panel._unhandled_input(esc)
	check(not panel.visible, "Escape closes it")
	panel.open(null)
	check(panel.sleep_button.disabled, "no survival feature: Sleep is greyed out")
	panel.queue_free()
	s.queue_free()


func test_storage_moves_between_pack_and_rack() -> void:
	var pack := Inventory.new(6)
	var rack := Inventory.new(4)
	var bread := Defs.item(&"trail_bread")
	var rope := Defs.item(&"rope")
	pack.add(bread, 3)
	pack.add(rope, 2)
	pack.stow_tool(ToolInstance.new(Defs.item(&"basic_pickaxe")))
	var win := HomeStorageWindow.new()
	add_child(win)
	win.open(pack, rack)
	check_eq(win.pack_buttons.size(), 6, "a slot per pack slot")
	check_eq(win.rack_buttons.size(), 4, "a slot per rack slot")
	# Click: across and back.
	check_eq(win.move_across(pack, 0), 3, "bread onto the rack")
	check_eq(rack.count(bread), 3, "the rack holds it")
	check_eq(pack.count(bread), 0, "the pack doesn't")
	check(win.hint_text().contains("storage"), "the hint says where it went (%s)" % win.hint_text())
	check_eq(win.rack_buttons.size(), 4, "redrawn on change")
	check_eq(win.move_across(rack, 0), 3, "and back into the pack")
	check_eq(pack.count(bread), 3, "bread back in the pack")
	# Carried tools stay in the pack.
	var tool_index := -1
	for i in pack.capacity:
		if pack.slots[i] != null and pack.slots[i].has("tool"):
			tool_index = i
	check(tool_index >= 0, "the pickaxe is stowed")
	check_eq(win.move_across(pack, tool_index), 0, "a carried tool doesn't go on the rack")
	check_eq(win.hint_text(), HomeStorageWindow.TOOL_STAYS, "and the hint says why")
	var tool_drag := ItemDragData.from_slot(&"pack", pack, tool_index)
	check(not win._can_drop(tool_drag, rack, 0), "nor by dragging")
	# Drag: onto a chosen rack slot.
	var rope_index := -1
	for i in pack.capacity:
		if pack.slots[i] != null and pack.slots[i].item == rope:
			rope_index = i
	var drag := ItemDragData.from_slot(&"pack", pack, rope_index)
	check(win._can_drop(drag, rack, 2), "rope can go on rack slot 3")
	win._drop(drag, rack, 2)
	check(rack.slots[2] != null and rack.slots[2].item == rope, "dropped where aimed")
	# A swap that would bring the pickaxe onto the rack is refused.
	var back := ItemDragData.from_slot(&"rack", rack, 2)
	check(not win._can_drop(back, pack, tool_index), "no swap with a carried tool")
	# A full rack says so.
	var small := Inventory.new(1)
	small.add(rope, 1)
	var other := HomeStorageWindow.new()
	add_child(other)
	other.open(pack, small)
	var bread_index := -1
	for i in pack.capacity:
		if pack.slots[i] != null and pack.slots[i].item == bread:
			bread_index = i
	check_eq(other.move_across(pack, bread_index), 0, "no room on a full rack")
	check(other.hint_text().begins_with("No room"), "the hint says so")
	check_eq(pack.count(bread), 3, "nothing lost")
	other.close()
	other.queue_free()
	# Filters dim the same way in both grids.
	win.filter_bar.search_box.text = "zzz-nothing"
	win.filter_bar.search_box.text_changed.emit("zzz-nothing")
	var dimmed := true
	for b in win.rack_buttons:
		var slot := b as UiItemSlot
		if not slot.is_empty() and not slot.filtered:
			dimmed = false
	check(dimmed, "a search that matches nothing dims the rack too")
	win.close()
	check(not win.visible, "Close")
	check(not pack.changed.is_connected(win.refresh), "stops listening when closed")
	win.queue_free()
