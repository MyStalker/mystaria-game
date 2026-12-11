extends PanelContainer
## HUD line for Rascal's implement reservoir (units of the default untuned implement) and short
## environment hints. Stays visible in tactical combat (water matters there). Polls the feature.

var feature: Node

var _water: Label
var _hint: Label
var _hint_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.75)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	_water = Label.new()
	_water.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	box.add_child(_water)
	_hint = Label.new()
	_hint.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.visible = false
	box.add_child(_hint)
	for l: Label in [_water, _hint]:
		l.add_theme_font_size_override("font_size", 13)


func show_hint(text: String, seconds: float = 2.0) -> void:
	_hint.text = text
	_hint.visible = true
	_hint_t = seconds


func water_text() -> String:
	return _water.text


func _process(delta: float) -> void:
	if feature == null or feature.reservoir == null:
		return
	var r: WaterReservoir = feature.reservoir
	_water.text = "Reservoir water %d/%d (%.1f kg)" % [r.units, r.capacity, r.total_weight()]
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			_hint.visible = false
