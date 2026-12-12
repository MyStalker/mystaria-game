class_name VolumePanel
extends GridContainer
## The sound settings: Master / Effects / Ambience sliders (0-100 %) in the new UI style (the
## themed HSlider: dark track, gold-edged fill, gold grabber). Lives in the pause menu (PauseMenu).
## Each slider drives its bus through Audio.set_volume, which saves the setting.

const LABELS := {&"Master": "Master", &"SFX": "Effects", &"Ambience": "Ambience"}
const SLIDER_WIDTH := 300.0

## Bus name -> HSlider (0-100), exposed for tests.
var sliders: Dictionary[StringName, HSlider] = {}
var _percent: Dictionary[StringName, Label] = {}


func _ready() -> void:
	name = "VolumePanel"
	columns = 3
	add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	add_theme_constant_override("v_separation", UiTokens.SPACE_M)
	for bus: StringName in Audio.VOLUME_BUSES:
		var label := Label.new()
		label.text = LABELS.get(bus, String(bus))
		label.custom_minimum_size = Vector2(110, 0)
		add_child(label)
		var slider := HSlider.new()
		slider.name = "%sSlider" % LABELS.get(bus, String(bus))
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 32)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		slider.value = roundf(Audio.get_volume(bus) * 100.0)
		slider.value_changed.connect(func(v: float) -> void: Audio.set_volume(bus, v / 100.0))
		add_child(slider)
		sliders[bus] = slider
		var pct := Label.new()
		pct.custom_minimum_size = Vector2(56, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_BOLD))
		pct.text = "%d%%" % slider.value
		add_child(pct)
		_percent[bus] = pct
	Audio.volume_changed.connect(_on_volume_changed)


func _exit_tree() -> void:
	if Audio.volume_changed.is_connected(_on_volume_changed):
		Audio.volume_changed.disconnect(_on_volume_changed)


func _on_volume_changed(bus: StringName, linear: float) -> void:
	if sliders.has(bus):
		sliders[bus].set_value_no_signal(roundf(linear * 100.0))
		_percent[bus].text = "%d%%" % sliders[bus].value
