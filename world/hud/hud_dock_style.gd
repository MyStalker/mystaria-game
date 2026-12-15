class_name HudDockStyle
extends StyleBox
## The v05 washed window or plate (HudDockSkin) as a StyleBox, so buttons and panels in the dock
## draw it under their own text. Picks the 2x art when HudDockStyle.hi is set (the dock sets it
## from its screen density every frame) and draws it at half scale, so logical sizes never double.

## Shared by every dock style: the screen is dense enough for the 2x art.
static var hi := false

var kind := HudDockSkin.PLATE
var tint := Color.WHITE


static func make(p_kind: String, p_tint: Color = Color.WHITE, pad: Vector4 = Vector4(10, 4, 10, 4)) -> HudDockStyle:
	var s := HudDockStyle.new()
	s.kind = p_kind
	s.tint = p_tint
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	return s


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var t := HudDockSkin.panel_texture(kind, hi)
	if t == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var m := float(HudDockSkin.MARGIN[kind])
	var k := clampf(minf(rect.size.x, rect.size.y) / (2.0 * m), 0.05, 1.0)
	var f := (0.5 if hi else 1.0) * k
	var src_m := m * (2.0 if hi else 1.0)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D(0.0, Vector2(f, f), 0.0, rect.position))
	RenderingServer.canvas_item_add_nine_patch(to_canvas_item, Rect2(Vector2.ZERO, rect.size / f), Rect2(), t.get_rid(),
			Vector2(src_m, src_m), Vector2(src_m, src_m), RenderingServer.NINE_PATCH_STRETCH,
			RenderingServer.NINE_PATCH_STRETCH, true, tint)
	RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D())
