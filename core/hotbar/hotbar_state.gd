class_name HotbarState
## The hotbar layout and keybindings outlive a single World (like survival's stats) and are
## saved to user://hotbar.cfg whenever they change, so they survive restarting the game.
## Tests switch `persist` off so they never read or write the player's file.
## The v05 dock adds the view (rows per tab, scroll per tab, the lock) under "view", and the tab
## keys (F1 / F2) are Keybinds targets mirrored onto their InputMap actions
## (Keybinds.apply_to_input_map) whenever the keys load or change.

const SAVE_PATH := "user://hotbar.cfg"

static var persist := true
static var _layout: HotbarLayout
static var _keybinds: Keybinds


static func layout() -> HotbarLayout:
	if _layout == null:
		_load()
	return _layout


static func keybinds() -> Keybinds:
	if _keybinds == null:
		_load()
	return _keybinds


## Fresh defaults (tests, and "Reset" in the hotbar menu writes them through).
static func reset_persistent() -> void:
	_make_defaults()
	_watch()
	save()


static func _make_defaults() -> void:
	_layout = HotbarLayout.new()
	_keybinds = Keybinds.new()


static func _watch() -> void:
	_layout.changed.connect(save)
	_layout.view_changed.connect(save)
	_keybinds.changed.connect(save)
	_keybinds.changed.connect(_sync_input_map)
	_sync_input_map()


static func _sync_input_map() -> void:
	if _keybinds != null:
		_keybinds.apply_to_input_map()


static func _load() -> void:
	_make_defaults()
	if persist:
		_read_file()
	_watch()


static func _read_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var lay: Variant = cfg.get_value("hotbar", "layout", null)
	var keys: Variant = cfg.get_value("hotbar", "keybinds", null)
	var view: Variant = cfg.get_value("hotbar", "view") if cfg.has_section_key("hotbar", "view") else null
	if lay is Dictionary:
		_layout.from_dict(lay)
	if view is Dictionary:
		_layout.view_from_dict(view)
	if keys is Dictionary:
		_keybinds.from_dict(keys)
	# A save from before lanterns lived on the hotbar gets the lantern's button once.
	if lay is Dictionary and _layout.seed_lantern():
		save()


static func save() -> void:
	if not persist or _layout == null or _keybinds == null:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("hotbar", "layout", _layout.to_dict())
	cfg.set_value("hotbar", "view", _layout.view_to_dict())
	cfg.set_value("hotbar", "keybinds", _keybinds.to_dict())
	cfg.save(SAVE_PATH)
