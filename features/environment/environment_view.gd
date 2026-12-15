extends Node2D
## Placeholder presentation of the environment layers: puddles (light blue), deep water (dark
## blue), rivers (blue with moving flow streaks), ice (pale cyan with cracks), surfaces (tinted
## squares), steam (white drifting haze) and smoke (grey haze). Primitives only, no art.
##
## Draws below the fog (absolute z 3, like the structure view) and only on tiles Rascal can see
## right now, so nothing here reveals concealed or remembered-but-changed ground. Steam and smoke
## draw on the AtmosphereLayer child (absolute z 4: above actors, still below the fog) so they
## visibly veil whoever stands inside.

const Z := 2
const ATMOS_Z := 4

const PUDDLE := Color(0.45, 0.7, 1.0, 0.42)
const DEEP := Color(0.1, 0.25, 0.6, 0.78)
const RIVER := Color(0.15, 0.4, 0.8, 0.72)
const RIVER_STREAK := Color(0.7, 0.88, 1.0, 0.55)
const ICE := Color(0.78, 0.93, 1.0, 0.72)
const ICE_CRACK := Color(0.55, 0.75, 0.9, 0.9)
const STEAM := Color(0.95, 0.97, 1.0, 0.5)
const SMOKE := Color(0.3, 0.3, 0.32, 0.6)
const SURFACE := Color(0.5, 0.45, 0.4, 0.5)

var env: TacticalEnvironment
var camera: Camera2D
## Callable(cell) -> bool. Unset = everything visible.
var is_visible_cell: Callable

var _atmos: Node2D
var _time := 0.0


func _init() -> void:
	z_index = Z
	z_as_relative = false


func _ready() -> void:
	_atmos = Node2D.new()
	_atmos.name = "AtmosphereLayer"
	_atmos.z_index = ATMOS_Z
	_atmos.z_as_relative = false
	_atmos.draw.connect(_draw_atmosphere)
	add_child(_atmos)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	_atmos.queue_redraw()


func _visible(c: Vector2i) -> bool:
	return not is_visible_cell.is_valid() or is_visible_cell.call(c)


func _draw() -> void:
	if env == null:
		return
	var t := float(Grid.TILE_SIZE)
	for c: Vector2i in env.cells_on(TacticalEnvironment.Layer.SURFACE):
		if _visible(c):
			draw_rect(Grid.cell_rect(c).grow(-3), SURFACE)
	for c: Vector2i in env.cells_on(TacticalEnvironment.Layer.LIQUID):
		if not _visible(c):
			continue
		var r := Grid.cell_rect(c)
		match env.liquid_at(c):
			TacticalEnvironment.Liquid.PUDDLE:
				draw_circle(r.get_center(), t * 0.42, PUDDLE)
				draw_circle(r.get_center() + Vector2(-5, -4), t * 0.12, Color(1, 1, 1, 0.25))
			TacticalEnvironment.Liquid.DEEP:
				draw_rect(r, DEEP)
				draw_rect(r.grow(-6), Color(0.05, 0.12, 0.35, 0.5))
			TacticalEnvironment.Liquid.RIVER:
				draw_rect(r, RIVER)
				for i in 2:
					var y := fposmod(_time * 22.0 + i * t * 0.5 + c.x * 7.0, t)
					draw_line(r.position + Vector2(6, y), r.position + Vector2(t - 6, y), RIVER_STREAK, 2.0)
	for c: Vector2i in env.cells_on(TacticalEnvironment.Layer.ICE):
		if not _visible(c):
			continue
		var r := Grid.cell_rect(c)
		draw_rect(r.grow(-1), ICE)
		draw_line(r.position + Vector2(6, 8), r.position + Vector2(18, 20), ICE_CRACK, 1.0)
		draw_line(r.position + Vector2(18, 20), r.position + Vector2(26, 12), ICE_CRACK, 1.0)


func _draw_atmosphere() -> void:
	if env == null:
		return
	var t := float(Grid.TILE_SIZE)
	for c: Vector2i in env.cells_on(TacticalEnvironment.Layer.ATMOSPHERE):
		if not _visible(c):
			continue
		var centre := Grid.cell_rect(c).get_center()
		var wobble := Vector2(sin(_time * 1.3 + c.x), cos(_time * 1.1 + c.y)) * 3.0
		if env.has_smoke(c):
			_atmos.draw_circle(centre + wobble, t * 0.62, SMOKE)
		if env.has_steam(c):
			var fade := clampf(env.steam_seconds(c) / 6.0, 0.25, 1.0)
			var col := STEAM
			col.a *= fade
			_atmos.draw_circle(centre - wobble, t * 0.6, col)
