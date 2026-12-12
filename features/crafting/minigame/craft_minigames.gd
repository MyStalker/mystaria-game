class_name CraftMinigames
## Finds the minigame for an operation. Real minigames register themselves with a
## `minigame.tres` (CraftMinigameDef) in res://features/crafting/minigames/<name>/. An operation
## nobody has registered yet falls back to the stand-in (two sliders), so every recipe can
## always be crafted.

const MINIGAME_DIR := "res://features/crafting/minigames/"
const STAND_IN_PATH := "res://features/crafting/standin/minigame.tres"

## Test switch: use the stand-in for every step, even where a real minigame exists.
static var force_stand_in: bool = false

static var _by_operation: Dictionary = {}
static var _loaded := false


static func reload() -> void:
	_by_operation.clear()
	_loaded = true
	for entry in ResourceLoader.list_directory(MINIGAME_DIR):
		if not entry.ends_with("/"):
			continue
		var path := MINIGAME_DIR + entry + "minigame.tres"
		if not ResourceLoader.exists(path):
			continue
		var def := load(path) as CraftMinigameDef
		if def == null or def.scene == null or def.operation == &"":
			push_warning("CraftMinigames: %s is not a complete CraftMinigameDef" % path)
			continue
		if _by_operation.has(def.operation):
			push_warning("CraftMinigames: two minigames registered for '%s'; keeping the first" % def.operation)
			continue
		_by_operation[def.operation] = def


static func stand_in() -> CraftMinigameDef:
	return load(STAND_IN_PATH)


## True if a real minigame is registered for the operation.
static func has_real(operation: StringName) -> bool:
	if not _loaded:
		reload()
	return _by_operation.has(operation)


## The minigame to play for an operation: the registered one, or the stand-in.
static func find(operation: StringName) -> CraftMinigameDef:
	if not _loaded:
		reload()
	if force_stand_in or not _by_operation.has(operation):
		return stand_in()
	return _by_operation[operation]


## Operations with a real minigame registered.
static func registered_operations() -> Array:
	if not _loaded:
		reload()
	return _by_operation.keys()
