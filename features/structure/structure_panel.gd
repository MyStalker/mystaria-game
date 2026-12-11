extends PanelContainer
## HUD widget: supports carried, the right-mouse controls, short hints, and a red "Cave-in!" line
## with the seconds left while Rascal is under (or right next to) a roof that is about to fall.
## Polls StructureFeature each frame; the integration pass may restyle it.

var feature: Node

var _supports: Label
var _danger: Label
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
	_supports = Label.new()
	box.add_child(_supports)
	_danger = Label.new()
	_danger.add_theme_color_override("font_color", Color(1, 0.35, 0.3))
	_danger.visible = false
	box.add_child(_danger)
	_hint = Label.new()
	_hint.add_theme_color_override("font_color", Color(1, 0.75, 0.55))
	_hint.visible = false
	box.add_child(_hint)
	for l: Label in [_supports, _danger, _hint]:
		l.add_theme_font_size_override("font_size", 13)


func show_hint(text: String, seconds: float = 2.0) -> void:
	_hint.text = text
	_hint.visible = true
	_hint_t = seconds


func hint_text() -> String:
	return _hint.text if _hint.visible else ""


func danger_text() -> String:
	return _danger.text if _danger.visible else ""


func _process(delta: float) -> void:
	if feature == null:
		return
	_supports.text = "Supports: %d   (hold RMB: place / take down)" % feature.supports_carried()
	var t: float = feature.danger_seconds()
	_danger.visible = t >= 0.0
	if _danger.visible:
		_danger.text = "Cave-in! Get clear or brace it: %.1f s" % t
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			_hint.visible = false
