extends TestCase
## Flow Mode settings (N05): the settings state (approved eligibility defaults, independent HP and
## mana limits, button visibility, saving), the panel that edits it, and the ways to open it
## (click the hotbar button, hold the Flow Mode key, the Keys menu); a tap of the key toggles.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"############",
	"#..........#",
	"#..........#",
	"#..........#",
	"############",
]
const SCRATCH := "user://test_flow_mode.cfg"

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(2, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame


func _key(pressed: bool) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = &"flow_mode"
	e.pressed = pressed
	return e


# --- State ----------------------------------------------------------------------------------------

func test_defaults_follow_the_approval() -> void:
	var fm := FlowMode.state()
	check(not fm.enabled, "Flow Mode starts off")
	check(fm.button_visible, "the button shows by default")
	check(fm.is_eligible(FlowMode.PARTY_AMBUSH), "party ambush eligible by default")
	check(fm.is_eligible(FlowMode.NORMAL), "normal encounter eligible by default")
	check(not fm.is_eligible(FlowMode.ENEMY_AMBUSH), "enemy ambush not eligible by default")
	check(fm.hp_limit_on and fm.mp_limit_on, "both limits start switched on")
	check(fm.at_defaults(), "at defaults")
	check(InputMap.has_action(&"flow_mode"), "the Flow Mode key is an input action")
	check_eq(FlowModePanel.key_label(), "F", "on F by default")


func test_limits_are_independent_and_clamped() -> void:
	var fm := FlowMode.state()
	var count := [0]
	fm.changed.connect(func() -> void: count[0] += 1)
	fm.set_hp_limit_on(false)
	check(not fm.hp_limit_on and fm.mp_limit_on, "HP limit off, mana limit still on")
	fm.set_mp_limit(500)
	check_eq(fm.mp_limit, FlowMode.LIMIT_MAX, "clamped to the maximum")
	fm.set_hp_limit(1)
	check_eq(fm.hp_limit, FlowMode.LIMIT_MIN, "clamped to the minimum")
	fm.set_hp_limit(33)
	check_eq(fm.hp_limit, 35, "snapped to the step")
	var before: int = count[0]
	fm.set_hp_limit(35)
	check_eq(count[0], before, "no change, no signal")
	fm.set_eligible(&"nonsense", true)
	check(not fm.eligible.has(&"nonsense"), "unknown opening ignored")
	fm.set_eligible(FlowMode.ENEMY_AMBUSH, true)
	fm.set_button_visible(false)
	fm.set_enabled(true)
	check(not fm.at_defaults(), "changed")
	fm.restore_defaults()
	check(fm.at_defaults(), "Defaults restores conditions, limits and the button")
	check(fm.enabled, "Defaults leaves the master toggle alone")


func test_settings_persist() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))
	FlowMode.persist = true
	FlowMode.path = SCRATCH
	FlowMode.reset()
	var fm := FlowMode.state()
	fm.set_enabled(true)
	fm.set_eligible(FlowMode.NORMAL, false)
	fm.set_eligible(FlowMode.ENEMY_AMBUSH, true)
	fm.set_mp_limit_on(false)
	fm.set_hp_limit(60)
	fm.set_button_visible(false)
	FlowMode.reset()
	var again := FlowMode.state()
	check(again != fm, "a fresh state")
	check(again.enabled, "master toggle saved")
	check(not again.is_eligible(FlowMode.NORMAL) and again.is_eligible(FlowMode.ENEMY_AMBUSH)
			and again.is_eligible(FlowMode.PARTY_AMBUSH), "eligibility saved")
	check(not again.mp_limit_on and again.hp_limit_on, "limit switches saved")
	check_eq(again.hp_limit, 60, "limit value saved")
	check(not again.button_visible, "button visibility saved")
	# A damaged file keeps the defaults for what it can't read.
	var file := ConfigFile.new()
	file.set_value(FlowMode.SECTION, "hp_limit", "lots")
	file.set_value(FlowMode.SECTION, "enabled", 3)
	file.save(SCRATCH)
	FlowMode.reset()
	check(FlowMode.state().at_defaults() and not FlowMode.state().enabled, "bad values fall back to the defaults")
	FlowMode.persist = false
	FlowMode.path = FlowMode.PATH
	FlowMode.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))


# --- Panel ----------------------------------------------------------------------------------------

func test_panel_edits_the_state() -> void:
	var panel := FlowModePanel.new()
	add_child(panel)
	panel.open()
	await get_tree().process_frame
	var fm := FlowMode.state()
	check_eq(panel.master_state.text, "Off", "state in words")
	check((panel.eligibility[FlowMode.PARTY_AMBUSH] as CheckBox).button_pressed
			and (panel.eligibility[FlowMode.NORMAL] as CheckBox).button_pressed
			and not (panel.eligibility[FlowMode.ENEMY_AMBUSH] as CheckBox).button_pressed, "checkboxes show on / on / off")
	check(panel.defaults_button.disabled, "Defaults greyed at the defaults")
	(panel.eligibility[FlowMode.ENEMY_AMBUSH] as CheckBox).button_pressed = true
	check(fm.is_eligible(FlowMode.ENEMY_AMBUSH), "ticking enemy ambush makes it eligible")
	check(not panel.defaults_button.disabled, "Defaults available after a change")
	panel.hp_slider.value = 40
	check_eq(fm.hp_limit, 40, "the HP slider sets the limit")
	check_eq(panel.hp_value.text, "40% of max", "value in words")
	panel.mp_check.button_pressed = false
	check(not fm.mp_limit_on, "mana limit switched off")
	check(not panel.mp_slider.editable and panel.mp_value.text == "No limit", "its slider locks and says no limit")
	check(panel.hp_slider.editable, "the HP slider still works")
	panel.button_check.button_pressed = false
	check(not fm.button_visible, "hide the button")
	check(panel.key_hint.text.contains("Keys menu"), "the key hint says how to get back here")
	panel.master_switch.button_pressed = true
	check(fm.enabled and panel.master_state.text == "On", "master switch")
	# State changed elsewhere (the hotkey) shows at once.
	fm.toggle()
	check(not panel.master_switch.button_pressed and panel.master_state.text == "Off", "follows the state")
	panel.defaults_button.pressed.emit()
	check(fm.at_defaults() and panel.button_check.button_pressed and panel.mp_check.button_pressed, "Defaults")
	var closed := [false]
	panel.closed.connect(func() -> void: closed[0] = true)
	panel.done_button.pressed.emit()
	check(not panel.visible and closed[0], "Done closes")
	panel.queue_free()


# --- Opening it from the HUD ------------------------------------------------------------------------

func test_button_hotkey_and_menu_open_the_settings() -> void:
	_make_world()
	await physics_frames(2)
	var bar: HudHotbar = world.context.hud.hotbar
	var panel := bar.flow_panel
	check(panel.get_parent() == world.context.hud.native_root, "panel on the HUD's native layer")
	check(not panel.visible, "closed at first")
	# Click the button: opens (does not toggle); click again closes.
	bar.flow_button.pressed.emit()
	await get_tree().process_frame
	check(panel.visible and not FlowMode.state().enabled, "click opens the settings")
	var r := panel.get_global_rect()
	check(world.context.hud.native_root.get_global_rect().encloses(r), "panel on screen (%s)" % r)
	check(r.end.y <= bar.frame.get_global_rect().position.y, "panel above the hotbar")
	bar.flow_button.pressed.emit()
	check(not panel.visible, "click again closes")
	# Tap the key: toggles, no panel.
	bar._unhandled_input(_key(true))
	bar._process(0.1)
	bar._unhandled_input(_key(false))
	check(FlowMode.state().enabled and not panel.visible, "tap turns Flow Mode on")
	check_eq(bar.flow_button.text, "Flow: On", "button label follows")
	check_eq(bar.last_note(), "Flow Mode on", "a hint says so")
	# Hold the key: opens once the hold time is reached, and letting go doesn't toggle.
	bar._unhandled_input(_key(true))
	bar._process(UiTokens.FLOW_HOLD_SECONDS * 0.5)
	check(not panel.visible, "not yet")
	bar._process(UiTokens.FLOW_HOLD_SECONDS)
	check(panel.visible, "hold opens the settings")
	bar._unhandled_input(_key(false))
	check(FlowMode.state().enabled, "releasing a hold doesn't toggle")
	# Escape closes the panel before the pause menu sees it.
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	panel._unhandled_input(esc)
	check(not panel.visible, "Escape closes it")
	# Hidden button: the Keys menu opens the settings.
	FlowMode.state().set_button_visible(false)
	check(not bar.flow_button.visible, "button hidden")
	bar.open_menu()
	(bar.menu.find_child("FlowSettingsButton", true, false) as Button).pressed.emit()
	check(panel.visible and not bar.menu.visible, "Keys menu > Flow Mode settings")
	panel.close()
	await _cleanup()
