class_name CaveWallView
extends Node2D
## Painted far-wall faces, wall ends and ore seams over the painted rock tops.
##
## Camera grammar (axis-aligned, tilted top-down): a rock cell with open floor directly south of
## it shows its face, painted inside that rock cell so the art never reaches over walkable floor.
## Faces repeat along a wall from the T04 stone or compacted-earth run; where a stone run meets an
## earth run with room on both sides, the T00 stone-to-earth join is painted over the boundary.
## Exposed wall ends get the narrow T04 end module. Other rock edges (sides, near rims) are the
## crest drawn by the ground shader. Redrawn whenever the terrain changes.

const ORE_SPRITES := {
	&"coal_ore_rock": &"ore_coal", &"iron_ore_rock": &"ore_copper", &"tungsten_ore_rock": &"ore_speckled",
}
const JOIN_CELLS_EACH_SIDE := 3
## `-- --classic-ore`: coal keeps the older boulder sprite on every coal cell (the A control for
## Morrie's ore pilot). Otherwise coal is drawn only on exposed faces by CaveOreFaceView.
const CLASSIC_ORE_FLAG := "--classic-ore"

var map: TerrainMap
var ground: CaveGroundView
var lib: CaveArtLibrary
var _queued := false
## False: coal is left to the face-seam layer (CaveOreFaceView).
var classic_coal := OS.get_cmdline_user_args().has(CLASSIC_ORE_FLAG)

## Statistics of the last draw, for tests and the known-issues list.
var face_cells := 0
var joins_drawn := 0
var hard_switches := 0
var ends_drawn := 0
## Short stone/earth switches blended instead of the join piece.
var crossfades := 0


func setup(p_map: TerrainMap, p_ground: CaveGroundView, library: CaveArtLibrary) -> void:
	map = p_map
	ground = p_ground
	lib = library
	name = "CaveWalls"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map.cell_changed.connect(_on_cell_changed)
	queue_redraw()


func _on_cell_changed(_cell: Vector2i) -> void:
	if not _queued:
		_queued = true
		_redraw_later.call_deferred()


func _redraw_later() -> void:
	_queued = false
	queue_redraw()


func is_face(cell: Vector2i) -> bool:
	var cls := ground.class_at(cell)
	return cls != CaveGroundView.CLASS_OPEN and cls != CaveGroundView.CLASS_TILE \
			and ground.class_at(cell + Vector2i(0, 1)) == CaveGroundView.CLASS_OPEN


## Host face for `cell`. Ore takes the face of the rock round it (settled once per ore run, see
## CaveGroundView.ore_host_is_earth), so a coal vein in a dirt wall sits in a dirt face instead of
## a lone slate block.
func style_of(cell: Vector2i) -> StringName:
	var cls := ground.class_at(cell)
	if cls == CaveGroundView.CLASS_ORE:
		return &"earth" if ground.ore_host_is_earth(cell) else &"stone"
	return &"earth" if cls == CaveGroundView.CLASS_EARTH else &"stone"


func _draw() -> void:
	face_cells = 0
	joins_drawn = 0
	hard_switches = 0
	ends_drawn = 0
	crossfades = 0
	var t := float(Grid.TILE_SIZE)
	for y in range(-1, map.size.y + 1):
		var x := -1
		while x <= map.size.x:
			if not is_face(Vector2i(x, y)):
				x += 1
				continue
			# One run of consecutive face cells on this row.
			var run: Array[Vector2i] = []
			while x <= map.size.x and is_face(Vector2i(x, y)):
				run.append(Vector2i(x, y))
				x += 1
			_draw_run(run, t)
	for y in map.size.y:
		for x2 in map.size.x:
			var cell := Vector2i(x2, y)
			var id := map.get_terrain(cell).id
			if ORE_SPRITES.has(id) and (classic_coal or id != CaveOreFaceView.COAL):
				_draw_ore(cell, ORE_SPRITES[id])


func _draw_run(run: Array[Vector2i], t: float) -> void:
	face_cells += run.size()
	for cell in run:
		_draw_face(cell, style_of(cell), t)
	# Joins between stone and earth stretches.
	for i in range(1, run.size()):
		var a := style_of(run[i - 1])
		var b := style_of(run[i])
		if a == b:
			continue
		var ok := i >= JOIN_CELLS_EACH_SIDE and run.size() - i >= JOIN_CELLS_EACH_SIDE
		if ok:
			for k in range(i - JOIN_CELLS_EACH_SIDE, i + JOIN_CELLS_EACH_SIDE):
				if style_of(run[k]) != (a if k < i else b):
					ok = false
		if ok:
			_draw_join(run[i], a == &"stone", t)
			joins_drawn += 1
		else:
			hard_switches += 1
			_draw_crossfade(run[i - 1], a, run[i], b, t)
	# Exposed ends (the floor wraps round the end of the wall).
	var first := run[0]
	var last := run[run.size() - 1]
	if ground.class_at(first + Vector2i(-1, 0)) == CaveGroundView.CLASS_OPEN:
		_draw_end(first, style_of(first), Vector2(first) * t, t)
	if ground.class_at(last + Vector2i(1, 0)) == CaveGroundView.CLASS_OPEN:
		_draw_end(last, style_of(last), Vector2(last + Vector2i(1, 0)) * t, t)


func _draw_face(cell: Vector2i, style: StringName, t: float) -> void:
	var sprite := StringName("wall_%s_strip" % style)
	var tex := lib.texture(sprite)
	var ws := lib.world_size(sprite)
	var ppu := lib.ppu_of(sprite)
	var bottom := (cell.y + 1) * t
	var x0 := cell.x * t
	var done := 0.0
	while done < t - 0.001:
		var u := fposmod(x0 + done, ws.x)
		var seg := minf(t - done, ws.x - u)
		draw_texture_rect_region(tex, Rect2(x0 + done, bottom - ws.y, seg, ws.y),
				Rect2(u * ppu, 0, seg * ppu, tex.get_height()))
		done += seg


## A stone/earth switch too short for the T00 join piece: blend the two faces over the half cell
## each side of the boundary instead of a hard vertical seam (50/50 at the boundary).
func _draw_crossfade(left_cell: Vector2i, left_style: StringName, right_cell: Vector2i, right_style: StringName, t: float) -> void:
	var bottom := (left_cell.y + 1) * t
	var bx := right_cell.x * t
	_draw_strip_fade(right_style, bx - t * 0.5, bx, bottom, 0.0, 0.5)
	_draw_strip_fade(left_style, bx, bx + t * 0.5, bottom, 0.5, 0.0)
	crossfades += 1


func _draw_strip_fade(style: StringName, x_from: float, x_to: float, bottom: float, alpha_from: float, alpha_to: float) -> void:
	var sprite := StringName("wall_%s_strip" % style)
	var tex := lib.texture(sprite)
	var ws := lib.world_size(sprite)
	var x := x_from
	while x < x_to - 0.001:
		var u := fposmod(x, ws.x)
		var seg := minf(x_to - x, ws.x - u)
		var a0 := lerpf(alpha_from, alpha_to, (x - x_from) / (x_to - x_from))
		var a1 := lerpf(alpha_from, alpha_to, (x + seg - x_from) / (x_to - x_from))
		var u0 := u / ws.x
		var u1 := (u + seg) / ws.x
		draw_polygon(
			PackedVector2Array([Vector2(x, bottom - ws.y), Vector2(x + seg, bottom - ws.y), Vector2(x + seg, bottom), Vector2(x, bottom)]),
			PackedColorArray([Color(1, 1, 1, a0), Color(1, 1, 1, a1), Color(1, 1, 1, a1), Color(1, 1, 1, a0)]),
			PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]),
			tex)
		x += seg


func _draw_join(boundary_cell: Vector2i, stone_left: bool, t: float) -> void:
	var tex := lib.texture(&"wall_join_stone_earth")
	var ws := lib.world_size(&"wall_join_stone_earth")
	var bottom := (boundary_cell.y + 1) * t
	var cx := boundary_cell.x * t
	if stone_left:
		draw_texture_rect(tex, Rect2(cx - ws.x * 0.5, bottom - ws.y, ws.x, ws.y), false)
	else:
		draw_set_transform(Vector2(cx, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect(tex, Rect2(-ws.x * 0.5, bottom - ws.y, ws.x, ws.y), false)
		draw_set_transform(Vector2.ZERO)


func _draw_end(cell: Vector2i, style: StringName, edge: Vector2, t: float) -> void:
	var sprite := StringName("wall_%s_end" % style)
	var tex := lib.texture(sprite)
	var ws := lib.world_size(sprite)
	var h := t * 1.12
	var w := ws.x * h / ws.y
	var bottom := (cell.y + 1) * t
	draw_texture_rect(tex, Rect2(edge.x - w * 0.5, bottom - h, w, h), false)
	ends_drawn += 1


func _draw_ore(cell: Vector2i, sprite: StringName) -> void:
	var tex := lib.texture(sprite)
	var ws := lib.world_size(sprite)
	var c := Grid.cell_to_world(cell)
	var flip := (hash(cell) & 1) == 1
	if flip:
		draw_set_transform(c, 0.0, Vector2(-1, 1))
		draw_texture_rect(tex, Rect2(-ws * 0.5 + Vector2(0, 2), ws), false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex, Rect2(c - ws * 0.5 + Vector2(0, 2), ws), false)
