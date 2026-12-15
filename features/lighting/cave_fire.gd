class_name CaveFire
extends Node2D
## Burning floor tiles (Stalker, 2026-12-15): a broken lamp sets its tile and every adjacent tile
## on fire. Each burning tile is its own small light (group &"light_source", so fire lights the
## tiles round it for sight and makes actors cast shadows) with a flickering flame.
##
## Life (Mystaria time: one combat round is 6 seconds): on an underground stone floor a fire burns
## `fire_seconds` (18) of overworld time, or `fire_combat_seconds` (6, one full round) of combat
## time. Every tile keeps a share of its life left (1 -> 0) so a fire lit out of combat keeps its
## share when a fight starts, and the other way round. In combat the lighting feature ages it a
## slice of a round at the end of every turn (`age_turns`), so a fire lit mid-round burns until
## the same point of the next round.
##
## Water: fire never starts on a tile holding water or ice; the water flashes to steam instead
## (TACTICAL_COMBAT_DESIGN: fire and water make steam). Water reaching a burning tile puts it out.
##
## Pure presentation plus a small state; damage and buildup are applied by the combat feature.

signal changed(cells: Array)

const FLAME := &"flame_torch"
const COLOR := Color(1.0, 0.6, 0.28)

var config: LightingConfig
var map: TerrainMap
var env: TacticalEnvironment
## cell -> FireTile
var tiles := {}


func setup(p_config: LightingConfig, p_map: TerrainMap, p_env: TacticalEnvironment = null) -> void:
	config = p_config
	map = p_map
	env = p_env
	name = "CaveFire"
	z_index = 1
	if env != null:
		env.changed.connect(_on_env_changed)


func is_burning(cell: Vector2i) -> bool:
	return tiles.has(cell)


func burning_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in tiles:
		out.append(c)
	return out


## Life left on a burning tile, 0..1 (0 when not burning).
func life(cell: Vector2i) -> float:
	return tiles[cell].life if tiles.has(cell) else 0.0


## Sets `cells` alight (open floor only). Tiles with water or ice turn it to steam instead. A tile
## already burning is refreshed to full life. Returns the cells that are now burning.
func ignite(cells: Array) -> Array[Vector2i]:
	var lit: Array[Vector2i] = []
	for c: Vector2i in cells:
		if not map.in_bounds(c) or map.is_solid(c):
			continue
		if env != null and (env.liquid_units(c) > 0 or env.has_ice(c)):
			env.vaporize(c, 1)
			continue
		if tiles.has(c):
			tiles[c].life = 1.0
		else:
			var t := FireTile.new()
			t.setup(c, config.fire_light_radius_tiles)
			add_child(t)
			tiles[c] = t
		lit.append(c)
	if not lit.is_empty():
		changed.emit(lit)
	return lit


## Overworld time passes.
func age_seconds(seconds: float) -> void:
	if tiles.is_empty() or seconds <= 0.0:
		return
	_age(seconds / maxf(0.001, config.fire_seconds))


## Combat time passes: `rounds` of a round (a turn is 1 / turns-per-round).
func age_turns(rounds: float) -> void:
	if tiles.is_empty() or rounds <= 0.0:
		return
	# A round is 6 s; fire in combat lasts fire_combat_seconds of it.
	_age(rounds * 6.0 / maxf(0.001, config.fire_combat_seconds))


func put_out(cell: Vector2i) -> void:
	if not tiles.has(cell):
		return
	tiles[cell].queue_free()
	tiles.erase(cell)
	changed.emit([cell])


func clear() -> void:
	for c: Vector2i in tiles.keys():
		put_out(c)


func _age(share: float) -> void:
	var out: Array[Vector2i] = []
	for c: Vector2i in tiles:
		var t: FireTile = tiles[c]
		t.life -= share
		if t.life <= 0.000001:
			out.append(c)
	for c in out:
		put_out(c)


func _on_env_changed(layer: int, cells: Array) -> void:
	if layer != TacticalEnvironment.Layer.LIQUID and layer != TacticalEnvironment.Layer.ICE:
		return
	for c: Vector2i in cells:
		if tiles.has(c) and (env.liquid_units(c) > 0 or env.has_ice(c)):
			put_out(c)
			env.vaporize(c, 1)


## One burning tile: a flame and a warm light. A light source for LightField.
class FireTile:
	extends Node2D

	var cell: Vector2i
	var radius := 2.5
	var life := 1.0
	var light: PointLight2D
	var _flames: Array[Texture2D] = []
	var _t := 0.0
	var _seed := 0.0

	func setup(p_cell: Vector2i, p_radius: float) -> void:
		cell = p_cell
		radius = p_radius
		name = "Fire_%d_%d" % [cell.x, cell.y]
		position = Grid.cell_to_world(cell)
		add_to_group(&"light_source")
		add_to_group(&"cave_fire")
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_seed = float(absi(hash(cell)) % 1000) * 0.013
		_t = _seed
		var lib := CaveArtLibrary.shared()
		_flames = lib.flame_frames(CaveFire.FLAME)
		light = PointLight2D.new()
		light.color = CaveFire.COLOR
		light.energy = 0.9
		light.texture = LightLook.falloff_texture()
		light.texture_scale = LightLook.texture_scale_for(radius)
		light.position = Vector2(0, -4)
		LightLook.apply_shadow(light)
		add_child(light)

	func _process(delta: float) -> void:
		_t += delta
		var n := sin(_t * 9.1) * 0.5 + sin(_t * 15.3 + _seed) * 0.3 + sin(_t * 3.7) * 0.2
		# Dies down over its last third. Nine tiles of a lamp fire overlap, so each stays modest.
		var f := clampf(life * 3.0, 0.25, 1.0)
		light.energy = (0.42 + 0.06 * n) * f
		queue_redraw()

	func _draw() -> void:
		var f := clampf(life * 3.0, 0.35, 1.0)
		# Scorched, oil-soaked floor: a soft uneven stain, not a disc.
		for k in 4:
			var a := float(k) * 1.7 + _seed
			var p := Vector2(cos(a), sin(a) * 0.6) * 6.0
			draw_circle(p + Vector2(0, 5), 9.0 - k, Color(0.07, 0.04, 0.03, 0.12))
		# Warm glow on the ground under the flames.
		draw_circle(Vector2(0, 4), 11.0 * f, Color(1.0, 0.55, 0.2, 0.18 * f))
		if _flames.is_empty():
			draw_circle(Vector2(0, -2), 8.0 * f, Color(1.0, 0.55, 0.2, 0.85))
			return
		var lib := CaveArtLibrary.shared()
		var fs := lib.flame_world_size(CaveFire.FLAME)
		# Four tongues per tile, out of step and of different heights, so a burning area reads as
		# one fire, not a grid of torches.
		for k in 4:
			var tex := _flames[(int(_t * 9.0) + k * 3 + int(_seed * 10.0)) % _flames.size()]
			var s: float = ([1.55, 1.2, 1.0, 0.8][k] + 0.08 * sin(_t * 5.0 + k)) * f
			var off := Vector2([-6.0, 7.0, 0.0, -11.0][k], [7.0, 3.0, 12.0, -2.0][k])
			var size := fs * s
			draw_texture_rect(tex, Rect2(off - Vector2(size.x * 0.5, size.y * 0.92), size), false)

	func light_origin() -> Vector2:
		return global_position

	func light_height() -> float:
		return 10.0

	func light_radius_tiles() -> float:
		# Two steps only (a changing radius re-traces the light): full, then smaller as it dies.
		return radius if life > 0.34 else radius * 0.6

	func light_is_on() -> bool:
		return is_inside_tree() and life > 0.0
