class_name AccessibilitySettings
## Game-wide accessibility switches. So far: "Reduced effects" (pause menu), read by the
## illustrated interiors' cursor glow (static thin outline, near-instant fades). Saved to
## user://accessibility.cfg. Readers poll reduced_effects() when they draw.

const PATH := "user://accessibility.cfg"

## Tests switch this off so they never touch the player's settings file.
static var persist: bool = true
static var _reduced := false
static var _loaded := false


static func reduced_effects() -> bool:
	_load()
	return _reduced


static func set_reduced_effects(on: bool) -> void:
	_load()
	_reduced = on
	if persist:
		var file := ConfigFile.new()
		file.load(PATH)
		file.set_value("display", "reduced_effects", on)
		file.save(PATH)


## Back to defaults without touching the file (tests).
static func reset() -> void:
	_reduced = false
	_loaded = true


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if persist and file.load(PATH) == OK:
		_reduced = bool(file.get_value("display", "reduced_effects", false))
