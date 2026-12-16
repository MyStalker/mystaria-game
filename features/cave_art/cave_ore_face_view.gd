class_name CaveOreFaceView
extends Node2D
## Coal veins on exposed wall faces (Morrie's coal vein rendering decision, 2026-12-16).
##
## The host wall face is painted first by CaveWallView; this layer then lays coal over it, only
## where a `coal_ore_rock` cell shows its face (rock with open floor directly south). Never on the
## rock top (the cap), the floor, a hidden vein or a missing tile: those cells are not faces.
##
## How a vein is drawn (cave_ore_vein.gdshader does the per-pixel work; the maths is mirrored here
## in vein_centre() / vein_half_width() / taper_at() for tests and captures):
## - Each wall row has one seeded path: its height and thickness are smooth functions of world x,
##   seeded by the row and the cave seed. Neighbouring coal faces sample the same path, so a run
##   reads as one vein across cell boundaries, with no repeating stamp grid. The painted coal is
##   Morrie's T06 band (ore_face_coal.png), laid along that path.
## - The vein is fitted to the painted face, not the square cell: it is masked by the host strip's
##   own alpha (also checked a few pixels higher, so the uneven top edge, the rim and the cap stay
##   clear) and fades out above the floor line.
## - Where the coal stops, the vein tapers to a point instead of being cut: against a plain wall
##   face it tapers right at the boundary; at an exposed wall end (an outer corner, where the floor
##   wraps round and the end piece is painted) it ends short of the end piece.
## - Across a stone/earth change inside one vein the path stays the same and the tint blends to
##   the host. Coal cells take their host face from the rock round them (CaveWallView.style_of).
## - Mining a cell clears its section only; the cells either side get a new tapered end. Nothing
##   is re-rolled, because the path depends only on the row, world x and the seed.
## Collision, drops, generation, lighting and fog are untouched (presentation only).

const COAL := &"coal_ore_rock"
const TEXTURE := preload("res://assets/environment/cave/ore/ore_face_coal.png")
const SHADER := preload("res://features/cave_art/cave_ore_vein.gdshader")

## Vein centre above the bottom edge of the face, world px.
const BAND_Y := 15.0
## Wave amplitudes of the path (world px) and their spatial frequencies (per world px).
const WAVE := Vector3(3.0, 1.6, 0.7)
const WAVE_FREQ := Vector3(0.045, 0.13, 0.31)
## Half thickness of the vein, world px (before the slow width wobble and end taper).
const HALF_W := 5.0
## Taper length at an end, and how far short of the cell edge the taper reaches zero: against
## another wall face (WALL_MARGIN) and at an exposed wall end / outer corner (END_MARGIN, which
## clears the end piece painted over the edge).
const TAPER := 13.0
const WALL_MARGIN := 1.0
const END_MARGIN := 8.0
## The host face must also be painted this far above a vein pixel (feathers the top edge).
const ERODE := 3.0
## Tint blend length across a stone/earth boundary inside a vein.
const BLEND := 8.0
## How strongly the vein takes on the host wall's colour.
const HOST_TINT := 0.25
## Band centre line and half thickness in ore_face_coal.png pixels, and source px per world px.
const SEAM_A := Vector2(80, 126)
const SEAM_B := Vector2(305, 73)
const SEAM_HALF_PX := 13.0
const ALONG_PX := 3.25

## What a vein does at a cell edge: carries on into the next coal face, ends against a plain wall
## face, or ends at an exposed wall end (outer corner).
enum End { CONTINUES, WALL, EXPOSED }

var map: TerrainMap
var walls: CaveWallView
var _queued := false
var _tints := {}
var _image: Image
var _cell_tex: ImageTexture
var _origin := Vector2i(-1, -1)
var _material: ShaderMaterial

## Statistics of the last layout, for tests and captures: coal face cells, segments drawn, and
## every segment as { cell, rect (the face quad, world px), left, right (End), x0, x1 (where the
## visible vein starts and stops after tapering, world px), style (host face) }.
var seam_cells := 0
var pieces := 0
var drawn: Array[Dictionary] = []


func setup(p_map: TerrainMap, p_walls: CaveWallView) -> void:
	map = p_map
	walls = p_walls
	name = "CaveOreFaces"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var size := map.size + Vector2i(2, 2)
	_image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	_fill_cells()
	_cell_tex = ImageTexture.create_from_image(_image)
	var lib := walls.lib
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var params := {
		&"cell_tex": _cell_tex,
		&"grid_origin": Vector2(_origin * Grid.TILE_SIZE),
		&"grid_size": Vector2(size),
		&"tile": float(Grid.TILE_SIZE),
		&"seam_tex": TEXTURE,
		&"seam_a": SEAM_A,
		&"seam_b": SEAM_B,
		&"seam_px": Vector2(TEXTURE.get_size()),
		&"seam_half_px": SEAM_HALF_PX,
		&"stone_strip": lib.texture(&"wall_stone_strip"),
		&"earth_strip": lib.texture(&"wall_earth_strip"),
		&"strip_world": lib.world_size(&"wall_stone_strip"),
		&"stone_tint": _tint3(&"stone"),
		&"earth_tint": _tint3(&"earth"),
		&"row_seed": row_seed(),
		&"band_y": BAND_Y,
		&"wave_a": WAVE.x,
		&"wave_b": WAVE.y,
		&"wave_c": WAVE.z,
		&"half_w": HALF_W,
		&"along_px": ALONG_PX,
		&"taper_len": TAPER,
		&"wall_margin": WALL_MARGIN,
		&"end_margin": END_MARGIN,
		&"erode": ERODE,
		&"blend_len": BLEND,
	}
	for key in params:
		_material.set_shader_parameter(key, params[key])
	material = _material
	map.cell_changed.connect(_on_cell_changed)
	queue_redraw()


func _on_cell_changed(_cell: Vector2i) -> void:
	if not _queued:
		_queued = true
		_redraw_later.call_deferred()


func _redraw_later() -> void:
	_queued = false
	_fill_cells()
	_cell_tex.update(_image)
	queue_redraw()


## True when `cell` is coal showing its face (where the vein is drawn).
func is_ore_face(cell: Vector2i) -> bool:
	return map.get_terrain(cell).id == COAL and walls.is_face(cell)


func _draw() -> void:
	for seg in layout():
		draw_rect(seg.rect, Color.WHITE)


## Every vein segment for the current terrain, without drawing (the draw covers exactly these
## quads; the shader shapes the vein inside them). Refreshes `seam_cells`, `pieces` and `drawn`.
func layout() -> Array[Dictionary]:
	seam_cells = 0
	drawn.clear()
	for y in map.size.y:
		for x in map.size.x:
			var seg := segment(Vector2i(x, y))
			if not seg.is_empty():
				seam_cells += 1
				drawn.append(seg)
	pieces = drawn.size()
	return drawn


## The vein segment on coal face `cell`, or {} if the cell is not a coal face.
func segment(cell: Vector2i) -> Dictionary:
	if not is_ore_face(cell):
		return {}
	var t := float(Grid.TILE_SIZE)
	var left := end_kind(cell, -1)
	var right := end_kind(cell, 1)
	var bottom := (cell.y + 1) * t
	var face_h := minf(walls.lib.world_size(&"wall_stone_strip").y, t)
	return {
		"cell": cell,
		"rect": Rect2(cell.x * t, bottom - face_h, t, face_h),
		"left": left,
		"right": right,
		"x0": cell.x * t + margin_of(left),
		"x1": (cell.x + 1) * t - margin_of(right),
		"style": walls.style_of(cell),
	}


## What the vein does at the `side` (-1 left, 1 right) edge of coal face `cell`.
func end_kind(cell: Vector2i, side: int) -> End:
	var nb := cell + Vector2i(side, 0)
	if is_ore_face(nb):
		return End.CONTINUES
	if walls.ground.class_at(nb) == CaveGroundView.CLASS_OPEN:
		return End.EXPOSED
	return End.WALL


## Distance from the cell edge where the taper reaches zero, for an end of this kind.
static func margin_of(kind: End) -> float:
	match kind:
		End.WALL:
			return WALL_MARGIN
		End.EXPOSED:
			return END_MARGIN
	return 0.0


## The vein's centre line (world y) on wall row `row` at world x. Same formula as the shader.
func vein_centre(row: int, x: float) -> float:
	var p1 := _hash1(row * 3.1 + 1.0) * TAU
	var p2 := _hash1(row * 5.7 + 2.0) * TAU
	var p3 := _hash1(row * 7.3 + 3.0) * TAU
	var off := WAVE.x * sin(x * WAVE_FREQ.x + p1) + WAVE.y * sin(x * WAVE_FREQ.y + p2) \
			+ WAVE.z * sin(x * WAVE_FREQ.z + p3)
	return (row + 1) * Grid.TILE_SIZE - BAND_Y + off


## The vein's half thickness on row `row` at world x, before end tapering. Same as the shader.
func vein_half_width(row: int, x: float) -> float:
	var p4 := _hash1(row * 9.1 + 4.0) * TAU
	var p5 := _hash1(row * 11.3 + 5.0) * TAU
	return HALF_W * (0.8 + 0.28 * sin(x * 0.07 + p4) + 0.12 * sin(x * 0.23 + p5))


## End taper (0..1) at world x on coal face `cell`, as the shader computes it: 1 inside a run,
## 0 at the point where the vein ends. 0 for a cell that is not a coal face.
func taper_at(cell: Vector2i, x: float) -> float:
	if not is_ore_face(cell):
		return 0.0
	var t := float(Grid.TILE_SIZE)
	var lx := x - cell.x * t
	return _side_taper(end_kind(cell, -1), lx) * _side_taper(end_kind(cell, 1), t - lx)


static func _side_taper(kind: End, dist: float) -> float:
	if kind == End.CONTINUES:
		return 1.0
	var m := margin_of(kind)
	return smoothstep(m, m + TAPER, dist)


## Per-cave phase seed for the vein paths (from the map's seed, so a reload draws the same veins).
func row_seed() -> float:
	return float(posmod(int(map.metadata.get("seed", 0)), 1000)) * 0.731


func _hash1(n: float) -> float:
	# Same as the shader's hash1 (GLSL fract of a sine hash), in 32-bit float as the GPU computes it.
	var v := sin(n * 12.9898 + row_seed() * 78.233) * 43758.5453
	return v - floorf(v)


## Per-cell data for the shader: r coal face, g earth host, b open floor.
func _fill_cells() -> void:
	for ty in _image.get_height():
		for tx in _image.get_width():
			var cell := Vector2i(tx, ty) + _origin
			var c := Color(0, 0, 0, 1)
			if is_ore_face(cell):
				c.r = 1.0
				c.g = 1.0 if walls.style_of(cell) == &"earth" else 0.0
			if walls.ground.class_at(cell) == CaveGroundView.CLASS_OPEN:
				c.b = 1.0
			_image.set_pixel(tx, ty, c)


func _tint3(style: StringName) -> Vector3:
	var c := _tint(style)
	return Vector3(c.r, c.g, c.b)


## Modulate that pulls the vein toward the host wall's average colour (computed once per style).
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
