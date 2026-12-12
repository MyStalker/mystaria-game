class_name UiResourceBar
extends ProgressBar
## A resource bar built from the minimalist bar textures (combat UI pack 1.1, scalable bar contract):
## dark track, coloured fill clipped at the real value, optional sprint reserve overlay, then the
## gold frame on top. The live number is drawn centred on the bar in bold (value_text); nothing is
## baked into the art. A ProgressBar underneath, so value / max_value work as usual.
##
## Every layer is a 256x24 canvas with a 2 px rim and a 20 px interior. For any width the textures
## are 3-slice stretched: the 12 px ends keep their shape (scaled with the bar height), only the
## middle stretches. A partial fill is the full-width fill art clipped at the value, never squashed;
## at 0 only the track and frame show.
##
## The sprint reserve uses `kind = &"sprint"` with `bare = true`: only the translucent overlay,
## clipped at the reserve, laid over the whole mana bar (it is not a standalone bar).

## Which fill to draw: health, mana, nourishment, hydration, working_stamina, shimmer (Shimmer
## Guard; `shimmer_guard` is accepted too), sprint.
var kind: StringName = &"health":
	set(v):
		kind = v
		queue_redraw()
## Text drawn centred on the bar in the bold UI face (the live number, "145/151"). Empty hides it.
var value_text := "":
	set(v):
		if v == value_text:
			return
		value_text = v
		_ensure_text_label()
		_text_label.text = v
		_text_label.visible = not v.is_empty()
## Fill only (no track, no frame).
var bare := false:
	set(v):
		bare = v
		queue_redraw()

## Runtime canvas of every bar layer, its rim and the fixed end width (texels at 1x).
const CANVAS := Vector2(256, 24)
const RIM := 2.0
const END := 12.0
## kind -> texture id. Shimmer Guard uses the purple shimmer fill.
const FILL_IDS := {
	&"health": "ui_bar_fill_health",
	&"mana": "ui_bar_fill_mana",
	&"nourishment": "ui_bar_fill_nourishment",
	&"hydration": "ui_bar_fill_hydration",
	&"working_stamina": "ui_bar_fill_working_stamina",
	&"shimmer": "ui_bar_fill_shimmer",
	&"shimmer_guard": "ui_bar_fill_shimmer",
	&"sprint": "ui_bar_overlay_sprint",
	&"xp_combat": "ui_bar_fill_xp_combat",
	&"xp_skill": "ui_bar_fill_xp_skill",
}
## Painted fills that stand in until a kind's own art exists (XP bars borrow the amber and the
## working-stamina fills), so a missing texture never shows as a flat block.
const STANDIN_FILLS := {
	&"xp_combat": "ui_bar_fill_nourishment",
	&"xp_skill": "ui_bar_fill_working_stamina",
}
const FALLBACK_COLORS := {
	&"health": UiTokens.HEALTH,
	&"mana": UiTokens.MANA,
	&"nourishment": UiTokens.NOURISHMENT,
	&"hydration": UiTokens.HYDRATION,
	&"working_stamina": UiTokens.STAMINA,
	&"shimmer": UiTokens.SHIMMER,
	&"shimmer_guard": UiTokens.SHIMMER,
	&"sprint": Color(0.88, 0.95, 1.0, 0.45),
	&"xp_combat": UiTokens.XP_COMBAT,
	&"xp_skill": UiTokens.XP_SKILL,
}


func _init() -> void:
	show_percentage = false
	custom_minimum_size = Vector2(160, UiTokens.BAR_HEIGHT)
	var empty := StyleBoxEmpty.new()
	add_theme_stylebox_override("background", empty)
	add_theme_stylebox_override("fill", empty)
	value_changed.connect(func(_v: float) -> void: queue_redraw())
	changed.connect(queue_redraw)
	resized.connect(queue_redraw)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


var _text_label: Label


## Font size of the centred value text (scaled with the bar height when 0).
var value_font_size := 0:
	set(v):
		value_font_size = v
		if _text_label != null:
			_text_label.add_theme_font_size_override("font_size", _value_size())


func _value_size() -> int:
	return value_font_size if value_font_size > 0 else maxi(12, roundi(size.y * 0.68))


func _ensure_text_label() -> void:
	if _text_label != null:
		return
	_text_label = Label.new()
	_text_label.name = "ValueText"
	_text_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_label.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_BOLD))
	_text_label.add_theme_font_size_override("font_size", _value_size())
	_text_label.add_theme_color_override("font_color", Color.WHITE)
	_text_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_text_label.add_theme_constant_override("outline_size", 4)
	add_child(_text_label)
	resized.connect(func() -> void: _text_label.add_theme_font_size_override("font_size", _value_size()))


func fraction() -> float:
	var span := max_value - min_value
	return 0.0 if span <= 0.0 else clampf((value - min_value) / span, 0.0, 1.0)


## The texture id the fill uses (exposed for tests and the preview).
func fill_id() -> String:
	return FILL_IDS.get(kind, "ui_bar_fill_" + String(kind))


## Right edge (local x) of the clipped fill.
func fill_clip_x() -> float:
	var k := size.y / CANVAS.y
	return RIM * k + (size.x - 2.0 * RIM * k) * fraction()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if not bare:
		_layer("ui_bar_track_dark", r, r.end.x, Color(UiTokens.NIGHT, 0.85))
	var f := fraction()
	if f > 0.0:
		_layer(fill_id(), r, fill_clip_x(), FALLBACK_COLORS.get(kind, Color.WHITE))
	if not bare:
		var t := UiTheme.tex("ui_bar_frame_gold")
		if t == null:
			draw_rect(r, Color(UiTokens.GOLD, 0.8), false, 1.0)
		else:
			_slice(t, r, r.end.x)


## Draws a whole bar layer 3-sliced into `r`, clipped on the right at local x `clip`.
func _layer(id: String, r: Rect2, clip: float, fallback: Color) -> void:
	var t := UiTheme.tex(id)
	if t == null and STANDIN_FILLS.has(kind) and id == fill_id():
		t = UiTheme.tex(STANDIN_FILLS[kind])
	if t == null:
		if fallback.a > 0.0:
			var k := r.size.y / CANVAS.y
			var inner := r.grow(-RIM * k)
			inner.size.x = maxf(minf(clip, inner.end.x) - inner.position.x, 0.0)
			draw_rect(inner, fallback)
		return
	_slice(t, r, clip)


func _slice(t: Texture2D, r: Rect2, clip: float) -> void:
	var k := r.size.y / CANVAS.y
	var end := minf(END * k, r.size.x * 0.5)
	var src_end := end / k
	var segs := [
		[Rect2(r.position.x, r.position.y, end, r.size.y), Rect2(0, 0, src_end, CANVAS.y)],
		[Rect2(r.position.x + end, r.position.y, r.size.x - 2.0 * end, r.size.y),
				Rect2(src_end, 0, CANVAS.x - 2.0 * src_end, CANVAS.y)],
		[Rect2(r.end.x - end, r.position.y, end, r.size.y), Rect2(CANVAS.x - src_end, 0, src_end, CANVAS.y)],
	]
	for s in segs:
		var d: Rect2 = s[0]
		var u: Rect2 = s[1]
		if d.size.x <= 0.0 or d.position.x >= clip:
			continue
		if d.end.x > clip:
			var tt := (clip - d.position.x) / d.size.x
			d.size.x *= tt
			u.size.x *= tt
		draw_texture_rect_region(t, d, u)
