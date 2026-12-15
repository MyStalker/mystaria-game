extends Node
## Debug toggles (autoload "DebugFlags"). Every overlay is OFF by default.
## Features read the flag and listen to `changed` to show or hide their overlay. The debug panel
## (F10) lists every flag as a checkbox; the F keys toggle the same flags. F1 and F2 belong to the
## hotbar's tabs (v05 dock), so the info panel and the grid moved to Ctrl+F1 and Ctrl+F2. Those
## actions match exactly (Ctrl must be held), so a plain F1 / F2 never toggles them.

signal changed(flag: StringName, enabled: bool)

const FLAGS: Array[StringName] = [
	&"info_panel",       # Ctrl+F1  position, cell, speed, zoom, seed
	&"grid",             # Ctrl+F2  tile grid
	&"line_of_sight",    # F3  visibility thread
	&"stability",        # F4  supports/cave-ins thread
	&"hidden_ore",       # F5  caves thread
	&"danger_range",     # F6  survival thread: stat test buttons under the bars (the sprint
	                     #     danger range itself was retired; sprint always costs the reserve)
	&"seed",             #     generation seed in the top-right corner (debug panel only, no key)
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
		var action := StringName("debug_" + f)
		if InputMap.has_action(action) and event.is_action_pressed(action, false, true):
			toggle(f)
			get_viewport().set_input_as_handled()
