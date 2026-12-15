class_name SurfaceFeature
extends Node
## Surface mining area (Assignment 001 section 12).
##
## On the surface map (context.kind &"surface", built by SurfaceGenerator) it places the trees
## and the signpost home, and shows a short arrival hint. Mining itself is NOT done here: the
## nodes are ordinary mineral terrain, so the shared mining feature (pickaxe, durability, work
## costs, cracks, particles, sounds, inventory) and the prospector's surface mode (arrow to the
## nearest node, no distance) handle them unchanged.
##
## In the start area (config.trail_from_kinds: sandbox, later the hub) it places a signpost
## beside Rascal's start; pressing E there emits Events.surface_area_requested and the scene that
## owns maps (scenes/main.gd) opens a fresh surface area. F11 does the same from anywhere.
##
## Every tunable is in res://data/config/surface_mining.tres (docs/SURFACE_TUNING.md).

const DEFAULT_CONFIG := preload("res://data/config/surface_mining.tres")

@export var config: SurfaceConfig = DEFAULT_CONFIG

var context: WorldContext
var sign_post: TrailSign
## True on the surface map (the sign leads home); false in the start area (it leads out).
var on_surface := false
var trees: Array[SurfaceTree] = []
var hint_time := 0.0

var _prompt: Label
var _hint: Label


func setup(p_context: WorldContext) -> void:
	on_surface = p_context.kind == &"surface"
	if not on_surface and not config.trail_from_kinds.has(p_context.kind):
		queue_free()
		return
	context = p_context
	_prompt = _make_label()
	context.hud.add_prompt(_prompt)
	if on_surface:
		_setup_surface()
	else:
		# After every feature has set up, so the sign can keep clear of the home bed.
		_place_start_sign.call_deferred()


func _exit_tree() -> void:
	for n in [_prompt, _hint, sign_post]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	for t in trees:
		if is_instance_valid(t):
			t.queue_free()


func _setup_surface() -> void:
	var props := _props()
	for cell: Vector2i in context.terrain.metadata.get("trees", []):
		var t := SurfaceTree.new()
		t.position = Grid.cell_to_world(cell)
		props.add_child(t)
		trees.append(t)
	var spawn: Vector2i = context.terrain.metadata.get("spawn_cell", context.terrain.size / 2)
	var cell: Vector2i = context.terrain.metadata.get("trailhead_cell", spawn + Vector2i.DOWN)
	_add_sign(cell, false)
	_prompt.text = "E: Walk back home"
	if config.arrival_hint_seconds > 0.0:
		_hint = _make_label()
		# Wrapped to the HUD column's width so it doesn't stretch the other panels.
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint.custom_minimum_size.x = 300
		_hint.text = "Surface mining area: break the ore rocks with the pickaxe. " \
				+ "The prospector points to the nearest one. The signpost leads home."
		context.hud.add_panel(_hint)
		hint_time = config.arrival_hint_seconds


func _place_start_sign() -> void:
	if context == null or not is_inside_tree():
		return
	var cell: Variant = context.terrain.metadata.get("surface_trail_cell")
	if cell == null:
		cell = find_start_sign_cell()
	if cell != null:
		_add_sign(cell, true)
		_prompt.text = "E: Walk to the surface mining area"


## An open cell about three tiles from the spawn, away from obstacles and the home bed, so the
## two E prompts never overlap. Null when there is no room (then only F11 opens the surface).
func find_start_sign_cell() -> Variant:
	var map := context.terrain
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	var blocked := {}
	for c in map.metadata.get("obstacles", []):
		blocked[c] = true
	var bed := context.world.get_node_or_null(^"Props/HomeBed") as Node2D if context.world else null
	var keep_clear := (config.sign_use_range_tiles + 1.6) * Grid.TILE_SIZE
	var best: Variant = null
	var best_err := INF
	var seen := {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var d := Vector2(c - spawn).length()
		var clear_of_bed := bed == null or bed.global_position.distance_to(Grid.cell_to_world(c)) > keep_clear
		if d >= 2.0 and d <= 6.0 and clear_of_bed and absf(d - 3.0) < best_err:
			best_err = absf(d - 3.0)
			best = c
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = c + off
			if seen.has(n) or not map.in_bounds(n) or map.is_solid(n) or blocked.has(n) \
					or Vector2(n - spawn).length() > 6.0:
				continue
			seen[n] = true
			queue.append(n)
	return best


func _add_sign(cell: Vector2i, pointing_up: bool) -> void:
	sign_post = TrailSign.new()
	sign_post.name = "SurfaceTrailSign"
	sign_post.pointing_up = pointing_up
	sign_post.position = Grid.cell_to_world(cell)
	_props().add_child(sign_post)


func sign_in_range() -> bool:
	return sign_post != null and context.rascal.global_position.distance_to(sign_post.global_position) \
			<= config.sign_use_range_tiles * Grid.TILE_SIZE


func _process(delta: float) -> void:
	if context == null:
		return
	var near := sign_in_range()
	if sign_post != null:
		sign_post.highlighted = near
	_prompt.visible = near
	if _hint != null:
		hint_time = maxf(0.0, hint_time - delta)
		_hint.visible = hint_time > 0.0


func _unhandled_input(event: InputEvent) -> void:
	if context != null and event.is_action_pressed(&"interact") and sign_in_range():
		get_viewport().set_input_as_handled()
		use_sign()


## Follows the signpost: home from the surface, out to the surface from the start area.
func use_sign() -> void:
	if on_surface:
		Events.expedition_exit_requested.emit()
	else:
		Events.surface_area_requested.emit()


func _props() -> Node2D:
	var props: Node2D = context.world.get_node_or_null(^"Props") if context.world else null
	return props if props != null else context.overlay_root


static func _make_label() -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	return l
