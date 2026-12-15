class_name UiPreview
extends Control
## The UI component preview: every piece of the pilot art built into live Godot controls, in every
## state, and every component built during the UI overhaul (UiPreviewSections: HUD, pack and home,
## character pages, dialogue, combat, crafting skin, settings and developer styling), at the native
## 1920x1080 base layout. For checking the art and the components in the engine (alpha on dark and
## on ivory, slice margins, state geometry, text fit) in one place.
##
## Open it from the F10 panel ("UI preview") or run res://ui/preview/ui_preview.tscn.
## Esc or the Close button closes it. Item stacks and grades here are SAMPLE DATA for the preview,
## not game data.

signal closed

const STATES := ["normal", "hover", "pressed", "selected", "disabled", "focused"]

var _content: Control
var _scale_label: Label
var _guard_bar: UiResourceBar
var _guard_on := false


## Opens the preview over the current scene on its own canvas layer.
static func open_over(tree: SceneTree) -> UiPreview:
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.name = "UiPreviewLayer"
	var p := UiPreview.new()
	layer.add_child(p)
	tree.root.add_child(layer)
	p.closed.connect(layer.queue_free)
	return p


func _ready() -> void:
	name = "UiPreview"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(self)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var back := ColorRect.new()
	back.color = UiTokens.NIGHT
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, UiTokens.SPACE_XL)
	add_child(outer)
	var frame := UiFrame.new()
	outer.add_child(frame)
	var col := VBoxContainer.new()
	frame.add_child(col)
	col.add_child(_toolbar())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	col.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	scroll.add_child(_content)

	_content.add_child(_imported_art_section())
	_content.add_child(_combat_section())
	_content.add_child(_type_section())
	_content.add_child(_button_section())
	_content.add_child(_controls_section())
	_content.add_child(_slot_section())
	_content.add_child(_bar_section())
	for section in UiPreviewSections.build_all(self):
		_content.add_child(section)


## Escape is taken before the panels shown inside (the bed, storage and Flow Mode panels close on
## it themselves): it closes the settings screen opened over the preview, else the preview.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	var settings := get_node_or_null(^"PreviewSettings")
	if settings != null:
		settings.queue_free()
	else:
		close()
	get_viewport().set_input_as_handled()


func close() -> void:
	closed.emit()
	queue_free()


# --- Toolbar -------------------------------------------------------------------------------------

## The preview's own controls are developer tools, in plain styling (DevTheme), so they never
## read as one of the components on show.
func _toolbar() -> Control:
	var bar := PanelContainer.new()
	DevTheme.apply(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	bar.add_child(row)
	var title := Label.new()
	title.text = "UI preview: components and states"
	title.theme_type_variation = &"DevTitle"
	row.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_scale_label = Label.new()
	_scale_label.text = "UI scale 100%"
	row.add_child(_scale_label)
	var slider := HSlider.new()
	slider.min_value = 0.75
	slider.max_value = 1.5
	slider.step = 0.05
	slider.value = 1.0
	slider.custom_minimum_size = Vector2(200, 32)
	slider.value_changed.connect(_set_ui_scale)
	row.add_child(slider)
	for preset: Array in [["720p", Vector2i(1280, 720)], ["1080p", Vector2i(1920, 1080)],
			["1440p", Vector2i(2560, 1440)], ["Ultrawide", Vector2i(2560, 1080)]]:
		var b := Button.new()
		b.text = preset[0]
		b.custom_minimum_size = Vector2(110, 0)
		b.tooltip_text = "Resize the window to %dx%d" % [preset[1].x, preset[1].y]
		b.pressed.connect(func() -> void: _set_window(preset[1]))
		row.add_child(b)
	var close_b := Button.new()
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(110, 0)
	close_b.pressed.connect(close)
	row.add_child(close_b)
	return bar


func _set_ui_scale(v: float) -> void:
	_content.scale = Vector2(v, v)
	_content.custom_minimum_size = Vector2.ZERO
	_scale_label.text = "UI scale %d%%" % roundi(v * 100.0)


func _set_window(size_px: Vector2i) -> void:
	var w := get_window()
	if w.mode != Window.MODE_WINDOWED:
		w.mode = Window.MODE_WINDOWED
	w.size = size_px
	w.move_to_center()


# --- Sections ------------------------------------------------------------------------------------

func _type_section() -> Control:
	var box := _section("Type and surfaces")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	box.add_child(row)
	var dark := VBoxContainer.new()
	dark.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	for pair: Array in [["HeadingLabel", "Title, Alegreya 32"], ["SectionLabel", "Section, Alegreya 24"],
			["", "Body text, Source Sans 3 20: the quick brown fox jumps over the lazy dog."],
			["DenseLabel", "Dense label, Source Sans 3 16: weight 2.5, value 40 silver"]]:
		var l := Label.new()
		l.text = pair[1]
		l.theme_type_variation = pair[0]
		dark.add_child(l)
	row.add_child(dark)
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	var ivory := VBoxContainer.new()
	ivory.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	for pair: Array in [["InkLabel", "Ink on ivory, Source Sans 3 20"], ["InkDenseLabel", "Dense ink on ivory, 16"]]:
		var l := Label.new()
		l.text = pair[1]
		l.theme_type_variation = pair[0]
		ivory.add_child(l)
	card.add_child(ivory)
	row.add_child(card)
	return box


func _button_section() -> Control:
	var box := _section("Buttons: every state from the art (normal, hover, pressed, selected, disabled, focused)")
	for fam: Array in [["Primary", "Button", "ui_button_primary", Vector2(170, 52), "Accept"],
			["Secondary", "SecondaryButton", "ui_button_secondary", Vector2(170, 52), "Cancel"],
			["Tab", "TabButton", "ui_tab", Vector2(170, 44), "Materials"],
			["Icon", "IconButton", "ui_button_icon", Vector2(56, 56), ""]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_XL)
		var name_l := _dense(fam[0])
		name_l.custom_minimum_size.x = 110
		row.add_child(name_l)
		for state: String in STATES:
			var cell := VBoxContainer.new()
			cell.add_theme_constant_override("separation", UiTokens.SPACE_XS)
			cell.add_child(StateSwatch.new(fam[1], state, fam[3], fam[4]))
			var cap := _dense(state)
			cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(cap)
			row.add_child(cell)
		box.add_child(row)

	box.add_child(_dense("Live buttons (hover, press and Tab-focus them). The last ones test long labels."))
	var live := HFlowContainer.new()
	live.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	live.add_theme_constant_override("v_separation", UiTokens.SPACE_L)
	for spec: Array in [["Craft", "", false, false], ["Disabled", "", true, false], ["Sell", "SecondaryButton", false, false],
			["Toggle me", "ToggleButton", false, true], ["Filter: ore", "SecondaryToggleButton", false, true],
			["Repair every tool in the workshop", "", false, false],
			["Deliver the captives to Dame Vespera", "SecondaryButton", false, false]]:
		var b := Button.new()
		b.text = spec[0]
		b.theme_type_variation = spec[1]
		b.disabled = spec[2]
		b.toggle_mode = spec[3]
		b.custom_minimum_size = UiTokens.BUTTON_MIN
		live.add_child(b)
	var group := ButtonGroup.new()
	for t in ["All", "Materials", "Tools"]:
		var tab := Button.new()
		tab.text = t
		tab.theme_type_variation = &"TabButton"
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = t == "All"
		tab.custom_minimum_size = UiTokens.TAB_MIN
		live.add_child(tab)
	box.add_child(live)
	return box


func _controls_section() -> Control:
	var box := _section("Checkbox, toggle, search")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	for spec: Array in [["Auto-drink", true, false], ["Show grid", false, false], ["Locked option", false, true]]:
		var c := CheckBox.new()
		c.text = spec[0]
		c.button_pressed = spec[1]
		c.disabled = spec[2]
		row.add_child(c)
	for spec: Array in [["Reduced effects", false], ["Sound", true]]:
		var t := CheckButton.new()
		t.text = spec[0]
		t.button_pressed = spec[1]
		row.add_child(t)
	var search := LineEdit.new()
	search.placeholder_text = "Search items"
	search.custom_minimum_size.x = 260
	row.add_child(search)
	box.add_child(row)
	return box


func _slot_section() -> Control:
	var box := _section("Slots (sample data): bases, icons, grades, badges, counts, overlays")
	var pick := _item(&"boughsteel_pickaxe", "Boughsteel pickaxe")
	var ore := _item(&"iron_ore", "Iron ore")
	var coal := _item(&"coal", "Coal")
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_L)
	var add := func(caption: String, setup: Callable) -> void:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", UiTokens.SPACE_XS)
		var s := UiItemSlot.new()
		setup.call(s)
		cell.add_child(s)
		var l := _dense(caption)
		l.custom_minimum_size.x = 96
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(l)
		grid.add_child(cell)
	add.call("Empty", func(_s: UiItemSlot) -> void: pass)
	add.call("Pickaxe", func(s: UiItemSlot) -> void: s.item = pick; s.qty = 1)
	add.call("Iron ore x17", func(s: UiItemSlot) -> void: s.item = ore; s.qty = 17)
	add.call("Coal x6", func(s: UiItemSlot) -> void: s.item = coal; s.qty = 6)
	for g: StringName in [&"S", &"A", &"B", &"C", &"F"]:
		add.call("Grade " + g, func(s: UiItemSlot) -> void: s.item = pick; s.qty = 1; s.grade = g)
	add.call("Equipped", func(s: UiItemSlot) -> void: s.item = pick; s.qty = 1; s.grade = &"B"; s.equipped = true)
	add.call("Fav + protected", func(s: UiItemSlot) -> void: s.item = ore; s.qty = 240; s.favorite = true; s.protected = true)
	add.call("Selected", func(s: UiItemSlot) -> void: s.item = ore; s.qty = 3; s.selected = true)
	add.call("Filtered out", func(s: UiItemSlot) -> void: s.item = ore; s.qty = 3; s.filtered = true)
	add.call("Unavailable", func(s: UiItemSlot) -> void: s.unavailable = true)
	for t: StringName in [&"valid", &"danger", &"marked", &"special"]:
		add.call("Tint " + t, func(s: UiItemSlot) -> void: s.item = ore; s.qty = 2; s.tint = t)
	add.call("Shimmer empty", func(s: UiItemSlot) -> void: s.kind = UiItemSlot.Kind.SHIMMER)
	add.call("Shimmer item", func(s: UiItemSlot) -> void: s.kind = UiItemSlot.Kind.SHIMMER; s.item = ore; s.qty = 20)
	add.call("Shimmer selected", func(s: UiItemSlot) -> void: s.kind = UiItemSlot.Kind.SHIMMER; s.item = pick; s.qty = 1; s.selected = true)
	box.add_child(grid)

	# The same slots on an ivory card, to check the alpha edges on a light surface.
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	var on_ivory := HBoxContainer.new()
	on_ivory.add_theme_constant_override("separation", UiTokens.SPACE_S)
	for setup: Callable in [
			func(_s: UiItemSlot) -> void: pass,
			func(s: UiItemSlot) -> void: s.item = pick; s.qty = 1; s.grade = &"S",
			func(s: UiItemSlot) -> void: s.item = ore; s.qty = 17; s.selected = true,
			func(s: UiItemSlot) -> void: s.kind = UiItemSlot.Kind.SHIMMER; s.item = ore; s.qty = 5,
			func(s: UiItemSlot) -> void: s.item = ore; s.qty = 5; s.favorite = true; s.grade = &"F"]:
		var s := UiItemSlot.new()
		setup.call(s)
		on_ivory.add_child(s)
	card.add_child(on_ivory)
	var label := _dense("On ivory:")
	var row := HBoxContainer.new()
	row.add_child(label)
	row.add_child(card)
	box.add_child(row)
	return box


func _bar_section() -> Control:
	var box := _section("Resource bars: track, clipped fill, frame (0%, 3%, 50%, 100%); symbol + live number")
	for kind: StringName in [&"health", &"mana", &"nourishment", &"hydration", &"working_stamina", &"shimmer_guard"]:
		var row := HBoxContainer.new()
		var l := _dense(String(kind).replace("_", " ").capitalize())
		l.custom_minimum_size.x = 160
		row.add_child(l)
		var sym := TextureRect.new()
		sym.texture = UiTheme.tex(BAR_SYMBOLS.get(kind, ""))
		sym.custom_minimum_size = Vector2(24, 24)
		sym.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sym.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sym)
		for v in [0.0, 3.0, 50.0, 100.0]:
			var bar := UiResourceBar.new()
			bar.kind = kind
			bar.value = v
			bar.custom_minimum_size = Vector2(240, UiTokens.BAR_HEIGHT)
			row.add_child(bar)
		box.add_child(row)

	# Mana with the sprint reserve laid over its bottom edge.
	var mana_row := HBoxContainer.new()
	var ml := _dense("Mana + sprint")
	ml.custom_minimum_size.x = 160
	mana_row.add_child(ml)
	for pair: Array in [[80.0, 100.0], [80.0, 35.0], [20.0, 0.0]]:
		var mana := UiResourceBar.new()
		mana.kind = &"mana"
		mana.value = pair[0]
		mana.custom_minimum_size = Vector2(240, UiTokens.BAR_HEIGHT)
		var sprint := UiResourceBar.new()
		sprint.kind = &"sprint"
		sprint.bare = true
		sprint.value = pair[1]
		sprint.custom_minimum_size = Vector2.ZERO
		sprint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mana.add_child(sprint)
		mana_row.add_child(mana)
	box.add_child(mana_row)

	# Width range and the Shimmer Guard switch.
	var row2 := HBoxContainer.new()
	var wl := _dense("Widths / guard")
	wl.custom_minimum_size.x = 160
	row2.add_child(wl)
	for w in [100.0, 420.0]:
		var bar := UiResourceBar.new()
		bar.kind = &"health"
		bar.value = 64
		bar.custom_minimum_size = Vector2(w, UiTokens.BAR_HEIGHT)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row2.add_child(bar)
	_guard_bar = UiResourceBar.new()
	_guard_bar.kind = &"health"
	_guard_bar.value = 30
	_guard_bar.custom_minimum_size = Vector2(240, UiTokens.BAR_HEIGHT)
	_guard_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row2.add_child(_guard_bar)
	var guard := Button.new()
	guard.text = "Shimmer Guard on/off"
	guard.theme_type_variation = &"SecondaryButton"
	guard.custom_minimum_size = UiTokens.BUTTON_MIN
	guard.pressed.connect(func() -> void:
		_guard_on = not _guard_on
		_guard_bar.kind = &"shimmer_guard" if _guard_on else &"health"
		_guard_bar.value = 85 if _guard_on else 30
	)
	row2.add_child(guard)
	box.add_child(row2)
	return box


const BAR_SYMBOLS := {
	&"health": "icon_resource_health",
	&"mana": "icon_resource_mana",
	&"nourishment": "icon_resource_nourishment",
	&"hydration": "icon_resource_hydration",
	&"working_stamina": "icon_resource_working_stamina",
	&"shimmer_guard": "icon_resource_shimmer",
}
const ACTION_ICON_IDS := ["icon_action_quick_attack", "icon_action_full_attack", "icon_action_dash",
	"icon_action_double_dash", "icon_action_half_parry", "icon_action_full_parry",
	"icon_action_support", "icon_action_capture", "icon_action_end_turn", "icon_action_cancel"]


## Combat UI pack 1.1: every hotbar and initiative piece in every state.
func _combat_section() -> Control:
	var box := _section("Combat UI: action slots, pips, End Turn, initiative portraits, badges, log and hit chance")
	# Slot states with the same symbol, then every symbol on a normal slot.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_M)
	for st: StringName in [&"normal", &"hover", &"pressed", &"selected", &"disabled", &"focused"]:
		var slot := UiActionSlot.new()
		slot.icon_id = "icon_action_full_attack"
		slot.cost = 2
		slot.preview_state = st
		slot.tooltip_text = String(st)
		row.add_child(_captioned(slot, String(st)))
	box.add_child(row)
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", UiTokens.SPACE_S)
	for id: String in ACTION_ICON_IDS:
		var slot := UiActionSlot.new()
		slot.icon_id = id
		slot.cost = 1
		slot.toggle_mode = true
		icons.add_child(_captioned(slot, id.trim_prefix("icon_action_").replace("_", " ")))
	box.add_child(icons)
	# Pips and End Turn.
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", UiTokens.SPACE_M)
	for kind in ["action", "offensive"]:
		for st in ["full", "preview", "empty"]:
			row2.add_child(_captioned(_tex_rect("ui_pip_%s_%s" % [kind, st], Vector2(32, 32)), "%s %s" % [kind, st]))
	for st in ["normal", "hover", "pressed", "disabled", "focused"]:
		row2.add_child(_captioned(_tex_rect("ui_button_end_turn_" + st, Vector2(96, 96)), "End Turn " + st))
	row2.add_child(_tex_rect("ui_hotbar_divider_vertical", Vector2(8, 96)))
	box.add_child(row2)
	# Initiative: every placeholder portrait, the missing-art fallback, both frames, the current-turn
	# overlay and each badge.
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", UiTokens.SPACE_M)
	var entries := [
		["portrait_rascal", true, true, -1, "Rascal (current)"],
		["portrait_kobold_runt", false, false, -1, "Runt"],
		["portrait_kobold_miner", false, false, Combatant.State.INCAPACITATED, "Miner (incap.)"],
		["portrait_kobold_hunter", false, false, Combatant.State.DEAD, "Hunter (dead)"],
		["", false, true, -1, "Kharak (fallback)"],
		["portrait_kobold_runt", false, false, Combatant.State.CAPTURED, "Runt (captured)"],
		["portrait_rascal", true, false, Combatant.State.KNOCKED_OUT, "Rascal (KO)"],
	]
	for e: Array in entries:
		var p := UiInitiativePortrait.new()
		p.portrait_id = e[0]
		p.party = e[1]
		p.current = e[2]
		p.badge_state = e[3]
		row3.add_child(_captioned(p, e[4]))
	box.add_child(row3)
	# Log mark, hit chance plate, item icons.
	var row4 := HBoxContainer.new()
	row4.add_theme_constant_override("separation", UiTokens.SPACE_M)
	var log_line := RichTextLabel.new()
	log_line.fit_content = true
	log_line.custom_minimum_size = Vector2(360, 0)
	log_line.add_image(UiTheme.tex("icon_log_d20"), 18, 18)
	log_line.add_text(" Rascal attacks: d20 14 + 3 = 17 vs 12")
	row4.add_child(log_line)
	var plate := _tex_rect("ui_hit_chance_plate", Vector2(64, 32))
	var pct := Label.new()
	pct.text = "55%"
	pct.add_theme_font_size_override("font_size", 14)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pct.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.add_child(pct)
	row4.add_child(plate)
	for id in ["rope", "wooden_support", "sword", "basic_pickaxe", "prospector", "trufula_root", "coal", "tungsten_ore"]:
		var slot := UiItemSlot.new()
		slot.custom_minimum_size = Vector2(64, 64)
		slot.item = _item(StringName(id), id.capitalize())
		slot.qty = 3
		row4.add_child(slot)
	box.add_child(row4)
	return box


## The art families imported in F4 (2026-12-15), each on a dark test panel at display size, so
## alpha, fringe and scale can be checked in the engine. Families: minimap I1 to I3, quest
## tracker J1, R1 info panel, dialogue, crafting A and B, smelting, forge VFX, anvil, quench.
const IMPORTED_FAMILIES := [
	["Minimap I1 to I3", [["ui_minimap_backing", Vector2(132, 132)], ["ui_minimap_vignette", Vector2(132, 132)],
		["ui_minimap_border", Vector2(142, 142)], ["ui_minimap_player", Vector2(16, 16)],
		["ui_minimap_marker_quest", Vector2(16, 16)], ["ui_minimap_marker_quest_turnin", Vector2(16, 16)],
		["ui_minimap_marker_exit", Vector2(16, 16)], ["ui_minimap_marker_captive", Vector2(16, 16)]]],
	["Quest tracker J1, R1 info panel, dialogue", [["ui_quest_tracker_backing", Vector2(240, 160)],
		["ui_hud_info_panel", Vector2(150, 120)], ["ui_hud_info_pointer_left", Vector2(16, 24)],
		["ui_hud_info_pointer_up", Vector2(24, 16)], ["ui_dialogue_panel_base_nineslice", Vector2(251, 187)],
		["ui_dialogue_tail_left", Vector2(46, 38)], ["ui_dialogue_divider_star", Vector2(22, 20)]]],
	["Crafting A01 to A08", [["crafting_a01_backdrop", Vector2(240, 135)], ["crafting_a02_title_banner", Vector2(220, 35)],
		["crafting_a03_divider", Vector2(220, 19)], ["crafting_a04_divider_vertical", Vector2(10, 110)],
		["crafting_a05_wash", Vector2(200, 99)], ["crafting_a06_footer", Vector2(220, 28)],
		["crafting_a07_scroll_track", Vector2(12, 100)], ["crafting_a08_scroll_handle", Vector2(14, 40)]]],
	["Crafting B01 to B11", [["crafting_b01_tab_active", Vector2(175, 21)], ["crafting_b01_tab_inactive", Vector2(175, 21)],
		["crafting_b02_stone_bar", Vector2(200, 23)], ["crafting_b03_selection_highlight", Vector2(200, 32)],
		["crafting_b05a_dropdown_closed", Vector2(160, 35)], ["crafting_b05b_dropdown_open", Vector2(105, 80)],
		["crafting_b06a_search_field", Vector2(200, 40)], ["crafting_b06b_magnifier", Vector2(32, 32)],
		["crafting_b07_primary_button", Vector2(160, 34)], ["crafting_b08_secondary_button", Vector2(160, 31)],
		["crafting_b09_quantity_selector", Vector2(160, 57)], ["crafting_b10_tooltip", Vector2(180, 88)],
		["crafting_b11_disclosure", Vector2(16, 8)]]],
	["Smelting, forge VFX, anvil, quench", [["smelt_workshop_backdrop_candidate", Vector2(240, 135)],
		["smelt_heat_frame", Vector2(25, 100)], ["smelt_draught_face", Vector2(60, 62)],
		["smelt_coal_01", Vector2(48, 39)], ["bellows_frame", Vector2(200, 100)],
		["overarching_flame_tall", Vector2(60, 93)], ["forge_anvil_northlight", Vector2(240, 137)],
		["forge_tongs_open", Vector2(220, 43)], ["quench_liquid_surface", Vector2(220, 20)],
		["quench_ripple_smooth", Vector2(96, 36)]]],
]


func _imported_art_section() -> Control:
	var box := _section("Imported art (F4): minimap, tracker, info panel, dialogue, crafting, forge")
	for fam: Array in IMPORTED_FAMILIES:
		box.add_child(_dense(fam[0]))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", UiTokens.SPACE_M)
		for e: Array in fam[1]:
			var r := _tex_rect(e[0], e[1])
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if r.texture == null:
				push_warning("UiPreview: missing imported art " + e[0])
			row.add_child(r)
		box.add_child(row)
	return box


func _tex_rect(id: String, sz: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = UiTheme.tex(id)
	r.custom_minimum_size = sz
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.tooltip_text = id
	return r


func _captioned(c: Control, caption: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(c)
	var l := _dense(caption)
	l.add_theme_font_size_override("font_size", 13)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v


# --- Helpers -------------------------------------------------------------------------------------

func _section(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.SPACE_M)
	var l := Label.new()
	l.text = title
	l.theme_type_variation = &"SectionLabel"
	box.add_child(l)
	return box


func _dense(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DenseLabel"
	return l


## The game's item if it exists, else a stand-in definition with the same id (so the preview also
## runs outside the game).
func _item(id: StringName, display: String) -> ItemDef:
	var def: ItemDef = null
	var defs := get_node_or_null(^"/root/Defs")
	if defs != null:
		def = defs.item(id)
	if def == null:
		def = ItemDef.new()
		def.id = id
		def.display_name = display
		def.placeholder_color = UiTokens.MIST
	return def


## Draws one button family's art for one state with a label, at a fixed size.
class StateSwatch:
	extends Control
	var _type: String
	var _state: String
	var _text: String

	func _init(type: String, state: String, box: Vector2, text: String) -> void:
		_type = type
		_state = state
		_text = text
		custom_minimum_size = box
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme_type_variation = type if type != "Button" else ""

	func _draw() -> void:
		var key: String = {"selected": "hover_pressed"}.get(_state, _state)
		var r := Rect2(Vector2.ZERO, size)
		if _state == "focused":
			# Focus is a ring over whichever state shows; here over the normal state.
			draw_style_box(get_theme_stylebox("normal", _type), r)
			draw_style_box(get_theme_stylebox("focus", _type), r)
		elif _state == "selected" and _type in ["Button", "SecondaryButton"]:
			# Momentary buttons show "selected" through their toggle variants (ToggleButton,
			# SecondaryToggleButton); draw that variant's selected style.
			var toggle := "ToggleButton" if _type == "Button" else "SecondaryToggleButton"
			draw_style_box(get_theme_stylebox("hover_pressed", toggle), r)
		else:
			draw_style_box(get_theme_stylebox(key, _type), r)
		if _text.is_empty():
			return
		var font := get_theme_font("font", "Button") if theme_type_variation == &"" else get_theme_font("font")
		var fs := get_theme_font_size("font_size", "Button") if theme_type_variation == &"" else get_theme_font_size("font_size")
		var color_key: String = {"normal": "font_color", "hover": "font_hover_color", "pressed": "font_pressed_color",
				"selected": "font_hover_pressed_color", "disabled": "font_disabled_color", "focused": "font_focus_color"}[_state]
		var col := get_theme_color(color_key, "Button") if theme_type_variation == &"" else get_theme_color(color_key)
		var w := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 + fs * 0.35), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
