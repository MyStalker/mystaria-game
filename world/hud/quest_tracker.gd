class_name HudQuestTracker
extends MarginContainer
## The quest tracker under the minimap, in the spirit of WoW's Questie: the quest title in the
## display face, its objectives as short indented lines, and one muted line of supplies, on the
## approved J1 backing (a translucent watercolor strip with a gold hairline and star along its
## top; ASSET_CATALOGUE J1). The backing is a nine-slice of the 480x320 source drawn at half
## scale (32 px source margins; the top band with the hairline and star never stretches
## vertically and the star keeps its width), sized to the tracker's width and its text.
## Passive: ignores the mouse. Features fill it with set_quest(); an empty title hides it.

const WIDTH := UiTokens.QUEST_TRACKER_WIDTH

var _title: Label
var _objectives: VBoxContainer
var _footer: Label
var _backing: Texture2D


func _init() -> void:
	name = "QuestTracker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size.x = WIDTH
	var pad: Array = UiTokens.QUEST_TRACKER_PAD
	add_theme_constant_override("margin_left", pad[0])
	add_theme_constant_override("margin_top", pad[1])
	add_theme_constant_override("margin_right", pad[2])
	add_theme_constant_override("margin_bottom", pad[3])
	_backing = UiTheme.tex(UiTokens.QUEST_TRACKER_BACKING)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	var text_w := WIDTH - float(pad[0]) - float(pad[2])
	_title = _label(UiTokens.QUEST_TRACKER_TITLE, UiTokens.GOLD, UiTheme.display_font(), text_w)
	column.add_child(_title)
	_objectives = VBoxContainer.new()
	_objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objectives.add_theme_constant_override("separation", 0)
	column.add_child(_objectives)
	_footer = _label(UiTokens.QUEST_TRACKER_FOOTER, UiTokens.QUEST_TRACKER_FOOTER_TEXT, UiTheme.ui_font(), text_w)
	column.add_child(_footer)
	visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	UiNineSlice.draw_on(self, _backing, Rect2(Vector2.ZERO, size), UiTokens.QUEST_TRACKER_SLICE,
			UiTokens.QUEST_TRACKER_ART_SCALE, UiTokens.QUEST_TRACKER_STAR_BLOCK)


## Shows a quest. `objectives` are short lines ("0/3 runts delivered"); a line starting with "✓ "
## is drawn as done. `footer` is one muted line under them ("" hides it).
func set_quest(title: String, objectives: PackedStringArray = PackedStringArray(), footer: String = "") -> void:
	_title.text = title
	visible = not title.is_empty()
	while _objectives.get_child_count() > objectives.size():
		var c := _objectives.get_child(_objectives.get_child_count() - 1)
		_objectives.remove_child(c)
		c.queue_free()
	var text_w := _title.custom_minimum_size.x
	while _objectives.get_child_count() < objectives.size():
		var l := _label(UiTokens.QUEST_TRACKER_OBJECTIVE, UiTokens.QUEST_TRACKER_TEXT, UiTheme.ui_font(), text_w)
		_objectives.add_child(l)
	for i in objectives.size():
		var l := _objectives.get_child(i) as Label
		var done := objectives[i].begins_with("✓ ")
		l.text = ("  " + objectives[i]) if done else ("  - " + objectives[i])
		l.add_theme_color_override("font_color", UiTokens.QUEST_TRACKER_DONE if done else UiTokens.QUEST_TRACKER_TEXT)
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


func _label(font_size: int, color: Color, font: Font, width: float) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	return l
