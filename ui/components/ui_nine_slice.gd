class_name UiNineSlice
extends Control
## Draws a painted panel as a nine-slice at a display scale, for 2x source art (J1 quest tracker
## backing, R1 info panel). Godot's NinePatchRect and StyleBoxTexture draw the corner patches at
## source size; these families are painted at twice their display size, so the margins here are
## given in source pixels and drawn at `art_scale`.
##
## `fixed_top_centre` keeps a centred block of the top band (an ornament such as J1's star) at its
## own width while the rails either side stretch, so a wider panel never smears the ornament.
## Passive: ignores the mouse. Missing art draws a flat placeholder box instead.

var texture: Texture2D:
	set(v):
		texture = v
		queue_redraw()
## Source-pixel margins: left, top, right, bottom.
var margins: Array = [32, 32, 32, 32]:
	set(v):
		margins = v
		queue_redraw()
## Display pixels per source pixel (0.5 for art painted at 2x).
var art_scale := 0.5:
	set(v):
		art_scale = v
		queue_redraw()
## Width in source pixels of the top band's centre block that keeps its size (0: none).
var fixed_top_centre := 0.0:
	set(v):
		fixed_top_centre = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _draw() -> void:
	draw_on(self, texture, Rect2(Vector2.ZERO, size), margins, art_scale, fixed_top_centre)


## Draws `tex` as a nine-slice into `rect` on canvas item `ci`. Margins are source pixels (left, top,
## right, bottom), shown at `scale`. When the rect is smaller than the margins, they shrink
## together so the corners never overlap.
static func draw_on(ci: CanvasItem, tex: Texture2D, rect: Rect2, src_margins: Array, scale: float,
		fixed_centre_src: float = 0.0) -> void:
	if tex == null:
		ci.draw_style_box(UiTheme.placeholder_box(), rect)
		return
	var ts := tex.get_size()
	var sl: float = src_margins[0]
	var st: float = src_margins[1]
	var sr: float = src_margins[2]
	var sb: float = src_margins[3]
	var dl := sl * scale
	var dt := st * scale
	var dr := sr * scale
	var db := sb * scale
	var fit := minf(1.0, minf(rect.size.x / maxf(dl + dr, 0.001), rect.size.y / maxf(dt + db, 0.001)))
	dl *= fit
	dt *= fit
	dr *= fit
	db *= fit
	var sx := [0.0, sl, ts.x - sr, ts.x]
	var sy := [0.0, st, ts.y - sb, ts.y]
	var dx := [rect.position.x, rect.position.x + dl, rect.end.x - dr, rect.end.x]
	var dy := [rect.position.y, rect.position.y + dt, rect.end.y - db, rect.end.y]
	for row in 3:
		for col in 3:
			var src := Rect2(sx[col], sy[row], sx[col + 1] - sx[col], sy[row + 1] - sy[row])
			var dst := Rect2(dx[col], dy[row], dx[col + 1] - dx[col], dy[row + 1] - dy[row])
			if src.size.x <= 0.0 or src.size.y <= 0.0 or dst.size.x <= 0.0 or dst.size.y <= 0.0:
				continue
			if row == 0 and col == 1 and fixed_centre_src > 0.0:
				_draw_top_centre(ci, tex, src, dst, fixed_centre_src, scale * fit)
			else:
				ci.draw_texture_rect_region(tex, dst, src)


## The top band's middle: rail, fixed ornament block, rail.
static func _draw_top_centre(ci: CanvasItem, tex: Texture2D, src: Rect2, dst: Rect2, fixed_src: float,
		scale: float) -> void:
	var fixed_dst := fixed_src * scale
	if fixed_dst >= dst.size.x or fixed_src >= src.size.x:
		ci.draw_texture_rect_region(tex, dst, src)
		return
	var src_mid := src.position.x + src.size.x * 0.5
	var dst_mid := dst.position.x + dst.size.x * 0.5
	var s0 := src_mid - fixed_src * 0.5
	var s1 := src_mid + fixed_src * 0.5
	var d0 := dst_mid - fixed_dst * 0.5
	var d1 := dst_mid + fixed_dst * 0.5
	ci.draw_texture_rect_region(tex, Rect2(dst.position.x, dst.position.y, d0 - dst.position.x, dst.size.y),
			Rect2(src.position.x, src.position.y, s0 - src.position.x, src.size.y))
	ci.draw_texture_rect_region(tex, Rect2(d0, dst.position.y, fixed_dst, dst.size.y),
			Rect2(s0, src.position.y, fixed_src, src.size.y))
	ci.draw_texture_rect_region(tex, Rect2(d1, dst.position.y, dst.end.x - d1, dst.size.y),
			Rect2(s1, src.position.y, src.end.x - s1, src.size.y))
