class_name SettingsScreen
extends Control
## The settings screen (S06), opened from the pause menu (PauseMenu > Settings). The game stays
## paused while it is open; Escape or Back returns to the pause menu.
##
## Six categories, as approved (UI_REFERENCE_DIRECTION.md, "Functional interface milestone
## complete"): gameplay, controls, interface, accessibility, audio, automation. A category lists
## only settings whose system exists in the game; the others are absent (not greyed out), and a
## category with none yet says so in one line. Today:
##   Gameplay       none yet (Flow Mode has its own panel, opened from the hotbar; N05)
##   Controls       hotbar keys: the current keys, Rebind hotbar keys (closes the menu and starts
##                  the hotbar's rebind mode), Reset hotbar keys; the fixed game keys, read only
##   Interface      Interface size 75-150 % and Text size 100-150 % (F2)
##   Accessibility  Reduced effects; Minigame speed 100 / 85 / 70 / 50 % (penalty free)
##   Audio          Master / Effects / Ambience volume (VolumePanel)
##   Automation     none yet (no automatic drinking exists, so its settings are absent)
## Not yet present because their systems don't exist: animation speeds (combat has only the
## designer value CombatConfig.animation_speed_scale), visual equivalents for audio cues, and the
## automation settings (auto-drink container preference, automatic implement drinking, minimum
## reservoir reserve).
##
## Every setting is saved by the store that owns it, the moment it changes:
## AccessibilitySettings (user://accessibility.cfg), Audio (user://audio_settings.cfg),
## CraftSettings (user://crafting_settings.cfg) and HotbarState (user://hotbar.cfg). This screen
## holds no state of its own; refresh() re-reads every store when the screen is shown.

## Back (or Escape) was pressed.
signal back_requested
## Rebind hotbar keys was pressed (the pause menu closes and starts the hotbar's rebind mode).
signal rebind_requested

const CATEGORIES: Array[StringName] = [&"gameplay", &"controls", &"interface", &"accessibility", &"audio", &"automation"]
const TITLES := {
	&"gameplay": "Gameplay",
	&"controls": "Controls",
	&"interface": "Interface",
	&"accessibility": "Accessibility",
	&"audio": "Audio",
	&"automation": "Automation",
}
## The line a category with no settings yet shows.
const EMPTY_NOTES := {
	&"gameplay": "No gameplay settings yet.",
	&"automation": "No automation settings yet.",
}
## Readable names for the fixed game keys (InputMap actions), in display order. Actions not
## listed show under their own name; ui_* and debug_* actions never show.
const GAME_KEYS := {
	&"move_up": "Move up",
	&"move_down": "Move down",
	&"move_left": "Move left",
	&"move_right": "Move right",
	&"sprint": "Sprint",
	&"primary_action": "Use / attack",
	&"secondary_action": "Secondary use",
	&"interact": "Interact",
	&"toggle_inventory": "Pack",
	&"zoom_in": "Zoom in",
	&"zoom_out": "Zoom out",
	&"camera_look": "Look around (hold)",
	&"combat_cancel": "Cancel (combat)",
	&"hotbar_row_up": "Hotbar: scroll rows up",
	&"hotbar_row_down": "Hotbar: scroll rows down",
}
const SPEED_CONFIG := CraftRules.CONFIG_DIR + "minigame_speed.tres"

## The category showing.
var category: StringName = &"gameplay"
## Category id -> its tab button / its page.
var tabs: Dictionary[StringName, Button] = {}
var pages: Dictionary[StringName, Control] = {}
## The controls, exposed for tests and the pause menu.
var volume: VolumePanel
var ui_scale_slider: HSlider
var text_scale_slider: HSlider
var reduced_effects: CheckButton
## Minigame speed choice (share of normal speed) -> its button.
var speed_buttons: Dictionary[float, Button] = {}
var rebind_button: Button
var reset_keys_button: Button
var back_button: Button

var _window: UiFrame
var _scroll: ScrollContainer
var _page_title: Label
var _hotbar_keys: GridContainer
var _rebind_note: Label
var _speed_config: CraftSpeedConfig
## Callables that copy a store's value into its control (refresh()).
var _syncs: Array[Callable] = []


func _init() -> void:
	name = "Settings"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_config = load(SPEED_CONFIG) as CraftSpeedConfig if ResourceLoader.exists(SPEED_CONFIG) else null
	if _speed_config == null:
		_speed_config = CraftSpeedConfig.new()
	_build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_window()


## Shows a category (one of CATEGORIES).
func show_category(id: StringName) -> void:
	if not pages.has(id):
		return
	category = id
	for c: StringName in pages:
		pages[c].visible = c == id
		tabs[c].set_pressed_no_signal(c == id)
	_page_title.text = TITLES[id]
	_scroll.scroll_vertical = 0
	refresh()


## True when a category holds at least one setting (false: it shows its "none yet" line).
func category_has_settings(id: StringName) -> bool:
	return not EMPTY_NOTES.has(id)


## Copies every store's current value into its control (the screen keeps no state of its own),
## and shows the hotbar's Rebind only when a hotbar is on screen to rebind.
func refresh() -> void:
	for sync in _syncs:
		sync.call()
	_fill_hotbar_keys()
	var can_rebind := has_rebind_target.call() as bool if has_rebind_target.is_valid() else false
	rebind_button.visible = can_rebind
	_rebind_note.visible = not can_rebind


## Set by the pause menu: returns whether a hotbar is on screen to rebind.
var has_rebind_target: Callable


# --- Layout ------------------------------------------------------------------------------------

func _fit_window() -> void:
	if _window == null:
		return
	var room := size - Vector2(UiTokens.SETTINGS_MARGIN, UiTokens.SETTINGS_MARGIN) * 2.0
	var s := Vector2(minf(UiTokens.SETTINGS_WINDOW.x, room.x), minf(UiTokens.SETTINGS_WINDOW.y, room.y))
	s = s.max(_window.get_combined_minimum_size())
	_window.size = s
	_window.position = ((size - s) * 0.5).floor()


func _build() -> void:
	_window = UiFrame.new()
	_window.name = "Window"
	add_child(_window)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_L)
	_window.add_child(col)

	var title := Label.new()
	title.text = "Settings"
	title.theme_type_variation = &"DisplayTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	col.add_child(body)

	var tab_col := VBoxContainer.new()
	tab_col.name = "Categories"
	tab_col.custom_minimum_size = Vector2(UiTokens.SETTINGS_TAB_WIDTH, 0)
	tab_col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	body.add_child(tab_col)
	var group := ButtonGroup.new()
	for id in CATEGORIES:
		var tab := Button.new()
		tab.name = "Tab_%s" % id
		tab.text = TITLES[id]
		tab.theme_type_variation = &"TabButton"
		tab.toggle_mode = true
		tab.button_group = group
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(show_category.bind(id))
		tab_col.add_child(tab)
		tabs[id] = tab

	body.add_child(_vrule())

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", UiTokens.SPACE_M)
	body.add_child(right)
	_page_title = Label.new()
	_page_title.theme_type_variation = &"HeadingLabel"
	right.add_child(_page_title)
	_scroll = ScrollContainer.new()
	_scroll.name = "Page"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(stack)
	for id in CATEGORIES:
		var page := VBoxContainer.new()
		page.name = "Page_%s" % id
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", UiTokens.SPACE_L)
		stack.add_child(page)
		pages[id] = page
	_build_gameplay(pages[&"gameplay"])
	_build_controls(pages[&"controls"])
	_build_interface(pages[&"interface"])
	_build_accessibility(pages[&"accessibility"])
	_build_audio(pages[&"audio"])
	_build_automation(pages[&"automation"])

	col.add_child(_hrule())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", UiTokens.SPACE_L)
	col.add_child(foot)
	back_button = Button.new()
	back_button.name = "Back"
	back_button.text = "Back"
	back_button.theme_type_variation = &"SecondaryButton"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.custom_minimum_size = UiTokens.BUTTON_MIN
	back_button.pressed.connect(func() -> void: back_requested.emit())
	foot.add_child(back_button)
	var hint := Label.new()
	hint.text = "Esc: back. Settings are saved as you change them; the game stays paused."
	hint.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(hint)

	show_category(&"gameplay")


# --- Pages -------------------------------------------------------------------------------------

func _build_gameplay(page: VBoxContainer) -> void:
	page.add_child(_empty_note(&"gameplay"))


func _build_controls(page: VBoxContainer) -> void:
	page.add_child(_section("Hotbar keys"))
	page.add_child(_note("Keys belong to hotbar slots by position. Rebind closes this menu: point at a "
			+ "hotbar button and press a key to add it, Esc clears that button's keys, and Esc again or "
			+ "Done finishes."))
	_hotbar_keys = _key_grid("HotbarKeys")
	page.add_child(_hotbar_keys)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", UiTokens.SPACE_L)
	page.add_child(buttons)
	rebind_button = Button.new()
	rebind_button.name = "RebindKeys"
	rebind_button.text = "Rebind hotbar keys"
	rebind_button.focus_mode = Control.FOCUS_NONE
	rebind_button.custom_minimum_size = UiTokens.BUTTON_MIN
	rebind_button.pressed.connect(func() -> void: rebind_requested.emit())
	buttons.add_child(rebind_button)
	reset_keys_button = Button.new()
	reset_keys_button.name = "ResetKeys"
	reset_keys_button.text = "Reset hotbar keys"
	reset_keys_button.theme_type_variation = &"SecondaryButton"
	reset_keys_button.focus_mode = Control.FOCUS_NONE
	reset_keys_button.custom_minimum_size = UiTokens.BUTTON_MIN
	reset_keys_button.tooltip_text = "1-9 and 0 on the top row, Space for End Turn."
	reset_keys_button.pressed.connect(func() -> void:
		HotbarState.keybinds().reset()
		_fill_hotbar_keys())
	buttons.add_child(reset_keys_button)
	_rebind_note = _note("Rebinding happens on the hotbar, so it is available while the hotbar is on screen.")
	_rebind_note.name = "RebindNote"
	page.add_child(_rebind_note)

	page.add_child(_hrule())
	page.add_child(_section("Game keys"))
	page.add_child(_note("These keys are fixed for now."))
	var grid := _key_grid("GameKeys")
	page.add_child(grid)
	for action: StringName in _game_actions():
		_key_pair(grid, GAME_KEYS.get(action, String(action).replace("_", " ").capitalize()), _action_keys(action))


func _build_interface(page: VBoxContainer) -> void:
	page.add_child(_note("Interface size scales the HUD and menus; text size scales only the text. "
			+ "A size applies when you let go of its slider."))
	var grid := _setting_grid()
	page.add_child(grid)
	ui_scale_slider = _scale_row(grid, "UiScale", "Interface size", AccessibilitySettings.UI_SCALE_MIN,
			AccessibilitySettings.UI_SCALE_MAX, AccessibilitySettings.ui_scale, AccessibilitySettings.set_ui_scale)
	text_scale_slider = _scale_row(grid, "TextScale", "Text size", AccessibilitySettings.TEXT_SCALE_MIN,
			AccessibilitySettings.TEXT_SCALE_MAX, AccessibilitySettings.text_scale, AccessibilitySettings.set_text_scale)


func _build_accessibility(page: VBoxContainer) -> void:
	reduced_effects = CheckButton.new()
	reduced_effects.name = "ReducedEffects"
	reduced_effects.text = "Reduced effects"
	reduced_effects.focus_mode = Control.FOCUS_NONE
	reduced_effects.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reduced_effects.toggled.connect(AccessibilitySettings.set_reduced_effects)
	page.add_child(reduced_effects)
	page.add_child(_note("Interiors show a still outline instead of the moving glow, with near-instant fades."))
	_syncs.append(func() -> void: reduced_effects.set_pressed_no_signal(AccessibilitySettings.reduced_effects()))

	page.add_child(_hrule())
	page.add_child(_section("Minigame speed"))
	var row := HBoxContainer.new()
	row.name = "MinigameSpeed"
	row.add_theme_constant_override("separation", UiTokens.SPACE_M)
	page.add_child(row)
	var group := ButtonGroup.new()
	for option: float in _speed_config.speed_options:
		var b := Button.new()
		b.name = "Speed%d" % roundi(option * 100.0)
		b.text = "%d%%" % roundi(option * 100.0)
		b.theme_type_variation = &"ToggleButton"
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = UiTokens.SETTINGS_CHOICE
		b.pressed.connect(CraftSettings.set_minigame_speed.bind(option))
		row.add_child(b)
		speed_buttons[option] = b
	page.add_child(_note("Slows a crafting minigame and all its timers together. There is no XP, grade "
			+ "or record penalty. The same choice is in the crafting Guide."))
	_syncs.append(func() -> void:
		var current := CraftSettings.minigame_speed(_speed_config)
		for option: float in speed_buttons:
			speed_buttons[option].set_pressed_no_signal(is_equal_approx(option, current)))


func _build_audio(page: VBoxContainer) -> void:
	volume = VolumePanel.new()
	volume.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.add_child(volume)


func _build_automation(page: VBoxContainer) -> void:
	page.add_child(_empty_note(&"automation"))


# --- Hotbar and game keys ------------------------------------------------------------------------

func _fill_hotbar_keys() -> void:
	if _hotbar_keys == null:
		return
	for c in _hotbar_keys.get_children():
		_hotbar_keys.remove_child(c)
		c.queue_free()
	var kb := HotbarState.keybinds()
	var targets: Array[StringName] = []
	for t: StringName in kb.binds:
		if not kb.keys_for(t).is_empty():
			targets.append(t)
	targets.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ia := Keybinds.slot_index(a)
		var ib := Keybinds.slot_index(b)
		return (ia if ia >= 0 else 999) < (ib if ib >= 0 else 999))
	for t in targets:
		_key_pair(_hotbar_keys, Keybinds.target_label(t), kb.full_label(t))
	if targets.is_empty():
		_key_pair(_hotbar_keys, "No keys", "")


func _game_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for a: StringName in GAME_KEYS:
		if InputMap.has_action(a):
			out.append(a)
	for a: StringName in InputMap.get_actions():
		var s := String(a)
		# hotbar_* actions (the dock's tab keys and row scrolling) are listed with the hotbar keys
		# or are fixed; ui_* and debug_* never show.
		if not s.begins_with("ui_") and not s.begins_with("debug_") and not s.begins_with("hotbar_tab_") \
				and not out.has(a):
			out.append(a)
	return out


## Every key and mouse button of an action, readable ("W", "Left click", "Wheel up, =").
static func _action_keys(action: StringName) -> String:
	var parts := PackedStringArray()
	for e in InputMap.action_get_events(action):
		var t := ""
		if e is InputEventKey:
			var k := e as InputEventKey
			var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			var key := int(code)
			if k.shift_pressed:
				key |= KEY_MASK_SHIFT
			if k.ctrl_pressed:
				key |= KEY_MASK_CTRL
			if k.alt_pressed:
				key |= KEY_MASK_ALT
			t = Keybinds.key_label(key)
		elif e is InputEventMouseButton:
			t = {MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click",
					MOUSE_BUTTON_MIDDLE: "Middle click", MOUSE_BUTTON_WHEEL_UP: "Wheel up",
					MOUSE_BUTTON_WHEEL_DOWN: "Wheel down"}.get((e as InputEventMouseButton).button_index, "Mouse")
		if not t.is_empty() and not parts.has(t):
			parts.append(t)
	return ", ".join(parts)


# --- Pieces --------------------------------------------------------------------------------------

## Name, slider and "NN%" on one grid row. The value applies when the slider is let go, or at
## once for a key or wheel step, so the screen never resizes under the pointer mid-drag.
func _scale_row(grid: GridContainer, node_name: String, caption: String, lo: float, hi: float,
		read: Callable, apply: Callable) -> HSlider:
	var label := _row_label(caption)
	grid.add_child(label)
	var slider := HSlider.new()
	slider.name = node_name
	slider.min_value = lo
	slider.max_value = hi
	slider.step = AccessibilitySettings.SCALE_STEP
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(UiTokens.SETTINGS_SLIDER_WIDTH, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(slider)
	var pct := _value_label()
	grid.add_child(pct)
	var dragging := [false]
	var show := func(v: float) -> void: pct.text = "%d%%" % roundi(v * 100.0)
	slider.drag_started.connect(func() -> void: dragging[0] = true)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		dragging[0] = false
		apply.call(slider.value))
	slider.value_changed.connect(func(v: float) -> void:
		show.call(v)
		if not dragging[0]:
			apply.call(v))
	_syncs.append(func() -> void:
		if not dragging[0]:
			slider.set_value_no_signal(read.call())
			show.call(slider.value))
	slider.set_value_no_signal(read.call())
	show.call(slider.value)
	return slider


func _setting_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_M)
	return grid


## A grid of name / key pairs, two pairs a row.
func _key_grid(node_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_XL)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_XS)
	return grid


func _key_pair(grid: GridContainer, what: String, keys: String) -> void:
	var name_label := Label.new()
	name_label.text = what
	name_label.custom_minimum_size = Vector2(UiTokens.SETTINGS_KEY_NAME_WIDTH, 0)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_child(name_label)
	var key_label := Label.new()
	key_label.text = keys if not keys.is_empty() else "-"
	key_label.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_BOLD))
	key_label.add_theme_color_override("font_color", UiTokens.GOLD)
	key_label.custom_minimum_size = Vector2(UiTokens.SETTINGS_KEY_WIDTH, 0)
	key_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	key_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_child(key_label)


func _row_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(UiTokens.SETTINGS_LABEL_WIDTH, 0)
	return l


func _value_label() -> Label:
	var l := Label.new()
	l.custom_minimum_size = Vector2(UiTokens.SETTINGS_VALUE_WIDTH, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_BOLD))
	return l


func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"SectionLabel"
	return l


## A line of explanation: body size (dense text drops under 12 px at 1280x720), dim colour.
func _note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(UiTokens.SETTINGS_SLIDER_WIDTH, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _empty_note(id: StringName) -> Label:
	var l := _note(EMPTY_NOTES[id])
	l.name = "NoneYet"
	return l


func _hrule() -> Control:
	var r := ColorRect.new()
	r.color = UiTokens.PAUSE_RULE
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _vrule() -> Control:
	var r := ColorRect.new()
	r.color = UiTokens.PAUSE_RULE
	r.custom_minimum_size = Vector2(1, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
