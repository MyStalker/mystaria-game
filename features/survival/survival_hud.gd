class_name SurvivalHud
extends PanelContainer
## Survival bars: health, mana (with the sprint reserve as a thin translucent bar laid over it),
## food and water, with the live number centred on each bar in bold. Plus a status line (mana
## reserve in use, too exhausted to work, the message after sleeping) and, while F6 is on, buttons
## that refill or empty each stat. Sits at the bottom left of the HUD, the same place in and out of
## combat; the sleep prompt is with the other "E:" prompts above the hotbar.
##
## Combat never makes anything pop: when it starts, the food and water rows fade out and fold away
## over COMBAT_FADE_SECONDS while health and mana slide down into their place (the window is
## anchored at the bottom); when it ends they fade back in.

const BAR_WIDTH := 260.0
const BAR_HEIGHT := 26.0
## Seconds for food and water to fade out (or back in) when combat starts (or ends).
const COMBAT_FADE_SECONDS := 1.5
const STATS := [
	# stat, label, colour (functional colour tokens; the painted fills carry the same hues)
	[&"health", "Health", UiTokens.HEALTH],
	[&"mana", "Mana", UiTokens.MANA],
	[&"food", "Food", UiTokens.NOURISHMENT],
	[&"water", "Water", UiTokens.HYDRATION],
]
## The rows that fold away in combat.
const OUT_OF_COMBAT_ONLY: Array[StringName] = [&"food", &"water"]
## Small resource symbol per stat (assets/ui/icons/resources). The resource name lives in the
## tooltip / accessible name.
const SYMBOLS := {
	&"health": "icon_resource_health",
	&"mana": "icon_resource_mana",
	&"food": "icon_resource_nourishment",
	&"water": "icon_resource_hydration",
}
const SHIMMER_SYMBOL := "icon_resource_shimmer"
const SYMBOL_SIZE := Vector2(24, 24)
const ROW_SEPARATION := 6.0
## Which painted fill each stat uses (assets/ui/bars).
const BAR_KINDS := {
	&"health": &"health",
	&"mana": &"mana",
	&"food": &"nourishment",
	&"water": &"hydration",
}
const SHIMMER_COLOR := UiTokens.SHIMMER

var feature: SurvivalFeature
var _bars := {}
## stat -> the row's fold wrapper (a clipping Control whose height and opacity animate).
var _rows := {}
## Tactical combat layout: food and water folded away (TACTICAL_COMBAT_DESIGN). Set at once;
## the look follows over COMBAT_FADE_SECONDS.
var combat_layout := false
## 0 = exploration layout, 1 = combat layout; eases toward combat_layout each frame.
var combat_blend := 0.0
var _health_fill: StyleBoxFlat
var _health_label: Label
var _health_symbol: TextureRect
var _status: Label
var _debug_row: HFlowContainer
## Sprint reserve, drawn over the bottom of the mana bar.
var sprint_bar: ProgressBar
## Status buildup (frost...) as translucent bars over the health bar, icons at its right end.
var status_overlay: UiStatusOverlay


func _init() -> void:
	name = "SurvivalHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A HUD window (watercolor wash + gold border) at the 1920x1080 layout.
	theme_type_variation = &"HudFrame"
	size_flags_vertical = Control.SIZE_SHRINK_END

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)

	_status = _label("")
	_status.add_theme_color_override("font_color", Color("ffd27a"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = BAR_WIDTH + SYMBOL_SIZE.x
	_status.visible = false
	col.add_child(_status)

	for i in STATS.size():
		var s: Array = STATS[i]
		# Each row sits in a clipping wrapper so it can fold to zero height without squashing.
		var fold := Control.new()
		fold.name = "%sRow" % s[1]
		fold.clip_contents = true
		fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fold.custom_minimum_size = Vector2(0, _row_height(i))
		col.add_child(fold)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		row.position = Vector2(0, _row_height(i) - BAR_HEIGHT)
		fold.add_child(row)
		var label := _label(s[1])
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
		# Painted track / fill / frame bars (UiResourceBar is a ProgressBar) with the number on top.
		var bar := UiResourceBar.new()
		bar.kind = BAR_KINDS[s[0]]
		bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_PASS
		bar.tooltip_text = s[1]
		bar.value_font_size = 17
		var fill := StyleBoxFlat.new()
		fill.bg_color = s[2]
		row.add_child(bar)
		fold.custom_minimum_size.x = SYMBOL_SIZE.x + 10 + BAR_WIDTH
		_rows[s[0]] = fold
		if s[0] == &"health":
			_health_fill = fill
			_health_label = label
			_health_symbol = symbol
		_bars[s[0]] = bar
		if s[0] == &"mana":
			sprint_bar = _make_sprint_overlay()
			bar.add_child(sprint_bar)
		if s[0] == &"health":
			status_overlay = UiStatusOverlay.new()
			bar.add_child(status_overlay)

	_debug_row = HFlowContainer.new()
	_debug_row.add_theme_constant_override("h_separation", 3)
	_debug_row.custom_minimum_size.x = BAR_WIDTH + SYMBOL_SIZE.x
	for pair in [["HP", &"health"], ["MP", &"mana"], ["Sprint", &"sprint"], ["Food", &"food"],
			["Water", &"water"], ["All (F7)", &"all"]]:
		var b := Button.new()
		b.text = "+" + pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.theme_type_variation = &"SecondaryButton"
		b.pressed.connect(_on_restore.bind(pair[1]))
		_debug_row.add_child(b)
	for pair in [["Food", &"food"], ["Water", &"water"], ["MP", &"mana"], ["Sprint", &"sprint"]]:
		var b := Button.new()
		b.text = "0 " + pair[0]
		b.tooltip_text = "Debug: empty %s" % pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.theme_type_variation = &"SecondaryButton"
		b.pressed.connect(_on_empty.bind(pair[1]))
		_debug_row.add_child(b)
	col.add_child(_debug_row)
	col.move_child(_debug_row, 0)


## Height of row `i` in the exploration layout: the bar plus the gap above it.
func _row_height(i: int) -> float:
	return BAR_HEIGHT + (ROW_SEPARATION if i > 0 else 0.0)


## Switches between the exploration and tactical combat layouts. The change animates over
## COMBAT_FADE_SECONDS; `instant` snaps (map loads).
func set_combat_layout(on: bool, instant: bool = false) -> void:
	combat_layout = on
	if instant:
		combat_blend = 1.0 if on else 0.0
	_apply_blend()


## Opacity of a stat's row right now (1 shown, 0 folded away). For tests.
func row_opacity(stat: StringName) -> float:
	return (_rows[stat] as Control).modulate.a


func _apply_blend() -> void:
	# Smoothstep: the fold starts and ends gently.
	var t := combat_blend * combat_blend * (3.0 - 2.0 * combat_blend)
	for i in STATS.size():
		var stat: StringName = STATS[i][0]
		if not stat in OUT_OF_COMBAT_ONLY:
			continue
		var fold: Control = _rows[stat]
		# Fade a little ahead of the fold so the bar is mostly gone before the rows slide.
		fold.modulate.a = clampf(1.0 - t * 1.25, 0.0, 1.0)
		fold.custom_minimum_size.y = _row_height(i) * (1.0 - t)
		fold.visible = t < 0.999
	sprint_bar.modulate.a = 1.0 - t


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


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE + 2)
	l.add_theme_color_override("font_color", UiTokens.TEXT)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _process(delta: float) -> void:
	var target := 1.0 if combat_layout else 0.0
	if combat_blend != target:
		combat_blend = move_toward(combat_blend, target, delta / COMBAT_FADE_SECONDS)
		_apply_blend()
	if feature == null or feature.stats == null:
		return
	var st := feature.stats
	if status_overlay.statuses != st.statuses:
		status_overlay.statuses = st.statuses
	for s in STATS:
		var bar: ProgressBar = _bars[s[0]]
		bar.max_value = st.get_max(s[0])
		bar.value = st.get_value(s[0])
		(bar as UiResourceBar).value_text = "%d/%d" % [ceili(st.get_value(s[0])), roundi(st.get_max(s[0]))]
	# Shimmer: once the reserve is active the health bar shows Shimmer HP (purple).
	var shimmer_active := st.shimmer_state == 2
	_health_fill.bg_color = SHIMMER_COLOR if shimmer_active else STATS[0][2]
	(_bars[&"health"] as UiResourceBar).kind = &"shimmer" if shimmer_active else &"health"
	_health_label.text = "Shimmer" if shimmer_active else "Health"
	_health_symbol.texture = UiTheme.tex(SHIMMER_SYMBOL if shimmer_active else SYMBOLS[&"health"])
	_health_symbol.tooltip_text = "Shimmer Guard" if shimmer_active else "Health"
	# Keep the live number clear of the status icons at the bar's right end.
	var value_label := _bars[&"health"].get_node_or_null(^"ValueText") as Label
	if value_label != null:
		value_label.offset_right = -UiStatusOverlay.icons_width(st.statuses.entries(), BAR_HEIGHT)
	# Text equivalent of the status overlay (never colour alone): each status, severity, buildup.
	var status_text := UiStatusOverlay.describe(st.statuses.entries()) if not st.statuses.is_empty() else ""
	_bars[&"health"].tooltip_text = _health_symbol.tooltip_text + ("\n" + status_text if status_text != "" else "")
	if shimmer_active:
		_bars[&"health"].max_value = st.max_shimmer()
		_bars[&"health"].value = st.shimmer
		(_bars[&"health"] as UiResourceBar).value_text = "%d/%d" % [ceili(st.shimmer), roundi(st.max_shimmer())]
	elif combat_layout:
		# In combat the Shimmer Guard waiting behind health is shown on the same bar.
		var hb := _bars[&"health"] as UiResourceBar
		hb.value_text += "  +%d" % ceili(st.shimmer) if st.shimmer_state == 1 else "  (broken)"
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
