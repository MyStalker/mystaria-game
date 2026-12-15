class_name DialogueLibrary
extends RefCounted
## Registry of scripted conversations, in the manner of the Defs autoload: every
## res://data/dialogue/*.json file is one DialogueDef, found by its id. Add a conversation by
## adding a file; no code changes needed. Loaded lazily on first use and cached.
## PROPOSAL pending Quill/Stalker review (docs/DIALOGUE_DATA.md).

const DIR := "res://data/dialogue/"

static var _defs: Dictionary = {}  # StringName -> DialogueDef
static var _errors: Dictionary = {}  # file -> PackedStringArray
static var _loaded := false


static func get_def(dialogue_id: StringName) -> DialogueDef:
	_ensure()
	return _defs.get(dialogue_id)


static func has_def(dialogue_id: StringName) -> bool:
	_ensure()
	return _defs.has(dialogue_id)


static func ids() -> Array:
	_ensure()
	var out := _defs.keys()
	out.sort()
	return out


## Problems found while loading, by file (empty when every file is valid). Invalid files are
## still registered when they parse, so a writer can preview them, but tests fail on them.
static func errors() -> Dictionary:
	_ensure()
	return _errors


static func reload() -> void:
	_defs.clear()
	_errors.clear()
	_loaded = false
	_ensure()


## Parses one JSON text into a definition (null when it is not a JSON object).
static func parse(json_text: String) -> DialogueDef:
	var data: Variant = JSON.parse_string(json_text)
	return DialogueDef.from_dict(data) if data is Dictionary else null


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	if not DirAccess.dir_exists_absolute(DIR) and ResourceLoader.list_directory(DIR).is_empty():
		return
	for file in ResourceLoader.list_directory(DIR):
		if not file.ends_with(".json"):
			continue
		var res: Variant = load(DIR + file)
		var data: Variant = res.data if res is JSON else null
		if not data is Dictionary:
			_errors[file] = PackedStringArray(["not a JSON object"])
			continue
		var def := DialogueDef.from_dict(data)
		var problems := def.validate()
		if _defs.has(def.id):
			problems.append("duplicate dialogue id '%s'" % def.id)
		if not problems.is_empty():
			_errors[file] = problems
			push_warning("Dialogue %s: %s" % [file, "; ".join(problems)])
		if def.id != &"" and not _defs.has(def.id):
			_defs[def.id] = def
