extends Node2D
## World-space tactical feedback: 5-ft grid near the fight, reachable area, path preview with
## remaining allowance, hit % above targets during ability targeting, pending cave-in markers and
## floating damage numbers. Pure presentation: CombatFeature fills the fields every frame.

var active := false
## cell -> cost, for the current player's reachable cells.
var reachable: Dictionary = {}
var path: Array = []
var path_cost := 0
var path_ok := true
## Disengage contest on the previewed path: {chance, step_index} or {}.
var path_contest: Dictionary = {}
var move_left := 0
var hover_cell: Variant = null
var grid_centre := Vector2i.ZERO
var grid_radius := 10
## [{pos: Vector2, text: String, color: Color}] hit chances shown above targets.
var target_labels: Array = []
## Cells of active-turn creature for a ring.
var active_cells: Array = []
## Cells that will collapse at the end of Rascal's turn / later.
var collapse_armed: Array = []
var collapse_pending: Array = []
var is_visible_cell: Callable

var _floaters: Array = []  # {pos, text, color, t, life}


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # UI plate and text only; the world keeps nearest
	z_index = 6


func float_text(world_pos: Vector2, text: String, color: Color, big: bool = false) -> void:
	_floaters.append({ "pos": world_pos + Vector2(randf_range(-4, 4), -14), "text": text, "color": color, "t": 0.0, "life": 1.1, "big": big })


func _process(delta: float) -> void:
	for f in _floaters:
		f.t += delta
		f.pos.y -= delta * 28.0
	_floaters = _floaters.filter(func(f: Dictionary) -> bool: return f.t < f.life)
	queue_redraw()


func _draw() -> void:
	var ts := float(Grid.TILE_SIZE)
	if active:
		# Grid lines near the fight (the map has no arena bounds; this is only a reading aid).
		var g := Color(1, 1, 1, 0.07)
		for y in range(grid_centre.y - grid_radius, grid_centre.y + grid_radius + 1):
			for x in range(grid_centre.x - grid_radius, grid_centre.x + grid_radius + 1):
				var c := Vector2i(x, y)
				if is_visible_cell.is_valid() and not is_visible_cell.call(c):
					continue
				draw_rect(Grid.cell_rect(c), g, false, 1.0)
		for c in reachable:
			draw_rect(Grid.cell_rect(c).grow(-2), Color(0.45, 0.75, 1.0, 0.13))
		for c in collapse_pending:
			draw_rect(Grid.cell_rect(c).grow(-3), Color(1, 0.6, 0.2, 0.5), false, 2.0)
		for c in collapse_armed:
			draw_rect(Grid.cell_rect(c).grow(-3), Color(1, 0.15, 0.1, 0.8), false, 3.0)
		for c in active_cells:
			draw_arc(Grid.cell_to_world(c), ts * 0.46, 0, TAU, 28, Color(1, 0.9, 0.4, 0.8), 2.0)
		if not path.is_empty():
			var col := Color(0.55, 0.85, 1.0, 0.9) if path_ok else Color(1, 0.35, 0.3, 0.9)
			if path_ok and not path_contest.is_empty():
				col = Color(1.0, 0.82, 0.35, 0.95)
			var pts := PackedVector2Array()
			for c in path:
				pts.append(Grid.cell_to_world(c))
			if pts.size() >= 2:
				draw_polyline(pts, col, 2.0)
			for p in pts:
				draw_circle(p, 3, col)
			var last: Vector2 = pts[pts.size() - 1]
			_text(last + Vector2(8, -8), "%d / %d" % [path_cost, move_left] if path_ok else "✕", col, 12)
			if path_ok and not path_contest.is_empty():
				var at: Vector2 = pts[mini(int(path_contest.step_index), pts.size() - 1)]
				_text(at + Vector2(0, -14), "Disengage %d%%" % roundi(float(path_contest.chance) * 100.0), col, 13)
		if hover_cell != null:
			draw_rect(Grid.cell_rect(hover_cell), Color(1, 1, 1, 0.5), false, 1.5)
		for l in target_labels:
			if l.get("plate", false):
				_hit_plate(l.pos, l.text, l.color)
			else:
				_text(l.pos, l.text, l.color, 13)
	for f in _floaters:
		var a := 1.0 - clampf((f.t - f.life * 0.6) / (f.life * 0.4), 0.0, 1.0)
		var c: Color = f.color
		c.a = a
		_text(f.pos, f.text, c, 18 if f.big else 14)


func _text(p: Vector2, t: String, c: Color, size: int) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := p - Vector2(w / 2.0, 0)
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, c.a))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## Hit chance on the painted plate (ui_hit_chance_plate, 64x32 with an 18 px body); the number
## stays live text.
func _hit_plate(p: Vector2, t: String, c: Color) -> void:
	var plate := UiTheme.tex("ui_hit_chance_plate")
	if plate == null:
		_text(p, t, c, 13)
		return
	var size := Vector2(48, 24)
	var r := Rect2(p - Vector2(size.x * 0.5, size.y * 0.5 + 4.0), size)
	draw_texture_rect(plate, r, false)
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var base := Vector2(r.get_center().x - w / 2.0, r.get_center().y + 4.0)
	draw_string_outline(font, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, c.a))
	draw_string(font, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTokens.IVORY)
