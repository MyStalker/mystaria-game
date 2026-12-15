class_name FlowMode
extends RefCounted
## Flow Mode's master toggle (TACTICAL_COMBAT_DESIGN "Flow Mode"): presentation state for the
## fixed, hideable Flow Mode button on the hotbar. Toggle only for now: the settings panel, the
## hotkey (tap toggles, hold opens settings) and the pre-combat simulation arrive with packet N05,
## which should take this state over. Nothing in combat reads it yet, so turning it on changes no
## outcome.

signal changed

static var _instance: FlowMode
## Master toggle.
var enabled := false
## Whether the button is shown (the design makes it hideable; N05 adds the setting).
var button_visible := true


static func state() -> FlowMode:
	if _instance == null:
		_instance = FlowMode.new()
	return _instance


static func reset() -> void:
	_instance = null


func set_enabled(on: bool) -> void:
	if on != enabled:
		enabled = on
		changed.emit()


func toggle() -> void:
	set_enabled(not enabled)


func set_button_visible(on: bool) -> void:
	if on != button_visible:
		button_visible = on
		changed.emit()
