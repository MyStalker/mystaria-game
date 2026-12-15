class_name FlowModePanel
extends UiFrame
## Flow Mode settings (N05; TACTICAL_COMBAT_DESIGN "Flow Mode", "Final Flow Mode settings
## revision", "Final pre-combat Flow Mode approval"). Opened by clicking the Flow Mode button on
## the hotbar, by holding the Flow Mode hotkey, or from the hotbar's Keys menu (the way back when
## the button is hidden). Native 1080p panel that the hotbar attaches to the HUD's native layer,
## above the hotbar's right end. It edits FlowMode.state() and redraws whenever that changes, so
## a tap of the hotkey while it is open shows at once.
##
##   Flow Mode                                    [toggle] On
##   (one line: what it does, and that resolution is not built yet)
##   Use Flow Mode when            [x] We ambush the enemies  [x] Ordinary  [ ] Enemies ambush us
##   Hand control back when        [x] Health lost reaches  ----o----  25% of max
##                                 [x] Mana spent reaches   ------o--  50% of max
##   Bosses always use the tactical screen.
##   Button and key                [x] Show the Flow Mode button on the hotbar
##                                 F: tap to turn Flow Mode on or off, hold for these settings
##                                                               [Defaults]  [Done]
##
## Presentation only: no combat code reads these settings yet, and there is no result summary to
## show because Flow Mode resolution is not in the game.

signal closed

var master_switch: CheckButton
var master_state: Label
var eligibility := {}
var hp_check: CheckBox
var hp_slider: HSlider
var hp_value: Label
var mp_check: CheckBox
var mp_slider: HSlider
var mp_value: Label
var button_check: CheckBox
var key_hint: Label
var defaults_button: Button
var done_button: Button

var _syncing := false


func _init() -> void:
	super(true)
	name = "FlowModePanel"
	visible = false
	custom_minimum_size.x = UiTokens.FLOW_PANEL_WIDTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTokens.SPACE_S)
	col.add_child(head)
	var title := Label.new()
	title.text = "Flow Mode"
	title.theme_type_variation = &"HeadingLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	master_switch = CheckButton.new()
	master_switch.name = "MasterSwitch"
	master_switch.focus_mode = Control.FOCUS_NONE
	master_switch.tooltip_text = "Turn Flow Mode on or off (same as tapping its key)."
	master_switch.toggled.connect(func(on: bool) -> void:
		if not _syncing:
			FlowMode.state().set_enabled(on))
	head.add_child(master_switch)
	master_state = Label.new()
	master_state.name = "MasterState"
	master_state.custom_minimum_size.x = 40
	master_state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(master_state)

	var about := _dim("When on, eligible fights are settled before the tactical screen opens, with "
			+ "real costs and rewards. Not in the game yet: every fight still opens the tactical screen.")
	about.name = "About"
	col.add_child(about)
	col.add_child(_rule())

	var elig_box := _section(col, "Use Flow Mode when")
	for o: StringName in FlowMode.OPENINGS:
		var c := _check(FlowMode.opening_name(o))
		c.name = "Eligible_" + String(o)
		c.toggled.connect(func(on: bool) -> void:
			if not _syncing:
				FlowMode.state().set_eligible(o, on))
		elig_box.add_child(c)
		eligibility[o] = c

	var limit_box := _section(col, "Hand control back when")
	var hp := _limit_row("Health lost reaches", "HpLimit",
			func(on: bool) -> void: FlowMode.state().set_hp_limit_on(on),
			func(v: float) -> void: FlowMode.state().set_hp_limit(int(v)))
	hp_check = hp[0]
	hp_slider = hp[1]
	hp_value = hp[2]
	limit_box.add_child(hp[3])
	var mp := _limit_row("Mana spent reaches", "MpLimit",
			func(on: bool) -> void: FlowMode.state().set_mp_limit_on(on),
			func(v: float) -> void: FlowMode.state().set_mp_limit(int(v)))
	mp_check = mp[0]
	mp_slider = mp[1]
	mp_value = mp[2]
	limit_box.add_child(mp[3])
	var limit_note := _dim("Counted over the whole encounter. Bosses always use the tactical screen.")
	limit_note.name = "LimitNote"
	limit_box.add_child(limit_note)

	var btn_box := _section(col, "Button and key")
	button_check = _check("Show the Flow Mode button on the hotbar")
	button_check.name = "ShowButton"
	button_check.toggled.connect(func(on: bool) -> void:
		if not _syncing:
			FlowMode.state().set_button_visible(on))
	btn_box.add_child(button_check)
	key_hint = _dim("")
	key_hint.name = "KeyHint"
	btn_box.add_child(key_hint)

	col.add_child(_rule())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", UiTokens.SPACE_M)
	col.add_child(foot)
	defaults_button = Button.new()
	defaults_button.name = "DefaultsButton"
	defaults_button.text = "Defaults"
	defaults_button.theme_type_variation = &"SecondaryButton"
	defaults_button.focus_mode = Control.FOCUS_NONE
	defaults_button.custom_minimum_size = UiTokens.BUTTON_MIN
	defaults_button.tooltip_text = "Put the conditions, limits and button back to their defaults.\nDoes not turn Flow Mode on or off."
	defaults_button.pressed.connect(func() -> void: FlowMode.state().restore_defaults())
	foot.add_child(defaults_button)
	done_button = Button.new()
	done_button.name = "DoneButton"
	done_button.text = "Done"
	done_button.focus_mode = Control.FOCUS_NONE
	done_button.custom_minimum_size = UiTokens.BUTTON_MIN
	done_button.pressed.connect(close)
	foot.add_child(done_button)


func _ready() -> void:
	sync()


func _enter_tree() -> void:
	var fm := FlowMode.state()
	if not fm.changed.is_connected(sync):
		fm.changed.connect(sync)


func _exit_tree() -> void:
	var fm := FlowMode.state()
	if fm.changed.is_connected(sync):
		fm.changed.disconnect(sync)


func open() -> void:
	# The shared state may have been replaced (FlowMode.reset()); follow the current one.
	_exit_tree()
	_enter_tree()
	sync()
	visible = true


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## Shows FlowMode.state() without sending anything back.
func sync() -> void:
	var fm := FlowMode.state()
	_syncing = true
	master_switch.set_pressed_no_signal(fm.enabled)
	master_state.text = "On" if fm.enabled else "Off"
	master_state.add_theme_color_override("font_color", UiTokens.QUEST if fm.enabled else UiTokens.TEXT_DIM)
	for o: StringName in eligibility:
		(eligibility[o] as CheckBox).set_pressed_no_signal(fm.is_eligible(o))
	_sync_limit(hp_check, hp_slider, hp_value, fm.hp_limit_on, fm.hp_limit)
	_sync_limit(mp_check, mp_slider, mp_value, fm.mp_limit_on, fm.mp_limit)
	button_check.set_pressed_no_signal(fm.button_visible)
	var key := key_label()
	key_hint.text = "%s: tap to turn Flow Mode on or off, hold to open these settings.%s" % [key,
			"" if fm.button_visible else " With the button hidden, the hotbar's Keys menu opens them too."]
	defaults_button.disabled = fm.at_defaults()
	_syncing = false


## The Flow Mode hotkey as text ("F"), from the flow_mode input action.
static func key_label() -> String:
	if not InputMap.has_action(&"flow_mode"):
		return "No key"
	for e in InputMap.action_get_events(&"flow_mode"):
		var k := e as InputEventKey
		if k != null:
			var code := int(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
			if k.shift_pressed:
				code |= KEY_MASK_SHIFT
			if k.ctrl_pressed:
				code |= KEY_MASK_CTRL
			if k.alt_pressed:
				code |= KEY_MASK_ALT
			return Keybinds.key_label(code)
	return "No key"


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		# Escape closes the panel before it can reach the pause menu.
		close()
		get_viewport().set_input_as_handled()


# --- Building -----------------------------------------------------------------------------------

func _sync_limit(check: CheckBox, slider: HSlider, value: Label, on: bool, percent: int) -> void:
	check.set_pressed_no_signal(on)
	slider.set_value_no_signal(percent)
	slider.editable = on
	slider.modulate.a = 1.0 if on else 0.6
	value.text = "%d%% of max" % percent if on else "No limit"
	value.add_theme_color_override("font_color", UiTokens.TEXT if on else UiTokens.TEXT_DIM)


## [check] [slider] [value]; returns [check, slider, value label, row].
func _limit_row(text: String, id: String, on_toggle: Callable, on_value: Callable) -> Array:
	var row := HBoxContainer.new()
	row.name = id
	row.add_theme_constant_override("separation", UiTokens.SPACE_M)
	var check := _check(text)
	check.name = id + "Check"
	check.custom_minimum_size.x = UiTokens.FLOW_LIMIT_LABEL_WIDTH
	check.toggled.connect(func(on: bool) -> void:
		if not _syncing:
			on_toggle.call(on))
	row.add_child(check)
	var slider := HSlider.new()
	slider.name = id + "Slider"
	slider.min_value = FlowMode.LIMIT_MIN
	slider.max_value = FlowMode.LIMIT_MAX
	slider.step = FlowMode.LIMIT_STEP
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size.x = UiTokens.FLOW_SLIDER_WIDTH
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			on_value.call(v))
	row.add_child(slider)
	var value := Label.new()
	value.name = id + "Value"
	value.custom_minimum_size.x = UiTokens.FLOW_LIMIT_VALUE_WIDTH
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)
	return [check, slider, value, row]


## A section: its label above, its controls in the returned box (indented).
func _section(parent: Control, text: String) -> VBoxContainer:
	var title := Label.new()
	title.text = text
	title.theme_type_variation = &"SectionLabel"
	parent.add_child(title)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", UiTokens.SPACE_L)
	parent.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	margin.add_child(box)
	return box


func _check(text: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.focus_mode = Control.FOCUS_NONE
	return c


func _dim(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DenseLabel"
	l.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = UiTokens.FLOW_PANEL_WIDTH - 2 * UiTokens.SPACE_XL
	return l


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = UiTokens.FLOW_RULE
	r.custom_minimum_size.y = 1
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
