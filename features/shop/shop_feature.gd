class_name ShopFeature
extends Node
## The shop stall in the start area (COMMERCE_DESIGN.md; BLACKSMITHING_DESIGN.md section 13).
##
## Places a stall near Rascal's start (beside the home bed and the surface signpost). Walk up and
## press E to open a simple two-column screen: buy on the left, sell on the right. E or Esc
## closes it. The rules are in Shop; every number is in res://data/config/crafting/shop.tres
## (docs/SHOP_TUNING.md).
##
## Lasting state:
## - Silver is on the shared crafting progress, CraftingFeature.progress(). Until the crafting
##   feature is in the build the shop keeps its own stand-in progress object, so it works either
##   way.
## - Stock left and "starting silver paid" are in ShopFeature.state(), which outlives every map
##   and refills the stock when Rascal comes home from a productive expedition.

const DEFAULT_CONFIG := preload("res://data/config/crafting/shop.tres")

static var _state: ShopState
static var _fallback_progress: CraftProgress

@export var config: ShopConfig = DEFAULT_CONFIG

var context: WorldContext
var shop: Shop
var stall: ShopStall
var screen: ShopScreen

var _prompt: Label
var _layer: CanvasLayer


## The shop's lasting state for this game (created on first use).
static func state(p_config: ShopConfig = null) -> ShopState:
	if p_config == null:
		p_config = DEFAULT_CONFIG
	if _state == null or _state.config != p_config:
		if _state != null:
			_state.disconnect_events()
		_state = ShopState.new(p_config)
		_state.connect_events()
	return _state


## The shared crafting progress that holds Rascal's silver.
static func progress() -> CraftProgress:
	var p := _crafting_progress()
	if p != null:
		return p
	if _fallback_progress == null:
		_fallback_progress = CraftProgress.new()
	return _fallback_progress


## Forgets stock and the stand-in silver (new game, tests).
static func reset_persistent() -> void:
	if _state != null:
		_state.disconnect_events()
	_state = null
	_fallback_progress = null


## CraftingFeature.progress() if the crafting feature is in the build. Looked up by name so the
## shop does not depend on it being there.
static func _crafting_progress() -> CraftProgress:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] != &"CraftingFeature":
			continue
		var script: Script = load(c["path"])
		if script == null:
			return null
		for m in script.get_script_method_list():
			if m["name"] == "progress":
				return script.call(&"progress") as CraftProgress
		return null
	return null


func setup(p_context: WorldContext) -> void:
	if not config.stall_map_kinds.has(p_context.kind):
		queue_free()
		return
	context = p_context
	shop = Shop.new(config, state(config), progress(), context.inventory)
	shop.grant_starting_silver()
	_prompt = Label.new()
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false
	context.hud.add_panel(_prompt)
	# Placed after the other features' props (the bed now, the surface signpost one frame
	# later) so the stall can keep clear of both.
	_place_stall_later.call_deferred()


func _exit_tree() -> void:
	close()
	for n in [_prompt, stall]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func _place_stall_later() -> void:
	_place_stall.call_deferred()


func _place_stall() -> void:
	if context == null or not is_inside_tree():
		return
	var cell: Variant = context.terrain.metadata.get("shop_cell")
	if cell == null:
		cell = find_stall_cell()
	if cell == null:
		push_warning("ShopFeature: no room for the stall near the start")
		return
	stall = ShopStall.new()
	stall.name = "ShopStall"
	stall.position = Grid.cell_to_world(cell)
	_props().add_child(stall)


## An open cell 3 to 6 tiles from the spawn, as close to 4 as possible, well clear of the home
## bed and the surface signpost so their E prompts never overlap. In a cramped start area it
## settles for just clear of them. Null if there is no room at all.
func find_stall_cell() -> Variant:
	var cell: Variant = _search_cell((config.use_range_tiles + 2.0) * Grid.TILE_SIZE)
	if cell == null:
		cell = _search_cell((config.use_range_tiles * 2.0 + 0.25) * Grid.TILE_SIZE)
	return cell


func _search_cell(keep_clear: float) -> Variant:
	var map := context.terrain
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	var blocked := {}
	for c in map.metadata.get("obstacles", []):
		blocked[c] = true
	var avoid: Array[Vector2] = []
	for n in _props().get_children():
		if n is HomeBed or n is TrailSign:
			avoid.append((n as Node2D).global_position)
	var best: Variant = null
	var best_err := INF
	var seen := {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var d := Vector2(c - spawn).length()
		var clear := true
		for p in avoid:
			if p.distance_to(Grid.cell_to_world(c)) <= keep_clear:
				clear = false
				break
		if d >= 3.0 and d <= 6.0 and clear and absf(d - 4.0) < best_err:
			best_err = absf(d - 4.0)
			best = c
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = c + off
			if seen.has(n) or not map.in_bounds(n) or map.is_solid(n) or blocked.has(n) \
					or Vector2(n - spawn).length() > 6.0:
				continue
			seen[n] = true
			queue.append(n)
	return best


func stall_in_range() -> bool:
	return stall != null and context.rascal.global_position.distance_to(stall.global_position) \
			<= config.use_range_tiles * Grid.TILE_SIZE


func is_open() -> bool:
	return screen != null and is_instance_valid(screen)


func _process(_delta: float) -> void:
	if context == null:
		return
	var near := stall_in_range() and not is_open()
	if stall != null:
		stall.highlighted = near
	_prompt.visible = near
	if near:
		_prompt.text = "E: %s  (%s silver)" % [config.stall_name, Shop.format_silver(shop.progress.silver)]


func _unhandled_input(event: InputEvent) -> void:
	if context == null:
		return
	if is_open():
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			close()
	elif event.is_action_pressed(&"interact") and stall_in_range():
		get_viewport().set_input_as_handled()
		open()


## Opens the stall screen. Rascal stands still while it is open.
func open() -> void:
	if is_open() or shop == null:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	screen = ShopScreen.new()
	screen.shop = shop
	screen.close_requested.connect(close)
	_layer.add_child(screen)
	context.rascal.input_enabled = false


func close() -> void:
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	screen = null
	if context != null and is_instance_valid(context.rascal):
		context.rascal.input_enabled = true


func _props() -> Node2D:
	var props: Node2D = context.world.get_node_or_null(^"Props") if context.world else null
	return props if props != null else context.overlay_root
