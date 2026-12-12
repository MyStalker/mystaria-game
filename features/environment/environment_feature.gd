class_name EnvironmentFeature
extends Node
## Layered battlefield environment on every map (Assignment 002 Milestone 3, non-spell part).
##
## Owns the map's TacticalEnvironment (liquids, ice, steam/smoke, surfaces, hazards; see
## core/environment/tactical_environment.gd) and Rascal's implement reservoir, and:
## - advances environment time in real seconds in the overworld; tactical combat switches
##   `turn_based` on and the Encounter advances it one round at a time instead;
## - refills the reservoir when Rascal walks through deep water or a river (overworld here, tactical
##   moves through refill_along_path() from the combat feature);
## - mirrors the structure feature's pending cave-ins into the HAZARD layer (kind &"collapse") so
##   combat AI and future spells can ask "is this tile about to fall?" without reaching into the
##   structure feature;
## - draws the layers (EnvironmentView) and a small reservoir HUD line.
##
## Repeatable scenario: launch with `-- --environment-test` (cave seed 12345): a river, a deep pool,
## puddles, an ice patch, a steam cloud and a smoke cloud around the spawn, plus a test runt behind
## the steam. See docs/ENVIRONMENT_TUNING.md.

const CONFIG_PATH := "res://data/config/environment.tres"
const EnvironmentView := preload("res://features/environment/environment_view.gd")
const TEST_FLAG := "--environment-test"

## Rascal's implement and its water travel with him between maps (like his inventory).
static var _persistent_reservoir: WaterReservoir
static var _scenario_done := false

var config: EnvironmentConfig
var context: WorldContext
var env: TacticalEnvironment
var reservoir: WaterReservoir
var view: Node2D
## True during tactical combat: time stops following the clock (rounds advance it instead).
var turn_based := false

var _structure: Node
var _last_cell := Vector2i(1 << 20, 1 << 20)


static func reset_persistent() -> void:
	_persistent_reservoir = null
	_scenario_done = false


func setup(ctx: WorldContext) -> void:
	if config == null:
		config = load(CONFIG_PATH)
	name = "Environment"
	context = ctx
	add_to_group(&"environment")
	env = TacticalEnvironment.new(ctx.terrain, config)
	if _persistent_reservoir == null:
		_persistent_reservoir = WaterReservoir.from_config(config)
	reservoir = _persistent_reservoir

	view = EnvironmentView.new()
	view.name = "EnvironmentView"
	view.env = env
	view.camera = ctx.camera
	view.is_visible_cell = _is_cell_visible
	ctx.overlay_root.add_child(view)

	Events.world_ready.connect(_on_world_ready, CONNECT_ONE_SHOT)


func _exit_tree() -> void:
	if env != null:
		env.detach()
	for n in [view]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func _on_world_ready(_ctx: WorldContext) -> void:
	_structure = get_tree().get_first_node_in_group(&"structure")
	if OS.get_cmdline_user_args().has(TEST_FLAG) and context.kind == &"underground" and not _scenario_done:
		_scenario_done = true
		build_test_scenario()


func _physics_process(delta: float) -> void:
	if env == null:
		return
	if not turn_based:
		env.advance_seconds(delta)
		_overworld_refill()
	_sync_hazards()


func _overworld_refill() -> void:
	if not config.refill_on_walk or context.rascal == null:
		return
	var cell := Grid.world_to_cell(context.rascal.global_position)
	if cell == _last_cell:
		return
	_last_cell = cell
	if env.is_deep(cell) and reservoir.refill_from(env, cell) > 0:
		_refill_hint()


## Tactical moves: refill from deep water / rivers along the walked path. Returns units gained.
func refill_along_path(path: Array) -> int:
	if not config.refill_on_walk:
		return 0
	var got := reservoir.refill_along(env, path)
	if got > 0:
		_refill_hint()
	return got


## The reservoir has no line of its own on screen; a refill shows a short hint above the hotbar.
func _refill_hint() -> void:
	if context != null and is_instance_valid(context.hud):
		context.hud.show_hint("Reservoir refilled (%d/%d)" % [reservoir.units, reservoir.capacity], 1.5)


## Pending cave-in tiles -> HAZARD layer (&"collapse").
func _sync_hazards() -> void:
	if _structure == null or not is_instance_valid(_structure) or _structure.system == null:
		return
	env.set_hazard_cells(TacticalEnvironment.COLLAPSE, _structure.system.pending_cells().keys())


func _is_cell_visible(cell: Vector2i) -> bool:
	var v := get_tree().get_first_node_in_group(&"visibility") if is_inside_tree() else null
	return v == null or v.is_cell_visible(cell)


# --- Repeatable scenario ---------------------------------------------------------------------

## Paints a fixed set of environment features around the spawn cell on the current map, using only
## natural open ground (nothing is dug, so structure stays untouched). Deterministic for a given map.
## Returns a description dictionary (tests).
func build_test_scenario() -> Dictionary:
	var spawn: Vector2i = context.terrain.metadata.get("spawn_cell", Grid.world_to_cell(context.rascal.global_position))
	var open := env.radial_cells(spawn, 16)
	var out := {}
	# River: a strip of open tiles in the column 4 to the right of the spawn (and the next one).
	var river: Array[Vector2i] = []
	for c in open:
		if (c.x == spawn.x + 4 or c.x == spawn.x + 5) and absi(c.y - spawn.y) <= 6:
			env.set_river(c)
			river.append(c)
	out.river = river
	# Deep pool: open tiles within 1.5 of the nearest open point 4 to the left.
	var pool_c := _nearest_in(open, spawn + Vector2i(-4, 0))
	var pool: Array[Vector2i] = []
	for c in open:
		if Vector2(c - pool_c).length() <= 1.5 and env.liquid_at(c) == TacticalEnvironment.Liquid.NONE:
			env.set_deep_water(c)
			pool.append(c)
	out.pool = pool
	# Puddles: 4 units poured 3 tiles above the spawn (they spread).
	var pud_c := _nearest_in(open, spawn + Vector2i(0, -3))
	out.puddles = env.deposit_water(pud_c, 4).placed
	# Ice: a 3x3 patch 3 tiles below the spawn.
	var ice_c := _nearest_in(open, spawn + Vector2i(0, 3))
	var ice: Array[Vector2i] = []
	for c in open:
		if maxi(absi(c.x - ice_c.x), absi(c.y - ice_c.y)) <= 1 and env.liquid_at(c) == TacticalEnvironment.Liquid.NONE:
			env.add_ice(c, 1)
			ice.append(c)
	out.ice = ice
	# Steam from one puddle (3x3) 8 tiles right of the spawn, smoke beside it.
	var steam_c := _nearest_in(open, spawn + Vector2i(8, 0))
	out.steam = env.make_steam(steam_c, 1)
	var smoke_c := _nearest_in(open, spawn + Vector2i(8, 3))
	out.smoke = env.add_smoke(smoke_c, 5)
	reservoir.units = 0
	reservoir.changed.emit(reservoir.units, reservoir.capacity)
	# A test runt waits behind the steam (combat feature, when present).
	var combat := get_tree().get_first_node_in_group(&"combat")
	var runt_c := _nearest_in(open, spawn + Vector2i(11, 0))
	if combat != null and combat.has_method("spawn_enemy") and runt_c != spawn:
		combat.spawn_enemy(combat.enemy_def(&"runt"), runt_c, false, &"env_test_runt")
		out.runt = runt_c
	print("Environment test scenario at spawn %s: river %d tiles, pool %d, puddles %d, ice %d, steam %d, smoke %d, runt %s" % [
		spawn, river.size(), pool.size(), out.puddles.size(), ice.size(), out.steam.size(), out.smoke.size(), out.get("runt")])
	if context != null and is_instance_valid(context.hud):
		context.hud.show_tutorial("Environment test", "River to the [b]right[/b], pool to the [b]left[/b], puddles [b]up[/b], ice [b]down[/b], and steam and a runt to the [b]east[/b].", 12.0)
	return out


static func _nearest_in(cells: Array[Vector2i], want: Vector2i) -> Vector2i:
	var best := cells[0]
	for c in cells:
		if Vector2(c - want).length_squared() < Vector2(best - want).length_squared():
			best = c
	return best
