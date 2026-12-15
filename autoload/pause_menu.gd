extends CanvasLayer
## The pause menu (autoload PauseMenu). Escape opens it from anywhere in the game, including the
## middle of a crafting minigame or a combat turn, and Escape or Resume closes it.
##
## While it is open the whole SceneTree is paused: movement, enemies, timers, tweens, the cave-in
## countdown, minigame clocks, everything that is not PROCESS_MODE_ALWAYS. Only this menu and the
## Audio autoload (so the sliders can be heard) keep running.
##
## It shows Resume, Settings and Quit game. Settings opens the settings screen (SettingsScreen,
## S06: gameplay, controls, interface, accessibility, audio, automation) in place of the menu; the
## game stays paused while it is open, and Escape or Back returns to the menu. The sound sliders,
## Reduced effects, the UI and text scales (F2), the minigame speed and the hotbar keys live there.
##
## Escape is shared. Whoever uses it for something closer at hand gets it first and marks it
## handled, and the menu only opens on an Escape nobody took:
## - hotbar rebind mode takes every key in _input (Escape clears the pointed-at button's keys);
## - the crafting screen closes its Guide or, on its home page, itself (_unhandled_key_input);
## - the shop stall, the UI preview, the open pack and an open tutorial window close themselves.
## Autoloads sit before the map in the tree, so this node sees unhandled input last. Inside the
## menu, Escape first closes the settings screen, then the menu.

signal opened
signal closed

const LAYER := 120

var _root: Control
var _menu: Control
var _resume: Button
var _settings_button: Button
var _quit: Button
## The settings screen (S06), and shortcuts to its sound sliders and its UI and text scale
## sliders (F2).
var settings: SettingsScreen
var volume: VolumePanel
var ui_scale_slider: HSlider
var text_scale_slider: HSlider


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root != null and _root.visible


## Opens the menu and freezes the game.
func open() -> void:
	if is_open():
		return
	_root.visible = true
	get_tree().paused = true
	opened.emit()


## Closes the menu (and the settings screen) and lets the game run again.
func close() -> void:
	if not is_open():
		return
	_show_settings(false)
	_root.visible = false
	get_tree().paused = false
	closed.emit()


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


## True while the settings screen shows (the game is paused under it).
func settings_open() -> bool:
	return is_open() and settings.visible


## Opens the settings screen (pausing first if needed), on `category` or the one shown last.
func open_settings(category: StringName = &"") -> void:
	open()
	_show_settings(true)
	settings.show_category(category if category != &"" else settings.category)


## Back from the settings screen to the menu; the game stays paused.
func close_settings() -> void:
	_show_settings(false)


## The hotbar on screen to rebind, or null (none in the world, or hidden by a full screen).
func rebind_target() -> Node:
	for n in get_tree().root.find_children("*", "HudHotbar", true, false):
		var bar := n as Control
		if bar != null and bar.is_visible_in_tree() and bar.has_method("start_rebind"):
			return bar
	return null


## Settings > Controls > Rebind hotbar keys: closes the menu and starts the hotbar's rebind mode
## (its own banner, Done button and Escape handling take over from there).
func start_hotbar_rebind() -> void:
	var bar := rebind_target()
	if bar == null:
		return
	close()
	bar.start_rebind()


func quit_game() -> void:
	close()
	Audio.silence_and_quit()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_escape(event):
		return
	get_viewport().set_input_as_handled()
	if settings_open():
		close_settings()
	else:
		toggle()


static func _is_escape(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	return k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_ESCAPE


func _build() -> void:
	_root = UiScaleRoot.new()
	_root.name = "PauseMenu"
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply(_root)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = UiTokens.PAUSE_DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var centre := CenterContainer.new()
	centre.name = "Menu"
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	_menu = centre

	var frame := UiFrame.new()
	frame.name = "Window"
	frame.custom_minimum_size = Vector2(UiTokens.PAUSE_WINDOW_WIDTH, 0)
	centre.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_L)
	frame.add_child(col)

	var title := Label.new()
	title.text = "Paused"
	title.theme_type_variation = &"DisplayTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_resume = _menu_button(col, "Resume", "Resume", &"")
	_resume.pressed.connect(close)
	_settings_button = _menu_button(col, "Settings", "Settings", &"")
	_settings_button.pressed.connect(open_settings)
	col.add_child(_rule())
	_quit = _menu_button(col, "QuitGame", "Quit game", &"SecondaryButton")
	_quit.pressed.connect(quit_game)

	var hint := Label.new()
	hint.text = "Esc: resume"
	hint.theme_type_variation = &"DenseLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)

	settings = SettingsScreen.new()
	settings.has_rebind_target = func() -> bool: return rebind_target() != null
	settings.back_requested.connect(close_settings)
	settings.rebind_requested.connect(start_hotbar_rebind)
	_root.add_child(settings)
	volume = settings.volume
	ui_scale_slider = settings.ui_scale_slider
	text_scale_slider = settings.text_scale_slider
	_show_settings(false)


func _show_settings(on: bool) -> void:
	if settings == null:
		return
	settings.visible = on
	_menu.visible = not on
	if on:
		settings.refresh()


func _menu_button(col: VBoxContainer, node_name: String, text: String, variation: StringName) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.theme_type_variation = variation
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = UiTokens.PAUSE_BUTTON
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(b)
	return b


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = UiTokens.PAUSE_RULE
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
