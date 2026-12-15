class_name DevTheme
extends RefCounted
## Plain, functional styling for developer tools (S12): the F10 test and debug panel and the UI
## preview's tool bar. Same rule as the crafting screen's developer drawer (CraftDevButton): flat
## boxes in the palette's night and indigo, a gold edge on what is pressed or focused, the UI face
## at the dense size, and no painted watercolor art, so a tester never mistakes a developer control
## for a player-facing one. Built from UiTokens; native 1920x1080.
##
## Types on top of the plain Godot types it styles (Panel, Button, CheckBox, LineEdit, SpinBox,
## TabContainer, Label, ScrollBar):
##   DevHeading  gold section heading
##   DevNote     dimmed wrapped note
##   DevMessage  the panel's result line (hint colour)

static var _cached: Theme


## The shared developer theme (built once).
static func theme() -> Theme:
	if _cached == null:
		_cached = build()
	return _cached


static func apply(root: Control) -> void:
	root.theme = theme()


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = UiTheme.ui_font()
	t.default_font_size = UiTokens.FONT_DENSE
	_panels(t)
	_buttons(t)
	_fields(t)
	_tabs(t)
	_labels(t)
	_scroll(t)
	return t


static func flat(bg: Color, radius: int = UiTokens.DEV_RADIUS, border: Color = Color.TRANSPARENT,
		margin: float = UiTokens.SPACE_S) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(1)
	return sb


static func _panels(t: Theme) -> void:
	var panel := flat(UiTokens.DEV_PANEL_BG, UiTokens.DEV_RADIUS, UiTokens.DEV_EDGE, UiTokens.SPACE_L)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	var tip := flat(UiTokens.NIGHT, UiTokens.DEV_RADIUS, UiTokens.DEV_EDGE, UiTokens.SPACE_S)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", UiTokens.TEXT)
	t.set_font_size("font_size", "TooltipLabel", UiTokens.FONT_DENSE)


static func _button_boxes(t: Theme, type: String) -> void:
	var states := {
		"normal": Color(UiTokens.INDIGO, 0.95),
		"hover": UiTokens.TWILIGHT,
		"pressed": UiTokens.TWILIGHT.lightened(0.15),
		"hover_pressed": UiTokens.TWILIGHT.lightened(0.2),
		"disabled": Color(UiTokens.INDIGO, 0.4),
	}
	for s: String in states:
		var border := UiTokens.GOLD if s.contains("pressed") else UiTokens.DEV_EDGE
		var sb := flat(states[s], UiTokens.DEV_RADIUS, border, UiTokens.SPACE_S)
		sb.content_margin_top = UiTokens.SPACE_XS
		sb.content_margin_bottom = UiTokens.SPACE_XS
		t.set_stylebox(s, type, sb)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = UiTokens.GOLD
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(UiTokens.DEV_RADIUS)
	t.set_stylebox("focus", type, focus)
	t.set_color("font_color", type, UiTokens.TEXT)
	t.set_color("font_hover_color", type, UiTokens.TEXT)
	t.set_color("font_focus_color", type, UiTokens.TEXT)
	t.set_color("font_pressed_color", type, UiTokens.GOLD)
	t.set_color("font_hover_pressed_color", type, UiTokens.GOLD)
	t.set_color("font_disabled_color", type, UiTokens.TEXT_DISABLED)


static func _buttons(t: Theme) -> void:
	_button_boxes(t, "Button")
	t.set_constant("h_separation", "Button", UiTokens.SPACE_S)
	# Check boxes keep Godot's own box glyph (plain on purpose) on a transparent row.
	var none := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(s, "CheckBox", none)
	t.set_color("font_color", "CheckBox", UiTokens.TEXT)
	t.set_color("font_hover_color", "CheckBox", UiTokens.GOLD)
	t.set_color("font_pressed_color", "CheckBox", UiTokens.TEXT)


static func _fields(t: Theme) -> void:
	var field := flat(UiTokens.NIGHT, UiTokens.DEV_RADIUS, UiTokens.DEV_EDGE, UiTokens.SPACE_S)
	field.content_margin_top = UiTokens.SPACE_XS
	field.content_margin_bottom = UiTokens.SPACE_XS
	var focused := field.duplicate() as StyleBoxFlat
	focused.border_color = UiTokens.GOLD
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", focused)
	t.set_stylebox("read_only", "LineEdit", field)
	t.set_color("font_color", "LineEdit", UiTokens.TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(UiTokens.TEXT_DIM, 0.6))
	t.set_color("caret_color", "LineEdit", UiTokens.GOLD)
	t.set_color("selection_color", "LineEdit", Color(UiTokens.TWILIGHT, 0.8))
	# SpinBox arrows: Godot's own, tinted to the text colour.
	t.set_color("up_icon_modulate", "SpinBox", UiTokens.TEXT)
	t.set_color("down_icon_modulate", "SpinBox", UiTokens.TEXT)


static func _tabs(t: Theme) -> void:
	t.set_stylebox("panel", "TabContainer", flat(Color(UiTokens.NIGHT, 0.6), UiTokens.DEV_RADIUS,
		UiTokens.DEV_EDGE, UiTokens.SPACE_M))
	var sel := flat(UiTokens.TWILIGHT, UiTokens.DEV_RADIUS, UiTokens.GOLD, UiTokens.SPACE_M)
	var unsel := flat(Color(UiTokens.INDIGO, 0.9), UiTokens.DEV_RADIUS, UiTokens.DEV_EDGE, UiTokens.SPACE_M)
	var hover := flat(Color(UiTokens.TWILIGHT, 0.7), UiTokens.DEV_RADIUS, UiTokens.DEV_EDGE, UiTokens.SPACE_M)
	for sb: StyleBoxFlat in [sel, unsel, hover]:
		sb.content_margin_top = UiTokens.SPACE_XS
		sb.content_margin_bottom = UiTokens.SPACE_XS
		sb.corner_radius_bottom_left = 0
		sb.corner_radius_bottom_right = 0
	t.set_stylebox("tab_selected", "TabContainer", sel)
	t.set_stylebox("tab_unselected", "TabContainer", unsel)
	t.set_stylebox("tab_hovered", "TabContainer", hover)
	t.set_color("font_selected_color", "TabContainer", UiTokens.GOLD)
	t.set_color("font_unselected_color", "TabContainer", UiTokens.TEXT_DIM)
	t.set_color("font_hovered_color", "TabContainer", UiTokens.TEXT)
	t.set_font_size("font_size", "TabContainer", UiTokens.FONT_DENSE)
	t.set_constant("side_margin", "TabContainer", 0)


static func _labels(t: Theme) -> void:
	t.set_color("font_color", "Label", UiTokens.TEXT)
	t.set_font_size("font_size", "Label", UiTokens.FONT_DENSE)
	t.set_type_variation("DevTitle", "Label")
	t.set_font("font", "DevTitle", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	t.set_font_size("font_size", "DevTitle", UiTokens.FONT_BODY)
	t.set_type_variation("DevHeading", "Label")
	t.set_font("font", "DevHeading", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	t.set_color("font_color", "DevHeading", UiTokens.GOLD)
	t.set_type_variation("DevNote", "Label")
	t.set_color("font_color", "DevNote", UiTokens.TEXT_DIM)
	t.set_font_size("font_size", "DevNote", UiTokens.FONT_DENSE - 2)
	t.set_type_variation("DevMessage", "Label")
	t.set_color("font_color", "DevMessage", UiTokens.HUD_HINT)


static func _scroll(t: Theme) -> void:
	var grabber := flat(UiTokens.TWILIGHT, UiTokens.DEV_RADIUS, Color.TRANSPARENT, 0)
	var grabber_hi := flat(UiTokens.TWILIGHT.lightened(0.2), UiTokens.DEV_RADIUS, Color.TRANSPARENT, 0)
	var track := flat(Color(UiTokens.NIGHT, 0.6), UiTokens.DEV_RADIUS, Color.TRANSPARENT, 0)
	track.content_margin_left = 4
	track.content_margin_right = 4
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("grabber", type, grabber)
		t.set_stylebox("grabber_highlight", type, grabber_hi)
		t.set_stylebox("grabber_pressed", type, grabber_hi)
