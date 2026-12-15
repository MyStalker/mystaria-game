class_name Keybinds
extends RefCounted
## Which keys trigger which hotbar button. A button (a "target") can have any number of keys; a
## key can end up on more than one button, which is allowed but reported as a conflict so the
## player can fix it.
##
## Targets are StringNames: &"slot_0" ... &"slot_N" for the hotbar slots (by position on the
## page, like Baldur's Gate 3: the key stays with the slot whatever is placed in it, on every tab,
## and whichever rows are scrolled into view), &"end_turn" for the End Turn button, and the two
## tab keys of the v05 dock: &"tab_primary" (F1: Tools out of combat, Combat in combat) and
## &"tab_wakecraft" (F2). Tab keys are separate targets, so they never share a slot's shortcut,
## and each one is also an InputMap action (TAB_ACTIONS, kept in step by apply_to_input_map()).
##
## A key is one int: the layout-independent physical key code with Godot's modifier masks
## (KEY_MASK_SHIFT / CTRL / ALT) or-ed in, so "Shift+1" and "1" are different keys and the
## number row works the same on QWERTY and AZERTY. Modifier keys on their own are never keys.

signal changed

## Keys a binding may never use: Escape clears bindings in rebind mode.
const RESERVED := [KEY_ESCAPE]
const MODIFIERS := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]
const NUMBER_ROW := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const MOD_MASK := KEY_MASK_SHIFT | KEY_MASK_CTRL | KEY_MASK_ALT
## The dock's tab keys: target -> its InputMap action (project.godot holds the same defaults).
const TAB_ACTIONS := { &"tab_primary": &"hotbar_tab_primary", &"tab_wakecraft": &"hotbar_tab_wakecraft" }
const TAB_DEFAULTS := { &"tab_primary": KEY_F1, &"tab_wakecraft": KEY_F2 }
## Saved format. 2 added the tab keys: a save without a version gets their defaults, each only
## if no other button already uses that key (a player's own binding always wins).
const VERSION := 2

## target -> Array[int] of keys, in the order they were added.
var binds: Dictionary = {}


func _init() -> void:
	reset()


## The defaults: the first ten slots of the top row on 1-9 and 0, End Turn on Space.
static func default_binds() -> Dictionary:
	var out := {}
	for i in NUMBER_ROW.size():
		out[slot_target(i)] = [int(NUMBER_ROW[i])]
	out[&"end_turn"] = [int(KEY_SPACE)]
	for t: StringName in TAB_DEFAULTS:
		out[t] = [int(TAB_DEFAULTS[t])]
	return out


static func is_tab_target(target: StringName) -> bool:
	return TAB_ACTIONS.has(target)


## Readable name of a target without the hotbar's slot contents: "Slot 3", "End Turn",
## "Tools / Combat tab", "Wakecraft tab".
static func target_label(target: StringName) -> String:
	var i := slot_index(target)
	if i >= 0:
		return "Slot %d" % (i + 1)
	match target:
		&"end_turn":
			return "End Turn"
		&"tab_primary":
			return "Tools / Combat tab"
		&"tab_wakecraft":
			return "Wakecraft tab"
	return String(target).capitalize()


## Mirrors the tab keys onto their InputMap actions: the action's key events become exactly this
## target's keys (exact modifiers), so the input action and the dock agree after a rebind.
## Joypad or mouse events on the action are left alone.
func apply_to_input_map() -> void:
	for t: StringName in TAB_ACTIONS:
		var action: StringName = TAB_ACTIONS[t]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				InputMap.action_erase_event(action, e)
		for k: int in keys_for(t):
			var ev := InputEventKey.new()
			ev.physical_keycode = k & ~MOD_MASK
			ev.shift_pressed = k & KEY_MASK_SHIFT != 0
			ev.ctrl_pressed = k & KEY_MASK_CTRL != 0
			ev.alt_pressed = k & KEY_MASK_ALT != 0
			InputMap.action_add_event(action, ev)


static func slot_target(index: int) -> StringName:
	return StringName("slot_%d" % index)


## Slot index of a slot target, or -1.
static func slot_index(target: StringName) -> int:
	var s := String(target)
	return int(s.substr(5)) if s.begins_with("slot_") else -1


func reset() -> void:
	binds = default_binds()
	changed.emit()


## The key a key event stands for, or -1 for modifier-only presses, echoes and releases.
static func key_from_event(event: InputEvent) -> int:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return -1
	var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	if code == KEY_NONE or code in MODIFIERS:
		return -1
	var key := int(code)
	if k.shift_pressed:
		key |= KEY_MASK_SHIFT
	if k.ctrl_pressed:
		key |= KEY_MASK_CTRL
	if k.alt_pressed:
		key |= KEY_MASK_ALT
	return key


## A press of `key` as an event (tests and tools).
static func event_for(key: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = key & ~MOD_MASK
	e.keycode = e.physical_keycode
	e.shift_pressed = key & KEY_MASK_SHIFT != 0
	e.ctrl_pressed = key & KEY_MASK_CTRL != 0
	e.alt_pressed = key & KEY_MASK_ALT != 0
	e.pressed = true
	return e


## How a key reads on screen, in the player's keyboard layout ("1", "Shift+Q", "Space").
static func key_label(key: int) -> String:
	var code := key & ~MOD_MASK
	var shown := code
	if DisplayServer.get_name() != "headless":
		var logical := DisplayServer.keyboard_get_keycode_from_physical(code)
		if logical != KEY_NONE:
			shown = logical
	return OS.get_keycode_string(shown | (key & MOD_MASK))


func keys_for(target: StringName) -> Array:
	return binds.get(target, [])


## Every target that `key` triggers, in binding order.
func targets_for(key: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for t: StringName in binds:
		if key in binds[t]:
			out.append(t)
	return out


## Adds `key` to `target` (once). Returns the other targets that already use it: a conflict the
## caller should warn about. Escape is refused (returns [] and changes nothing).
func add(target: StringName, key: int) -> Array[StringName]:
	if key < 0 or (key & ~MOD_MASK) in RESERVED:
		return []
	var others := targets_for(key)
	others.erase(target)
	var list: Array = binds.get(target, []).duplicate()
	if not key in list:
		list.append(key)
		binds[target] = list
		changed.emit()
	return others


## Removes every key from `target`.
func clear(target: StringName) -> void:
	if binds.has(target) and not binds[target].is_empty():
		binds.erase(target)
		changed.emit()


func remove_key(target: StringName, key: int) -> void:
	if binds.has(target) and key in binds[target]:
		var list: Array = binds[target].duplicate()
		list.erase(key)
		binds[target] = list
		changed.emit()


## Keys used by more than one target: key -> Array[StringName] of targets.
func conflicts() -> Dictionary:
	var users := {}
	for t: StringName in binds:
		for k: int in binds[t]:
			if not users.has(k):
				users[k] = []
			users[k].append(t)
	var out := {}
	for k: int in users:
		if users[k].size() > 1:
			out[k] = users[k]
	return out


## Whether any of `target`'s keys is also on another target.
func has_conflict(target: StringName) -> bool:
	for k: int in keys_for(target):
		if targets_for(k).size() > 1:
			return true
	return false


## The game control (InputMap action) that already uses `key`, as readable text, or "".
## Debug keys and Godot's own ui_* actions don't count.
static func game_control_for(key: int) -> String:
	var code := key & ~MOD_MASK
	for action: StringName in InputMap.get_actions():
		var s := String(action)
		if s.begins_with("ui_") or s.begins_with("debug_"):
			continue
		for e in InputMap.action_get_events(action):
			var k := e as InputEventKey
			if k == null:
				continue
			var ec := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			if ec == code and k.shift_pressed == (key & KEY_MASK_SHIFT != 0) \
					and k.ctrl_pressed == (key & KEY_MASK_CTRL != 0) and k.alt_pressed == (key & KEY_MASK_ALT != 0):
				return s.replace("_", " ").capitalize()
	return ""


## Short text for a target's keys: the first key, plus "+1" style when there are more.
func short_label(target: StringName) -> String:
	var keys := keys_for(target)
	if keys.is_empty():
		return ""
	var t := key_label(keys[0])
	return t if keys.size() == 1 else "%s+%d" % [t, keys.size() - 1]


## Every key of a target, readable ("1, Shift+Q").
func full_label(target: StringName) -> String:
	var parts := PackedStringArray()
	for k: int in keys_for(target):
		parts.append(key_label(k))
	return ", ".join(parts)


func to_dict() -> Dictionary:
	var out := {}
	for t: StringName in binds:
		out[String(t)] = binds[t].duplicate()
	out["_version"] = VERSION
	return out


## Replaces every binding with `d` (from to_dict). Unknown shapes are ignored. A save from before
## the tab keys (no "_version") keeps every key the player set and gains F1 / F2 on the tabs only
## where no button already has that key, so one key never ends up firing two things.
func from_dict(d: Dictionary) -> void:
	binds = {}
	for t in d:
		if String(t).begins_with("_") or not d[t] is Array:
			continue
		var list: Array = []
		for k in d[t]:
			if typeof(k) in [TYPE_INT, TYPE_FLOAT]:
				list.append(int(k))
		if not list.is_empty():
			binds[StringName(t)] = list
	if int(d.get("_version", 1)) < 2:
		for t: StringName in TAB_DEFAULTS:
			var key := int(TAB_DEFAULTS[t])
			if not binds.has(t) and targets_for(key).is_empty():
				binds[t] = [key]
	changed.emit()
