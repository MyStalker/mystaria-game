extends Node2D
## Presentation of CaveInSystem: wooden supports, unstable-tile outlines, the pulsing red area of a
## pending cave-in, falling pebbles, collapse dust, the hold-to-place/remove ring, and camera shake.
## Placeholder art drawn with primitives.
##
## Draws below the fog (absolute z 3, fog is 5), and only shows warnings on tiles Rascal can see
## right now, so nothing here reveals concealed or remembered-but-changed ground. Supports sit above
## Rascal (z 0) because they are roof timbers he walks under.

const Z := 3
const SYMBOL_Z := 12
const PEBBLE_COLORS: Array[Color] = [Color(0.55, 0.5, 0.45), Color(0.42, 0.38, 0.34), Color(0.65, 0.6, 0.52)]

var system: CaveInSystem
var config: StructureConfig
var camera: Camera2D
## For the danger symbol over his head.
var rascal: Node2D
## Callable(cell) -> bool: is the cell in Rascal's sight now? Unset = everything visible.
var is_visible_cell: Callable

## Hold-to-place/remove feedback, set by StructureFeature each frame.
var action_cell: Variant = null
var action_progress := 0.0
var action_removing := false
var action_valid := true

var _pebbles: Array = []   # { pos: Vector2, vel: Vector2, t: float, life: float, size: float, color: Color }
var _dust: Array = []      # { pos: Vector2, r: float, t: float, life: float }
var _time := 0.0
var _symbol: Node2D
var _danger_t := 0.0
var _danger_total := 1.0
var _shake := 0.0
var _shake_peak := 0.0
var _applied_offset := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	z_index = Z
	z_as_relative = false
	_rng.randomize()


func _ready() -> void:
	Events.collapse_happened.connect(_on_collapse_happened)
	# The danger symbol floats over Rascal's head, above the fog (it is about him, not the terrain).
	_symbol = Node2D.new()
	_symbol.name = "DangerSymbol"
	_symbol.z_index = SYMBOL_Z
	_symbol.z_as_relative = false
	_symbol.draw.connect(_draw_symbol)
	add_child(_symbol)


func _exit_tree() -> void:
	if camera != null and is_instance_valid(camera):
		camera.offset -= _applied_offset
		_applied_offset = Vector2.ZERO


## Shows the danger symbol (a warning triangle) over Rascal's head for `seconds`.
func show_danger_symbol(seconds: float) -> void:
	_danger_total = maxf(seconds, 0.01)
	_danger_t = _danger_total


func danger_symbol_visible() -> bool:
	return _danger_t > 0.0


func _visible(cell: Vector2i) -> bool:
	return not is_visible_cell.is_valid() or is_visible_cell.call(cell)


## Active falling pebbles (for tests).
func pebble_count() -> int:
	return _pebbles.size()


func _process(delta: float) -> void:
	if system == null:
		return
	_time += delta
	# Pebbles from unstable tiles (sparse) and from tiles about to fall (heavy, more as time runs out).
	var pending := system.pending_cells()
	if config.show_unstable_tiles and config.unstable_pebbles_per_second > 0.0:
		for c in system.stability.cells_at_level(StabilityMap.Level.UNSTABLE):
			if not pending.has(c) and _visible(c) and _rng.randf() < config.unstable_pebbles_per_second * delta:
				_spawn_pebble(c, 1)
	var rumble := -1.0
	for z in system.zones:
		var rate := config.warning_pebbles_per_second * (0.5 + z.progress())
		for c in z.cells:
			if _visible(c) and _rng.randf() < rate * delta:
				_spawn_pebble(c, 1 + int(z.progress() * 2.0))
		rumble = maxf(rumble, z.progress())
	if rumble >= 0.0:
		# Light shake that builds as the roof is about to fall.
		_shake = maxf(_shake, lerpf(config.warning_shake_pixels, config.warning_shake_end_pixels, rumble))
	_danger_t = maxf(0.0, _danger_t - delta)
	_step_particles(delta)
	_update_shake(delta)
	queue_redraw()
	_symbol.queue_redraw()


func _spawn_pebble(cell: Vector2i, n: int) -> void:
	var rect := Grid.cell_rect(cell)
	for i in n:
		var start := rect.position + Vector2(_rng.randf_range(3, rect.size.x - 3), _rng.randf_range(0, 6))
		_pebbles.append({
			"pos": start, "vel": Vector2(_rng.randf_range(-8, 8), _rng.randf_range(10, 30)),
			"t": 0.0, "life": _rng.randf_range(0.35, 0.6), "size": _rng.randf_range(1.5, 3.0),
			"color": PEBBLE_COLORS[_rng.randi() % PEBBLE_COLORS.size()],
		})


func _step_particles(delta: float) -> void:
	for p in _pebbles:
		p.t += delta
		p.vel.y += 260.0 * delta
		p.pos += p.vel * delta
	_pebbles = _pebbles.filter(func(p: Dictionary) -> bool: return p.t < p.life)
	for d in _dust:
		d.t += delta
	_dust = _dust.filter(func(d: Dictionary) -> bool: return d.t < d.life)


func _on_collapse_happened(cells: Array[Vector2i]) -> void:
	if system == null:
		return
	var seen := false
	for c in cells:
		if not _visible(c):
			continue
		seen = true
		_spawn_pebble(c, 6)
		_dust.append({ "pos": Grid.cell_to_world(c), "r": Grid.TILE_SIZE * 0.6, "t": 0.0, "life": 0.9 })
	if seen:
		_shake = maxf(_shake, config.collapse_shake_pixels)
		_shake_peak = _shake


func _update_shake(delta: float) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	camera.offset -= _applied_offset
	_applied_offset = Vector2.ZERO
	if _shake <= 0.05:
		_shake = 0.0
		return
	_applied_offset = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake
	camera.offset += _applied_offset
	# Rumble holds steady while zones are pending; the collapse jolt decays quickly.
	_shake = move_toward(_shake, 0.0, maxf(_shake_peak, 1.0) * 2.5 * delta)


func _draw() -> void:
	if system == null:
		return
	var ts := float(Grid.TILE_SIZE)
	# Unstable tiles: thin amber inner outline.
	if config.show_unstable_tiles:
		var pending := system.pending_cells()
		for c in system.stability.cells_at_level(StabilityMap.Level.UNSTABLE):
			if not pending.has(c) and _visible(c):
				_dashed_rect(Grid.cell_rect(c).grow(-3), config.unstable_color)
	# Pending cave-ins: pulsing red tiles, faster as time runs out, with a draining bar.
	for z in system.zones:
		var k := z.progress()
		var pulse := 0.5 + 0.5 * sin(_time * TAU * lerpf(1.5, 6.0, k))
		var fill := config.warning_color
		fill.a = config.warning_color.a * lerpf(0.6, 1.4, pulse)
		var any_visible := false
		var top_left := Vector2.INF
		for c in z.cells:
			if not _visible(c):
				continue
			any_visible = true
			var r := Grid.cell_rect(c)
			draw_rect(r, fill)
			draw_rect(r.grow(-1), Color(fill.r, fill.g, fill.b, 0.9), false, 2.0)
			if r.position.y < top_left.y or (r.position.y == top_left.y and r.position.x < top_left.x):
				top_left = r.position
		if any_visible:
			var bar := Rect2(top_left + Vector2(2, -7), Vector2(ts - 4, 4))
			draw_rect(bar, Color(0, 0, 0, 0.6))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * (1.0 - k), bar.size.y)), Color(1, 0.3, 0.2, 0.95))
	# Supports.
	for c: Vector2i in system.support_cells():
		_draw_support(c, config.support_color)
	# Falling pebbles and dust.
	for d: Dictionary in _dust:
		var a: float = 1.0 - d.t / d.life
		draw_circle(d.pos, d.r * (1.0 + d.t), Color(0.55, 0.5, 0.45, 0.35 * a))
	for p: Dictionary in _pebbles:
		var col: Color = p.color
		col.a = 1.0 - maxf(0.0, p.t / p.life - 0.7) / 0.3
		var size: float = p.size
		draw_rect(Rect2(p.pos - Vector2.ONE * size * 0.5, Vector2.ONE * size), col)
	# Hold-to-place / remove ring.
	if action_cell != null:
		var center := Grid.cell_to_world(action_cell)
		var col := Color(1, 0.9, 0.5) if action_valid else Color(1, 0.35, 0.3)
		if not action_removing and action_valid:
			var ghost := config.support_color
			ghost.a = 0.35 + 0.4 * action_progress
			_draw_support(action_cell, ghost)
		draw_rect(Grid.cell_rect(action_cell).grow(-1), Color(col, 0.7), false, 1.5)
		draw_arc(center, ts * 0.42, -PI / 2, -PI / 2 + TAU * action_progress, 32, col, 3.0)


## Yellow warning triangle with "!" over Rascal's head, bobbing, fading out at the end.
func _draw_symbol() -> void:
	if _danger_t <= 0.0 or rascal == null or not is_instance_valid(rascal):
		return
	var a := clampf(_danger_t / minf(0.3, _danger_total), 0.0, 1.0)
	var top := rascal.global_position + Vector2(0, -52 + sin(_time * 10.0) * 1.5)
	var ink := Color(0.15, 0.1, 0.0, a)
	var tri := PackedVector2Array([top + Vector2(0, -9), top + Vector2(10, 8), top + Vector2(-10, 8)])
	_symbol.draw_colored_polygon(tri, Color(1.0, 0.82, 0.1, a))
	_symbol.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), ink, 1.5)
	_symbol.draw_rect(Rect2(top + Vector2(-1.25, -4), Vector2(2.5, 7)), ink)
	_symbol.draw_rect(Rect2(top + Vector2(-1.25, 4.5), Vector2(2.5, 2.2)), ink)


## Placeholder timber set: two posts and a cap beam across the tunnel. The beam runs across the
## tunnel (perpendicular to the open direction) when that can be told from the neighbours.
func _draw_support(c: Vector2i, color: Color) -> void:
	var r := Grid.cell_rect(c)
	var t := system.terrain
	var open_ns := not t.is_solid(c + Vector2i(0, -1)) or not t.is_solid(c + Vector2i(0, 1))
	var open_we := not t.is_solid(c + Vector2i(-1, 0)) or not t.is_solid(c + Vector2i(1, 0))
	var horizontal_beam := not (open_we and not open_ns)
	var dark := color.darkened(0.35)
	var post := 7.0
	var beam := 5.0
	if horizontal_beam:
		var y := r.get_center().y - beam / 2
		draw_rect(Rect2(r.position.x + 2, y, r.size.x - 4, beam), color)
		draw_rect(Rect2(r.position.x + 1, r.get_center().y - post / 2, post, post), dark)
		draw_rect(Rect2(r.end.x - 1 - post, r.get_center().y - post / 2, post, post), dark)
	else:
		var x := r.get_center().x - beam / 2
		draw_rect(Rect2(x, r.position.y + 2, beam, r.size.y - 4), color)
		draw_rect(Rect2(r.get_center().x - post / 2, r.position.y + 1, post, post), dark)
		draw_rect(Rect2(r.get_center().x - post / 2, r.end.y - 1 - post, post, post), dark)


func _dashed_rect(r: Rect2, color: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		draw_dashed_line(pts[i], pts[i + 1], color, 1.5, 4.0)
