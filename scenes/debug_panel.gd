class_name DebugPanel
extends CanvasLayer
## The test and debug panel (F10, or the hub's test board). One place for everything a tester
## needs that is not part of normal play:
##   Actions   travel (hub, new cave, cave by seed, surface, practice room), restore, repair,
##             supports, set any stat to empty or full, fill or empty the pack, wear out the pickaxe,
##             +1,000,000 silver
##   Overlays  every debug overlay as a checkbox (all off by default; the F keys toggle the same)
##   Balance   the important tuning numbers as editable boxes
##
## Native 1920x1080 in plain developer styling (DevTheme, S12): a flat night panel down the right
## edge, not the player-facing watercolor skin.
##
## Balance edits change the loaded config resources, so they apply at once and last until the game
## is closed. To keep a value, write it into the matching file under res://data/ (docs/TUNING.md
## says which). "Reset" puts back the values the game started with.

const OVERLAYS := [
	# flag, label
	[&"info_panel", "Info text: position, speed, tile, seed (Ctrl+F1)"],
	[&"grid", "Tile grid (Ctrl+F2)"],
	[&"line_of_sight", "Line of sight (F3)"],
	[&"stability", "Structural stability, in caves (F4)"],
	[&"hidden_ore", "Hidden ore (F5)"],
	[&"seed", "Generation seed, top right"],
	[&"danger_range", "Stat test buttons under the bars (F6)"],
]
## Silver the "+1,000,000 silver" button grants.
const DEBUG_SILVER := 1000000.0
const STATS := [[&"health", "Health"], [&"mana", "Mana"], [&"food", "Food"], [&"water", "Water"], [&"sprint", "Sprint reserve"]]

## Values the game started with, so Reset can put them back: [object, property] -> value.
static var _originals: Dictionary = {}

var main: Node

var _root: PanelContainer
var _where: Label
var _seed_edit: LineEdit
var _message: Label
var _flag_boxes: Dictionary = {}  # flag -> toggle Button
## Balance rows: { "object", "property", "spin", "after" }. Exposed for tests.
var balance_rows: Array = []


func _ready() -> void:
	layer = 20
	# Native 1920x1080, plain developer styling (DevTheme), not the player-facing watercolor skin.
	var host := Control.new()
	host.name = "DebugUi"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DevTheme.apply(host)
	add_child(host)
	_root = PanelContainer.new()
	_root.name = "Panel"
	_root.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_root.offset_left = -UiTokens.DEV_PANEL_WIDTH - UiTokens.DEV_PANEL_MARGIN
	_root.offset_right = -UiTokens.DEV_PANEL_MARGIN
	_root.offset_top = UiTokens.DEV_PANEL_MARGIN
	_root.offset_bottom = -UiTokens.DEV_PANEL_MARGIN
	_root.visible = false
	host.add_child(_root)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	_root.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("Test and debug settings", &"DevTitle")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Close (F10)", close))
	_where = _label("", &"DevNote")
	col.add_child(_where)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tabs)
	tabs.add_child(_scroll("Actions", _build_actions()))
	tabs.add_child(_scroll("Overlays", _build_overlays()))
	tabs.add_child(_scroll("Balance", _build_balance()))
	tabs.get_tab_bar().focus_mode = Control.FOCUS_NONE

	_message = _label("", &"DevMessage")
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_message)
	DebugFlags.changed.connect(_on_flag_changed)


func is_open() -> bool:
	return _root.visible


func _unhandled_input(event: InputEvent) -> void:
	# Escape closes the panel before it can reach the pause menu.
	if is_open() and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_root.visible = true
	_sync_balance()


func close() -> void:
	_root.visible = false
	var focus := _root.get_viewport().gui_get_focus_owner()
	if focus != null and _root.is_ancestor_of(focus):
		focus.release_focus()


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func _process(_delta: float) -> void:
	if not is_open():
		return
	var ctx := _context()
	if ctx != null:
		_where.text = "Now in: %s    seed %s" % [_kind_name(ctx.kind), str(ctx.terrain.metadata.get("seed", "-"))]


# --- Actions ----------------------------------------------------------------------------------

func _build_actions() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.add_child(_heading("Go to"))
	col.add_child(_row([
		_button("Hub (F12)", func() -> void: main.return_to_start()),
		_button("New cave (F9)", func() -> void: main.start_expedition(CaveGenerator.random_seed())),
		_button("Surface (F11)", func() -> void: main.start_surface(SurfaceGenerator.random_seed())),
		_button("Practice room", func() -> void: main.open_practice_room()),
	]))
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "seed number"
	_seed_edit.custom_minimum_size = Vector2(UiTokens.DEV_SEED_WIDTH, 0)
	_seed_edit.text_submitted.connect(func(_t: String) -> void: open_cave_from_seed_box())
	col.add_child(_row([_seed_edit, _button("Open the cave with this seed", open_cave_from_seed_box)]))

	col.add_child(_heading("Rascal"))
	col.add_child(_row([
		_button("Restore all (F7)", func() -> void: _say(HubActions.restore_all(get_tree()))),
		_button("Repair tools (F8)", func() -> void: _say(HubActions.repair_tools(_context()))),
		_button("+5 supports", func() -> void: _say(HubActions.give_supports(_context(), 5))),
	]))
	col.add_child(_row([
		_button("Wear out the pickaxe", wear_out_pickaxe),
		_button("Hurt Rascal (10)", func() -> void: _survival().apply_damage(10.0, &"debug")),
		_button("+1,000,000 silver", give_silver),
	]))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_S)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_XS)
	for pair in STATS:
		grid.add_child(_label(pair[1]))
		grid.add_child(_button("Empty", func() -> void: _survival().stats.debug_set(pair[0], 0.0)))
		grid.add_child(_button("Full", func() -> void: _survival().stats.debug_restore(pair[0])))
	col.add_child(grid)

	col.add_child(_heading("Pack"))
	col.add_child(_row([
		_button("Fill the pack (to test a full pack)", fill_pack),
		_button("Empty the pack", empty_pack),
	]))
	col.add_child(_heading("Interface"))
	col.add_child(_row([
		_button("UI preview (every component and state)", func() -> void: UiPreview.open_over(get_tree())),
	]))
	return col


func open_cave_from_seed_box() -> void:
	var text := _seed_edit.text.strip_edges()
	if not text.is_valid_int():
		_say("Type a whole number as the seed")
		return
	_seed_edit.release_focus()
	main.start_expedition(absi(text.to_int()))


func wear_out_pickaxe() -> void:
	for t in _context().tools.tools:
		if t.def.tool_type == ToolDef.ToolType.PICKAXE:
			t.durability = 0
			Events.tool_exhausted.emit(t.def.id)
	_say("Pickaxe worn out")


## Adds DEBUG_SILVER to Rascal's silver (on the shared crafting progress, so it is kept
## between maps and the shop sees it at once).
func give_silver() -> void:
	var progress := ShopFeature.progress()
	progress.silver += DEBUG_SILVER
	_say("+1,000,000 silver. Rascal has %s" % Shop.format_silver(progress.silver))


## Fills every free pack slot with wooden supports, so the next ore falls on the floor.
func fill_pack() -> void:
	var inv := _context().inventory
	var filler := Defs.item(&"wooden_support")
	inv.add(filler, inv.capacity * filler.max_stack)
	_say("Pack filled with wooden supports")


func empty_pack() -> void:
	var inv := _context().inventory
	for pack: Inventory in [inv, inv.shimmer]:
		if pack == null:
			continue
		for entry in pack.totals():
			pack.remove(entry.item, entry.qty)
	_say("Pack emptied")


# --- Overlays ---------------------------------------------------------------------------------

func _build_overlays() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	col.add_child(_note("Every overlay starts switched off. The F keys toggle the same switches."))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_M)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_XS)
	col.add_child(grid)
	for pair in OVERLAYS:
		var box := Button.new()
		box.toggle_mode = true
		box.custom_minimum_size = Vector2(64, 0)
		box.focus_mode = Control.FOCUS_NONE
		box.toggled.connect(func(on: bool) -> void:
			DebugFlags.set_flag(pair[0], on)
			box.text = "ON" if on else "off")
		box.set_pressed_no_signal(DebugFlags.is_on(pair[0]))
		box.text = "ON" if box.button_pressed else "off"
		grid.add_child(box)
		grid.add_child(_label(pair[1]))
		_flag_boxes[pair[0]] = box
	col.add_child(_button("Switch every overlay off", func() -> void:
		for f in DebugFlags.FLAGS:
			DebugFlags.set_flag(f, false)))
	col.add_child(_note("The sprint danger range overlay from the assignment is retired: by Stalker's change, sprinting always uses the sprint reserve, so there is no danger zone to draw."))
	return col


func _on_flag_changed(flag: StringName, enabled: bool) -> void:
	if _flag_boxes.has(flag):
		var box: Button = _flag_boxes[flag]
		box.set_pressed_no_signal(enabled)
		box.text = "ON" if enabled else "off"


# --- Balance ----------------------------------------------------------------------------------

func _build_balance() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.add_child(_note("Changes apply at once and last until the game is closed. To keep a value, put it in the matching file under data/ (see docs/TUNING.md)."))
	col.add_child(_button("Reset every value", reset_balance))
	for section in _balance_sections():
		var rows: Array = section[1].filter(func(r: Array) -> bool: return r[0] != null and r[1] in r[0])
		if rows.is_empty():
			continue
		col.add_child(_heading(section[0]))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("v_separation", UiTokens.SPACE_XS)
		col.add_child(grid)
		for r: Array in rows:
			var label := _label(r[2])
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(label)
			grid.add_child(_spin(r[0], r[1], r[3], r[4], r[5], r[6] if r.size() > 6 else Callable()))
	return col


## [section title, [[object, property, label, min, max, step, (after-change callback)], ...]].
func _balance_sections() -> Array:
	var move: Resource = load("res://data/config/rascal_movement.tres")
	var surv: Resource = load("res://data/config/survival.tres")
	var mining: Resource = load("res://features/mining/mining_config.tres")
	var structure: Resource = load("res://data/config/structure.tres")
	var sight: Resource = load("res://data/config/visibility.tres")
	var pack: Resource = load("res://data/config/inventory.tres")
	var hub: Resource = load("res://data/config/hub.tres")
	var tools: Array = []
	var rocks: Array = []
	for item in Defs.all_items():
		if item is ToolDef and item.tool_type == ToolDef.ToolType.PICKAXE:
			tools.append([item, "mining_power", "%s: work per strike" % item.display_name, 0.1, 20.0, 0.1])
			tools.append([item, "swing_interval", "%s: seconds between swings" % item.display_name, 0.05, 2.0, 0.05])
			tools.append([item, "max_durability", "%s: durability when repaired" % item.display_name, 1, 5000, 1])
			tools.append([item, "reach_tiles", "%s: reach (tiles)" % item.display_name, 0.5, 5.0, 0.25])
		elif item is ToolDef:
			tools.append([item, "scan_range_tiles", "%s: cave scan range (tiles)" % item.display_name, 1.0, 60.0, 1.0])
			tools.append([item, "scan_cone_degrees", "%s: cave scan width (degrees)" % item.display_name, 5.0, 180.0, 5.0])
			tools.append([item, "surface_scan_radius_tiles", "%s: surface scan radius (tiles)" % item.display_name, 5.0, 120.0, 5.0])
	for t in Defs.all_terrain():
		if t.solid and t.excavatable and t.hardness > 0.0:
			rocks.append([t, "hardness", t.display_name if not t.display_name.is_empty() else String(t.id), 0.5, 40.0, 0.5])
	return [
		["Movement", [
			[move, "walk_speed_tiles", "Walking speed (tiles per second)", 0.5, 20.0, 0.25],
			[move, "sprint_multiplier", "Sprint speed (times walking)", 1.0, 5.0, 0.1],
		]],
		["Health, mana, food, water", [
			# Maximum health and mana come from the hero sheet (HeroSheet.max_hp / max_mp), not
			# from these settings, so they have no sliders here.
			[surv, "max_food", "Maximum food", 5.0, 1000.0, 5.0],
			[surv, "max_water", "Maximum water", 5.0, 1000.0, 5.0],
			[surv, "food_per_work_unit", "Food used per pickaxe strike", 0.0, 10.0, 0.05],
			[surv, "water_per_work_unit", "Water used per pickaxe strike", 0.0, 10.0, 0.05],
			[surv, "mana_per_missing_food", "Mana paid per missing food", 0.0, 20.0, 0.25],
			[surv, "mana_per_missing_water", "Mana paid per missing water", 0.0, 20.0, 0.25],
			[surv, "home_min_health_fraction", "Health after sleeping (share of maximum)", 0.0, 1.0, 0.05],
		]],
		["Sprint", [
			[surv, "sprint_reserve_fraction", "Sprint reserve (share of maximum mana)", 0.0, 1.0, 0.05],
			[surv, "sprint_cost_per_tile", "Reserve used per tile sprinted", 0.0, 10.0, 0.05],
			[surv, "sprint_regen_per_second", "Reserve regained per second", 0.0, 50.0, 0.5],
		]],
		["Mining and tools", [
			[mining, "work_per_strike", "Work units per strike", 0.0, 10.0, 0.25],
			[mining, "durability_per_strike", "Durability lost per strike", 0, 50, 1],
		] + tools],
		["Rock: work to break (basic pickaxe does 1 per strike)", rocks],
		["Supports and cave-ins", [
			[structure, "stable_max_distance", "Stable up to (tiles from support)", 0, 20, 1],
			[structure, "unstable_max_distance", "Unstable up to (tiles); beyond is critical", 0, 20, 1],
			[structure, "warning_seconds", "Cave-in warning (seconds)", 0.5, 20.0, 0.5],
			[structure, "collapse_damage", "Cave-in damage", 0.0, 500.0, 5.0],
			[structure, "supports_on_expedition_start", "Supports topped up to at cave start", 0, 99, 1],
			[structure, "reach_tiles", "Support reach (tiles)", 0.5, 6.0, 0.25],
			[structure, "place_seconds", "Seconds to place a support", 0.0, 5.0, 0.05],
			[structure, "remove_seconds", "Seconds to take a support down", 0.0, 5.0, 0.05],
			[structure, "unsafe_removal_window_seconds", "Danger-symbol window (seconds)", 0.0, 600.0, 5.0],
		]],
		["Sight", [
			[sight, "max_sight_tiles", "Furthest sight (tiles)", 2.0, 80.0, 1.0],
			[sight, "remembered_brightness", "Brightness of remembered areas", 0.0, 1.0, 0.05],
		]],
		["Pack and hub", [
			[pack, "pack_slots", "Pack slots", 1, 60, 1, _apply_pack_slots],
			[hub, "supports_per_visit", "Supports per visit to the timber pile", 1, 20, 1],
		]],
	]


func _spin(object: Object, property: String, lo: float, hi: float, step: float, after: Callable) -> SpinBox:
	var key := [object, property]
	if not _originals.has(key):
		_originals[key] = object.get(property)
	var spin := SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.step = step
	spin.allow_greater = true
	spin.custom_minimum_size = Vector2(UiTokens.DEV_SPIN_WIDTH, 0)
	spin.value = object.get(property)
	var is_int := typeof(object.get(property)) == TYPE_INT
	spin.value_changed.connect(func(v: float) -> void:
		object.set(property, int(roundf(v)) if is_int else v)
		if after.is_valid():
			after.call())
	spin.get_line_edit().text_submitted.connect(func(_t: String) -> void: spin.get_line_edit().release_focus())
	balance_rows.append({ "object": object, "property": property, "spin": spin, "after": after })
	return spin


## Sets one balance value as if typed into its box. Returns false when there is no such row.
func set_balance(object: Object, property: String, value: float) -> bool:
	for row in balance_rows:
		if row.object == object and row.property == property:
			(row.spin as SpinBox).value = value
			return true
	return false


func reset_balance() -> void:
	for row in balance_rows:
		var original: Variant = _originals.get([row.object, row.property])
		if original != null:
			row.object.set(row.property, original)
			if row.after.is_valid():
				row.after.call()
	_sync_balance()
	_say("Every balance value is back to what the game started with")


func _sync_balance() -> void:
	for row in balance_rows:
		(row.spin as SpinBox).set_value_no_signal(row.object.get(row.property))


func _apply_pack_slots() -> void:
	var ctx := _context()
	if ctx != null:
		var config: InventoryConfig = load("res://data/config/inventory.tres")
		ctx.inventory.set_capacity(config.pack_slots)


# --- Helpers ----------------------------------------------------------------------------------

func _context() -> WorldContext:
	return main.world.context if main != null and main.world != null else null


func _survival() -> Node:
	return get_tree().get_first_node_in_group(&"player_stats")


func _say(text: String) -> void:
	_message.text = text
	var ctx := _context()
	if ctx != null and is_instance_valid(ctx.hud):
		ctx.hud.show_hint(text, 2.5)


static func _kind_name(kind: StringName) -> String:
	match kind:
		&"hub": return "the test hub"
		&"underground": return "a cave"
		&"surface": return "the surface mining area"
		&"sandbox": return "the practice room"
	return String(kind)


func _button(text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(pressed)
	return b


func _row(controls: Array) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", UiTokens.SPACE_S)
	row.add_theme_constant_override("v_separation", UiTokens.SPACE_S)
	for c: Control in controls:
		row.add_child(c)
	return row


func _label(text: String, variation: StringName = &"") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	return l


func _heading(text: String) -> Label:
	var l := _label(text, &"DevHeading")
	# A little air above each heading, so the sections read apart.
	l.custom_minimum_size.y = UiTokens.SPACE_XXL
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


func _note(text: String) -> Label:
	var l := _label(text, &"DevNote")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _scroll(tab_name: String, content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Keep the content clear of the scroll bar.
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", UiTokens.SPACE_L)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(content)
	scroll.add_child(pad)
	return scroll
