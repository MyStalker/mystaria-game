class_name VolumePanel
extends VBoxContainer
## Compact volume control: a "Sound" toggle button that expands into Master / Effects / Ambience
## sliders. Audio adds one to each world's HUD; the integration pass may move it into a settings
## or debug panel instead (set Audio.add_volume_panel_to_hud = false and instance it there).

const LABELS := {&"Master": "Master", &"SFX": "Effects", &"Ambience": "Ambience"}

## Bus name -> HSlider (0-100), exposed for tests.
var sliders: Dictionary[StringName, HSlider] = {}
var _toggle: Button
var _body: GridContainer
var _percent: Dictionary[StringName, Label] = {}


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toggle = Button.new()
	_toggle.toggle_mode = true
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_toggle.text = "Sound ▸"
	_toggle.toggled.connect(set_expanded)
	add_child(_toggle)

	_body = GridContainer.new()
	_body.columns = 3
	_body.visible = false
	add_child(_body)
	for bus: StringName in Audio.VOLUME_BUSES:
		var label := Label.new()
		label.text = LABELS.get(bus, String(bus))
		_body.add_child(label)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.custom_minimum_size = Vector2(140, 0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		slider.value = roundf(Audio.get_volume(bus) * 100.0)
		slider.value_changed.connect(func(v: float) -> void: Audio.set_volume(bus, v / 100.0))
		_body.add_child(slider)
		sliders[bus] = slider
		var pct := Label.new()
		pct.custom_minimum_size = Vector2(44, 0)
		pct.text = "%d%%" % slider.value
		_body.add_child(pct)
		_percent[bus] = pct
	Audio.volume_changed.connect(_on_volume_changed)


func set_expanded(expanded: bool) -> void:
	_body.visible = expanded
	_toggle.set_pressed_no_signal(expanded)
	_toggle.text = "Sound ▾" if expanded else "Sound ▸"


func _on_volume_changed(bus: StringName, linear: float) -> void:
	if sliders.has(bus):
		sliders[bus].set_value_no_signal(roundf(linear * 100.0))
		_percent[bus].text = "%d%%" % sliders[bus].value
