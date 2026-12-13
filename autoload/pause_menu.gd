extends CanvasLayer
## The pause menu (autoload PauseMenu). Escape opens it from anywhere in the game, including the
## middle of a crafting minigame or a combat turn, and Escape or Resume closes it.
##
## While it is open the whole SceneTree is paused: movement, enemies, timers, tweens, the cave-in
## countdown, minigame clocks, everything that is not PROCESS_MODE_ALWAYS. Only this menu and the
## Audio autoload (so the sliders can be heard) keep running.
##
## It holds the sound settings (VolumePanel: Master, Effects, Ambience) and Quit game.
##
## Escape is shared. Whoever uses it for something closer at hand gets it first and marks it
## handled, and the menu only opens on an Escape nobody took:
## - hotbar rebind mode takes every key in _input (Escape clears the pointed-at button's keys);
## - the crafting screen closes its Guide or, on its home page, itself (_unhandled_key_input);
## - the shop stall, the UI preview, the open pack and an open tutorial window close themselves.
## Autoloads sit before the map in the tree, so this node sees unhandled input last.

signal opened
signal closed

const LAYER := 120

var _root: Control
var _resume: Button
var _quit: Button
var volume: VolumePanel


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


## Closes the menu and lets the game run again.
func close() -> void:
	if not is_open():
		return
	_root.visible = false
	get_tree().paused = false
	closed.emit()


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func quit_game() -> void:
	close()
	Audio.silence_and_quit()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_escape(event):
		return
	get_viewport().set_input_as_handled()
	toggle()


static func _is_escape(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	return k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_ESCAPE


func _build() -> void:
	_root = Control.new()
	_root.name = "PauseMenu"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply(_root)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.04, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)

	var frame := UiFrame.new()
	frame.name = "Window"
	frame.custom_minimum_size = Vector2(620, 0)
	centre.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_L)
	frame.add_child(col)

	var title := Label.new()
	title.text = "Paused"
	title.theme_type_variation = &"DisplayTitle"
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_resume = Button.new()
	_resume.name = "Resume"
	_resume.text = "Resume"
	_resume.focus_mode = Control.FOCUS_NONE
	_resume.custom_minimum_size = Vector2(260, 52)
	_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_resume.pressed.connect(close)
	col.add_child(_resume)

	col.add_child(_rule())
	var sound := Label.new()
	sound.text = "Sound"
	sound.theme_type_variation = &"SectionLabel"
	col.add_child(sound)
	volume = VolumePanel.new()
	volume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(volume)
	col.add_child(_rule())
	var reduced := CheckButton.new()
	reduced.name = "ReducedEffects"
	reduced.text = "Reduced effects"
	reduced.tooltip_text = "Interiors show a still outline instead of the moving glow, with near-instant fades."
	reduced.focus_mode = Control.FOCUS_NONE
	reduced.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reduced.button_pressed = AccessibilitySettings.reduced_effects()
	reduced.toggled.connect(AccessibilitySettings.set_reduced_effects)
	col.add_child(reduced)
	col.add_child(_rule())

	_quit = Button.new()
	_quit.name = "QuitGame"
	_quit.text = "Quit game"
	_quit.theme_type_variation = &"SecondaryButton"
	_quit.focus_mode = Control.FOCUS_NONE
	_quit.custom_minimum_size = Vector2(260, 48)
	_quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_quit.pressed.connect(quit_game)
	col.add_child(_quit)

	var hint := Label.new()
	hint.text = "Esc: resume"
	hint.theme_type_variation = &"DenseLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(UiTokens.GOLD, 0.35)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
