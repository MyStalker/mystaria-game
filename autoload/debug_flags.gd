extends Node
## Debug toggles (autoload "DebugFlags"). Every overlay is OFF by default.
## Features read the flag and listen to `changed` to show or hide their overlay.

signal changed(flag: StringName, enabled: bool)

const FLAGS: Array[StringName] = [
	&"info_panel",       # F1  position, cell, speed, zoom, seed
	&"grid",             # F2  tile grid
	&"line_of_sight",    # F3  visibility thread
	&"stability",        # F4  supports/cave-ins thread
	&"hidden_ore",       # F5  caves thread
	&"danger_range",     # F6  survival thread
]

var _state: Dictionary = {}


func _ready() -> void:
	for f in FLAGS:
		_state[f] = false


func is_on(flag: StringName) -> bool:
	return _state.get(flag, false)


func set_flag(flag: StringName, enabled: bool) -> void:
	if _state.get(flag, false) == enabled:
		return
	_state[flag] = enabled
	changed.emit(flag, enabled)


func toggle(flag: StringName) -> void:
	set_flag(flag, not is_on(flag))


func _unhandled_input(event: InputEvent) -> void:
	for f in FLAGS:
		if event.is_action_pressed(StringName("debug_" + f)):
			toggle(f)
			get_viewport().set_input_as_handled()
