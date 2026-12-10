extends Node2D
## Strike and break feedback: stone chips, a white hit flash, a camera nudge, debris and dust when
## a cell breaks, and floating "+1 Copper ore" text. Presentation only; MiningFeature calls
## strike()/broke() with the result of each landed strike. Sounds are the audio thread's job
## (it listens to Events.tile_struck / tile_broken).

var config: MiningConfig
var camera: Camera2D

var _flashes: Array = []   # [{ "rect": Rect2, "t": float }]
var _popups: Array = []    # [{ "text": String, "pos": Vector2, "t": float, "color": Color }]
var _shake_t := 0.0
var _shake_strength := 0.0
var _applied_offset := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## Cell outlined as the current mining target (null for none) and its colour. Set every frame by
## MiningFeature; replaces the mouse-cell outline while the pickaxe is selected.
var target_cell: Variant = null
var target_color := Color.WHITE


## A strike landed on `cell` from `from` (Rascal's position).
func strike(cell: Vector2i, from: Vector2, terrain: TerrainDef) -> void:
	var rect := Grid.cell_rect(cell)
	var impact := _impact_point(rect, from)
	var away_from_wall := (from - impact).normalized()
	if away_from_wall == Vector2.ZERO:
		away_from_wall = Vector2.DOWN
	_burst(impact, away_from_wall, 65.0, config.chip_particles, terrain.placeholder_color, Vector2(50, 130), Vector2(1.5, 3.0), 0.35)
	_flashes.append({ "rect": rect, "t": 0.0 })
	_shake(config.strike_shake_pixels)
	queue_redraw()


## The strike broke the cell. `drop` / `collected` / `dropped` describe the award.
func broke(cell: Vector2i, terrain: TerrainDef, drop: ItemDef, collected: int, dropped: int) -> void:
	var centre := Grid.cell_to_world(cell)
	_burst(centre, Vector2.UP, 180.0, config.break_particles, terrain.placeholder_color, Vector2(40, 150), Vector2(2.0, 4.5), 0.5)
	_burst(centre, Vector2.UP, 180.0, config.dust_particles, Color(0.7, 0.66, 0.6, 0.55), Vector2(10, 35), Vector2(4.0, 7.0), 0.7, 0.0)
	if drop != null:
		# Ore glints so the award reads as treasure, not more rubble.
		_burst(centre, Vector2.UP, 180.0, 6, drop.placeholder_color.lightened(0.3), Vector2(30, 80), Vector2(1.5, 2.5), 0.6)
		if collected > 0:
			popup("+%d %s" % [collected, drop.display_name], centre, drop.placeholder_color.lightened(0.45))
		if dropped > 0:
			popup("Inventory full: dropped", centre + Vector2(0, 12), Color(1, 0.55, 0.45))
	_shake(config.break_shake_pixels)
	queue_redraw()


func active_flash_count() -> int:
	return _flashes.size()


func _process(delta: float) -> void:
	for f in _flashes:
		f.t += delta
	_flashes = _flashes.filter(func(f: Dictionary) -> bool: return f.t < config.flash_seconds)
	for p in _popups:
		p.t += delta
	_popups = _popups.filter(func(p: Dictionary) -> bool: return p.t < config.popup_seconds)
	_update_shake(delta)
	queue_redraw()


func _draw() -> void:
	if target_cell != null:
		draw_rect(Grid.cell_rect(target_cell).grow(-1), target_color, false, 2.0)
	for f in _flashes:
		var k: float = 1.0 - f.t / config.flash_seconds
		draw_rect(f.rect, Color(1, 1, 1, config.flash_alpha * k))
	var font := ThemeDB.fallback_font
	for p in _popups:
		var k: float = p.t / config.popup_seconds
		var pos: Vector2 = p.pos + Vector2(0, -config.popup_rise_pixels * ease(k, 0.4))
		var c: Color = p.color
		c.a = 1.0 - ease(k, 3.0)
		var size := 10
		var w := font.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string_outline(font, pos - Vector2(w / 2.0, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0, 0, 0, c.a * 0.8))
		draw_string(font, pos - Vector2(w / 2.0, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## Point on the struck cell's edge nearest Rascal, nudged inside so chips start on the rock face.
static func _impact_point(rect: Rect2, from: Vector2) -> Vector2:
	var p := Vector2(clampf(from.x, rect.position.x, rect.end.x), clampf(from.y, rect.position.y, rect.end.y))
	return p.move_toward(rect.get_center(), 3.0)


func _burst(at: Vector2, direction: Vector2, spread_degrees: float, amount: int, color: Color,
		speed: Vector2, scale_range: Vector2, lifetime: float, gravity: float = 320.0) -> void:
	if amount <= 0:
		return
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = lifetime
	p.direction = direction
	p.spread = spread_degrees
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	# Top-down three-quarter view: a little downward pull reads as chips arcing to the floor.
	p.gravity = Vector2(0, gravity)
	p.damping_min = 60.0
	p.damping_max = 120.0
	p.scale_amount_min = scale_range.x
	p.scale_amount_max = scale_range.y
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	var ramp := Gradient.new()
	ramp.set_color(0, color.darkened(0.25))
	ramp.set_color(1, color.lightened(0.2))
	p.color_initial_ramp = ramp
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.6, Color.WHITE)
	p.color_ramp = fade
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func popup(text: String, at: Vector2, color: Color = Color(1, 0.95, 0.8)) -> void:
	_popups.append({ "text": text, "pos": at + Vector2(0, -10), "t": 0.0, "color": color })


func _shake(strength: float) -> void:
	if strength <= 0.0:
		return
	_shake_strength = maxf(_shake_strength if _shake_t > 0.0 else 0.0, strength)
	_shake_t = config.shake_seconds


## Adds a decaying random offset to the camera, removing exactly what it added so other users
## of Camera2D.offset are not disturbed.
func _update_shake(delta: float) -> void:
	if camera == null:
		return
	camera.offset -= _applied_offset
	_applied_offset = Vector2.ZERO
	if _shake_t <= 0.0:
		return
	_shake_t = maxf(0.0, _shake_t - delta)
	var k := _shake_t / config.shake_seconds
	_applied_offset = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake_strength * k
	camera.offset += _applied_offset


func _exit_tree() -> void:
	if camera != null and is_instance_valid(camera):
		camera.offset -= _applied_offset
		_applied_offset = Vector2.ZERO
