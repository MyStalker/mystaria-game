class_name UiResourceBar
extends ProgressBar
## A resource bar built from separate painted layers: dark track, coloured fill clipped to the
## current value, then the gold frame on top. A ProgressBar underneath, so value / max_value work
## as usual; only the drawing changes. Any width; the fill is clipped, never squashed.
##
## The sprint reserve uses `kind = &"sprint"` with `bare = true`: just the translucent strip, laid
## over the bottom of the mana bar (it is not a standalone bar).

## Which fill to draw: health, mana, nourishment, hydration, working_stamina, shimmer_guard, sprint.
var kind: StringName = &"health":
	set(v):
		kind = v
		queue_redraw()
## Fill only (no track, no frame).
var bare := false:
	set(v):
		bare = v
		queue_redraw()

## The painted part of every 256x32 bar layer: 4..252 across, 4..28 down. All layers share it so
## they line up.
const ART_REGION := Rect2(4, 4, 248, 24)
const FALLBACK_COLORS := {
	&"health": UiTokens.HEALTH,
	&"mana": UiTokens.MANA,
	&"nourishment": UiTokens.NOURISHMENT,
	&"hydration": UiTokens.HYDRATION,
	&"working_stamina": UiTokens.STAMINA,
	&"shimmer_guard": UiTokens.SHIMMER,
	&"sprint": Color(0.88, 0.95, 1.0, 0.6),
}


func _init() -> void:
	show_percentage = false
	custom_minimum_size = Vector2(160, UiTokens.BAR_HEIGHT)
	var empty := StyleBoxEmpty.new()
	add_theme_stylebox_override("background", empty)
	add_theme_stylebox_override("fill", empty)
	value_changed.connect(func(_v: float) -> void: queue_redraw())
	changed.connect(queue_redraw)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func fraction() -> float:
	var span := max_value - min_value
	return 0.0 if span <= 0.0 else clampf((value - min_value) / span, 0.0, 1.0)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if not bare:
		_layer("ui_bar_track_dark", r, 1.0, Color(UiTokens.NIGHT, 0.85))
	var f := fraction()
	if f > 0.0:
		var id := "ui_bar_overlay_sprint" if kind == &"sprint" else "ui_bar_fill_" + String(kind)
		# Inset the fill a little inside the frame so the frame's ink edge stays visible.
		var inset := r.grow_individual(-2, -2, -2, -2) if not bare else r
		_layer(id, inset, f, FALLBACK_COLORS.get(kind, Color.WHITE))
	if not bare:
		_layer("ui_bar_frame_gold", r, 1.0, Color(0, 0, 0, 0))


## Draws the left `portion` of a bar layer into the left `portion` of `rect`.
func _layer(id: String, rect: Rect2, portion: float, fallback: Color) -> void:
	var dest := Rect2(rect.position, Vector2(rect.size.x * portion, rect.size.y))
	var t := UiTheme.tex(id)
	if t == null:
		if fallback.a > 0.0:
			draw_rect(dest, fallback)
		return
	var src := Rect2(ART_REGION.position, Vector2(ART_REGION.size.x * portion, ART_REGION.size.y))
	draw_texture_rect_region(t, dest, src)
