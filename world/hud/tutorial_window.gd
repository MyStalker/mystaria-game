class_name HudTutorialWindow
extends UiFrame
## A tutorial in a proper window: the dark watercolor frame with the gold border, the title in the
## display face, a wrapped body in the UI face and a "Got it" button. Shown by Hud.show_tutorial()
## at the top centre of the screen, clear of the minimap and the hotbar. Body text may use BBCode
## ([b], [color]) for keys and names.
##
## Closes on its button, on Escape (Hud), or by itself after `seconds` when that is above 0. It
## never takes the mouse away from the world outside its own rect.

signal dismissed

const WIDTH := 640.0
const TOP := 200.0

var _title: Label
var _body: RichTextLabel
var _time_left := 0.0


func _init() -> void:
	super(true)
	name = "TutorialWindow"
	custom_minimum_size.x = WIDTH * UiTheme.text_scale()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	add_child(col)
	_title = Label.new()
	_title.theme_type_variation = &"DisplayTitle"
	_title.add_theme_font_size_override("font_size", UiTheme.font_px(26))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	var rule := ColorRect.new()
	rule.color = Color(UiTokens.GOLD, 0.45)
	rule.custom_minimum_size = Vector2(0, 1)
	col.add_child(rule)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = WIDTH * UiTheme.text_scale() - 2.0 * UiTokens.SPACE_XXL
	_body.add_theme_font_override("normal_font", UiTheme.ui_font())
	_body.add_theme_font_override("bold_font", UiTheme.ui_font(UiTheme.WGHT_BOLD))
	# Sizes go through font_px so the text scale setting (F2) applies to each new window.
	_body.add_theme_font_size_override("normal_font_size", UiTheme.font_px(18))
	_body.add_theme_font_size_override("bold_font_size", UiTheme.font_px(18))
	_body.add_theme_color_override("default_color", UiTokens.TEXT)
	_body.add_theme_constant_override("line_separation", 2)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_body)
	var ok := Button.new()
	ok.name = "GotIt"
	ok.text = "Got it"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = UiTokens.BUTTON_MIN
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(dismiss)
	col.add_child(ok)


## Fills and shows the window. `seconds` > 0 closes it by itself after that long.
func open(title: String, body: String, seconds: float = 0.0) -> void:
	_title.text = title
	_body.text = body
	_time_left = seconds
	visible = true
	_place.call_deferred()


func title_text() -> String:
	return _title.text


func body_text() -> String:
	return _body.get_parsed_text()


func dismiss() -> void:
	if not visible:
		return
	visible = false
	dismissed.emit()
	queue_free()


func _place() -> void:
	var parent := get_parent_control()
	if parent == null:
		return
	reset_size()
	position = Vector2(roundf((parent.size.x - size.x) * 0.5), TOP)


func _process(delta: float) -> void:
	if _time_left > 0.0:
		_time_left -= delta
		if _time_left <= 0.0:
			dismiss()
