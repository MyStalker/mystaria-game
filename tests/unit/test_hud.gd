extends TestCase
## The HUD (Assignment 001 section 13): every required reading is on screen and follows the game.
## Health, mana, sprint reserve, food, water, pickaxe durability, selected tool, resource
## quantities (pack window), prospecting results, structural warnings, plus the minimap and the
## pack window with the Shimmer slots. The bottom-right pack summary was removed (HUD rework).

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
# Natural corridor on row 1; rock below it for digging, shafts and ore.
const ROWS := [
	"###########",
	"#....S....#",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
]
const SPAWN := Vector2i(5, 1)
const BELOW := Vector2i(5, 2)

var world: World


func _make_world(kind: StringName = &"underground") -> World:
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = SPAWN
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	return world


## Lets the HUD catch up: a process_frame signal fires before that frame's _process calls.
func _settle() -> void:
	await physics_frames(2)
	await get_tree().process_frame
	await get_tree().process_frame


func _cleanup() -> void:
	for f in DebugFlags.FLAGS:
		DebugFlags.set_flag(f, false)
	if is_instance_valid(world):
		world.queue_free()
	for p in Audio.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D:
			p.stop()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


## Any ore-bearing rock that drops an item, so the test doesn't depend on which ores exist.
func _ore_rock() -> TerrainDef:
	var found: Array = []
	for t in Defs.all_terrain():
		if t.mineral and t.solid and t.excavatable and t.drop_item != null and t.drop_quantity > 0 and t.broken_into == &"floor":
			found.append(t)
	found.sort_custom(func(a: TerrainDef, b: TerrainDef) -> bool: return String(a.id) < String(b.id))
	return found[0] if not found.is_empty() else null


func _on_screen(control: Control) -> bool:
	return control != null and control.is_visible_in_tree() \
			and control.get_viewport_rect().intersects(control.get_global_rect())


func test_vitals_show_health_mana_sprint_food_and_water() -> void:
	_make_world()
	await physics_frames(3)
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	var bars := survival.hud_panel
	check(_on_screen(bars), "survival bars on screen")
	var screen := bars.get_viewport_rect().size
	# v05 (Stalker, Dec 15): the vitals moved from the bottom left to the top left.
	check(bars.get_global_rect().position.x < 100 and bars.get_global_rect().position.y < 100 \
			and bars.get_global_rect().end.y < screen.y * 0.5, "bars sit at the top left")
	survival.stats.debug_set(&"health", 40.0)
	# Maximum mana is the hero's MP (19 at level 1), the sprint reserve 20% of it (3.8).
	survival.stats.debug_set(&"mana", 12.0)
	survival.stats.debug_set(&"food", 30.0)
	survival.stats.debug_set(&"water", 20.0)
	survival.stats.debug_set(&"sprint", 1.0)
	await _settle()
	for pair in [[&"health", 40.0], [&"mana", 12.0], [&"food", 30.0], [&"water", 20.0]]:
		check_near(bars._bars[pair[0]].value, pair[1], 0.01, "%s bar follows the stat" % pair[0])
		check((bars._bars[pair[0]] as UiResourceBar).value_text.begins_with(str(int(pair[1]))), "%s number ready for the bar (shown on hover)" % pair[0])
	# The reserve refills for free while Rascal isn't sprinting, so it has crept up a little.
	check_near(bars.sprint_bar.value, survival.stats.sprint_reserve, 0.5, "sprint reserve overlay follows the reserve")
	check(bars.sprint_bar.value >= 1.0 and bars.sprint_bar.value < survival.stats.max_sprint_reserve() - 0.5, "overlay shows the lowered reserve (%.1f)" % bars.sprint_bar.value)
	check(_on_screen(bars.sprint_bar), "sprint reserve overlay on screen, over the mana bar")
	await _cleanup()


func test_hotbar_shows_selected_tool_and_durability() -> void:
	_make_world()
	await physics_frames(3)
	var bar := world.hud.hotbar
	check(_on_screen(bar), "hotbar on screen")
	check(bar.get_global_rect().get_center().y > bar.get_viewport_rect().size.y * 0.75, "hotbar sits at the bottom")
	var pick := world.context.tools.tools[0]
	check_eq(bar.selected_slot(), 0, "pickaxe selected at the start")
	check(bar.slot_text(0).contains(pick.def.display_name), "pickaxe named (%s)" % bar.slot_text(0))
	check(bar.slot_text(0).contains("%d/%d" % [pick.def.max_durability, pick.def.max_durability]), "full durability shown")
	check(bar.slot_text(1).contains(world.context.tools.tools[1].def.display_name), "prospector named")

	var mining := world.features.get_node(^"Mining") as MiningFeature
	mining.target_override = BELOW
	mining.swing(pick)
	mining.swing(pick)
	await _settle()
	check(bar.slot_text(0).contains("%d/%d" % [pick.def.max_durability - 2, pick.def.max_durability]),
			"durability drops with each strike (%s)" % bar.slot_text(0))

	world.context.tools.select(1)
	await _settle()
	check_eq(bar.selected_slot(), 1, "selecting the prospector moves the highlight")
	world.context.tools.select(0)
	pick.durability = 0
	await _settle()
	check(bar.slot_text(0).contains("WORN OUT"), "a worn-out pickaxe says so")
	await _cleanup()


func test_no_bottom_right_pack_summary() -> void:
	_make_world()
	await physics_frames(2)
	check(not "pack_panel" in world.hud, "the HUD has no pack summary panel")
	var screen := world.hud.native_root.get_viewport_rect().size
	for c: Control in world.hud.find_children("*", "Label", true, false):
		if not _on_screen(c) or world.hud.hotbar.is_ancestor_of(c):
			continue
		var r := c.get_global_rect()
		check(not (r.position.x > screen.x * 0.8 and r.position.y > screen.y * 0.6) or c.text.is_empty(),
				"nothing left in the bottom-right corner out of combat (%s)" % c.text)
	await _cleanup()


func test_mining_xp_carries_between_maps() -> void:
	_make_world()
	var ore := _ore_rock()
	if ore == null or ore.mining_xp <= 0:
		await _cleanup()
		return
	world.context.terrain.set_terrain(BELOW, ore.id)
	var mining := world.features.get_node(^"Mining") as MiningFeature
	mining.target_override = BELOW
	for i in 40:
		if not world.context.terrain.is_solid(BELOW):
			break
		mining.swing(mining.selected_pickaxe())
	check_eq(MiningFeature.persistent_xp, ore.mining_xp, "XP counted")
	world.queue_free()
	await _settle()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = SPAWN
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"hub")
	check_eq(MiningFeature.persistent_xp, ore.mining_xp, "XP carried to the next map")
	await _cleanup()


func test_prospecting_result_shows_above_the_tool_bar() -> void:
	_make_world()
	var ore := _ore_rock()
	if ore == null:
		check(false, "an ore rock is defined")
		await _cleanup()
		return
	for x in range(7, 10):
		world.context.terrain.set_terrain(Vector2i(x, 4), ore.id)
	await physics_frames(2)
	var prospector: Node = world.features.get_node(^"Prospector")
	check(not _on_screen(prospector._panel), "no prospecting line while the pickaxe is selected")
	world.context.tools.select(1)
	await _settle()
	check(_on_screen(prospector._panel), "prospecting line appears with the prospector")
	var toward := (Grid.cell_to_world(Vector2i(8, 4)) - world.rascal.global_position).normalized()
	var reading: ProspectorScan.Reading = prospector.scan(toward)
	await _settle()
	check(reading != null and reading.positive, "ore found through the rock")
	check(prospector._label.text.to_lower().contains("ore signal"), "positive reading on the HUD (%s)" % prospector._label.text)
	prospector._cooldown = 0.0
	prospector.scan(Vector2.UP)
	await _settle()
	check(prospector._label.text.contains("nothing"), "negative reading on the HUD (%s)" % prospector._label.text)
	check(prospector._panel.get_global_rect().end.y <= world.hud.hotbar.get_global_rect().position.y + 1.0, "it sits above the tool bar")
	await _cleanup()


func test_structural_warnings_show_at_the_top() -> void:
	_make_world()
	var structure := world.features.get_node(^"Structure") as StructureFeature
	await physics_frames(2)
	check_eq(structure.panel.danger_text(), "", "no warning on stable ground")
	check(not _on_screen(structure.panel), "warning hidden when there is nothing to warn about")
	# Four tiles down: the fourth is unstable but nothing falls yet.
	for d in range(1, 5):
		world.context.terrain.set_terrain(Vector2i(5, 1 + d), &"floor")
	structure.system.refresh()
	await physics_frames(2)  # the tile colliders catch up before Rascal is placed in the shaft
	world.rascal.global_position = Grid.cell_to_world(Vector2i(5, 5))
	await _settle()
	check(structure.panel.danger_text().contains("Unstable"), "unstable roof warned about (%s)" % structure.panel.danger_text())
	check(_on_screen(structure.panel), "warning on screen")
	check(structure.panel.get_global_rect().position.y < 80.0, "warning sits at the top of the screen")
	# A fifth tile is critical: the cave-in countdown takes over.
	world.context.terrain.set_terrain(Vector2i(5, 6), &"floor")
	structure.system.refresh()
	await physics_frames(2)
	world.rascal.global_position = Grid.cell_to_world(Vector2i(5, 6))
	await _settle()
	check(structure.panel.danger_text().contains("CAVE-IN"), "cave-in countdown shown (%s)" % structure.panel.danger_text())
	# Away from it, the warning says it is nearby.
	world.rascal.global_position = Grid.cell_to_world(Vector2i(1, 1))
	await _settle()
	check(structure.panel.danger_text().contains("nearby"), "cave-in elsewhere is announced (%s)" % structure.panel.danger_text())
	await _cleanup()


func test_minimap_stays_top_right_and_prompts_bottom_centre() -> void:
	_make_world()
	await physics_frames(3)
	var minimap := world.hud.find_child("Minimap", true, false) as Control
	check(_on_screen(minimap), "minimap on screen")
	var screen := world.hud.get_viewport().get_visible_rect().size
	check(minimap.get_global_rect().get_center().x > screen.x * 0.75 and minimap.get_global_rect().get_center().y < screen.y * 0.35,
			"minimap in the top-right corner")
	world.hud.show_hint("Hello", 1.0)
	check_eq(world.hud.hint_text(), "Hello", "hint shown")
	check(world.hud.controls_text().contains("Hold left mouse") and world.hud.controls_text().contains("Hold right mouse"),
			"controls line lists digging and supports (%s)" % world.hud.controls_text())
	await _cleanup()


func test_pack_window_opens_and_moves_stacks_to_the_shimmer() -> void:
	_make_world()
	await physics_frames(2)
	var window := world.hud.inventory_window
	check(not window.visible, "pack window closed at the start")
	var ev := InputEventAction.new()
	ev.action = &"toggle_inventory"
	ev.pressed = true
	Input.parse_input_event(ev)
	# Parsed input is flushed on process frames, not physics frames.
	await get_tree().process_frame
	await get_tree().process_frame
	await physics_frames(2)
	check(window.visible, "Tab opens the pack window")
	check_eq(window.pack_buttons.size(), world.context.inventory.capacity, "one button per pack slot")
	check_eq(window.shimmer_buttons.size(), 3, "three Shimmer slots shown")
	var supports := Defs.item(&"wooden_support")
	check((window.pack_buttons[0] as UiItemSlot).item == supports, "first slot shows the supports")
	window.pack_buttons[0].pressed.emit()
	await _settle()
	check_eq(world.context.inventory.shimmer.count_here(supports), 3, "clicking the stack moved one support (a large item) into each Shimmer slot")
	check((window.shimmer_buttons[0] as UiItemSlot).item == supports, "Shimmer slot shows it")
	check_eq(world.context.inventory.count(supports), 10, "all ten still carried")
	window.shimmer_buttons[0].pressed.emit()
	await _settle()
	check_eq(world.context.inventory.count_here(supports), 8, "clicking a Shimmer slot moved its support back")
	Input.parse_input_event(ev)
	await physics_frames(2)
	check(not window.visible, "Tab closes it again")
	await _cleanup()


func _press_key(keycode: Key, unicode: int = 0) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.unicode = unicode if down else 0
		ev.pressed = down
		Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func _first_focusable_button(node: Node) -> Control:
	for c in node.get_children():
		if c is BaseButton and (c as Control).focus_mode != Control.FOCUS_NONE and (c as Control).is_visible_in_tree():
			return c
		var found := _first_focusable_button(c)
		if found != null:
			return found
	return null


## Stalker, Dec 17: Tab always closes the menu it opened, whatever has focus inside it.
func test_tab_always_closes_the_pack_window() -> void:
	_make_world()
	await _settle()
	var window := world.hud.inventory_window
	var vp := world.hud.get_viewport()
	await _press_key(KEY_TAB)
	check(window.visible, "Tab opens the pack window")
	# Focus in the search box: Godot's focus navigation would otherwise eat Tab.
	window.search_box.grab_focus()
	check(window.search_box.has_focus(), "the search box has focus")
	await _press_key(KEY_TAB)
	check(not window.visible, "Tab closes the pack even with the search box focused")
	check(vp.gui_get_focus_owner() == null or not window.is_ancestor_of(vp.gui_get_focus_owner()),
			"and nothing hidden keeps focus")
	# I, the other pack key, still types into the search box instead of closing it.
	await _press_key(KEY_TAB)
	check(window.visible, "Tab opens it again")
	window.search_box.grab_focus()
	await _press_key(KEY_I, "i".unicode_at(0))
	check(window.visible, "I typed into the focused search box does not close the pack")
	await _press_key(KEY_TAB)
	check(not window.visible, "but Tab does")
	# Any focusable button inside the window.
	await _press_key(KEY_TAB)
	var button := _first_focusable_button(window)
	if button != null:
		button.grab_focus()
		await _press_key(KEY_TAB)
		check(not window.visible, "Tab closes it with a button inside focused (%s)" % button.name)
		await _press_key(KEY_TAB)
	# Mid-drag: the drag is cancelled and the window closes.
	check(window.visible, "open for the drag check")
	(window.pack_buttons[0] as Control).force_drag({"test": true}, null)
	check(vp.gui_is_dragging(), "a drag is in progress")
	await _press_key(KEY_TAB)
	check(not window.visible, "Tab closes it mid-drag")
	check(not vp.gui_is_dragging(), "and the drag is cancelled")
	# Opened another way (the level-up notice), Tab still closes it.
	window.open_level_up()
	await _settle()
	await _press_key(KEY_TAB)
	check(not window.visible, "Tab closes the pack opened on its Level Up page")
	await _cleanup()


func test_clicks_on_hud_buttons_do_not_dig() -> void:
	_make_world()
	await physics_frames(2)
	var mining := world.features.get_node(^"Mining") as MiningFeature
	mining.direction_override = Vector2.DOWN
	world.hud.inventory_window.visible = true
	await _settle()
	# Mouse events arrive in window pixels; the headless window is smaller than the game view.
	var to_window := get_tree().root.get_final_transform()
	var over := to_window * world.hud.inventory_window.get_global_rect().get_center()
	Input.parse_input_event(_mouse_motion(over))
	Input.parse_input_event(_mouse_button(over, true))
	await physics_frames(30)
	check(world.hud.pointer_over_ui(), "mouse is over the pack window")
	check_eq(world.context.terrain.get_damage(BELOW), 0.0, "holding the mouse on the HUD does not dig")
	world.hud.inventory_window.visible = false
	var away := to_window * Vector2(640, 200)
	Input.parse_input_event(_mouse_motion(away))
	await physics_frames(30)
	check(not world.hud.pointer_over_ui(), "mouse is back over the world")
	check(world.context.terrain.get_damage(BELOW) > 0.0 or not world.context.terrain.is_solid(BELOW), "the same held button digs once it is off the HUD")
	Input.parse_input_event(_mouse_button(away, false))
	await physics_frames(2)
	await _cleanup()


func _mouse_motion(at: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	return e


func _mouse_button(at: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = at
	e.global_position = at
	return e
