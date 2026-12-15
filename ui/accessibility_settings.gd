class_name AccessibilitySettings
## Game-wide accessibility settings, saved to user://accessibility.cfg:
## - "Reduced effects" (pause menu), read by the illustrated interiors' cursor glow (static thin
##   outline, near-instant fades). Readers poll reduced_effects() when they draw.
## - UI scale, 75 to 150 % (F2): how big the HUD and menus are drawn. UiScaleRoot applies it to the
##   HUD's native root and the pause menu; it polls ui_scale(), so a change shows at once.
## - Text scale, 100 to 150 % (F2), independent of the UI scale: every font size in the shared
##   UiTheme (UiTheme.set_text_scale), applied live.
## Defaults are 100 % (the scale range is a candidate in the technical UI specification).
## This class pushes the text scale into UiTheme (one way). The pause menu autoload reads these
## settings at startup, which loads the saved text scale.

const PATH := "user://accessibility.cfg"
const UI_SCALE_MIN := 0.75
const UI_SCALE_MAX := 1.5
const TEXT_SCALE_MIN := 1.0
const TEXT_SCALE_MAX := 1.5
## Slider step for both scales.
const SCALE_STEP := 0.05

## Tests switch this off so they never touch the player's settings file.
static var persist: bool = true
## Where the settings are saved (tests point it at a scratch file to check persistence).
static var path := PATH
static var _reduced := false
static var _ui_scale := 1.0
static var _text_scale := 1.0
static var _loaded := false


static func reduced_effects() -> bool:
	_load()
	return _reduced


static func set_reduced_effects(on: bool) -> void:
	_load()
	_reduced = on
	_save("reduced_effects", on)


## The UI scale (0.75 to 1.5).
static func ui_scale() -> float:
	_load()
	return _ui_scale


static func set_ui_scale(s: float) -> void:
	_load()
	_ui_scale = clampf(snappedf(s, 0.01), UI_SCALE_MIN, UI_SCALE_MAX)
	_save("ui_scale", _ui_scale)


## The text scale (1.0 to 1.5).
static func text_scale() -> float:
	_load()
	return _text_scale


static func set_text_scale(s: float) -> void:
	_load()
	_text_scale = clampf(snappedf(s, 0.01), TEXT_SCALE_MIN, TEXT_SCALE_MAX)
	UiTheme.set_text_scale(_text_scale)
	_save("text_scale", _text_scale)


## Forgets what was loaded, so the next read loads the file again (tests).
static func forget_loaded() -> void:
	_loaded = false
	_reduced = false
	_ui_scale = 1.0
	_text_scale = 1.0


## Back to defaults without touching the file (tests).
static func reset() -> void:
	_reduced = false
	_ui_scale = 1.0
	_text_scale = 1.0
	UiTheme.set_text_scale(1.0)
	_loaded = true


static func _save(key: String, value: Variant) -> void:
	if not persist:
		return
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("display", key, value)
	file.save(path)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if persist and file.load(path) == OK:
		_reduced = bool(file.get_value("display", "reduced_effects", false))
		_ui_scale = clampf(float(file.get_value("display", "ui_scale", 1.0)), UI_SCALE_MIN, UI_SCALE_MAX)
		_text_scale = clampf(float(file.get_value("display", "text_scale", 1.0)), TEXT_SCALE_MIN, TEXT_SCALE_MAX)
		UiTheme.set_text_scale(_text_scale)
