class_name StructureFeature
extends Node
## Supports and cave-ins (Assignment 001 section 11). Underground only (StructureConfig.enabled_kinds).
##
## Rules live in CaveInSystem / StabilityMap; this node:
## - advances the simulation every physics frame;
## - handles the right mouse button: hold on an open tile within reach to put a wooden support up,
##   hold on a support to take it down (the item comes back). A support holding up the roof is
##   refused the first time, with a danger symbol over Rascal's head; for the next
##   `unsafe_removal_window_seconds` a click on a load-bearing support breaks it at once and the
##   roof it held falls instantly (Stalker, 2026-12-11);
## - moves Rascal out from under a roof that is coming down: damage, then the nearest safe tile he
##   has explored, following open ground (never through walls);
## - wires StructureView (supports, warnings, pebbles), the F4 stability overlay and the HUD
##   warning at the top centre (StructurePanel); the support count is on the HUD pack panel.
## Sounds follow from Events (support_placed/removed, collapse_warning/cancelled/happened,
## player_damaged), which the Audio autoload already plays.

const DEFAULT_CONFIG_PATH := "res://data/config/structure.tres"
const StructureView := preload("res://features/structure/structure_view.gd")
const StabilityDebugOverlay := preload("res://features/structure/stability_debug_overlay.gd")
const StructurePanel := preload("res://features/structure/structure_panel.gd")

## Outcome of a place/remove attempt (for hints and tests). UNSAFE: refused with the danger symbol.
enum Action { DONE, NO_ITEM, OUT_OF_REACH, BLOCKED, OCCUPIED, UNSAFE, NO_ROOM }

var config: StructureConfig
var context: WorldContext
var system: CaveInSystem
var view: Node2D
var debug_overlay: Node2D
var panel: PanelContainer

## Testing/automation hooks, like MiningFeature's: when not null they replace the right mouse
## button (bool) and the aimed cell (Vector2i).
var hold_override: Variant = null
var target_override: Variant = null

var _hold_cell: Variant = null
var _hold_t := 0.0
var _await_release := false
var _support_item: ItemDef
## Time (seconds, engine clock) until which load-bearing supports break on the next click.
var _danger_window_until := -1.0
## Tactical combat hooks. While `turn_based` is true, warning timers stop counting real time; the
## combat feature brings zones down on its turn schedule with system.collapse(zone). When
## `collapse_handler` is valid it replaces the overworld handling of creatures under a falling roof.
var turn_based := false
var collapse_handler: Callable


func setup(ctx: WorldContext) -> void:
	if config == null:
		config = load(DEFAULT_CONFIG_PATH)
	if not config.enabled_kinds.has(ctx.kind):
		queue_free()
		return
	name = "Structure"
	context = ctx
	add_to_group(&"structure")
	_support_item = Defs.item(config.support_item)
	system = CaveInSystem.new(ctx.terrain, config)
	system.before_collapse = _on_before_collapse

	if config.supports_on_expedition_start > 0 and _support_item != null:
		var missing := config.supports_on_expedition_start - ctx.inventory.count(_support_item)
		if missing > 0:
			ctx.inventory.add(_support_item, missing)

	view = StructureView.new()
	view.name = "StructureView"
	view.system = system
	view.config = config
	view.camera = ctx.camera
	view.rascal = ctx.rascal
	view.is_visible_cell = _is_cell_visible
	ctx.overlay_root.add_child(view)

	debug_overlay = StabilityDebugOverlay.new()
	debug_overlay.name = "StabilityDebug"
	debug_overlay.system = system
	debug_overlay.camera = ctx.camera
	ctx.overlay_root.add_child(debug_overlay)

	panel = StructurePanel.new()
	panel.name = "StructurePanel"
	panel.feature = self
	panel.hud = ctx.hud
	ctx.hud.add_alert(panel)
	ctx.hud.set_control_hint(&"structure", "Hold right mouse: place or take down a support")


func _exit_tree() -> void:
	if system != null:
		system.cancel_all()  # stops the rumble if the map is left mid-warning
	for n in [view, debug_overlay, panel]:
		if n != null and is_instance_valid(n):
			n.queue_free()


# --- Queries -------------------------------------------------------------------------------

func supports_carried() -> int:
	return context.inventory.count(_support_item) if context != null and _support_item != null else 0


## Seconds until the nearest roof falls on or right beside Rascal, or -1 when he is clear.
func danger_seconds() -> float:
	if system == null:
		return -1.0
	var best := -1.0
	var pos := context.rascal.global_position
	var reach := context.rascal.config.collision_radius + Grid.TILE_SIZE * 0.5
	for z in system.zones:
		for c in z.cells:
			if _rect_distance(Grid.cell_rect(c), pos) <= reach:
				best = z.time_left if best < 0.0 else minf(best, z.time_left)
				break
	return best


## Seconds until the next roof falls anywhere in the cave, or -1 when none is coming down.
func nearest_collapse_seconds() -> float:
	if system == null:
		return -1.0
	var best := -1.0
	for z in system.zones:
		best = z.time_left if best < 0.0 else minf(best, z.time_left)
	return best


## True while Rascal stands on, or right next to, ground that is unstable or worse.
func on_unstable_ground() -> bool:
	if system == null:
		return false
	var here := Grid.world_to_cell(context.rascal.global_position)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if system.stability.is_unsafe(here + Vector2i(dx, dy)):
				return true
	return false


# --- Supports ------------------------------------------------------------------------------

## What happens if Rascal tries to put a support up on / take one down from `cell` now.
func check_action(cell: Vector2i) -> Action:
	if not _in_reach(cell):
		return Action.OUT_OF_REACH
	if system.has_support(cell):
		if _no_room_for_support():
			return Action.NO_ROOM
		return Action.DONE
	if context.terrain.is_solid(cell):
		return Action.BLOCKED
	if not system.can_place_support(cell):
		return Action.OCCUPIED
	if supports_carried() <= 0:
		return Action.NO_ITEM
	return Action.DONE


## True while a load-bearing support breaks on the next click (after the danger symbol).
func in_danger_window() -> bool:
	return _danger_window_until >= 0.0 and _now() < _danger_window_until


## Puts a support up (or takes it down) immediately, skipping the hold time. Returns the outcome.
## A load-bearing support is refused with the danger symbol unless the danger window is open; then
## it breaks and the roof it held falls at once (instant_collapse_on_support_removal).
func act_on(cell: Vector2i) -> Action:
	var status := check_action(cell)
	if status != Action.DONE:
		_hint_for(status)
		return status
	if system.has_support(cell):
		var unsafe := system.removal_is_unsafe(cell)
		if unsafe and not in_danger_window():
			_danger_window_until = _now() + config.unsafe_removal_window_seconds
			view.show_danger_symbol(config.danger_symbol_seconds)
			panel.show_hint("That support is holding up the roof!", 2.0)
			return Action.UNSAFE
		system.remove_support(cell, unsafe and config.instant_collapse_on_support_removal)
		context.inventory.add(_support_item, 1)
	else:
		context.inventory.remove(_support_item, 1)
		system.place_support(cell)
	return Action.DONE


func _physics_process(delta: float) -> void:
	if system == null:
		return
	if turn_based:
		system.refresh()
		return
	system.advance(delta)
	_update_hold(delta)


func _update_hold(delta: float) -> void:
	var holding: bool = hold_override if hold_override != null \
		else (context.rascal.input_enabled and Input.is_action_pressed(&"secondary_action") \
			and not context.hud.pointer_over_ui())
	if not holding:
		_await_release = false
		_reset_hold()
		return
	if _await_release:
		return
	var cell: Vector2i = target_override if target_override != null else context.rascal.aim_cell
	if _hold_cell != cell:
		_hold_cell = cell
		_hold_t = 0.0
	var removing := system.has_support(cell)
	var status := check_action(cell)
	view.action_cell = cell
	view.action_removing = removing
	view.action_valid = status == Action.DONE
	if status != Action.DONE:
		_hint_for(status)
		_hold_t = 0.0
		view.action_progress = 0.0
		return
	var needed := config.remove_seconds if removing else config.place_seconds
	if removing and system.removal_is_unsafe(cell):
		# Load-bearing: no hold. The first click is refused with the danger symbol; the next click
		# inside the window breaks it.
		needed = 0.0
	if needed <= 0.0:
		act_on(cell)
		_await_release = true
		_reset_hold()
		return
	_hold_t += delta
	view.action_progress = clampf(_hold_t / maxf(needed, 0.001), 0.0, 1.0)
	if _hold_t >= needed:
		act_on(cell)
		_await_release = true
		_reset_hold()


func _reset_hold() -> void:
	_hold_cell = null
	_hold_t = 0.0
	if view != null:
		view.action_cell = null
		view.action_progress = 0.0


func _hint_for(status: Action) -> void:
	match status:
		Action.NO_ITEM: panel.show_hint("No wooden supports left", 1.0)
		Action.OUT_OF_REACH: panel.show_hint("Too far to reach", 0.6)
		Action.BLOCKED: panel.show_hint("Supports go on open ground", 0.6)
		Action.OCCUPIED: panel.show_hint("Already supported", 0.6)
		Action.NO_ROOM: panel.show_hint("No room to carry the support", 1.0)


func _no_room_for_support() -> bool:
	# Room if a slot is free or an existing stack has space.
	if context.inventory.free_slots() > 0:
		return false
	for slot in context.inventory.slots:
		if slot != null and slot.item == _support_item and slot.qty < _support_item.max_stack:
			return false
	return true


## Within reach (tile centre) and nothing solid on the straight line from Rascal.
func _in_reach(cell: Vector2i) -> bool:
	var from := context.rascal.global_position
	var to := Grid.cell_to_world(cell)
	if from.distance_to(to) > config.reach_tiles * Grid.TILE_SIZE:
		return false
	var steps := ceili(from.distance_to(to) / 4.0)
	for i in range(1, steps):
		var c := Grid.world_to_cell(from.lerp(to, float(i) / steps))
		if c != cell and context.terrain.is_solid(c):
			return false
	return true


# --- Cave-ins and Rascal -------------------------------------------------------------------

## Just before `zone` turns to rubble. If Rascal is under it he is hurt and moved to the nearest safe
## explored tile through open ground; with nowhere to go, the roof spares his tile. If he is only
## brushing the edge of it he is nudged back onto his own tile, unhurt.
func _on_before_collapse(zone: CaveInSystem.Zone) -> void:
	if collapse_handler.is_valid():
		collapse_handler.call(zone)
		return
	var rascal := context.rascal
	var here := Grid.world_to_cell(rascal.global_position)
	if zone.has(here):
		_damage_rascal(config.collapse_damage)
		var avoid := system.pending_cells()
		var safe: Variant = CaveInSystem.find_safe_cell(context.terrain, here, avoid,
			config.relocation_max_tiles, _is_cell_explored, config.diagonal_steps)
		if safe != null:
			rascal.global_position = Grid.cell_to_world(safe)
			rascal.velocity = Vector2.ZERO
		else:
			zone.spared.append(here)
		if panel != null:
			panel.show_hint("Caught in the cave-in!", 2.5)
		return
	var radius := rascal.config.collision_radius
	for c in zone.cells:
		if _rect_distance(Grid.cell_rect(c), rascal.global_position) < radius:
			rascal.global_position = Grid.cell_to_world(here)
			rascal.velocity = Vector2.ZERO
			return


func _damage_rascal(amount: float) -> void:
	var stats := get_tree().get_first_node_in_group(&"player_stats")
	if stats != null and stats.has_method("apply_damage"):
		stats.apply_damage(amount, &"cave_in")
	else:
		Events.player_damaged.emit(amount, &"cave_in")


func _visibility() -> Node:
	return get_tree().get_first_node_in_group(&"visibility") if is_inside_tree() else null


func _is_cell_visible(cell: Vector2i) -> bool:
	var v := _visibility()
	return v == null or v.is_cell_visible(cell)


func _is_cell_explored(cell: Vector2i) -> bool:
	var v := _visibility()
	return v == null or v.is_cell_explored(cell)


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func _rect_distance(r: Rect2, p: Vector2) -> float:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return q.distance_to(p)
