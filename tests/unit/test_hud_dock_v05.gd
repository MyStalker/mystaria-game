extends TestCase
## The v05 painted dock (Morrie's checkpoints 1-2, assets/ui/hud_v05/00_README.md): cost pips per
## action from the gameplay resolver (a diamond per action, the sunburst only for the attack),
## missing pips only for a missing requirement, hovering never spends, F1 / F2 tab keys in and out
## of combat, the debug overlays off F1 / F2, rows that scroll and remember their place per tab,
## and the End Turn box keeping a long key label inside it.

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
var feature: CombatFeature


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(2, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	return world


## Starts a fight with a runt next to Rascal and waits for Rascal's turn.
func _start_fight() -> void:
	feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(3, 2))
	var belt := world.context.tools
	for i in belt.tools.size():
		if belt.tools[i].def.id == &"sword":
			belt.select(i)
	feature.dice_script = [15, 20, 1, 1]
	world.rascal.aim_direction = Vector2.RIGHT
	feature.mouse_cell_override = Vector2i(3, 2)
	feature.start_swing()
	await physics_frames(40)
	for i in 600:
		if feature.in_combat and feature.is_player_turn() and not feature.is_busy():
			break
		await get_tree().physics_frame
	await get_tree().process_frame


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame


func _slot_of(bar: HudHotbar, id: StringName) -> int:
	return bar.layout.find(&"combat", &"action", id)


# --- Pure cost rules ------------------------------------------------------------------------------

func test_cost_rules_diamonds_and_sunburst() -> void:
	var full := HotbarCost.pool(2, 2, false, true)
	var fa := HotbarCost.requirement(2, true)
	check_eq(HotbarCost.pool_states(fa, full), PackedStringArray(["preview", "preview", "preview"]),
			"Full Attack lights both diamonds and the sunburst")
	check_eq(HotbarCost.pool_states(fa, full).size(), 3, "the sunburst never charges a third action")
	check_eq(HotbarCost.icon_states(fa, full, false), PackedStringArray(["full", "full", "full"]),
			"under the icon at rest: 2 diamonds + sunburst")
	var dd := HotbarCost.requirement(2, false)
	check_eq(HotbarCost.icon_states(dd, full, false).size(), 2, "Double Dash: 2 diamonds, no sunburst")
	check_eq(HotbarCost.pool_states(dd, full), PackedStringArray(["preview", "preview", "full"]),
			"Double Dash leaves the attack lit, not previewed")
	check_eq(HotbarCost.cost_line(fa, full), "Spends 2 actions and your attack for this turn.", "reference wording")
	var one_left := HotbarCost.pool(1, 2, false, true)
	check_eq(HotbarCost.pool_states(dd, one_left), PackedStringArray(["preview", "missing", "full"]),
			"one action short: one preview, one missing")
	check_eq(HotbarCost.cost_line(dd, one_left), "1 more action needed.", "short wording")
	var attacked := HotbarCost.pool(2, 2, true, true)
	var qa := HotbarCost.requirement(1, true)
	check_eq(HotbarCost.pool_states(qa, attacked), PackedStringArray(["preview", "full", "missing"]),
			"attack used: only the sunburst is missing")
	check_eq(HotbarCost.cost_line(qa, attacked), "Already attacked this turn.", "attacked wording")
	var theirs := HotbarCost.pool(0, 2, false, false)
	check(not HotbarCost.pool_states(fa, theirs).has("missing"), "outside Rascal's turn nothing goes red")
	check(not HotbarCost.pool_states(fa, theirs).has("preview"), "outside Rascal's turn nothing previews")
	var three := HotbarCost.requirement(3, false)
	check_eq(HotbarCost.pool_states(three, full), PackedStringArray(["preview", "preview", "missing", "full"]),
			"a cost above the turn's actions shows the extra as missing (no clamping)")


# --- In combat ------------------------------------------------------------------------------------

func test_pip_cost_per_action_from_the_resolver() -> void:
	_make_world()
	world.context.inventory.add(Defs.item(&"healing_draught"), 1)
	await physics_frames(3)
	await _start_fight()
	check(feature.is_player_turn(), "Rascal's turn")
	var bar := world.hud.hotbar
	var me := feature.encounter.player()
	me.actions_left = 2
	me.offensive_used = false
	var expect := {
		&"full_attack": [2, true], &"quick_attack": [1, true], &"dash": [1, false], &"double_dash": [2, false],
	}
	for id: StringName in expect:
		var req := feature.action_requirement(id)
		check_eq([int(req.actions), bool(req.attack)], expect[id], "%s requirement" % id)
	await get_tree().process_frame
	var fa: UiHotbarSlot = bar.slots[_slot_of(bar, &"full_attack")]
	check_eq(fa.pips, PackedStringArray(["full", "full", "full"]), "Full Attack: 2 diamonds + sunburst under the icon")
	check(fa.pip_attack, "its last pip is the sunburst")
	var dd: UiHotbarSlot = bar.slots[_slot_of(bar, &"double_dash")]
	check_eq(dd.pips.size(), 2, "Double Dash: 2 diamonds")
	check(not dd.pip_attack, "Double Dash has no sunburst")
	# An item from the pack: 1 to take it out + 1 to use; from the Shimmer just 1.
	var draught := Defs.item(&"healing_draught")
	check_eq(int(feature.item_requirement(draught).actions), 2, "potion from the pack: 2 actions")
	check(not bool(feature.item_requirement(draught).attack), "a potion is no attack")
	bar.layout.place_item(&"combat", 12, &"healing_draught")
	await get_tree().process_frame
	check_eq(bar.slots[12].pips, PackedStringArray(["full", "full"]), "the item button shows its 2 diamonds")
	# Hover previews exactly the same requirement in the pool.
	bar.hover_slot(_slot_of(bar, &"full_attack"))
	check_eq(bar.pip_states(), PackedStringArray(["preview", "preview", "preview"]), "pool previews Full Attack")
	bar.hover_slot(12)
	check_eq(bar.pip_states(), PackedStringArray(["preview", "preview", "full"]), "pool previews the potion")
	bar.hover_slot(-1)
	check_eq(bar.pip_states(), PackedStringArray(["full", "full", "full"]), "preview clears")
	await _cleanup()


func test_missing_pips_and_hover_never_spends() -> void:
	_make_world()
	world.context.inventory.add(Defs.item(&"healing_draught"), 1)
	await physics_frames(3)
	await _start_fight()
	var bar := world.hud.hotbar
	var me := feature.encounter.player()
	bar.layout.place_item(&"combat", 12, &"healing_draught")
	# One action short.
	me.actions_left = 1
	me.offensive_used = false
	var di := _slot_of(bar, &"double_dash")
	bar.hover_slot(di)
	await get_tree().process_frame
	check_eq(bar.pip_states(), PackedStringArray(["preview", "missing", "full"]), "one short: only the missing diamond is red")
	check_eq(bar.slots[di].pips, PackedStringArray(["preview", "missing"]), "same answer under the icon")
	check(bar.slots[di].tooltip_text.contains("1 more action needed."), "tooltip says what is missing")
	check_eq(bar.slots[di].missing_line, "1 more action needed.", "and draws that line red")
	# Attack already used.
	me.actions_left = 2
	me.offensive_used = true
	var qi := _slot_of(bar, &"quick_attack")
	bar.hover_slot(qi)
	await get_tree().process_frame
	check_eq(bar.pip_states(), PackedStringArray(["preview", "full", "missing"]), "attacked: the sunburst is missing")
	check(bar.slots[qi].tooltip_text.contains("Already attacked this turn."), "attacked wording")
	# An unrelated blocker (no melee weapon: a stance rule) never turns a pip red.
	me.offensive_used = false
	var reach := me.reach
	me.reach = 0
	var pi := _slot_of(bar, &"half_parry")
	check(not feature.action_state(&"half_parry").ok, "parry blocked without a melee weapon")
	bar.hover_slot(pi)
	await get_tree().process_frame
	check(not bar.pip_states().has("missing"), "stance blocker: no missing pip (%s)" % [bar.pip_states()])
	check(not bar.slots[pi].pips.has("missing"), "nor under the icon")
	check(bar.slots[pi].tooltip_text.contains("Unavailable: Needs a ready melee weapon"), "the blocker is still explained")
	me.reach = reach
	# Range: a target out of reach doesn't touch the cost either.
	var qa_req := feature.action_requirement(&"quick_attack")
	check(HotbarCost.affordable(qa_req, feature.action_pool()), "Quick Attack affordable whatever the range")
	# Hovering every slot spends nothing.
	var left := me.actions_left
	var used := me.offensive_used
	var n := HotbarItems.total(world.context.inventory, Defs.item(&"healing_draught"))
	for i in bar.slots.size():
		bar.hover_slot(i)
		await get_tree().process_frame
	bar.hover_slot(-1)
	check_eq(me.actions_left, left, "hover spends no action")
	check_eq(me.offensive_used, used, "hover spends no attack")
	check_eq(HotbarItems.total(world.context.inventory, Defs.item(&"healing_draught")), n, "hover uses no item")
	check_eq(feature.selected_action, &"", "hover selects nothing")
	# Keyboard focus previews the same as hover.
	me.actions_left = 1
	bar.slots[di].grab_focus()
	await get_tree().process_frame
	check_eq(bar.pip_states(), PackedStringArray(["preview", "missing", "full"]), "focus previews like hover")
	bar.slots[di].release_focus()
	await get_tree().process_frame
	check(not bar.pip_states().has("preview"), "preview clears when focus leaves")
	await _cleanup()


# --- Tab keys -------------------------------------------------------------------------------------

func test_f1_f2_switch_tabs_in_and_out_of_combat() -> void:
	_make_world()
	await physics_frames(3)
	var bar := world.hud.hotbar
	check_eq(bar.press_key(KEY_F2), "tab wakecraft", "F2: Wakecraft out of combat")
	check_eq(bar.current_tab(), &"wakecraft", "Wakecraft showing")
	check_eq(bar.press_key(KEY_F1), "tab tools", "F1: Tools out of combat")
	check_eq(bar.current_tab(), &"tools", "Tools showing")
	# Through real key events too.
	Input.parse_input_event(Keybinds.event_for(KEY_F2))
	await physics_frames(3)
	check_eq(bar.current_tab(), &"wakecraft", "a real F2 press switches")
	Input.parse_input_event(Keybinds.event_for(KEY_F1))
	await physics_frames(3)
	check_eq(bar.current_tab(), &"tools", "a real F1 press switches back")
	check_eq((bar.tab_buttons[&"tools"] as HudDockParts.Chip).key_text, "F1", "the Tools chip shows its live key")
	check_eq((bar.tab_buttons[&"wakecraft"] as HudDockParts.Chip).key_text, "F2", "the Wakecraft chip shows its live key")
	# Both are input actions, separate from the slot keys.
	check(Keybinds.event_for(KEY_F1).is_action_pressed(&"hotbar_tab_primary", false, true), "F1 is the hotbar_tab_primary action")
	check(Keybinds.event_for(KEY_F2).is_action_pressed(&"hotbar_tab_wakecraft", false, true), "F2 is the hotbar_tab_wakecraft action")
	for i in 12:
		check(not KEY_F1 in bar.keybinds.keys_for(Keybinds.slot_target(i)), "F1 on no slot")
	# Rebindable: the action follows the new key.
	bar.keybinds.clear(&"tab_wakecraft")
	bar.keybinds.add(&"tab_wakecraft", KEY_F7)
	check(Keybinds.event_for(KEY_F7).is_action_pressed(&"hotbar_tab_wakecraft", false, true), "rebinding moves the input action")
	check(not Keybinds.event_for(KEY_F2).is_action_pressed(&"hotbar_tab_wakecraft", false, true), "the old key is gone")
	check_eq(bar.press_key(KEY_F7), "tab wakecraft", "the new key switches")
	bar.keybinds.reset()
	# In combat F1 is the Combat tab.
	await _start_fight()
	check_eq(bar.current_tab(), &"combat", "combat opens the Combat tab")
	check_eq(bar.press_key(KEY_F2), "tab wakecraft", "F2: Wakecraft in combat")
	check_eq(bar.press_key(KEY_F1), "tab combat", "F1: Combat in combat")
	check_eq(bar.current_tab(), &"combat", "Combat showing")
	await _cleanup()


func test_debug_keys_moved_off_f1_f2() -> void:
	var f1 := Keybinds.event_for(KEY_F1)
	var f2 := Keybinds.event_for(KEY_F2)
	var cf1 := Keybinds.event_for(KEY_F1 | KEY_MASK_CTRL)
	var cf2 := Keybinds.event_for(KEY_F2 | KEY_MASK_CTRL)
	check(not f1.is_action_pressed(&"debug_info_panel"), "plain F1 no longer opens the info panel")
	check(not f2.is_action_pressed(&"debug_grid"), "plain F2 no longer toggles the grid")
	check(cf1.is_action_pressed(&"debug_info_panel", false, true), "Ctrl+F1 is the info panel")
	check(cf2.is_action_pressed(&"debug_grid", false, true), "Ctrl+F2 is the grid")
	check(not cf1.is_action_pressed(&"hotbar_tab_primary", false, true), "Ctrl+F1 doesn't switch tabs")
	check(not cf2.is_action_pressed(&"hotbar_tab_wakecraft", false, true), "Ctrl+F2 doesn't switch tabs")
	# One key never fires both: a plain F1 press changes no debug flag.
	DebugFlags.set_flag(&"info_panel", false)
	Input.parse_input_event(f1)
	await physics_frames(3)
	check(not DebugFlags.is_on(&"info_panel"), "F1 leaves the info panel off")
	Input.parse_input_event(cf1)
	await physics_frames(3)
	check(DebugFlags.is_on(&"info_panel"), "Ctrl+F1 toggles it")
	DebugFlags.set_flag(&"info_panel", false)
	# A save from before the tab keys keeps the player's own keys; F1 / F2 go to the tabs only
	# where free.
	var k := Keybinds.new()
	k.from_dict({ "slot_10": [KEY_F1], "end_turn": [KEY_SPACE] })
	check(k.keys_for(&"tab_primary").is_empty(), "F1 stays on the player's slot 11")
	check_eq(k.keys_for(&"tab_wakecraft"), [int(KEY_F2)], "F2 was free: the Wakecraft tab gets it")
	check(not k.has_conflict(Keybinds.slot_target(10)), "no key ends up on two buttons")
	var again := Keybinds.new()
	again.from_dict(k.to_dict())
	check(again.keys_for(&"tab_primary").is_empty(), "a saved, cleared tab key stays cleared")


# --- Rows -----------------------------------------------------------------------------------------

func test_rows_scroll_and_persist_per_tab() -> void:
	var l := HotbarLayout.new()
	check_eq(l.row_count(&"combat"), HotbarLayout.DEFAULT_ROWS, "tabs start with the default rows")
	check_eq(l.set_scroll(&"combat", 2), 2, "combat scrolled to rows 3-4")
	check_eq(l.set_scroll(&"tools", 9), l.max_scroll(&"tools"), "scroll is clamped")
	check(l.add_row(&"tools"), "a row can be added")
	l.set_entry(&"tools", l.slot_count(&"tools") - 1, HotbarLayout.entry(&"item", &"trail_bread"))
	check(not l.remove_row(&"tools"), "a row with something in it is never removed")
	l.move(&"combat", 0, 30)
	var copy := HotbarLayout.new()
	copy.from_dict(l.to_dict())
	copy.view_from_dict(l.view_to_dict())
	check_eq(copy.get_scroll(&"combat"), 2, "combat scroll survives saving")
	check_eq(copy.get_scroll(&"tools"), l.get_scroll(&"tools"), "tools scroll survives saving")
	check_eq(copy.row_count(&"tools"), HotbarLayout.DEFAULT_ROWS + 1, "row count survives saving")
	check_eq(copy.get_entry(&"combat", 30).id, &"quick_attack", "the order on a scrolled row survives saving")
	# An old two-row save gains the new rows without losing a slot.
	var old := HotbarLayout.new()
	var page := []
	page.resize(24)
	page[23] = { "kind": "item", "id": "trail_bread" }
	old.from_dict({ "tools": page })
	check_eq(old.row_count(&"tools"), HotbarLayout.DEFAULT_ROWS, "old save opens with the default rows")
	check_eq(old.get_entry(&"tools", 23).id, &"trail_bread", "and keeps its slots where they were")

	_make_world()
	await physics_frames(3)
	var bar := world.hud.hotbar
	check_eq(bar.scroll_row(), 0, "rows 1-2 showing")
	check(bar.slot_visible(0) and not bar.slot_visible(24), "row 3 hidden")
	# Mouse wheel over the grid.
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	bar._grid_clip._gui_input(wheel)
	check_eq(bar.scroll_row(), 1, "the wheel scrolls one row")
	# Keyboard.
	var down := InputEventAction.new()
	down.action = &"hotbar_row_down"
	down.pressed = true
	Input.parse_input_event(down)
	await physics_frames(3)
	check_eq(bar.scroll_row(), 2, "PageDown scrolls a row")
	check_eq(bar.scrollbar.value, 2.0, "the scrollbar follows")
	await get_tree().create_timer(0.3).timeout
	check_near(bar.grid_offset(), -2 * (HudHotbar.SLOT.y + UiTokens.DOCK_SLOT_GAP), 0.5, "the grid moved two rows")
	# Per tab: Wakecraft keeps its own place.
	bar.select_tab(&"wakecraft")
	check_eq(bar.scroll_row(), 0, "Wakecraft has its own scroll")
	bar.select_tab(&"tools")
	check_eq(bar.scroll_row(), 2, "Tools remembers rows 3-4")
	check_eq(bar.layout.view_to_dict().scroll["tools"], 2, "and it is in the saved view")
	# Focus on a hidden slot scrolls it into view.
	bar.slots[2].grab_focus()
	await get_tree().process_frame
	check_eq(bar.scroll_row(), 0, "focus on row 1 scrolls back up")
	bar.slots[2].release_focus()
	# Hand slots, tabs and End Turn stay put while scrolling.
	var hand := bar.main_hand.get_global_rect()
	var chip := (bar.tab_buttons[&"tools"] as Control).get_global_rect()
	bar.scroll_rows(2)
	await get_tree().process_frame
	check_eq(bar.main_hand.get_global_rect(), hand, "hand slots fixed")
	check_eq((bar.tab_buttons[&"tools"] as Control).get_global_rect(), chip, "tabs fixed")
	# - row / + row on the current tab.
	var rows := bar.layout.row_count(&"tools")
	check(bar.add_row(), "+ row")
	check_eq(bar.slots.size(), (rows + 1) * HotbarLayout.COLUMNS, "a slot per place on the longer page")
	check(bar.remove_row(), "- row on an empty last row")
	check_eq(bar.layout.row_count(&"tools"), rows, "back to the old count")
	# Lock: no rearranging while locked.
	bar.layout.set_locked(true)
	check(bar.drag_from(0) == null, "locked: nothing can be dragged")
	bar.layout.set_locked(false)
	check(bar.drag_from(0) != null, "unlocked: drag again")
	await _cleanup()


# --- End Turn box -----------------------------------------------------------------------------------

func test_end_turn_box_keeps_a_long_key_label_inside() -> void:
	_make_world()
	await physics_frames(3)
	await _start_fight()
	var bar := world.hud.hotbar
	await get_tree().process_frame
	var label := bar.end_turn_key_label()
	check_eq(label.text, "Space", "the live key label, from the binding")
	bar.keybinds.binds[&"end_turn"] = [int(KEY_KP_ENTER | KEY_MASK_SHIFT | KEY_MASK_CTRL | KEY_MASK_ALT), int(KEY_SPACE)]
	await get_tree().process_frame
	await get_tree().process_frame
	var box := bar.end_turn_box().get_global_rect()
	var frame := bar.frame.get_global_rect()
	check(label.text.length() > 10, "a long rebound label (%s)" % label.text)
	check(box.encloses(label.get_global_rect()), "the label stays inside the End Turn box")
	check(frame.encloses(box), "the box stays inside the dock")
	check(frame.end.y - box.end.y >= UiTokens.DOCK_PAD.w - 0.5, "the box keeps a safe bottom inset from the ragged edge")
	check(box.encloses(bar.end_turn_button.get_global_rect()), "the hourglass is in the same box")
	bar.keybinds.reset()
	await _cleanup()
