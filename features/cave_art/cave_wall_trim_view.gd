class_name CaveWallTrimView
extends Node2D
## Morrie's painted dirt-wall trim (D-scale supplement, December 15-16): a straight lip along the
## exposed edge of each earth rock top, with an elbow at every right-angle turn.
##
## Composed from the top cap's exposed boundary, not from every cell outline: a cap cell is an earth
## rock cell that is not itself a far-wall face (a face fills its whole cell, so the cap ends where
## the face begins). An edge is exposed where the neighbour is walkable floor or a far-wall face.
## - Straight runs: dirt_wall_lip_v01, its phase taken from the world position along the run and
##   mirror-repeated, so long banks never restart square by square.
## - Outer (convex) turn: one cap cell at a corner point with both its edges there exposed ->
##   dirt_wall_outer_corner_v01. Inner (concave) notch: three cap cells round the point and the
##   fourth open -> dirt_wall_inner_corner_v01.
## Each elbow is mirrored so its pale raised edge stays on the cap side and its rough slope faces
## the floor, sits with its ridge corner on the boundary corner, and replaces the lip ends there:
## the lip fades out across the elbow's leg end rather than running on underneath it.
## Presentation only: no collision, movement, fog or light changes. Redrawn when terrain changes.

const LIP_PATH := "res://assets/environment/cave/trim/dirt_wall_lip_v01.png"
const OUTER_PATH := "res://assets/environment/cave/trim/dirt_wall_outer_corner_v01.png"
const INNER_PATH := "res://assets/environment/cave/trim/dirt_wall_inner_corner_v01.png"

## Painted band of the lip (rows with alpha) and its pale ridge, in lip image pixels. The ridge is
## laid on the boundary line: cap side above it, floor side below.
const LIP_BAND_PX := 86.0
const LIP_RIDGE_ROW := 87.0
## The lip's usable middle (its two painted ends are ragged), mirror-repeated.
const LIP_MID_FROM := 40
const LIP_MID_TO := 2130
## Each elbow's ridge corner in its own image, and which quadrant round that corner is cap
## (outer) or floor (inner) as authored: outer is cap to the north-west (bend at the south-east),
## inner is floor to the south-west (bend at the north-east).
const OUTER_RIDGE := Vector2(486, 452)
const INNER_RIDGE := Vector2(519, 59)
## Share of an elbow's leg over which the lip fades out underneath it.
const BLEND_SHARE := 0.3
const FADE_STEPS := 5

## Apparent trim width in world px: Morrie's first pass is 5-8 px on a 1080p screen, and the
## default camera shows 3 screen px per world px there (zoom 2 x view scale 1.5).
@export var lip_world_px := 2.4
## `-- --trim-px=6`: try another width in a capture.
const WIDTH_FLAG := "--trim-px="
## `-- --no-trim`: hide the trim (the before shot).
const OFF_FLAG := "--no-trim"

var map: TerrainMap
var ground: CaveGroundView
var walls: CaveWallView
var _lip: Texture2D
var _outer: Texture2D
var _inner: Texture2D
var _queued := false

## Statistics of the last draw, for tests and captures.
var edges_drawn := 0
var outer_corners: Array[Vector2i] = []
var inner_corners: Array[Vector2i] = []


func setup(p_map: TerrainMap, p_ground: CaveGroundView, p_walls: CaveWallView) -> void:
	map = p_map
	ground = p_ground
	walls = p_walls
	name = "CaveWallTrim"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(WIDTH_FLAG):
			lip_world_px = maxf(0.5, arg.substr(WIDTH_FLAG.length()).to_float())
		elif arg == OFF_FLAG:
			visible = false
	_outer = load(OUTER_PATH) as Texture2D
	_inner = load(INNER_PATH) as Texture2D
	_lip = _mirrored_lip(load(LIP_PATH) as Texture2D)
	map.cell_changed.connect(_on_cell_changed)
	queue_redraw()


## The lip's middle followed by its mirror image: one period that repeats without a seam.
static func _mirrored_lip(src: Texture2D) -> Texture2D:
	if src == null:
		return null
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var mid := img.get_region(Rect2i(LIP_MID_FROM, 0, LIP_MID_TO - LIP_MID_FROM, img.get_height()))
	var flipped := mid.duplicate() as Image
	flipped.flip_x()
	var out := Image.create(mid.get_width() * 2, mid.get_height(), false, Image.FORMAT_RGBA8)
	out.blit_rect(mid, Rect2i(Vector2i.ZERO, mid.get_size()), Vector2i.ZERO)
	out.blit_rect(flipped, Rect2i(Vector2i.ZERO, flipped.get_size()), Vector2i(mid.get_width(), 0))
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


func _on_cell_changed(_cell: Vector2i) -> void:
	if not _queued:
		_queued = true
		_redraw_later.call_deferred()


func _redraw_later() -> void:
	_queued = false
	queue_redraw()


## World px per lip/elbow image px.
func image_scale() -> float:
	return lip_world_px / LIP_BAND_PX


func is_cap(cell: Vector2i) -> bool:
	return ground.class_at(cell) == CaveGroundView.CLASS_EARTH and not walls.is_face(cell)


## Walkable floor, or a far-wall face (the cap's edge is the top of the face).
func is_exposed(cell: Vector2i) -> bool:
	return ground.class_at(cell) == CaveGroundView.CLASS_OPEN or walls.is_face(cell)


const DIRS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]


func _draw() -> void:
	edges_drawn = 0
	outer_corners.clear()
	inner_corners.clear()
	if _lip == null or _outer == null or _inner == null:
		return
	var t := float(Grid.TILE_SIZE)
	var s := image_scale()
	var found := find_corners()
	var outer: Dictionary = found.outer
	var inner: Dictionary = found.inner
	for p in outer:
		_draw_elbow(_outer, OUTER_RIDGE, Vector2(p) * t, outer[p], Vector2i(-1, -1), s)
		outer_corners.append(p)
	for p in inner:
		_draw_elbow(_inner, INNER_RIDGE, Vector2(p) * t, inner[p], Vector2i(-1, 0), s)
		inner_corners.append(p)
	var outer_reach := maxf(OUTER_RIDGE.x, OUTER_RIDGE.y) * s
	var inner_reach := maxf(INNER_RIDGE.x, float(_inner.get_height()) - INNER_RIDGE.y) * s
	# Straight lips along every exposed cap edge, faded where an elbow takes over.
	for y in range(-1, map.size.y + 1):
		for x in range(-1, map.size.x + 1):
			var c := Vector2i(x, y)
			if not is_cap(c):
				continue
			for d in DIRS:
				if not is_exposed(c + d):
					continue
				_draw_edge(c, d, t, s, outer, inner, outer_reach, inner_reach)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Every turn of the cap's exposed boundary, by corner point (cell-corner coordinates):
## {outer: {point: cap quadrant}, inner: {point: floor quadrant}}, a quadrant being the cell's
## offset from the point, (-1|0, -1|0).
func find_corners() -> Dictionary:
	var outer := {}
	var inner := {}
	for y in range(-1, map.size.y + 2):
		for x in range(-1, map.size.x + 2):
			var p := Vector2i(x, y)
			var caps: Array[Vector2i] = []
			var open: Array[Vector2i] = []
			for q in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
				if is_cap(p + q):
					caps.append(q)
				elif is_exposed(p + q):
					open.append(q)
			if caps.size() == 3 and open.size() == 1:
				inner[p] = open[0]
			else:
				for q in caps:
					# The two orthogonal neighbours of this quadrant round the point.
					var qx := Vector2i(-1 - q.x, q.y)
					var qy := Vector2i(q.x, -1 - q.y)
					if is_exposed(p + qx) and is_exposed(p + qy):
						outer[p] = q
	return { "outer": outer, "inner": inner }


## An elbow with its ridge corner on `at`, mirrored from its authored quadrant to `quadrant`.
func _draw_elbow(tex: Texture2D, ridge: Vector2, at: Vector2, quadrant: Vector2i, authored: Vector2i, s: float) -> void:
	var fx := 1.0 if quadrant.x == authored.x else -1.0
	var fy := 1.0 if quadrant.y == authored.y else -1.0
	draw_set_transform(at, 0.0, Vector2(fx * s, fy * s))
	draw_texture(tex, -ridge)


## One cell edge of lip. Local frame: x runs along the edge, y points to the floor.
func _draw_edge(c: Vector2i, d: Vector2i, t: float, s: float, outer: Dictionary, inner: Dictionary,
		outer_reach: float, inner_reach: float) -> void:
	# Run direction (local +x) and the start/end corner points of this edge.
	var along: Vector2i
	var start: Vector2i
	match d:
		Vector2i(0, 1):  # floor south: lip as authored, runs east along the cell's bottom
			along = Vector2i(1, 0)
			start = c + Vector2i(0, 1)
		Vector2i(0, -1):  # floor north: turned half round, runs west along the top
			along = Vector2i(-1, 0)
			start = c + Vector2i(1, 0)
		Vector2i(1, 0):  # floor east: runs north up the right side
			along = Vector2i(0, -1)
			start = c + Vector2i(1, 1)
		_:  # floor west: runs south down the left side
			along = Vector2i(0, 1)
			start = c
	var end := start + along
	var from := 0.0
	var to := t
	var fade_from := 0.0  # fade lengths at each end (0: full strength to the end)
	var fade_to := 0.0
	var ends := [[start, -along, true], [end, along, false]]
	for e in ends:
		var p: Vector2i = e[0]
		var step: Vector2i = e[1]
		var reach := 0.0
		if outer.has(p):
			reach = outer_reach
		elif inner.has(p):
			reach = inner_reach
		elif is_cap(c + step) and is_exposed(c + step + d):
			continue  # the run carries on into the next cell
		else:
			reach = 0.0  # a plain end: fade out over a short stretch
		var fade := maxf(reach * BLEND_SHARE, lip_world_px)
		var cut := maxf(reach - fade, 0.0)
		if e[2]:
			from = cut
			fade_from = fade
		else:
			to = t - cut
			fade_to = fade
	if to - from < 0.5:
		return
	var origin := Vector2(start) * t
	var rot := Vector2(along).angle()
	draw_set_transform(origin, rot, Vector2.ONE)
	# Phase from the world coordinate along the run, so neighbouring cells continue the paint.
	var base := Vector2(start).dot(Vector2(along)) * t
	var h := float(_lip.get_height()) * s
	var top := -LIP_RIDGE_ROW * s
	edges_drawn += 1
	# Split into a faded head, a full middle and a faded tail.
	var pieces: Array = []
	if fade_from > 0.0:
		var stop := minf(from + fade_from, to)
		for i in FADE_STEPS:
			var a := from + (stop - from) * i / FADE_STEPS
			var b := from + (stop - from) * (i + 1) / FADE_STEPS
			pieces.append([a, b, (i + 0.5) / FADE_STEPS])
		from = stop
	var tail_start := maxf(to - fade_to, from) if fade_to > 0.0 else to
	if tail_start > from:
		pieces.append([from, tail_start, 1.0])
	if fade_to > 0.0 and to > tail_start:
		for i in FADE_STEPS:
			var a := tail_start + (to - tail_start) * i / FADE_STEPS
			var b := tail_start + (to - tail_start) * (i + 1) / FADE_STEPS
			pieces.append([a, b, 1.0 - (i + 0.5) / FADE_STEPS])
	for piece in pieces:
		_draw_lip_span(piece[0], piece[1], base, top, h, s, piece[2])


func _draw_lip_span(a: float, b: float, base: float, top: float, h: float, s: float, alpha: float) -> void:
	var period := float(_lip.get_width()) * s
	var pos := a
	while pos < b - 0.001:
		var u := fposmod(base + pos, period)
		var seg := minf(b - pos, period - u)
		draw_texture_rect_region(_lip, Rect2(pos, top, seg, h), Rect2(u / s, 0, seg / s, _lip.get_height()),
				Color(1, 1, 1, alpha))
		pos += seg
