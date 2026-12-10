extends PanelContainer
## HUD widget: selected pickaxe durability, mining XP and short status hints ("Pickaxe worn
## out", "Too tired to mine"). Polls the tool each frame; the integration pass may restyle it.

var tools: ToolBelt
var excavation: Excavation

var _name: Label
var _bar: ProgressBar
var _value: Label
var _hint: Label
var _hint_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.09, 0.75)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	_name = Label.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_name)
	_value = Label.new()
	row.add_child(_value)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 6)
	box.add_child(_bar)
	_hint = Label.new()
	_hint.add_theme_color_override("font_color", Color(1, 0.75, 0.55))
	_hint.visible = false
	box.add_child(_hint)
	for l: Label in [_name, _value, _hint]:
		l.add_theme_font_size_override("font_size", 13)


## Shows a hint for a few seconds (repeats just refresh the timer).
func show_hint(text: String, seconds: float = 2.0) -> void:
	_hint.text = text
	_hint.visible = true
	_hint_t = seconds


func hint_text() -> String:
	return _hint.text if _hint.visible else ""


func _process(delta: float) -> void:
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			_hint.visible = false
	var pick: ToolInstance = tools.selected_of_type(ToolDef.ToolType.PICKAXE) if tools else null
	if pick == null:
		for t in (tools.tools if tools else []):
			if t.def.tool_type == ToolDef.ToolType.PICKAXE:
				pick = t
				break
	visible = pick != null
	if pick == null:
		return
	_name.text = pick.def.display_name + ("  (XP %d)" % excavation.xp_total if excavation and excavation.xp_total > 0 else "")
	_value.text = "%d/%d" % [pick.durability, pick.def.max_durability]
	_bar.max_value = pick.def.max_durability
	_bar.value = pick.durability
	var ratio := float(pick.durability) / maxf(1.0, pick.def.max_durability)
	_bar.modulate = Color(0.95, 0.35, 0.3) if ratio <= 0.15 else (Color(1, 0.8, 0.35) if ratio <= 0.4 else Color(0.6, 0.9, 0.6))
	if not pick.is_usable() and not _hint.visible:
		show_hint("Pickaxe worn out (F8 debug repair)", 0.5)
