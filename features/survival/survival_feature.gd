class_name SurvivalFeature
extends Node
## Survival feature: owns Rascal's PlayerStats for the running world, the sprint-reserve rules,
## the home bed and the survival HUD/debug controls.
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
## Debug: F6 shows buttons that refill or empty each stat, F7 refills everything.

const GROUP := &"player_stats"
const DEFAULT_CONFIG := preload("res://data/config/survival.tres")
const REST_MESSAGE_SECONDS := 3.0

static var persistent_stats: PlayerStats

@export var config: SurvivalConfig = DEFAULT_CONFIG

var stats: PlayerStats
var context: WorldContext
var rascal: Rascal
var home: HomeBed
var hud_panel: SurvivalHud
var rest_message := ""
var rest_message_time := 0.0
var _sprint_blocked := false
## Set by tactical combat: pauses sprint-reserve regeneration (no free regeneration between turns)
## and switches the HUD to the combat layout. Stats themselves are shared, never copied.
var combat_mode := false
var _prompt: Label


static func reset_persistent_stats() -> void:
	persistent_stats = null


func _init() -> void:
	# Decide sprint permission before Rascal (priority 0) moves this frame.
	process_physics_priority = -10


func setup(p_context: WorldContext) -> void:
	context = p_context
	rascal = context.rascal
	var hero := HeroSheet.get_persistent()
	if persistent_stats == null or persistent_stats.config != config:
		persistent_stats = PlayerStats.new(config, hero)
	elif persistent_stats.hero != hero:
		persistent_stats.link_hero(hero)
	stats = persistent_stats
	add_to_group(GROUP)
	stats.work_exhausted.connect(_on_work_exhausted)
	Events.player_moved.connect(_on_player_moved)

	hud_panel = SurvivalHud.new()
	hud_panel.feature = self
	context.hud.add_vitals(hud_panel)
	_prompt = Label.new()
	_prompt.text = "E: Sleep (restores mana, health to at least 50%)"
	_prompt.visible = false
	context.hud.add_prompt(_prompt)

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


## Tactical combat on/off (see combat_mode).
func set_combat_mode(on: bool) -> void:
	combat_mode = on
	if hud_panel != null:
		hud_panel.set_combat_layout(on)


func home_in_range() -> bool:
	return home != null and rascal != null \
		and rascal.global_position.distance_to(home.global_position) <= config.home_interact_range_tiles * Grid.TILE_SIZE


# --- Frame logic ----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if rascal == null:
		return
	# Regeneration is free whenever Rascal isn't sprinting, standing still or moving.
	if rascal.move_state != Rascal.MoveState.SPRINT and not combat_mode:
		stats.regen_sprint(delta)
	# Out of reserve (and mana): block sprint. Once blocked, Shift must be released before sprint
	# resumes, so a trickle of regeneration doesn't make Rascal flicker between walk and sprint.
	if not stats.can_sprint():
		_set_sprint_blocked(true)
	elif _sprint_blocked and not rascal.get_sprint_intent():
		_set_sprint_blocked(false)


func _process(delta: float) -> void:
	if rest_message_time > 0.0:
		rest_message_time = maxf(0.0, rest_message_time - delta)
	if home:
		home.highlighted = home_in_range()
		_prompt.visible = home.highlighted


## Only touches Rascal.sprint_permitted when survival's own verdict changes, so other systems
## (tests, cutscenes, future encumbrance) can also block sprinting without being overwritten.
func _set_sprint_blocked(blocked: bool) -> void:
	if blocked == _sprint_blocked:
		return
	_sprint_blocked = blocked
	rascal.sprint_permitted = not blocked


## Sprinting always costs the reserve (then mana), per tile actually covered.
func _on_player_moved(distance: float, sprinting: bool) -> void:
	if not sprinting:
		return
	stats.spend_sprint(distance / Grid.TILE_SIZE)
	if not stats.can_sprint():
		_set_sprint_blocked(true)


func _on_work_exhausted() -> void:
	Events.work_energy_exhausted.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and home_in_range() and rascal.input_enabled:
		rest_at_home()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"debug_restore_all"):
		stats.debug_restore(&"all")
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
