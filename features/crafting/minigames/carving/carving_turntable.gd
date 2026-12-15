class_name CarvingTurntable
## The finished-piece review (R3): the two carved faces put together and turned about the long
## axis, so the player can look the work over from every side. Pure helpers, drawn by the
## minigame; placeholder for Morrie's final art (CarvingConfig.finished_art), which is shown
## beside it as the reference.
##
## The piece is what both carvings leave: a bit of wood at (x, y, z) is there when the side face
## still has wood at (x, y) and the top face still has wood at (x, z). Per column that is a few
## boxes (each run of wood on the side face times each run on the top face). A box made only of
## target cells on both faces is the shape; any other box is waste still hanging off. So a
## perfect carve draws exactly the target shape, and the bits left on show as rough rind.
##
## The view is side-on (orthographic), the way a piece looks turned in the hand at eye level.
## The shape itself is drawn with an oval cross-section filling its two profiles, as a whittler
## rounds the corners off last (a guess: the score does not ask for the rounding). Waste still
## on is drawn as square, rough boxes hanging off it. Simplification: the log's round
## cross-section is not cut into those boxes, so wood never touched shows square-edged.

## No oblique shift: a level, side-on view (kept as a setting for a later 3/4 view).
const OBLIQUE := Vector2(0.0, 0.0)
## Bands down an oval strip for its shading.
const BANDS := 10


## Runs of wood down one column of a face: [[from, to, is_target]] (rows, `to` exclusive).
## With `as_target` the runs are of the target shape alone.
## `waste_min`: material a waste cell needs to count (thin filed remnants below it read as clean).
## A run of waste only one cell thick lying on the shape is not drawn either: at this scale it is
## the surface finish, not a bit hanging off. It still costs precision as waste left on; anything
## thicker shows whole.
static func column_runs(face: CarvingBlock, i: int, as_target: bool = false, waste_min: float = CarvingBlock.PRESENT) -> Array:
	var runs: Array = []
	var start := -1
	var kind := false
	for j in face.h + 1:
		var here := false
		var t := false
		if j < face.h:
			t = face.is_target(i, j)
			here = t if as_target else (face.present(i, j) if t else face.value(i, j) >= waste_min)
		if here and start >= 0 and t != kind:
			runs.append([start, j, kind])
			start = j
			kind = t
		elif here and start < 0:
			start = j
			kind = t
		elif not here and start >= 0:
			runs.append([start, j, kind])
			start = -1
	if as_target:
		return runs
	var kept: Array = []
	for k in runs.size():
		var r: Array = runs[k]
		var on_shape: bool = (k > 0 and runs[k - 1][2] and runs[k - 1][1] == r[0]) \
				or (k + 1 < runs.size() and runs[k + 1][2] and runs[k + 1][0] == r[1])
		if not r[2] and r[1] - r[0] <= 1 and on_shape:
			continue
		kept.append(r)
	return kept


## The piece as boxes: [{"x0", "x1", "y0", "y1", "z0", "z1", "target"}] in cells, with columns
## that hold the same boxes merged. `as_target` builds the target shape itself.
static func piece_boxes(side: CarvingBlock, top: CarvingBlock, as_target: bool = false, waste_min: float = CarvingBlock.PRESENT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var open: Array = []
	var open_key := ""
	var open_from := 0
	for i in side.w + 1:
		var boxes: Array = []
		if i < side.w:
			var rs := column_runs(side, i, as_target, waste_min)
			var rt := column_runs(top, i, as_target, waste_min)
			for a in rs:
				for b in rt:
					boxes.append([a[0], a[1], b[0], b[1], a[2] and b[2]])
		var key := str(boxes)
		if key != open_key:
			for b in open:
				out.append({"x0": open_from, "x1": i, "y0": b[0], "y1": b[1], "z0": b[2], "z1": b[3], "target": b[4]})
			open = boxes
			open_key = key
			open_from = i
	return out


## {target, waste}: volume (cells cubed) of shape and of waste left hanging off.
static func volumes(boxes: Array[Dictionary]) -> Dictionary:
	var t := 0.0
	var wv := 0.0
	for b in boxes:
		var v := float((b.x1 - b.x0) * (b.y1 - b.y0) * (b.z1 - b.z0))
		if b.target:
			t += v
		else:
			wv += v
	return {"target": t, "waste": wv}


## Viewer direction in (x, u, w) for the oblique view (u down the screen, w toward the viewer).
static func _eye() -> Vector3:
	return Vector3(-OBLIQUE.x, -OBLIQUE.y, 1.0).normalized()


## Projects (x, y, z) in cells, turned by `angle` about the long axis through `centre` (the
## middle of the face's height), to screen pixels.
static func project(p: Vector3, angle: float, centre: float, origin: Vector2, px: float) -> Vector2:
	var yc := p.y - centre
	var zc := p.z - centre
	var u := yc * cos(angle) + zc * sin(angle)
	var wv := -yc * sin(angle) + zc * cos(angle)
	return origin + Vector2(p.x + OBLIQUE.x * wv, u + OBLIQUE.y * wv) * px


## Draws the piece on `ci` turned by `angle` (0 shows the side face, PI / 2 the top face).
## `origin` is where x = 0 on the long axis sits on screen.
static func draw(ci: CanvasItem, boxes: Array[Dictionary], angle: float, centre: float, origin: Vector2, px: float,
		target_colour: Color, waste_colour: Color, alpha: float = 1.0, rounded: bool = true) -> void:
	var eye := _eye()
	var light := Vector3(-0.4, -0.6, 0.7).normalized()
	var c := cos(angle)
	var s := sin(angle)
	var order: Array = []
	for b in boxes:
		var mid := Vector3((b.x0 + b.x1) * 0.5, (b.y0 + b.y1) * 0.5 - centre, (b.z0 + b.z1) * 0.5 - centre)
		var depth := mid.x * eye.x + (mid.y * c + mid.z * s) * eye.y + (-mid.y * s + mid.z * c) * eye.z
		order.append([depth, b])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Faces: corner indices (bit 0 x, bit 1 y, bit 2 z) and the outward normal in (x, y, z).
	var faces := [
		[[0, 2, 6, 4], Vector3(-1, 0, 0)], [[1, 3, 7, 5], Vector3(1, 0, 0)],
		[[0, 1, 5, 4], Vector3(0, -1, 0)], [[2, 3, 7, 6], Vector3(0, 1, 0)],
		[[0, 1, 3, 2], Vector3(0, 0, -1)], [[4, 5, 7, 6], Vector3(0, 0, 1)],
	]
	# Oval runs of the shape, left to right, so each can meet its neighbours halfway (small ramps
	# instead of one-cell steps between runs).
	var ovals := {}
	if rounded:
		var runs: Array = []
		for b in boxes:
			if b.target:
				runs.append(b)
		runs.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.x0 < q.x0)
		var ext: Array = []
		for b in runs:
			ext.append(_oval_extent(b, c, s, centre))
		for k in runs.size():
			var me: Vector2 = ext[k]
			var prev: Vector2 = ext[k - 1] if k > 0 and runs[k - 1].x1 == runs[k].x0 else me
			var next: Vector2 = ext[k + 1] if k + 1 < runs.size() and runs[k + 1].x0 == runs[k].x1 else me
			ovals[runs[k]] = [(prev + me) * 0.5, (me + next) * 0.5]
	for entry in order:
		var b: Dictionary = entry[1]
		if b.target and rounded:
			var ends: Array = ovals.get(b, [_oval_extent(b, c, s, centre), _oval_extent(b, c, s, centre)])
			_draw_oval_strip(ci, b, ends[0], ends[1], origin, px, target_colour, alpha)
			continue
		var pts: Array[Vector2] = []
		for k in 8:
			var p := Vector3(b.x1 if (k & 1) != 0 else b.x0, b.y1 if (k & 2) != 0 else b.y0, b.z1 if (k & 4) != 0 else b.z0)
			pts.append(project(p, angle, centre, origin, px))
		var base: Color = target_colour if b.target else waste_colour
		if not b.target:
			# Rough, uneven chunks: each box a slightly different tone.
			base = base.darkened(0.12 * absf(sin(float(b.x0) * 12.9898 + float(b.y0 + b.z0) * 78.233)))
		for f in faces:
			var n: Vector3 = f[1]
			var nv := Vector3(n.x, n.y * c + n.z * s, -n.y * s + n.z * c)
			if nv.dot(eye) <= 0.0001:
				continue
			var shade := 0.5 + 0.5 * maxf(0.0, nv.dot(light))
			var col := Color(base.r * shade, base.g * shade, base.b * shade, alpha)
			var idx: Array = f[0]
			ci.draw_colored_polygon(PackedVector2Array([pts[idx[0]], pts[idx[1]], pts[idx[2]], pts[idx[3]]]), col)


## (centre on screen, half extent) of a shape run's oval at this turn, in cells.
static func _oval_extent(b: Dictionary, c: float, s: float, centre: float) -> Vector2:
	var a: float = (b.y1 - b.y0) * 0.5
	var bb: float = (b.z1 - b.z0) * 0.5
	var yc: float = (b.y0 + b.y1) * 0.5 - centre
	var zc: float = (b.z0 + b.z1) * 0.5 - centre
	return Vector2(yc * c + zc * s, sqrt(a * a * c * c + bb * bb * s * s))


## One run of the shape along the length, drawn as an oval in cross-section: its height on
## screen is the oval's extent at this turn (`at_left` and `at_right`: centre and half extent at
## each end), shaded as a lit round surface.
static func _draw_oval_strip(ci: CanvasItem, b: Dictionary, at_left: Vector2, at_right: Vector2, origin: Vector2, px: float,
		colour: Color, alpha: float) -> void:
	var left: Array[Vector2] = []
	var right: Array[Vector2] = []
	var shades: Array[Color] = []
	for k in BANDS + 1:
		var t := -1.0 + 2.0 * float(k) / BANDS
		var nw := sqrt(maxf(0.0, 1.0 - t * t))
		var lit := maxf(0.0, -0.55 * t + 0.83 * nw)
		var shade := 0.42 + 0.58 * lit
		left.append(origin + Vector2(b.x0, at_left.x + t * at_left.y) * px)
		right.append(origin + Vector2(b.x1, at_right.x + t * at_right.y) * px)
		shades.append(Color(colour.r * shade, colour.g * shade, colour.b * shade, alpha))
	# One quad per band (a single long polygon triangulates into streaks).
	for k in BANDS:
		ci.draw_polygon(PackedVector2Array([left[k], right[k], right[k + 1], left[k + 1]]),
			PackedColorArray([shades[k], shades[k], shades[k + 1], shades[k + 1]]))
