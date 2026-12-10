class_name SurvivalFeature
extends Node
## Survival feature: owns Rascal's PlayerStats for the running world, the sprint-reserve rules,
## danger proximity, the home bed and the survival HUD/debug controls.
##
## Other features reach it through group &"player_stats":
##     var s := get_tree().get_first_node_in_group(&"player_stats")
##     if s == null or s.try_spend_work(1.0): ...strike...
## One work unit = one basic pickaxe strike (see SurvivalConfig).
##
## Stats outlive a single World: they live in `SurvivalFeature.persistent_stats` so leaving an
## expedition for the hub keeps Rascal's mana, food and water. Call reset_persistent_stats() for a
## fresh character (new game, tests).
##
## Debug: F6 shows danger ranges and stat refill buttons, middle-click (with F6 on) moves the test
## enemy to the cursor, F7 refills everything.

const GROUP := &"player_stats"
const DEFAULT_CONFIG := preload("res://data/config/survival.tres")
const DangerOverlay := preload("res://features/survival/danger_overlay.gd")
const REST_MESSAGE_SECONDS := 3.0

static var persistent_stats: PlayerStats

@export var config: SurvivalConfig = DEFAULT_CONFIG

var stats: PlayerStats
var context: WorldContext
var rascal: Rascal
## True while Rascal is within (view range x multiplier) of any active danger source.
var in_danger := false
var home: HomeBed
var debug_danger_marker: DangerSource
var hud_panel: SurvivalHud
var rest_message := ""
var rest_message_time := 0.0
var _sprint_blocked := false


static func reset_persistent_stats() -> void:
	persistent_stats = null


func _init() -> void:
	# Decide sprint permission before Rascal (priority 0) moves this frame.
	process_physics_priority = -10


func setup(p_context: WorldContext) -> void:
	context = p_context
	rascal = context.rascal
	if persistent_stats == null or persistent_stats.config != config:
		persistent_stats = PlayerStats.new(config)
	stats = persistent_stats
	add_to_group(GROUP)
	stats.work_exhausted.connect(_on_work_exhausted)
	Events.player_moved.connect(_on_player_moved)

	hud_panel = SurvivalHud.new()
	hud_panel.feature = self
	context.hud.add_panel(hud_panel)

	var overlay := DangerOverlay.new()
	overlay.name = "DangerOverlay"
	overlay.feature = self
	context.overlay_root.add_child(overlay)

	var props: Node2D = context.world.get_node_or_null("Props") if context.world else null
	if props == null:
		props = context.overlay_root
	var home_cell: Variant = context.terrain.metadata.get("home_cell")
	if home_cell == null and context.kind in config.home_map_kinds:
		home_cell = _find_cell_near_spawn(2.0, 6.0)
	if home_cell != null:
		home = HomeBed.new()
		home.name = "HomeBed"
		home.position = Grid.cell_to_world(home_cell)
		props.add_child(home)

	if config.debug_danger_marker_enabled and context.kind in config.debug_danger_marker_map_kinds:
		var cell: Variant = _find_cell_near_spawn(config.debug_danger_distance_tiles, INF)
		if cell != null:
			debug_danger_marker = DangerSource.new()
			debug_danger_marker.name = "DebugDangerMarker"
			debug_danger_marker.view_range_tiles = config.debug_danger_view_range_tiles
			debug_danger_marker.position = Grid.cell_to_world(cell)
			props.add_child(debug_danger_marker)
	_update_danger()


# --- Public API (group &"player_stats") ------------------------------------------------------

## Pays for `units` of work from food and water (1:2), falling back to mana. False = refused.
func try_spend_work(units: float = 1.0) -> bool:
	return stats.try_spend_work(units)


func can_work(units: float = 1.0) -> bool:
	return stats.can_work(units)


func apply_damage(amount: float, source: StringName = &"unknown") -> void:
	stats.apply_damage(amount, source)


## Sleep at home (baseline recovery). Called by the interact key near the bed.
func rest_at_home() -> void:
	stats.home_rest()
	rest_message = "Slept at home: mana full, health at least 50%."
	rest_message_time = REST_MESSAGE_SECONDS
	Events.player_rested.emit(&"home")


func home_in_range() -> bool:
	return home != null and rascal != null \
		and rascal.global_position.distance_to(home.global_position) <= config.home_interact_range_tiles * Grid.TILE_SIZE


func rascal_position() -> Vector2:
	return rascal.global_position if rascal else Vector2.ZERO


## True if `world_pos` is within sprint-danger range of any active danger source.
func is_position_in_danger(world_pos: Vector2) -> bool:
	var tile := float(Grid.TILE_SIZE)
	for src in DangerSource.all_active(get_tree()):
		var radius: float = float(src.get("view_range_tiles")) * config.danger_range_multiplier * tile
		if src.global_position.distance_to(world_pos) <= radius:
			return true
	return false


# --- Frame logic ----------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if rascal == null:
		return
	_update_danger()


func _process(delta: float) -> void:
	if rest_message_time > 0.0:
		rest_message_time = maxf(0.0, rest_message_time - delta)
	if home:
		home.highlighted = home_in_range()


func _update_danger() -> void:
	var now := is_position_in_danger(rascal.global_position)
	if now != in_danger:
		in_danger = now
		Events.danger_proximity_changed.emit(in_danger)
	# Safe sprinting is free; in danger it needs reserve (or, provisionally, mana).
	_set_sprint_blocked(in_danger and not stats.can_danger_sprint())


## Only touches Rascal.sprint_permitted when survival's own verdict changes, so other systems
## (tests, cutscenes, future encumbrance) can also block sprinting without being overwritten.
func _set_sprint_blocked(blocked: bool) -> void:
	if blocked == _sprint_blocked:
		return
	_sprint_blocked = blocked
	rascal.sprint_permitted = not blocked


func _on_player_moved(distance: float, sprinting: bool) -> void:
	var tiles := distance / Grid.TILE_SIZE
	if sprinting:
		if in_danger:
			stats.spend_danger_sprint(tiles)
			if not stats.can_danger_sprint():
				_set_sprint_blocked(true)
	elif rascal.move_state == Rascal.MoveState.WALK and not rascal.get_sprint_intent():
		# Only "walking normally" refills: holding Shift while sprint is blocked doesn't, or
		# Rascal would flicker between walking and sprinting on a trickle of regenerated reserve.
		stats.regen_sprint_from_walking(tiles)


func _on_work_exhausted() -> void:
	Events.work_energy_exhausted.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and home_in_range():
		rest_at_home()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"debug_restore_all"):
		stats.debug_restore(&"all")
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE \
			and DebugFlags.is_on(&"danger_range") and debug_danger_marker != null:
		debug_danger_marker.global_position = debug_danger_marker.get_global_mouse_position()
		get_viewport().set_input_as_handled()


# --- Placement ------------------------------------------------------------------------------

## Open cell reachable from spawn whose distance (tiles) is closest to `target`, within `max_dist`.
## Reachability is a 4-neighbour flood fill over non-solid, obstacle-free cells.
func _find_cell_near_spawn(target: float, max_dist: float) -> Variant:
	var map := context.terrain
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	var blocked := {}
	for c in map.metadata.get("obstacles", []):
		blocked[c] = true
	var seen := {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	var best: Variant = null
	var best_err := INF
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		var d := Vector2(cell - spawn).length()
		if cell != spawn and d <= max_dist and absf(d - target) < best_err:
			best_err = absf(d - target)
			best = cell
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = cell + off
			if seen.has(n) or not map.in_bounds(n) or map.is_solid(n) or blocked.has(n):
				continue
			seen[n] = true
			queue.append(n)
	return best
