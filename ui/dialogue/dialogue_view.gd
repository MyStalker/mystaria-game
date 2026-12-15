class_name DialogueView
extends Control
## The two-portrait dialogue screen (native 1920x1080): left portrait, the dialogue panel, right
## portrait, anchored to the bottom centre so wider screens keep the group together. Shows what
## a DialogueRunner says; it decides nothing.
##
## Input while open: E / Enter / Space or a click on the panel advance a line; with choices up,
## 1-9 pick one directly, arrows move focus and E / Enter pick the focused one. Escape closes
## the conversation when `closable` (the owner treats that as leaving).

signal closed

var runner: DialogueRunner
var panel: UiDialoguePanel
var left_portrait: UiDialoguePortrait
var right_portrait: UiDialoguePortrait
var text_label: Label
var choice_box: VBoxContainer
var continue_label: Label
var closable := true
var _row: HBoxContainer
## The speaker last shown on each side, so the listener keeps their last expression.
var _side_state := { &"left": {}, &"right": {} }


func _init() -> void:
	name = "DialogueView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.color = UiTokens.DIALOGUE_SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_on_panel_clicked())
	add_child(scrim)
	var anchor := Control.new()
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor.offset_bottom = -UiTokens.DIALOGUE_SCREEN_MARGIN
	add_child(anchor)
	_row = HBoxContainer.new()
	_row.name = "Composition"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", UiTokens.DIALOGUE_GAP)
	_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor.add_child(_row)
	left_portrait = UiDialoguePortrait.new(&"left")
	left_portrait.name = "LeftPortrait"
	left_portrait.size_flags_vertical = Control.SIZE_SHRINK_END
	_row.add_child(left_portrait)
	panel = UiDialoguePanel.new()
	panel.name = "Panel"
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	panel.custom_minimum_size = UiTokens.DIALOGUE_PANEL_MIN
	panel.clicked.connect(_on_panel_clicked)
	_row.add_child(panel)
	right_portrait = UiDialoguePortrait.new(&"right")
	right_portrait.name = "RightPortrait"
	right_portrait.size_flags_vertical = Control.SIZE_SHRINK_END
	_row.add_child(right_portrait)

	text_label = Label.new()
	text_label.name = "Text"
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.add_theme_font_override("font", UiTheme.ui_font())
	text_label.add_theme_font_size_override("font_size", UiTokens.FONT_DIALOGUE)
	text_label.add_theme_color_override("font_color", UiTokens.TEXT)
	panel.body.add_child(text_label)
	choice_box = VBoxContainer.new()
	choice_box.name = "Choices"
	choice_box.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	panel.body.add_child(choice_box)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.body.add_child(spacer)
	continue_label = Label.new()
	continue_label.name = "Continue"
	continue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	continue_label.theme_type_variation = &"DenseLabel"
	continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_label.text = "E / Enter: continue"
	panel.body.add_child(continue_label)
	left_portrait.visible = false
	right_portrait.visible = false


## Shows a conversation. Starts the runner if it is not running yet.
func open(p_runner: DialogueRunner) -> void:
	if runner != null:
		for pair in [[runner.line_shown, _on_line], [runner.choices_shown, _on_choices], [runner.finished, _on_finished]]:
			if pair[0].is_connected(pair[1]):
				pair[0].disconnect(pair[1])
	runner = p_runner
	_side_state = { &"left": {}, &"right": {} }
	# Both portraits from the start: the first speaker on each side, neutral.
	for sid: StringName in runner.def.speakers:
		var s: Dictionary = runner.def.speakers[sid]
		if _side_state[s.side].is_empty():
			_side_state[s.side] = { "portrait": s.portrait, "name": s.name, "expression": &"neutral" }
	runner.line_shown.connect(_on_line)
	runner.choices_shown.connect(_on_choices)
	runner.finished.connect(_on_finished)
	visible = true
	if not runner.is_running():
		runner.start()
	elif runner.awaiting_choice():
		_on_choices(runner.current_choices())
	else:
		_on_line(runner.current_line())


func close() -> void:
	if runner != null and runner.is_running():
		runner.stop()
		return  # _on_finished finishes closing.
	_finish_close()


func is_open() -> bool:
	return visible and runner != null and runner.is_running()


func choice_rows() -> Array[UiDialogueChoice]:
	var out: Array[UiDialogueChoice] = []
	for c in choice_box.get_children():
		if c is UiDialogueChoice and not c.is_queued_for_deletion():
			out.append(c)
	return out


# --- Runner events ------------------------------------------------------------------------------

func _on_line(line: Dictionary) -> void:
	if line.is_empty():
		return
	_side_state[line.side] = { "portrait": line.portrait, "name": line.name, "expression": line.expression }
	_refresh_portraits(line.side)
	panel.set_speaker(line.name, line.side)
	text_label.text = line.text
	text_label.visible = true
	_clear_choices()
	continue_label.visible = true


func _on_choices(choices: Array) -> void:
	_clear_choices()
	continue_label.visible = false
	# The last line stays above the choices; the player is the one answering.
	var i := 0
	for c: Dictionary in choices:
		var row := UiDialogueChoice.new(i, c)
		row.name = "Choice%d" % (i + 1)
		row.chosen.connect(_on_row_chosen)
		choice_box.add_child(row)
		i += 1
	var rows := choice_rows()
	if not rows.is_empty() and is_inside_tree():
		rows[0].grab_focus.call_deferred()


func _on_finished() -> void:
	_finish_close()


func _finish_close() -> void:
	visible = false
	_clear_choices()
	closed.emit()


func _refresh_portraits(active_side: StringName) -> void:
	for pair in [[left_portrait, &"left"], [right_portrait, &"right"]]:
		var p: UiDialoguePortrait = pair[0]
		var st: Dictionary = _side_state[pair[1]]
		if st.is_empty():
			p.visible = false
			continue
		p.show_speaker(st.portrait, st.name, st.expression)
		p.active = pair[1] == active_side


func _clear_choices() -> void:
	for c in choice_box.get_children():
		choice_box.remove_child(c)
		c.queue_free()


func _on_row_chosen(index: int) -> void:
	if runner != null:
		runner.choose(index)


func _on_panel_clicked() -> void:
	if runner != null and runner.is_running() and not runner.awaiting_choice():
		runner.advance()


# --- Input ----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed(&"ui_cancel"):
		if closable:
			get_viewport().set_input_as_handled()
			close()
		return
	if runner.awaiting_choice():
		if event is InputEventKey and event.pressed and not event.echo:
			var n: int = event.keycode - KEY_1
			if n >= 0 and n < 9 and n < choice_rows().size():
				get_viewport().set_input_as_handled()
				runner.choose(n)
				return
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
			get_viewport().set_input_as_handled()
			var rows := choice_rows()
			var pick := 0
			for r in rows:
				if r.has_focus():
					pick = r.index
			runner.choose(pick)
		return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		runner.advance()
