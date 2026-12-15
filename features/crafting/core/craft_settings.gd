class_name CraftSettings
## Player settings for crafting. Only one so far: the "Minigame speed" accessibility slider
## (crafting Guide, and Settings > Accessibility in the pause menu).
## Saved to user://crafting_settings.cfg. It carries no penalty and records do not note it.

const PATH := "user://crafting_settings.cfg"

## Tests switch this off so they never touch the player's settings file.
static var persist: bool = true
## Where the setting is saved (tests point it at a scratch file to check persistence).
static var path := PATH
static var _speed: float = -1.0
static var _loaded := false


## The chosen minigame speed (1.0 = normal), snapped to one of the offered choices.
static func minigame_speed(config: CraftSpeedConfig) -> float:
	if not _loaded:
		_loaded = true
		var file := ConfigFile.new()
		if persist and file.load(path) == OK:
			_speed = file.get_value("accessibility", "minigame_speed", -1.0)
	var wanted := _speed if _speed > 0.0 else config.default_speed
	var best := config.default_speed
	for option in config.speed_options:
		if absf(option - wanted) < absf(best - wanted):
			best = option
	return best


static func set_minigame_speed(value: float) -> void:
	_speed = value
	_loaded = true
	if persist:
		var file := ConfigFile.new()
		file.load(path)
		file.set_value("accessibility", "minigame_speed", value)
		file.save(path)


## Forgets what was loaded, so the next read loads the file again (tests).
static func forget_loaded() -> void:
	_loaded = false
	_speed = -1.0
