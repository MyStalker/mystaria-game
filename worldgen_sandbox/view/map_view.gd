extends Control
## Overhead debug map. Flat debug colours only. Reads the simulation and never changes it.
##
## Overview: every column shows its highest floor; a corner tick marks columns with more floors
## below. Level view: everything above the chosen level is cut away, like looking under a roof.

const W := preload("res://sim/voxel_world.gd")
const Walls := preload("res://view/wall_visuals.gd")

const ROCK := {
	W.SOFT: Color(0.27, 0.21, 0.17), W.STONE: Color(0.21, 0.20, 0.22), W.HARD: Color(0.15, 0.15, 0.18),
	W.ORE: Color(0.50, 0.33, 0.20), W.RUBBLE: Color(0.36, 0.33, 0.30), W.BEDROCK: Color(0.08, 0.08, 0.10),
	W.BRICK: Color(0.43, 0.25, 0.23), W.PLANK: Color(0.50, 0.36, 0.20),
}
const FLOOR_LOW := Color(0.23, 0.31, 0.43)
const FLOOR_HIGH := Color(0.90, 0.83, 0.67)
const ROUTE := {&"main": Color(1.0, 0.80, 0.25), &"loop": Color(0.35, 0.90, 0.75), &"branch": Color(0.85, 0.50, 0.95)}

signal tile_pressed(tile: Vector2i, button: int, mods: int)

var map := {}
## 0 = overview, otherwise the level to look at.
var view_level := 0
var walls := Walls.new()
var show_routes := true
var show_labels := true
var show_risk := true
var actor := Vector3i.ZERO
var facing := Vector2i(1, 0)
var structure: RefCounted
var findings := []
## Cells of the last shot, and tiles lowered by the last collapse.
var shot: Array[Vector3i] = []
var shot_hit := false
var lowered := {}
var hover := Vector2i(-1, -1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var t := tile_at(event.position)
		if t != hover:
			hover = t
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var mods := -1 if event.ctrl_pressed else (1 if event.shift_pressed else 0)
		tile_pressed.emit(tile_at(event.position), event.button_index, mods)


func tile_px() -> float:
	var w: W = map.world
	return floorf(minf(size.x / w.size.x, size.y / w.size.y))


func origin() -> Vector2:
	var w: W = map.world
	return ((size - Vector2(w.size.x, w.size.y) * tile_px()) / 2.0).floor()


func tile_at(p: Vector2) -> Vector2i:
	if map.is_empty():
		return Vector2i(-1, -1)
	return Vector2i(((p - origin()) / tile_px()).floor())


func centre(c: Vector3i) -> Vector2:
	return origin() + (Vector2(c.x, c.y) + Vector2(0.5, 0.5)) * tile_px()


## The floor drawn for a column, or 0 for solid wall.
func shown_floor(x: int, y: int) -> int:
	var w: W = map.world
	var top := w.size.z - 1 if view_level == 0 else view_level
	if view_level > 0 and w.is_solid(Vector3i(x, y, top)):
		return 0
	for z in range(top, 0, -1):
		if w.standable(Vector3i(x, y, z)):
			return 0 if w.get_v(Vector3i(x, y, z - 1)) == W.BRICK else z
	return 0


func floor_color(z: int) -> Color:
	var top: int = map.world.size.z - 3
	var c := FLOOR_LOW.lerp(FLOOR_HIGH, clampf(float(z - 1) / maxf(1.0, top - 1), 0.0, 1.0))
	return c.darkened(clampf(0.16 * (view_level - z), 0.0, 0.55)) if view_level > 0 else c


func _draw() -> void:
	if map.is_empty():
		return
	var w: W = map.world
	var px := tile_px()
	var o := origin()
	var font := get_theme_default_font()
	for y in w.size.y:
		for x in w.size.x:
			_draw_tile(w, x, y, o + Vector2(x, y) * px, px, font)
	# Wall faces go on top of the floor behind them, so they are a second pass.
	for y in w.size.y - 1:
		for x in w.size.x:
			if shown_floor(x, y) == 0 and shown_floor(x, y + 1) > 0:
				var mat := _wall_material(w, x, y)
				var h := walls.pixels(mat, px)
				if h >= 1.0:
					draw_rect(Rect2(o + Vector2(x * px, (y + 1) * px - h), Vector2(px, h)), (ROCK[mat] as Color).lightened(0.16))
	if show_risk and structure != null:
		for c: Vector3i in structure.dug:
			var steps: int = structure.dug[c]
			var col := Color(0.3, 0.9, 0.4, 0.35)
			if structure.pending.has(c):
				col = Color(1, 0.15, 0.1, 0.7)
			elif steps >= 4:
				col = Color(1, 0.7, 0.1, 0.5)
			draw_rect(Rect2(o + Vector2(c.x, c.y) * px, Vector2(px, px)).grow(-px * 0.2), col)
	for xy: Vector2i in lowered:
		draw_rect(Rect2(o + Vector2(xy) * px, Vector2(px, px)), Color(1, 0.35, 0.25, 0.9), false, 2.0)
	if show_routes:
		for kind: StringName in [&"branch", &"loop", &"main"]:
			for c in map.corridors:
				if c.kind == kind:
					_draw_line_cells(c.cells, ROUTE[kind], 3.0 if kind == &"main" else 2.0)
	if show_labels:
		for r in map.rooms:
			_draw_label(font, r, px)
	_draw_badge(font, map.start, "S", Color(0.35, 0.95, 0.45), px)
	_draw_badge(font, map.exit, "E", Color(1.0, 0.45, 0.40), px)
	for c: Vector3i in map.targets:
		_draw_body(c, Color(0.95, 0.35, 0.75), px)
	_draw_body(actor, Color(1, 1, 1), px)
	draw_line(centre(actor), centre(actor) + Vector2(facing) * px * 0.45, Color.BLACK, 2.0)
	if shot.size() > 1:
		draw_line(centre(shot[0]), centre(shot[-1]), Color(1, 0.3, 0.3) if shot_hit else Color(1, 1, 0.6), 2.0)
	for f in findings:
		draw_arc(centre(f.cell), px * 0.9, 0, TAU, 24, Color(1, 0.1, 0.1), 3.0)
	if hover.x >= 0 and hover.y >= 0 and hover.x < w.size.x and hover.y < w.size.y:
		draw_rect(Rect2(o + Vector2(hover) * px, Vector2(px, px)), Color(1, 1, 1, 0.7), false, 1.0)


func _wall_material(w: W, x: int, y: int) -> int:
	if view_level > 0:
		return w.get_v(Vector3i(x, y, view_level))
	for z in range(w.size.z - 2, 0, -1):
		if w.get_v(Vector3i(x, y, z)) != W.AIR:
			return w.get_v(Vector3i(x, y, z))
	return W.STONE


func _draw_tile(w: W, x: int, y: int, at: Vector2, px: float, font: Font) -> void:
	var box := Rect2(at, Vector2(px, px))
	var z := shown_floor(x, y)
	if z == 0:
		draw_rect(box, ROCK.get(_wall_material(w, x, y), ROCK[W.STONE]))
		return
	var c := Vector3i(x, y, z)
	draw_rect(box, floor_color(z))
	var v := w.get_v(c)
	if w.get_v(c - W.UP) == W.PLANK:
		draw_rect(box, Color(ROCK[W.PLANK], 0.75))
		draw_line(at + Vector2(0, px * 0.5), at + Vector2(px, px * 0.5), Color(0, 0, 0, 0.35), 1.0)
	if v == W.STAIR:
		var d := Vector2(w.stair_vec(c))
		var side := Vector2(absf(d.y), absf(d.x)) * px * 0.4
		var mid := at + Vector2(px, px) * 0.5
		for k in 3:
			var p := mid + d * px * (k - 1) * 0.3
			draw_line(p - side, p + side, Color(0.1, 0.1, 0.1, 0.35 + 0.25 * k), 2.0)
	elif v == W.PROP:
		draw_rect(box.grow(-px * 0.3), Color(0.60, 0.42, 0.22))
	var units := 0
	for k in range(z, mini(z + 2, w.size.z)):
		units += w.water[w.idx(Vector3i(x, y, k))]
	if units > 0:
		draw_rect(box, Color(0.15, 0.55, 0.95, 0.25 + 0.17 * mini(units, 3)))
	var below := false
	for k in range(1, z):
		below = below or w.standable(Vector3i(x, y, k))
	if below:
		draw_colored_polygon([at, at + Vector2(px * 0.45, 0), at + Vector2(0, px * 0.45)], Color(0.05, 0.9, 0.95))
	if px >= 26:
		draw_string(font, at + Vector2(px - 14, px - 5), str(z), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.6))


func _draw_line_cells(cells: Array, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for c: Vector3i in cells:
		pts.append(centre(c))
	if pts.size() > 1:
		draw_polyline(pts, color, width)


func _draw_label(font: Font, r: Dictionary, px: float) -> void:
	if not r.has("rect"):
		return
	var text: String = ("%d. %s" % [r.order + 1, r.label]) if r.on_main else r.label
	var at := origin() + Vector2(r.rect.position) * px + Vector2(0, -3)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_rect(Rect2(at + Vector2(-2, -13), Vector2(wide + 6, 16)), Color(0.05, 0.05, 0.07, 0.85))
	draw_string(font, at + Vector2(1, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ROUTE[&"main"] if r.on_main else ROUTE[&"branch"])


func _draw_badge(font: Font, c: Vector3i, text: String, color: Color, px: float) -> void:
	var r := maxf(7.0, px * 0.3)
	draw_circle(centre(c), r, color)
	draw_string(font, centre(c) + Vector2(-4, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK)


## Solid when that body's floor is the one on show; an outline when it is under (or above) it.
func _draw_body(c: Vector3i, color: Color, px: float) -> void:
	var r := maxf(4.0, px * 0.28)
	if shown_floor(c.x, c.y) == c.z:
		draw_circle(centre(c), r, color)
		draw_arc(centre(c), r, 0, TAU, 20, Color.BLACK, 1.5)
	else:
		draw_arc(centre(c), r + 2.0, 0, TAU, 20, color, 2.5)
