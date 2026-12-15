class_name TacticalEnvironment
extends RefCounted
## Layered battlefield environment over the shared TerrainMap (Assignment 002 Milestone 3, the
## non-spell part). Pure simulation: no nodes, no rendering, no input. Mining, combat, structural
## collapse and (later) Wakecraft all act on the same map; this object adds the layers that sit on
## top of its tiles.
##
## Layers are independent, so compatible effects coexist on one tile (water under steam, a surface
## under smoke, a hazard over anything):
## - STRUCTURE  the TerrainMap itself (walls, floor, rubble, supports live in the structure feature);
##              read through `terrain`, never duplicated here. A tile turning solid clears the other
##              layers on it and displaces its water (never deleted).
## - SURFACE    loose materials lying on the floor (placeholder ids such as &"ash"; draped squares).
## - LIQUID     puddles, deep water and rivers, counted in puddle units (Codex: one full water tile
##              = 3 puddles). Puddles never stack and never hinder walking; excess water spreads to
##              the nearest dry tiles in a circle; rivers absorb whatever reaches them and supply
##              `river_supply_per_tile` units per tile, refreshed every round.
## - ICE        frozen water, in the same units. Difficult terrain. Separate from the Freeze status.
## - ATMOSPHERE steam and smoke with seconds left. Each tile along a sightline costs -1 (steam) or
##              -2 (smoke) Attack; -10 or worse blocks direct vision.
## - HAZARD     active dangers keyed by kind (e.g. &"collapse" for tiles under a pending cave-in).
##
## Time: `advance_round()` in tactical combat, `advance_seconds()` in the overworld (a round is
## `seconds_per_round`). Durations and river refills use the same clock either way.
##
## Water is conserved: every operation moves units between tiles, the reservoir and steam, and
## reports what it did. Only rivers swallow water (counted in `river_absorbed`).
##
## Spell plug-in points (Wakecraft is blocked on the current Power formula): deposit_water,
## overshoot_cell, take_water, add_ice / freeze_puddle, melt_ice_within, make_steam / vaporize,
## add_smoke. None of them costs MP or rolls anything; the spell layer decides that.

enum Layer { STRUCTURE, SURFACE, LIQUID, ICE, ATMOSPHERE, HAZARD }
enum Liquid { NONE, PUDDLE, DEEP, RIVER }

const STEAM := &"steam"
const SMOKE := &"smoke"
const COLLAPSE := &"collapse"

## Something changed on `layer` at `cells` (views redraw, tests listen).
signal changed(layer: int, cells: Array)

var terrain: TerrainMap
var config: EnvironmentConfig

## Units of water that flowed into rivers (gone downstream; not lost by any rule bug).
var river_absorbed := 0
## Units of water or ice turned into steam (open in canon: steam does not condense back).
var vaporized := 0
## Rounds advanced so far (for tests and the HUD).
var rounds := 0

# cell -> { kind: Liquid, units: int }
var _liquid: Dictionary = {}
# cell -> units
var _ice: Dictionary = {}
# cell -> StringName
var _surface: Dictionary = {}
# cell -> { steam: float seconds, smoke: float seconds }
var _atmos: Dictionary = {}
# kind -> { cell: true }
var _hazards: Dictionary = {}
var _round_clock := 0.0


func _init(p_terrain: TerrainMap, p_config: EnvironmentConfig = null) -> void:
	terrain = p_terrain
	config = p_config if p_config != null else EnvironmentConfig.new()
	terrain.cell_changed.connect(_on_cell_changed)


## Stops listening to the map (call when the map is discarded or a clone is thrown away).
func detach() -> void:
	if terrain.cell_changed.is_connected(_on_cell_changed):
		terrain.cell_changed.disconnect(_on_cell_changed)


## Independent copy of every layer on the same map, for temporary evaluation (Flow Mode will
## simulate on a copy and commit one outcome). The copy does not follow later map changes until
## it is the live environment; call detach() on it when done.
func clone() -> TacticalEnvironment:
	var e := TacticalEnvironment.new(terrain, config)
	e._liquid = _liquid.duplicate(true)
	e._ice = _ice.duplicate()
	e._surface = _surface.duplicate()
	e._atmos = _atmos.duplicate(true)
	e._hazards = _hazards.duplicate(true)
	e.river_absorbed = river_absorbed
	e.vaporized = vaporized
	e.rounds = rounds
	e._round_clock = _round_clock
	return e


# --- Queries ---------------------------------------------------------------------------------

func is_open(cell: Vector2i) -> bool:
	return terrain.in_bounds(cell) and not terrain.is_solid(cell)


func liquid_at(cell: Vector2i) -> Liquid:
	return _liquid[cell].kind if _liquid.has(cell) else Liquid.NONE


func liquid_units(cell: Vector2i) -> int:
	return _liquid[cell].units if _liquid.has(cell) else 0


func has_puddle(cell: Vector2i) -> bool:
	return liquid_at(cell) == Liquid.PUDDLE


## Deep water or a river (both refill a reservoir when walked through).
func is_deep(cell: Vector2i) -> bool:
	var k := liquid_at(cell)
	return k == Liquid.DEEP or k == Liquid.RIVER


func ice_units(cell: Vector2i) -> int:
	return _ice.get(cell, 0)


func has_ice(cell: Vector2i) -> bool:
	return _ice.has(cell)


func surface_at(cell: Vector2i) -> StringName:
	return _surface.get(cell, &"")


func steam_seconds(cell: Vector2i) -> float:
	return _atmos[cell].get(STEAM, 0.0) if _atmos.has(cell) else 0.0


func smoke_seconds(cell: Vector2i) -> float:
	return _atmos[cell].get(SMOKE, 0.0) if _atmos.has(cell) else 0.0


func has_steam(cell: Vector2i) -> bool:
	return steam_seconds(cell) > 0.0


func has_smoke(cell: Vector2i) -> bool:
	return smoke_seconds(cell) > 0.0


func hazard_kinds(cell: Vector2i) -> Array[StringName]:
	var out: Array[StringName] = []
	for k in _hazards:
		if _hazards[k].has(cell):
			out.append(k)
	return out


func is_hazard(cell: Vector2i, kind: StringName = &"") -> bool:
	if kind != &"":
		return _hazards.has(kind) and _hazards[kind].has(cell)
	for k in _hazards:
		if _hazards[k].has(cell):
			return true
	return false


## Cells that hold something on `layer` (for views and tests). STRUCTURE returns [].
func cells_on(layer: Layer) -> Array:
	match layer:
		Layer.SURFACE: return _surface.keys()
		Layer.LIQUID: return _liquid.keys()
		Layer.ICE: return _ice.keys()
		Layer.ATMOSPHERE: return _atmos.keys()
		Layer.HAZARD:
			var all := {}
			for k in _hazards:
				all.merge(_hazards[k])
			return all.keys()
	return []


## Approved: deep water (rivers included) and ice are difficult terrain. Puddles are not.
func is_difficult(cell: Vector2i) -> bool:
	if config.ice_is_difficult and _ice.has(cell):
		return true
	return config.deep_water_is_difficult and is_deep(cell)


## Water held on the map that can still be recovered: puddles + deep pools + ice (rivers are an
## unlimited source and not counted). Used by conservation tests.
func total_water_units() -> int:
	var n := 0
	for c in _liquid:
		if _liquid[c].kind != Liquid.RIVER:
			n += _liquid[c].units
	for c in _ice:
		n += _ice[c]
	return n


# --- Concealment -----------------------------------------------------------------------------

## Attack penalty (positive number of points) from steam and smoke along the sightline `from` ->
## `to`: each tile the line passes through counts once (the observer's own tile only when
## `count_observer_tile`). Steam -1 and smoke -2 per tile; both on one tile add up.
func concealment(from: Vector2i, to: Vector2i) -> int:
	if _atmos.is_empty() or from == to:
		return 0
	var total := 0
	for c in sightline_cells(from, to):
		if c == from and not config.count_observer_tile:
			continue
		if _atmos.has(c):
			var a: Dictionary = _atmos[c]
			if a.get(STEAM, 0.0) > 0.0:
				total += config.steam_penalty_per_tile
			if a.get(SMOKE, 0.0) > 0.0:
				total += config.smoke_penalty_per_tile
	return total


## True when combined concealment reaches the threshold (-10): no direct vision along that line.
func blocks_vision(from: Vector2i, to: Vector2i) -> bool:
	return concealment(from, to) >= config.vision_block_threshold


## Every cell a centre-to-centre line passes through, in order, ends included (same sampling as
## LineOfSight: every quarter tile).
static func sightline_cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [from]
	var a := Vector2(from) + Vector2(0.5, 0.5)
	var b := Vector2(to) + Vector2(0.5, 0.5)
	var steps := ceili(a.distance_to(b) * 4.0)
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		var c := Vector2i(floori(p.x), floori(p.y))
		if c != out[out.size() - 1]:
			out.append(c)
	if out[out.size() - 1] != to:
		out.append(to)
	return out


# --- Liquids ---------------------------------------------------------------------------------

## Paints a river tile (map content, scenarios). Rivers hold a per-round supply.
func set_river(cell: Vector2i) -> void:
	if not is_open(cell):
		return
	_liquid[cell] = { "kind": Liquid.RIVER, "units": config.river_supply_per_tile }
	changed.emit(Layer.LIQUID, [cell])


## Paints a deep-water pool tile holding `units` (default: config.deep_water_units).
func set_deep_water(cell: Vector2i, units: int = -1) -> void:
	if not is_open(cell):
		return
	_liquid[cell] = { "kind": Liquid.DEEP, "units": config.deep_water_units if units < 0 else units }
	changed.emit(Layer.LIQUID, [cell])


## Puts `units` of water down at `cell` (spell hit, overshoot impact, melted ice, displaced water).
## One puddle per dry open tile; tiles that already hold a puddle or ice pass the water on; the
## rest spreads to the nearest dry tiles in a circle (Euclidean order, through open ground). A
## river or deep pool reached first absorbs everything left. Water that finds nowhere to go within
## `spread_max_tiles` pools as deep water on the starting tile.
## Returns {placed: Array[Vector2i] new puddles, absorbed: int (rivers), pooled: int (deep)}.
func deposit_water(cell: Vector2i, units: int) -> Dictionary:
	var out := { "placed": [] as Array[Vector2i], "absorbed": 0, "pooled": 0 }
	if units <= 0:
		return out
	var start := cell
	if not is_open(start):
		var near: Variant = _nearest_open(start, 2)
		if near == null:
			return out
		start = near
	var left := units
	for c in radial_cells(start, config.spread_max_tiles):
		if left <= 0:
			break
		var k := liquid_at(c)
		if k == Liquid.RIVER:
			river_absorbed += left
			out.absorbed += left
			left = 0
		elif k == Liquid.DEEP:
			_liquid[c].units += left
			out.pooled += left
			left = 0
			changed.emit(Layer.LIQUID, [c])
		elif k == Liquid.NONE and not _ice.has(c):
			_liquid[c] = { "kind": Liquid.PUDDLE, "units": 1 }
			out.placed.append(c)
			left -= 1
	if left > 0:
		# Nowhere left to spread: it pools (never deleted).
		var had := liquid_units(start) if liquid_at(start) != Liquid.RIVER else 0
		if liquid_at(start) == Liquid.RIVER:
			river_absorbed += left
			out.absorbed += left
		else:
			_liquid[start] = { "kind": Liquid.DEEP, "units": had + left }
			if out.placed.has(start):
				out.placed.erase(start)
				out.pooled += 1
			out.pooled += left
		left = 0
	if not out.placed.is_empty():
		changed.emit(Layer.LIQUID, out.placed)
	return out


## Draws up to `units` of water from `cell`: a puddle gives 1, a deep pool what it holds, a river
## its remaining supply this round. Returns the units actually taken (the caller owns them now).
func take_water(cell: Vector2i, units: int) -> int:
	if units <= 0 or not _liquid.has(cell):
		return 0
	var l: Dictionary = _liquid[cell]
	var got := mini(units, l.units)
	l.units -= got
	if l.units <= 0 and l.kind != Liquid.RIVER:
		_liquid.erase(cell)
	if got > 0:
		changed.emit(Layer.LIQUID, [cell])
	return got


## Water a reservoir could draw from `cell` right now.
func available_water(cell: Vector2i) -> int:
	return liquid_units(cell)


## Spell plug-in: where a missed medium attack lands. Continues the line from `from` through `to`
## up to `max_extra` tiles further (randomized with `rng`, slightly off-line), stopping on the last
## open tile before a wall, so misses usually splash near walls (TACTICAL_COMBAT_DESIGN.md).
func overshoot_cell(from: Vector2i, to: Vector2i, rng: RandomNumberGenerator, max_extra: int = 4) -> Vector2i:
	var dir := Vector2(to - from)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT.rotated(rng.randf() * TAU)
	dir = dir.normalized().rotated(rng.randf_range(-0.25, 0.25))
	var extra := rng.randi_range(1, maxi(1, max_extra))
	var base := Vector2(to) + Vector2(0.5, 0.5)
	var last := to
	for i in range(1, extra * 4 + 1):
		var p := base + dir * (i / 4.0)
		var c := Vector2i(floori(p.x), floori(p.y))
		if c == last:
			continue
		if not is_open(c):
			break
		last = c
	return last


# --- Ice -------------------------------------------------------------------------------------

## Adds `units` of ice to `cell` (spell plug-in: ice attacks deposit ice). A puddle on the tile
## freezes into it. Ice is a terrain layer, not the Freeze status.
func add_ice(cell: Vector2i, units: int = 1) -> bool:
	if units <= 0 or not is_open(cell) or is_deep(cell):
		return false
	var n := units
	if has_puddle(cell):
		n += _liquid[cell].units
		_liquid.erase(cell)
		changed.emit(Layer.LIQUID, [cell])
	_ice[cell] = _ice.get(cell, 0) + n
	changed.emit(Layer.ICE, [cell])
	return true


## Freezes the puddle on `cell` into ice (no new water). Returns true if there was one.
func freeze_puddle(cell: Vector2i) -> bool:
	if not has_puddle(cell):
		return false
	var u: int = _liquid[cell].units
	_liquid.erase(cell)
	_ice[cell] = _ice.get(cell, 0) + u
	changed.emit(Layer.LIQUID, [cell])
	changed.emit(Layer.ICE, [cell])
	return true


## Spell plug-in (approved: "all ice within 30 ft to water"): every ice tile whose centre is within
## `radius_tiles` of `center` melts; its units are deposited back as water on that tile (and spread
## if needed). Default radius: ice_melt_radius_feet / 5. Returns the units melted.
func melt_ice_within(center: Vector2i, radius_tiles: float = -1.0) -> int:
	var r := radius_tiles if radius_tiles >= 0.0 else config.ice_melt_radius_feet / 5.0
	var cells: Array[Vector2i] = []
	for c: Vector2i in _ice:
		if Vector2(c).distance_to(Vector2(center)) <= r + 0.001:
			cells.append(c)
	cells.sort()
	var total := 0
	for c in cells:
		var u: int = _ice[c]
		_ice.erase(c)
		total += u
		changed.emit(Layer.ICE, [c])
		deposit_water(c, u)
	return total


# --- Atmosphere ------------------------------------------------------------------------------

## Spell plug-in: turns the water or ice on `cell` into steam, up to `max_units` (puddle 1, ice its
## units, deep pool what it holds; rivers give their current supply). Each unit makes
## `steam_tiles_per_unit` steam tiles. Returns {units, cells}.
func vaporize(cell: Vector2i, max_units: int = 1) -> Dictionary:
	var units := 0
	if _ice.has(cell) and max_units > 0:
		var u := mini(max_units, _ice[cell])
		_ice[cell] -= u
		if _ice[cell] <= 0:
			_ice.erase(cell)
		units += u
		changed.emit(Layer.ICE, [cell])
	if max_units - units > 0:
		units += take_water(cell, max_units - units)
	if units <= 0:
		return { "units": 0, "cells": [] }
	vaporized += units
	return { "units": units, "cells": make_steam(cell, units) }


## Places steam for `units` of converted water centred on `center`: the first unit fills the 3x3
## square around it, every further unit spreads outward in a circle (Euclidean order through open
## ground). Tiles that already hold steam are refreshed, not stacked, and the steam moves further
## out. Steam lasts `steam_seconds`. Returns the cells that received steam.
func make_steam(center: Vector2i, units: int) -> Array[Vector2i]:
	return _spread_gas(center, units * config.steam_tiles_per_unit, STEAM, config.steam_seconds)


## Smoke over `tiles` tiles around `center` (fire is not in the slice; hook for torches/fire later).
func add_smoke(center: Vector2i, tiles: int, seconds: float = -1.0) -> Array[Vector2i]:
	return _spread_gas(center, tiles, SMOKE, config.smoke_seconds if seconds < 0.0 else seconds)


func _spread_gas(center: Vector2i, tiles: int, kind: StringName, seconds: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if tiles <= 0 or not is_open(center):
		return out
	var radius := ceili(sqrt(float(tiles))) + 6
	var left := tiles
	var refreshed: Array[Vector2i] = []
	for c in radial_cells(center, radius):
		if left <= 0:
			break
		var a: Dictionary = _atmos.get(c, {})
		if a.get(kind, 0.0) > 0.0:
			a[kind] = maxf(a[kind], seconds)
			refreshed.append(c)
			continue
		a[kind] = seconds
		_atmos[c] = a
		out.append(c)
		left -= 1
	if not out.is_empty() or not refreshed.is_empty():
		changed.emit(Layer.ATMOSPHERE, out + refreshed)
	return out


# --- Surfaces and hazards --------------------------------------------------------------------

func set_surface(cell: Vector2i, id: StringName) -> void:
	if id == &"":
		_surface.erase(cell)
	elif is_open(cell):
		_surface[cell] = id
	changed.emit(Layer.SURFACE, [cell])


## Replaces every hazard tile of `kind` with `cells` (e.g. the tiles under pending cave-ins).
func set_hazard_cells(kind: StringName, cells: Array) -> void:
	var d := {}
	for c in cells:
		d[c] = true
	var old: Dictionary = _hazards.get(kind, {})
	if d.is_empty():
		_hazards.erase(kind)
	else:
		_hazards[kind] = d
	if old.keys() != d.keys():
		changed.emit(Layer.HAZARD, old.keys() + d.keys())


# --- Time ------------------------------------------------------------------------------------

## One tactical round passes: atmosphere ages by `seconds_per_round` and river supply refreshes.
func advance_round() -> void:
	rounds += 1
	_age_atmosphere(config.seconds_per_round)
	_refresh_rivers()
	_round_clock = 0.0


## Real (overworld) time passes. Rivers refresh every `seconds_per_round`.
func advance_seconds(seconds: float) -> void:
	if seconds <= 0.0:
		return
	_age_atmosphere(seconds)
	_round_clock += seconds
	while _round_clock >= config.seconds_per_round:
		_round_clock -= config.seconds_per_round
		_refresh_rivers()


func _age_atmosphere(seconds: float) -> void:
	if _atmos.is_empty():
		return
	var gone: Array = []
	for c in _atmos.keys():
		var a: Dictionary = _atmos[c]
		for k in a.keys():
			a[k] -= seconds
			if a[k] <= 0.001:
				a.erase(k)
		if a.is_empty():
			_atmos.erase(c)
			gone.append(c)
	changed.emit(Layer.ATMOSPHERE, gone)


func _refresh_rivers() -> void:
	var cells: Array = []
	for c in _liquid:
		if _liquid[c].kind == Liquid.RIVER and _liquid[c].units != config.river_supply_per_tile:
			_liquid[c].units = config.river_supply_per_tile
			cells.append(c)
	if not cells.is_empty():
		changed.emit(Layer.LIQUID, cells)


# --- Structure interaction -------------------------------------------------------------------

## A tile turned solid (rubble from a cave-in, a wall): the layers on it go. Its water and ice are
## displaced to the nearest open tiles (water is conserved); steam, smoke, surface and hazards on it
## simply end.
func _on_cell_changed(cell: Vector2i) -> void:
	if not terrain.is_solid(cell):
		return
	var units := 0
	if _liquid.has(cell):
		if _liquid[cell].kind != Liquid.RIVER:
			units += _liquid[cell].units
		_liquid.erase(cell)
		changed.emit(Layer.LIQUID, [cell])
	if _ice.has(cell):
		units += _ice[cell]
		_ice.erase(cell)
		changed.emit(Layer.ICE, [cell])
	if _atmos.erase(cell):
		changed.emit(Layer.ATMOSPHERE, [cell])
	if _surface.erase(cell):
		changed.emit(Layer.SURFACE, [cell])
	for k in _hazards:
		_hazards[k].erase(cell)
	if units > 0:
		var near: Variant = _nearest_open(cell, config.spread_max_tiles)
		if near != null:
			deposit_water(near, units)


# --- Geometry --------------------------------------------------------------------------------

## Open cells reachable from `start` through open ground (no diagonal squeeze between two walls)
## within `max_tiles` steps, sorted by Euclidean distance from `start` (ties by y, then x), so
## spreading fills a circle. `start` comes first.
func radial_cells(start: Vector2i, max_tiles: int) -> Array[Vector2i]:
	var seen := { start: 0 }
	var q: Array[Vector2i] = [start]
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		if seen[c] >= max_tiles:
			continue
		for d in Grid.NEIGHBORS_8:
			var n: Vector2i = c + d
			if seen.has(n) or not is_open(n):
				continue
			if d.x != 0 and d.y != 0 and not is_open(c + Vector2i(d.x, 0)) and not is_open(c + Vector2i(0, d.y)):
				continue
			seen[n] = seen[c] + 1
			q.append(n)
	q.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := Vector2(a - start).length_squared()
		var db := Vector2(b - start).length_squared()
		if da != db:
			return da < db
		return a.y < b.y if a.y != b.y else a.x < b.x)
	return q


func _nearest_open(cell: Vector2i, max_r: int) -> Variant:
	for r in range(1, max_r + 1):
		var best: Variant = null
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var c := cell + Vector2i(x, y)
				if is_open(c) and (best == null or Vector2(c - cell).length_squared() < Vector2(best - cell).length_squared()):
					best = c
		if best != null:
			return best
	return null
