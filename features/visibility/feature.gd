extends Node
## Visibility feature: Rascal's line of sight, fog of war with monochrome memory, and the
## top-right minimap. Simulation is VisibilityMap; FogRenderer, MemoryLayer and Minimap present it.
##
## Other features can ask what Rascal currently sees through the node in group &"visibility":
##   get_tree().get_first_node_in_group(&"visibility").is_cell_visible(cell)
## Nodes in group &"hidden_when_unseen" (future NPCs, monsters) are hidden while their cell is not
## visible. Visibility is not enemy detection: never derive detection rules from it.
## Where the lighting feature runs (underground), a cell in line of sight is seen only while lit.

const CONFIG_PATH := "res://data/config/visibility.tres"

var config: VisibilityConfig
var context: WorldContext
var vis: VisibilityMap
var fog: FogRenderer
var memory: MemoryLayer
var minimap: Minimap

var _last_eye := Vector2.INF
var _last_extent := 0.0
var _update_queued := false
## The lighting feature, when the map has one and sight needs light.
var lighting: Node
var _dirty_light := false


func setup(p_context: WorldContext) -> void:
	context = p_context
	config = load(CONFIG_PATH)
	if not config.enabled_kinds.has(context.kind):
		queue_free()
		return
	name = "Visibility"
	add_to_group(&"visibility")
	vis = VisibilityMap.new(context.terrain, config.max_sight_tiles)

	memory = MemoryLayer.new()
	memory.setup(vis, context.terrain_view.layer.tile_set)
	context.terrain_view.add_child(memory)

	fog = FogRenderer.new()
	fog.name = "Fog"
	add_child(fog)
	fog.setup(vis, config)

	if config.minimap_enabled:
		minimap = Minimap.new()
		minimap.setup(vis, context.rascal, config)
		context.hud.add_corner_panel(minimap)

	context.terrain.cell_changed.connect(_on_terrain_changed)
	# Lighting is set up before this feature (alphabetical): only lit cells can be seen.
	lighting = get_tree().get_first_node_in_group(&"lighting")
	var ambient := context.world.get_node_or_null("CaveAmbient") as CanvasModulate
	if ambient != null:
		fog.set_ambient(ambient.color)
	if lighting != null and lighting.sight_needs_light():
		vis.light_filter = lighting.is_cell_lit
		lighting.field.changed.connect(_on_light_changed)
		fog.set_light_field(lighting.field, context.rascal)
	else:
		lighting = null
	refresh()


## Recomputes sight now from Rascal's position.
func refresh() -> void:
	_update_queued = false
	if lighting != null:
		lighting.update_now()  # a teleport moved Rascal's lantern since the lights last updated
	_dirty_light = false
	_last_eye = context.rascal.global_position
	_last_extent = sight_extent()
	vis.max_sight_tiles = _last_extent
	vis.update(_last_eye)
	_apply_hidden_group()


## How far sight is evaluated this frame, in tiles: the configured maximum, or (when
## `limit_sight_to_screen` is on) just past the screen corner at the current zoom, whichever is
## smaller. Only a cost limit: Rascal never sees less than the whole screen. Zooming in closer
## than the default never shrinks it below the default zoom's screen (what counts as seen, e.g.
## for an ambush, must not depend on a close-up), and a view moved away with Ctrl adds its offset.
func sight_extent() -> float:
	var ext := config.max_sight_tiles
	var cam := context.camera
	if config.limit_sight_to_screen and cam != null and cam.is_inside_tree():
		var zoom := minf(minf(cam.zoom.x, cam.current_zoom_level()), cam.default_zoom_level())
		var half := cam.get_viewport_rect().size / (2.0 * zoom * Grid.TILE_SIZE)
		var look := cam.look_offset.length() / Grid.TILE_SIZE
		ext = minf(ext, half.length() + look + config.screen_margin_tiles)
	return ext


func is_cell_visible(cell: Vector2i) -> bool:
	return vis.is_visible(cell)


func is_cell_explored(cell: Vector2i) -> bool:
	return vis.is_explored(cell)


func _physics_process(_delta: float) -> void:
	if vis == null:
		return
	# Features run after Props in the tree, so Rascal has already moved this frame.
	if vis.needs_update() or _dirty_light \
			or context.rascal.global_position.distance_to(_last_eye) >= config.recompute_distance_px \
			or absf(sight_extent() - _last_extent) > 0.5:
		refresh()
	else:
		_apply_hidden_group()


func _on_light_changed() -> void:
	# The lighting feature runs just before this one each physics frame; refresh in the same frame.
	_dirty_light = true


func _on_terrain_changed(_cell: Vector2i) -> void:
	# Excavation updates sight before the frame is drawn, batching several changes into one pass.
	if vis.needs_update() and not _update_queued:
		_update_queued = true
		refresh.call_deferred()


func _apply_hidden_group() -> void:
	for node in get_tree().get_nodes_in_group(&"hidden_when_unseen"):
		if node is CanvasItem:
			node.visible = vis.is_visible(Grid.world_to_cell(node.global_position))


func _exit_tree() -> void:
	if memory != null and is_instance_valid(memory):
		memory.queue_free()
	if minimap != null and is_instance_valid(minimap):
		minimap.queue_free()
