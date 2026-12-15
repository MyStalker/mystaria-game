class_name UiDialoguePortrait
extends Control
## One of the two speaker portraits beside the dialogue panel (approved Hades-style two-portrait
## composition with expression variants and active-speaker highlighting). The active speaker is
## full colour with a gold edge; the other is dimmed.
##
## Final portrait art does not exist yet. A portrait is final when
## res://assets/portraits/portrait_<id>_<expression>.png (or portrait_<id>_neutral.png) exists;
## it is then drawn whole, bottom-aligned. Until then the card is a placeholder: the shared
## question-mark portrait on a theme panel with the speaker's name and current expression.

var portrait_id := ""
var speaker_name := ""
var expression: StringName = &"neutral"
var texture: Texture2D
var placeholder := true
var active := false:
	set(v):
		active = v
		modulate = Color.WHITE if active else UiTokens.DIALOGUE_INACTIVE_MODULATE
		queue_redraw()
var side: StringName = &"left"


func _init(p_side: StringName = &"left") -> void:
	side = p_side
	custom_minimum_size = UiTokens.DIALOGUE_PORTRAIT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	active = false


## Shows a speaker with an expression. An empty id hides the card.
func show_speaker(p_portrait_id: String, p_name: String, p_expression: StringName = &"neutral") -> void:
	portrait_id = p_portrait_id
	speaker_name = p_name
	expression = p_expression if p_expression != &"" else &"neutral"
	var found := find_texture(portrait_id, expression)
	texture = found[0]
	placeholder = found[1]
	visible = portrait_id != ""
	queue_redraw()


## [texture, is_placeholder] for a portrait id and expression (see the class note).
static func find_texture(id: String, p_expression: StringName) -> Array:
	for e in [String(p_expression), "neutral"]:
		var path := "%sportrait_%s_%s.png" % [UiTheme.PORTRAIT_DIR, id, e]
		if id != "" and ResourceLoader.exists(path):
			return [load(path), false]
	return [UiTheme.portrait(id, true), true]


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if not placeholder and texture != null:
		var ts := texture.get_size()
		var k := minf(size.x / ts.x, size.y / ts.y)
		var d := ts * k
		draw_texture_rect(texture, Rect2(Vector2((size.x - d.x) * 0.5, size.y - d.y), d), false)
		if active:
			draw_rect(Rect2(0, size.y - 3, size.x, 3), UiTokens.DIALOGUE_ACTIVE_BORDER)
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTokens.NIGHT
	sb.border_color = UiTokens.DIALOGUE_ACTIVE_BORDER if active else Color(UiTokens.GOLD, 0.35)
	sb.set_border_width_all(3 if active else 2)
	sb.set_corner_radius_all(12)
	draw_style_box(sb, rect)
	var g: Vector2 = UiTokens.DIALOGUE_PORTRAIT_GLYPH
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2((size.x - g.x) * 0.5, size.y * 0.36 - g.y * 0.5), g), false)
	var font := UiTheme.heading_font(UiTheme.WGHT_BOLD)
	var fs := UiTokens.FONT_SECTION
	var y := size.y * 0.72
	draw_string(font, Vector2(0, y), speaker_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, UiTokens.GOLD)
	var small := UiTheme.ui_font()
	draw_string(small, Vector2(0, y + fs + UiTokens.SPACE_S), "(%s)" % String(expression).replace("_", " "),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
	draw_string(small, Vector2(0, size.y - UiTokens.SPACE_L), "placeholder portrait",
		HORIZONTAL_ALIGNMENT_CENTER, size.x, UiTokens.FONT_DENSE, Color(UiTokens.TEXT_DIM, 0.7))
