class_name CaveOreFaceView
extends Node2D
## Coal seams on exposed wall faces (Morrie's current-scale wall ore pilot, 2026-12-15).
##
## The host wall face is painted first by CaveWallView; this layer then lays the thin T06 coal
## seam over it, only where a `coal_ore_rock` cell shows its face (rock with open floor directly
## south). Never on the rock top (the cap), the floor, a hidden vein or a missing tile: those cells
## are not faces. Each seam stamp sits on a world-anchored grid (its place and flip come from the
## world column and row, not from the run), so a straight run reads as one seam, nothing jumps on
## reload, and mining a cell only takes away the pieces on that face. A stamp cut by the edge of a
## run fades out over a few pixels into the host stone instead of ending in a hard line.
## The same lights and shadows reach this layer as the wall under it (it is an ordinary canvas
## item), and the seam is tinted toward the host's colour so earth and stone hosts both hold it.

const COAL := &"coal_ore_rock"
const TEXTURE := preload("res://assets/environment/cave/ore/ore_face_coal.png")
## Stamp size on screen, world px (the 384x192 source reduced about 5x, so the thin T06 band
## stays readable at the normal zoom).
const STAMP := Vector2(76, 38)
## Stamp spacing along a wall, world px: less than the width, so neighbouring stamps overlap into
## one continuous seam.
const PERIOD := 34.0
## Seam centre above the bottom edge of the face, world px.
const BAND_Y := 16.0
## Fade length where a stamp is cut by the end of an ore run.
const FEATHER := 8.0
## How strongly the seam takes on the host wall's colour.
const HOST_TINT := 0.25

var map: TerrainMap
var walls: CaveWallView
var _queued := false
var _tints := {}

## Statistics of the last draw, for tests and captures: ore face cells, pieces drawn, and every
## piece as { cell, rect } (rect in world px, clipped).
var seam_cells := 0
var pieces := 0
var drawn: Array[Dictionary] = []


func setup(p_map: TerrainMap, p_walls: CaveWallView) -> void:
	map = p_map
	walls = p_walls
	name = "CaveOreFaces"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	map.cell_changed.connect(_on_cell_changed)
	queue_redraw()


func _on_cell_changed(_cell: Vector2i) -> void:
	if not _queued:
		_queued = true
		_redraw_later.call_deferred()


func _redraw_later() -> void:
	_queued = false
	queue_redraw()


## True when `cell` is coal showing its face (where the seam is drawn).
func is_ore_face(cell: Vector2i) -> bool:
	return map.get_terrain(cell).id == COAL and walls.is_face(cell)


func _draw() -> void:
	for p in layout():
		_draw_piece(p.left, p.top, p.rect, p.a, p.b, p.flip, _tint(p.style))


## Every seam piece for the current terrain, without drawing (the draw uses exactly this). Also
## refreshes `seam_cells`, `pieces` and `drawn`. Each piece: { cell, rect (world px, clipped to
## its cell), left, top (the whole stamp), a, b (the stamp's span clipped to its run), flip, style }.
func layout() -> Array[Dictionary]:
	seam_cells = 0
	drawn.clear()
	var t := float(Grid.TILE_SIZE)
	for y in map.size.y:
		var x := 0
		while x < map.size.x:
			if not is_ore_face(Vector2i(x, y)):
				x += 1
				continue
			var x0 := x
			while x < map.size.x and is_ore_face(Vector2i(x, y)):
				x += 1
			seam_cells += x - x0
			_layout_run(y, x0, x - 1, t)
	pieces = drawn.size()
	return drawn


func _layout_run(y: int, x0: int, x1: int, t: float) -> void:
	var span_a := x0 * t
	var span_b := (x1 + 1) * t
	var bottom := (y + 1) * t
	var k0 := floori((span_a - STAMP.x) / PERIOD)
	var k1 := ceili(span_b / PERIOD)
	for k in range(k0, k1 + 1):
		var h := hash(Vector2i(k, y))
		var cx := k * PERIOD + float(h % 7) - 3.0
		var jy := float((h >> 4) % 9) - 4.0
		var flip := ((h >> 8) & 1) == 1
		var left := cx - STAMP.x * 0.5
		var right := left + STAMP.x
		var a := maxf(left, span_a)
		var b := minf(right, span_b)
		if b - a < 2.0:
			continue
		var top := bottom - BAND_Y - STAMP.y * 0.5 + jy
		# One piece per face cell, so the host tint follows the wall under it.
		for cx_cell in range(floori(a / t), ceili(b / t)):
			var cell := Vector2i(cx_cell, y)
			var ca := maxf(a, cx_cell * t)
			var cb := minf(b, (cx_cell + 1) * t)
			if cb - ca < 0.5:
				continue
			var y0 := maxf(top, bottom - t)
			var y1 := minf(top + STAMP.y, bottom)
			drawn.append({ "cell": cell, "rect": Rect2(ca, y0, cb - ca, y1 - y0), "left": left, "top": top,
					"a": a, "b": b, "flip": flip, "style": walls.style_of(cell) })


## One clipped slice [ca, cb] of a stamp whose run-clipped span is [a, b]: alpha ramps to 0 over
## FEATHER at a run cut (not at the stamp's own feathered ends).
func _draw_piece(left: float, top: float, rect: Rect2, a: float, b: float, flip: bool, tint: Color) -> void:
	var ca := rect.position.x
	var cb := rect.end.x
	# Rows of the stamp kept inside the face cell (its gutters are transparent anyway).
	var y0 := rect.position.y
	var y1 := rect.end.y
	var v0 := (y0 - top) / STAMP.y
	var v1 := (y1 - top) / STAMP.y
	var cut_a := a > left + 0.01
	var cut_b := b < left + STAMP.x - 0.01
	var xs: Array[float] = [ca]
	for edge in [a + FEATHER if cut_a else NAN, b - FEATHER if cut_b else NAN]:
		if not is_nan(edge) and edge > ca and edge < cb:
			xs.append(edge)
	xs.append(cb)
	xs.sort()
	for i in xs.size() - 1:
		var p := xs[i]
		var q := xs[i + 1]
		if q - p < 0.01:
			continue
		var ap := _fade(p, a, b, cut_a, cut_b)
		var aq := _fade(q, a, b, cut_a, cut_b)
		var up := (p - left) / STAMP.x
		var uq := (q - left) / STAMP.x
		if flip:
			up = 1.0 - up
			uq = 1.0 - uq
		var cp := Color(tint, ap)
		var cq := Color(tint, aq)
		draw_polygon(
			PackedVector2Array([Vector2(p, y0), Vector2(q, y0), Vector2(q, y1), Vector2(p, y1)]),
			PackedColorArray([cp, cq, cq, cp]),
			PackedVector2Array([Vector2(up, v0), Vector2(uq, v0), Vector2(uq, v1), Vector2(up, v1)]),
			TEXTURE)


static func _fade(x: float, a: float, b: float, cut_a: bool, cut_b: bool) -> float:
	var f := 1.0
	if cut_a:
		f = minf(f, clampf((x - a) / FEATHER, 0.0, 1.0))
	if cut_b:
		f = minf(f, clampf((b - x) / FEATHER, 0.0, 1.0))
	return f


## Modulate that pulls the seam toward the host wall's average colour (computed once per style).
func _tint(style: StringName) -> Color:
	if _tints.has(style):
		return _tints[style]
	var tint := Color.WHITE
	var tex := walls.lib.texture(StringName("wall_%s_strip" % style))
	if tex != null:
		var img := tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			var sum := Vector3.ZERO
			var n := 0.0
			for py in range(0, img.get_height(), 4):
				for px in range(0, img.get_width(), 4):
					var c := img.get_pixel(px, py)
					if c.a > 0.5:
						sum += Vector3(c.r, c.g, c.b)
						n += 1.0
			if n > 0.0:
				var avg := sum / n
				var l := maxf((avg.x + avg.y + avg.z) / 3.0, 0.01)
				tint = Color.WHITE.lerp(Color(avg.x / l, avg.y / l, avg.z / l), HOST_TINT)
	_tints[style] = tint
	return tint
