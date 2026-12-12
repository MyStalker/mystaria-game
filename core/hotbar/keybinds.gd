class_name Keybinds
extends RefCounted
## Which keys trigger which hotbar button. A button (a "target") can have any number of keys; a
## key can end up on more than one button, which is allowed but reported as a conflict so the
## player can fix it.
##
## Targets are StringNames: &"slot_0" ... &"slot_23" for the hotbar slots (by position, like
## Baldur's Gate 3: the key stays with the slot whatever is placed in it, on every tab) and
## &"end_turn" for the End Turn button.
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
	return out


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
	return out


## Replaces every binding with `d` (from to_dict). Unknown shapes are ignored.
func from_dict(d: Dictionary) -> void:
	binds = {}
	for t in d:
		var list: Array = []
		for k in d[t]:
			if typeof(k) in [TYPE_INT, TYPE_FLOAT]:
				list.append(int(k))
		if not list.is_empty():
			binds[StringName(t)] = list
	changed.emit()
