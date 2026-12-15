class_name HudToolBar
extends HBoxContainer
## Bottom-centre tool bar: one slot per carried tool with its number key and name. The selected
## tool is outlined in gold and drawn brighter. Tools that wear out (pickaxes) show a durability
## bar with numbers, turning amber then red, and "WORN OUT" at zero. Polls the ToolBelt each
## frame; purely presentation.

const SELECTED_BORDER := Color(1.0, 0.86, 0.45)
const IDLE_BORDER := Color(0.3, 0.28, 0.32)
const GOOD := Color(0.55, 0.85, 0.55)
const LOW := Color(1.0, 0.78, 0.35)
const BAD := Color(0.95, 0.35, 0.3)

var tools: ToolBelt

## One Dictionary per slot: panel, style, name, bar, fill, value (bar/value null when unused).
var _slots: Array = []
var _built_for: Array = []


func _init() -> void:
	name = "ToolBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)


## Text of slot `index` as shown ("1  Basic pickaxe  200/200"), for tests.
func slot_text(index: int) -> String:
	if index < 0 or index >= _slots.size():
		return ""
	var s: Dictionary = _slots[index]
	return "%s  %s" % [s.name.text, s.value.text if s.value != null else ""]


func selected_slot() -> int:
	for i in _slots.size():
		if _slots[i].selected:
			return i
	return -1


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if tools == null:
		return
	if _built_for != tools.tools:
		_rebuild()
	for i in _slots.size():
		var s: Dictionary = _slots[i]
		var tool: ToolInstance = tools.tools[i]
		var selected := i == tools.selected_index
		s.selected = selected
		s.style.border_color = SELECTED_BORDER if selected else IDLE_BORDER
		s.style.bg_color = Color(0.16, 0.14, 0.12, 0.92) if selected else Color(0.08, 0.07, 0.1, 0.7)
		s.panel.modulate = Color.WHITE if selected else Color(1, 1, 1, 0.75)
		if s.bar == null:
			continue
		var max_d := maxi(1, tool.def.max_durability)
		var ratio := float(tool.durability) / max_d
		s.bar.max_value = max_d
		s.bar.value = tool.durability
		s.fill.bg_color = BAD if ratio <= 0.15 else (LOW if ratio <= 0.4 else GOOD)
		s.value.text = "%d/%d" % [tool.durability, tool.def.max_durability] if tool.is_usable() else "WORN OUT"
		s.value.add_theme_color_override("font_color", Color.WHITE if tool.is_usable() else BAD)


func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_slots.clear()
	_built_for = tools.tools.duplicate()
	for i in tools.tools.size():
		var tool: ToolInstance = tools.tools[i]
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := Hud.panel_style(Hud.PANEL_COLOR, 6)
		style.set_border_width_all(2)
		panel.add_theme_stylebox_override("panel", style)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 3)
		panel.add_child(col)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		col.add_child(row)
		row.add_child(Hud.make_label(str(i + 1), 13, SELECTED_BORDER))
		var swatch := ColorRect.new()
		swatch.color = tool.def.placeholder_color
		swatch.custom_minimum_size = Vector2(12, 12)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(swatch)
		var label := Hud.make_label(tool.def.display_name, 14)
		row.add_child(label)
		var slot := { "panel": panel, "style": style, "name": label, "bar": null, "fill": null,
				"value": null, "selected": false }
		if tool.def.tool_type == ToolDef.ToolType.PICKAXE:
			var value := Hud.make_label("", 13)
			row.add_child(value)
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(150, 7)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fill := StyleBoxFlat.new()
			fill.bg_color = GOOD
			var back := StyleBoxFlat.new()
			back.bg_color = Color(0, 0, 0, 0.6)
			bar.add_theme_stylebox_override("fill", fill)
			bar.add_theme_stylebox_override("background", back)
			col.add_child(bar)
			slot.bar = bar
			slot.fill = fill
			slot.value = value
		add_child(panel)
		_slots.append(slot)
