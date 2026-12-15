class_name UiDialogueChoice
extends PanelContainer
## One answer row in the dialogue panel: number key, symbols, then the live text (24 px Source
## Sans 3). Quest choices are yellow with "!" or "?"; temporary choices violet with their mark
## until chosen once; yellow wins and keeps both symbols (approved rules, see DialogueRunner).
## No choice-button art is approved yet, so rows are a flat placeholder: a soft wash on hover,
## a coloured edge on the left, an ivory outline on keyboard focus.

signal chosen(index: int)

var index := 0
var choice: Dictionary = {}
var highlight: StringName = DialogueRunner.HIGHLIGHT_NONE
var number_label: Label
var text_label: Label
var symbols: HBoxContainer
var _hover := false
var _down := false


func _init(p_index: int = 0, p_choice: Dictionary = {}) -> void:
	index = p_index
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size.y = UiTokens.DIALOGUE_CHOICE_MIN_HEIGHT
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	add_child(row)
	number_label = Label.new()
	number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number_label.custom_minimum_size.x = UiTokens.SPACE_XL
	number_label.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	number_label.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	number_label.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	number_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(number_label)
	symbols = HBoxContainer.new()
	symbols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbols.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	row.add_child(symbols)
	text_label = Label.new()
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_label.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	text_label.add_theme_font_size_override("font_size", UiTokens.FONT_DIALOGUE)
	row.add_child(text_label)
	mouse_entered.connect(func() -> void: _hover = true; _restyle())
	mouse_exited.connect(func() -> void: _hover = false; _down = false; _restyle())
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	set_choice(p_choice)


## Shows a choice as resolved by DialogueRunner.resolve_choice (text, highlight, symbols).
func set_choice(c: Dictionary) -> void:
	choice = c
	highlight = c.get("highlight", DialogueRunner.HIGHLIGHT_NONE)
	number_label.text = str(index + 1)
	text_label.text = c.get("text", "")
	for s in symbols.get_children():
		s.queue_free()
	for s: StringName in c.get("symbols", []):
		symbols.add_child(UiDialogueSymbol.new(s))
	symbols.visible = not c.get("symbols", []).is_empty()
	_restyle()


func text_color() -> Color:
	match highlight:
		DialogueRunner.HIGHLIGHT_QUEST:
			return UiTokens.QUEST
		DialogueRunner.HIGHLIGHT_TEMPORARY:
			return UiTokens.TEMPORARY_DIALOGUE
	return UiTokens.TEXT


func _restyle() -> void:
	if text_label == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	if _down:
		sb.bg_color = UiTokens.DIALOGUE_CHOICE_PRESSED
	elif _hover or has_focus():
		sb.bg_color = UiTokens.DIALOGUE_CHOICE_HOVER
	sb.set_corner_radius_all(6)
	sb.content_margin_left = UiTokens.SPACE_M
	sb.content_margin_right = UiTokens.SPACE_M
	sb.content_margin_top = UiTokens.SPACE_XS
	sb.content_margin_bottom = UiTokens.SPACE_XS
	if highlight != DialogueRunner.HIGHLIGHT_NONE or _hover or has_focus():
		sb.border_width_left = 3
		sb.border_color = text_color() if highlight != DialogueRunner.HIGHLIGHT_NONE else UiTokens.GOLD
	add_theme_stylebox_override("panel", sb)
	var col := text_color()
	if _hover and highlight == DialogueRunner.HIGHLIGHT_NONE:
		col = Color.WHITE
	text_label.add_theme_color_override("font_color", col)
	queue_redraw()


func _draw() -> void:
	# Static outline (no glow, so reduced-effects mode needs nothing); ivory, because violet on a
	# choice already means "temporary".
	if has_focus():
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = UiTokens.DIALOGUE_FOCUS_RING
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(6)
		draw_style_box(ring, Rect2(Vector2.ZERO, size))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
			_restyle()
		elif _down:
			_down = false
			_restyle()
			chosen.emit(index)
		accept_event()
	elif event.is_action_pressed(&"ui_accept"):
		accept_event()
		chosen.emit(index)
