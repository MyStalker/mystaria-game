class_name SurvivalHud
extends PanelContainer
## Prototype survival bars: health, mana (with the sprint reserve as a thin translucent bar laid
## over it), food and water. Plus a status line (mana reserve in use, too exhausted to work, the
## message after sleeping) and, while F6 is on, buttons that refill or empty each stat. Sits at the
## top left of the HUD; the sleep prompt is with the other "E:" prompts above the tool bar.

const BAR_WIDTH := 300.0
const STATS := [
	# stat, label, colour, bar height
	[&"health", "Health", Color("c0443c"), 24.0],
	[&"mana", "Mana", Color("4a78d8"), 24.0],
	[&"food", "Food", Color("d39a3f"), 24.0],
	[&"water", "Water", Color("3fb0c9"), 24.0],
]
## Small resource symbol per stat (assets/ui/icons/resources). The ordinary HUD shows the symbol
## and the live number; the resource name lives in the tooltip / accessible name.
const SYMBOLS := {
	&"health": "icon_resource_health",
	&"mana": "icon_resource_mana",
	&"food": "icon_resource_nourishment",
	&"water": "icon_resource_hydration",
}
const SHIMMER_SYMBOL := "icon_resource_shimmer"
const SYMBOL_SIZE := Vector2(24, 24)
## Which painted fill each stat uses (assets/ui/bars).
const BAR_KINDS := {
	&"health": &"health",
	&"mana": &"mana",
	&"food": &"nourishment",
	&"water": &"hydration",
}

var feature: SurvivalFeature
var _bars := {}
var _rows := {}
## Tactical combat layout: bigger health and mana, food/water/sprint hidden (TACTICAL_COMBAT_DESIGN).
var combat_layout := false
const COMBAT_BAR_WIDTH := 400.0
const COMBAT_BAR_HEIGHT := 24.0
const SHIMMER_COLOR := Color("b48cff")
var _health_fill: StyleBoxFlat
var _health_label: Label
var _health_symbol: TextureRect
var _values := {}
var _status: Label
var _debug_row: HFlowContainer
## Sprint reserve, drawn over the bottom of the mana bar.
var sprint_bar: ProgressBar


func _init() -> void:
	name = "SurvivalHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# UI pilot: a HUD window (watercolor wash + gold border) at the 1920x1080 layout.
	theme_type_variation = &"HudFrame"

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)

	for s in STATS:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := _label(s[1], 0.0)
		label.visible = false  # kept for the accessible name; the symbol is what shows
		row.add_child(label)
		var symbol := TextureRect.new()
		symbol.name = "Symbol"
		symbol.texture = UiTheme.tex(SYMBOLS[s[0]])
		symbol.custom_minimum_size = SYMBOL_SIZE
		symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		symbol.tooltip_text = s[1]
		symbol.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(symbol)
		# UI pilot: painted track / fill / frame bars (UiResourceBar is a ProgressBar).
		var bar := UiResourceBar.new()
		bar.kind = BAR_KINDS[s[0]]
		bar.custom_minimum_size = Vector2(BAR_WIDTH, s[3])
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_PASS
		bar.tooltip_text = s[1]
		var fill := StyleBoxFlat.new()
		fill.bg_color = s[2]
		row.add_child(bar)
		var value := _label("", 110.0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(value)
		col.add_child(row)
		_rows[s[0]] = row
		if s[0] == &"health":
			_health_fill = fill
			_health_label = label
			_health_symbol = symbol
		_bars[s[0]] = bar
		_values[s[0]] = value
		if s[0] == &"mana":
			sprint_bar = _make_sprint_overlay()
			bar.add_child(sprint_bar)

	_status = _label("", 0.0)
	_status.add_theme_color_override("font_color", Color("ffd27a"))
	col.add_child(_status)

	_debug_row = HFlowContainer.new()
	_debug_row.add_theme_constant_override("h_separation", 3)
	_debug_row.custom_minimum_size.x = BAR_WIDTH + 150.0
	for pair in [["HP", &"health"], ["MP", &"mana"], ["Sprint", &"sprint"], ["Food", &"food"],
			["Water", &"water"], ["All (F7)", &"all"]]:
		var b := Button.new()
		b.text = "+" + pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		b.theme_type_variation = &"SecondaryButton"
		b.pressed.connect(_on_restore.bind(pair[1]))
		_debug_row.add_child(b)
	for pair in [["Food", &"food"], ["Water", &"water"], ["MP", &"mana"], ["Sprint", &"sprint"]]:
		var b := Button.new()
		b.text = "0 " + pair[0]
		b.tooltip_text = "Debug: empty %s" % pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		b.theme_type_variation = &"SecondaryButton"
		b.pressed.connect(_on_empty.bind(pair[1]))
		_debug_row.add_child(b)
	col.add_child(_debug_row)


## Switches between the exploration and tactical combat layouts.
func set_combat_layout(on: bool) -> void:
	combat_layout = on
	for s in STATS:
		var bar: ProgressBar = _bars[s[0]]
		var big: bool = on and s[0] in [&"health", &"mana"]
		bar.custom_minimum_size = Vector2(COMBAT_BAR_WIDTH if big else BAR_WIDTH, COMBAT_BAR_HEIGHT if big else s[3])
		_rows[s[0]].visible = not on or s[0] in [&"health", &"mana"]
	sprint_bar.visible = not on


func _make_sprint_overlay() -> ProgressBar:
	# The translucent sprint reserve overlay over the mana bar (never a separate bar): same canvas
	# as the mana bar, clipped at the reserve.
	var b := UiResourceBar.new()
	b.name = "SprintReserve"
	b.kind = &"sprint"
	b.bare = true
	b.custom_minimum_size = Vector2.ZERO
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.tooltip_text = "Sprint reserve"
	return b


func _draw() -> void:
	draw_style_box(UiTheme.main_border(), Rect2(Vector2.ZERO, size))


func _label(text: String, min_width: float) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = min_width
	l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE + 2)
	l.add_theme_color_override("font_color", UiTokens.TEXT)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _process(_delta: float) -> void:
	if feature == null or feature.stats == null:
		return
	var st := feature.stats
	for s in STATS:
		var bar: ProgressBar = _bars[s[0]]
		bar.max_value = st.get_max(s[0])
		bar.value = st.get_value(s[0])
		_values[s[0]].text = "%d/%d" % [ceili(st.get_value(s[0])), roundi(st.get_max(s[0]))]
	# Shimmer: once the reserve is active the health bar shows Shimmer HP (purple).
	var shimmer_active := st.shimmer_state == 2
	_health_fill.bg_color = SHIMMER_COLOR if shimmer_active else STATS[0][2]
	(_bars[&"health"] as UiResourceBar).kind = &"shimmer" if shimmer_active else &"health"
	_health_label.text = "Shimmer" if shimmer_active else "Health"
	_health_symbol.texture = UiTheme.tex(SHIMMER_SYMBOL if shimmer_active else SYMBOLS[&"health"])
	_health_symbol.tooltip_text = "Shimmer Guard" if shimmer_active else "Health"
	_bars[&"health"].tooltip_text = _health_symbol.tooltip_text
	if shimmer_active:
		_bars[&"health"].max_value = st.max_shimmer()
		_bars[&"health"].value = st.shimmer
		_values[&"health"].text = "%d/%d" % [ceili(st.shimmer), roundi(st.max_shimmer())]
	elif combat_layout:
		_values[&"health"].text += " +%d" % ceili(st.shimmer) if st.shimmer_state == 1 else " (broken)"
	sprint_bar.max_value = st.max_sprint_reserve()
	sprint_bar.value = st.sprint_reserve

	var lines := PackedStringArray()
	if not st.can_work(1.0):
		lines.append("Too exhausted to work")
	elif st.is_using_mana_reserve():
		lines.append("Out of %s: work draws on mana" % ("food and water" if st.food <= 0.0 and st.water <= 0.0 else ("food" if st.food <= 0.0 else "water")))
	if feature.rest_message_time > 0.0:
		lines.append(feature.rest_message)
	_status.text = "\n".join(lines)
	_status.visible = not lines.is_empty()
	_debug_row.visible = DebugFlags.is_on(&"danger_range")


func _on_restore(stat: StringName) -> void:
	feature.stats.debug_restore(stat)


func _on_empty(stat: StringName) -> void:
	feature.stats.debug_set(stat, 0.0)
