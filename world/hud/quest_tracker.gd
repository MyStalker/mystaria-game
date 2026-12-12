class_name HudQuestTracker
extends VBoxContainer
## The quest tracker under the minimap, in the spirit of WoW's Questie: the quest title in the
## display face, its objectives as short indented lines, and one muted line of supplies. Compact
## (small sizes, tight spacing) but outlined so it stays legible over any ground. Passive: ignores
## the mouse. Features fill it with set_quest(); an empty title hides it.

const WIDTH := 300.0
const TITLE_SIZE := 19
const OBJECTIVE_SIZE := 16
const FOOTER_SIZE := 14
const OBJECTIVE_COLOR := Color("ece4d0")
const DONE_COLOR := Color("9fd88a")
const FOOTER_COLOR := Color("b9b2a3")

var _title: Label
var _objectives: VBoxContainer
var _footer: Label


func _init() -> void:
	name = "QuestTracker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 2)
	_title = _label(TITLE_SIZE, UiTokens.GOLD, UiTheme.display_font())
	add_child(_title)
	_objectives = VBoxContainer.new()
	_objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objectives.add_theme_constant_override("separation", 0)
	add_child(_objectives)
	_footer = _label(FOOTER_SIZE, FOOTER_COLOR, UiTheme.ui_font())
	add_child(_footer)
	visible = false


## Shows a quest. `objectives` are short lines ("0/3 runts delivered"); a line starting with "✓ "
## is drawn as done. `footer` is one muted line under them ("" hides it).
func set_quest(title: String, objectives: PackedStringArray = PackedStringArray(), footer: String = "") -> void:
	_title.text = title
	visible = not title.is_empty()
	while _objectives.get_child_count() > objectives.size():
		var c := _objectives.get_child(_objectives.get_child_count() - 1)
		_objectives.remove_child(c)
		c.queue_free()
	while _objectives.get_child_count() < objectives.size():
		var l := _label(OBJECTIVE_SIZE, OBJECTIVE_COLOR, UiTheme.ui_font())
		_objectives.add_child(l)
	for i in objectives.size():
		var l := _objectives.get_child(i) as Label
		var done := objectives[i].begins_with("✓ ")
		l.text = ("  " + objectives[i]) if done else ("  - " + objectives[i])
		l.add_theme_color_override("font_color", DONE_COLOR if done else OBJECTIVE_COLOR)
	_footer.text = footer
	_footer.visible = not footer.is_empty()


## Everything the tracker shows, one line per row (for tests).
func text() -> String:
	var lines := PackedStringArray([_title.text])
	for l: Label in _objectives.get_children():
		lines.append(l.text.strip_edges())
	if _footer.visible:
		lines.append(_footer.text)
	return "\n".join(lines)


func _label(font_size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	return l
