class_name UiDialogueSymbol
extends Control
## The mark beside a dialogue choice, so meaning never rests on colour alone (approved):
## quest offer "!" and quest turn-in "?" in a yellow ring; the temporary-choice mark is a small
## violet diamond (proposed placeholder: no symbol was specified for temporary choices).
## Drawn live, no art. Ignores the mouse.

var symbol: StringName = DialogueRunner.SYMBOL_QUEST_OFFER:
	set(v):
		symbol = v
		queue_redraw()


func _init(p_symbol: StringName = DialogueRunner.SYMBOL_QUEST_OFFER) -> void:
	symbol = p_symbol
	custom_minimum_size = UiTokens.DIALOGUE_SYMBOL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func glyph() -> String:
	match symbol:
		DialogueRunner.SYMBOL_QUEST_OFFER:
			return UiTokens.DIALOGUE_SYMBOL_QUEST_OFFER
		DialogueRunner.SYMBOL_QUEST_TURN_IN:
			return UiTokens.DIALOGUE_SYMBOL_QUEST_TURN_IN
	return ""


func color() -> Color:
	return UiTokens.TEMPORARY_DIALOGUE if symbol == DialogueRunner.SYMBOL_TEMPORARY else UiTokens.QUEST


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 1.0
	if symbol == DialogueRunner.SYMBOL_TEMPORARY:
		var d := r * 0.8
		var pts := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d * 0.72, 0), c + Vector2(0, d), c + Vector2(-d * 0.72, 0)])
		draw_colored_polygon(pts, Color(UiTokens.TEMPORARY_DIALOGUE, 0.35))
		pts.append(pts[0])
		draw_polyline(pts, UiTokens.TEMPORARY_DIALOGUE, 2.0, true)
		draw_circle(c, 2.5, UiTokens.IVORY)
		return
	draw_circle(c, r, Color(UiTokens.NIGHT, 0.85))
	draw_arc(c, r - 1.0, 0.0, TAU, 32, color(), 2.0, true)
	var font := UiTheme.ui_font(UiTheme.WGHT_BOLD)
	var fs := int(size.y * 0.72)
	var g := glyph()
	var w := font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	draw_string(font, Vector2(c.x - w * 0.5, base), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color())
