class_name UiTooltip
extends RefCounted
## The rich tooltip body every new-style control shares, all in the display face (Lanternwood,
## UiTokens.FONT_DISPLAY): the first line as a title, the rest as wrapped details on the ivory card (TooltipPanel). Lines starting
## with "» " are control hints and draw in italics. Return UiTooltip.build(for_text) from a
## control's _make_custom_tooltip().


static func build(for_text: String) -> Control:
	if for_text.is_empty():
		return null
	var lines := for_text.split("\n")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	var title := Label.new()
	title.text = lines[0]
	title.add_theme_font_override("font", UiTheme.display_font())
	title.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	title.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY)
	col.add_child(title)
	for i in range(1, lines.size()):
		var text := lines[i]
		var hint := text.begins_with("» ")
		var l := Label.new()
		l.text = text
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 300
		var font := UiTheme.display_font()
		if hint:
			var italic := FontVariation.new()
			italic.base_font = font
			italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
			font = italic
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE + 2)
		l.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY if i == 1 and not hint else UiTokens.TEXT_ON_IVORY_DIM)
		col.add_child(l)
	return col
