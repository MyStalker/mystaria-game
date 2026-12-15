class_name ProspectorView
extends Node2D
## World-space presentation of the prospector. Follows Rascal.
## - Underground, while the prospector is selected: a faint outline of the scan cone.
## - After an underground scan: the whole cone pulses outward, green for ore (brighter and with a
##   thicker edge for a stronger signal), red for nothing. The pulse fills the cone uniformly, so it never hints at which tiles hold ore.
## - After a surface scan: a ring sweeps out to the scan radius, then an arrow beside Rascal points
##   to the nearest deposit (or the ring flashes red when there is none). No distance is shown.

const POSITIVE_COLOR := Color(0.55, 1.0, 0.45)
const NEGATIVE_COLOR := Color(0.85, 0.35, 0.3)
const AIM_COLOR := Color(0.4, 0.8, 0.9, 0.35)
const SWEEP_TIME := 0.45
const HOLD_TIME := 1.6
const ARROW_TIME := 3.5
const ARC_POINTS := 24

var rascal: Node2D
var show_aim := false
var aim_direction := Vector2.DOWN
var range_tiles := 12.0
var cone_degrees := 30.0

var _reading: ProspectorScan.Reading
var _pulse_dir := Vector2.DOWN
var _age := INF


func _ready() -> void:
	z_index = 5


func play(reading: ProspectorScan.Reading, aim: Vector2) -> void:
	_reading = reading
	_pulse_dir = aim.normalized() if aim != Vector2.ZERO else Vector2.DOWN
	_age = 0.0


## Ends any pulse, ring or arrow at once (the prospector was put away).
func stop() -> void:
	_reading = null
	_age = INF
	queue_redraw()


func _process(delta: float) -> void:
	if rascal != null:
		global_position = rascal.global_position
	_age += delta
	queue_redraw()


func _draw() -> void:
	if show_aim:
		_draw_cone(aim_direction, range_tiles * Grid.TILE_SIZE, cone_degrees, AIM_COLOR, false)
	if _reading == null:
		return
	var color := POSITIVE_COLOR if _reading.positive else NEGATIVE_COLOR
	var reach := _reading.range_tiles * Grid.TILE_SIZE
	if _reading.mode == ProspectorScan.Mode.UNDERGROUND:
		if _age > SWEEP_TIME + HOLD_TIME:
			return
		var grow := clampf(_age / SWEEP_TIME, 0.0, 1.0)
		var fade := 1.0 - clampf((_age - SWEEP_TIME) / HOLD_TIME, 0.0, 1.0)
		# Stronger signals pulse brighter and with a thicker edge.
		var level := float(_reading.strength) / ProspectorScan.Strength.STRONG if _reading.positive else 0.5
		var fill := color
		fill.a = (0.15 + 0.25 * level) * fade
		_draw_cone(_pulse_dir, reach * grow, _reading.cone_degrees, fill, true)
		var edge := color
		edge.a = 0.9 * fade
		_draw_cone(_pulse_dir, reach * grow, _reading.cone_degrees, edge, false, 1.5 + 2.5 * level)
	else:
		var grow := clampf(_age / SWEEP_TIME, 0.0, 1.0)
		var ring_fade := 1.0 - clampf((_age - SWEEP_TIME) / 0.6, 0.0, 1.0)
		if ring_fade > 0.0:
			var ring := color
			ring.a = 0.7 * ring_fade
			draw_arc(Vector2.ZERO, maxf(4.0, reach * grow), 0.0, TAU, 96, ring, 3.0)
		if _reading.positive and _age > SWEEP_TIME and _age < SWEEP_TIME + ARROW_TIME:
			var a := 1.0 - clampf((_age - SWEEP_TIME - ARROW_TIME + 0.8) / 0.8, 0.0, 1.0)
			var bob := sin(_age * 6.0) * 2.0
			_draw_arrow(_reading.direction, Grid.TILE_SIZE * 1.1 + bob, Color(color, a))


func _draw_cone(dir: Vector2, length: float, degrees: float, color: Color, filled: bool, width: float = 2.0) -> void:
	if length <= 1.0 or dir == Vector2.ZERO:
		return
	var half := deg_to_rad(degrees * 0.5)
	var base := dir.angle()
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in ARC_POINTS + 1:
		var t := base - half + (2.0 * half) * float(i) / ARC_POINTS
		pts.append(Vector2.from_angle(t) * length)
	if filled:
		draw_colored_polygon(pts, color)
	else:
		pts.append(Vector2.ZERO)
		draw_polyline(pts, color, width, true)


func _draw_arrow(dir: Vector2, start: float, color: Color) -> void:
	var tip := dir * (start + 22.0)
	var back := dir * start
	var side := dir.orthogonal() * 8.0
	draw_line(back, tip - dir * 6.0, color, 4.0, true)
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 12.0 + side, tip - dir * 12.0 - side]), color)
