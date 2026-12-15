extends Node
## Lighting feature: live, unbaked light for underground maps.
##
## - LightField: which cells each light reaches (traced like sight, so rock blocks it) and how
##   brightly. Any node in group &"light_source" is a light (wall torches, the exit lantern,
##   Rascal's carried lantern; later a torch-bearing enemy or a campfire).
## - LightOccluderField: one occluder set from the terrain for every PointLight2D, rebuilt after
##   mining, so walls cast real rock shadows and dug holes let light through.
## - ActorShadowLayer: every node in group &"casts_shadow" (Rascal, the runt, any future enemy)
##   casts a soft shadow away from each light that reaches it.
## - CarriedLantern: the off-hand lantern on Rascal; L opens or closes its shutter.
##
## Other features ask through the node in group &"lighting":
##   is_cell_lit(cell), light_level(cell), sight_needs_light(), enemies_need_light()
## Lighting never changes mining, collision or the minimap.

const CONFIG_PATH := "res://data/config/lighting.tres"

var config: LightingConfig
var context: WorldContext
var field: LightField
var occluders: LightOccluderField
var shadows: ActorShadowLayer
var lantern: CarriedLantern
var ambient: CanvasModulate


func setup(p_context: WorldContext) -> void:
	context = p_context
	config = load(CONFIG_PATH)
	if not config.enabled_kinds.has(context.kind):
		queue_free()
		return
	name = "Lighting"
	add_to_group(&"lighting")
	field = LightField.new(context.terrain)

	occluders = LightOccluderField.new()
	occluders.name = "LightOccluders"
	context.world.add_child(occluders)
	occluders.setup(context.terrain)

	if config.actor_shadows:
		shadows = ActorShadowLayer.new()
		shadows.name = "ActorShadows"
		context.terrain_view.add_child(shadows)
		shadows.setup(field)

	if context.tools != null:
		lantern = CarriedLantern.new()
		context.rascal.add_child(lantern)
		lantern.setup(context.rascal, context.tools)

	# One ambient for the world: reuse the cave art's if it made one.
	ambient = context.world.get_node_or_null("CaveAmbient") as CanvasModulate
	if ambient == null:
		ambient = CanvasModulate.new()
		ambient.name = "CaveAmbient"
		context.world.add_child(ambient)
	ambient.color = config.ambient
	# A pickaxe break re-traces the lights it touches before the frame is drawn; sight (set up
	# after this feature) refreshes after this, so a dug hole is lit and seen in the same frame.
	context.terrain.cell_changed.connect(_on_terrain_changed)
	update_now()


func _exit_tree() -> void:
	for n in [occluders, shadows, lantern]:
		if n != null and is_instance_valid(n):
			n.queue_free()


## Re-traces every light now (tests, and after a teleport).
func update_now() -> bool:
	if field == null:
		return false
	return field.update(get_tree().get_nodes_in_group(&"light_source"))


func _physics_process(_delta: float) -> void:
	# Runs before visibility (feature order), so sight sees this frame's light.
	update_now()


var _update_queued := false


func _on_terrain_changed(_cell: Vector2i) -> void:
	if not _update_queued:
		_update_queued = true
		_deferred_update.call_deferred()


func _deferred_update() -> void:
	_update_queued = false
	update_now()


func is_cell_lit(cell: Vector2i) -> bool:
	return field != null and field.is_lit(cell)


## is_cell_lit after bringing the lights up to date first (a source may have moved earlier this
## frame, before this feature's own update: combat runs ahead of it, and teleports happen).
func is_cell_lit_now(cell: Vector2i) -> bool:
	update_now()
	return is_cell_lit(cell)


func light_level(cell: Vector2i) -> float:
	return 0.0 if field == null else field.level_at(cell)


func sight_needs_light() -> bool:
	return field != null and config.sight_needs_light


func enemies_need_light() -> bool:
	return field != null and config.enemies_need_light


## Opens or closes the carried lantern's shutter. Returns whether it is now lit.
func toggle_lantern() -> bool:
	if context.tools == null or context.tools.off_hand_light() == null:
		return false
	var lit := context.tools.toggle_light()
	update_now()
	return lit


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_lantern") and not event.is_echo():
		toggle_lantern()
		get_viewport().set_input_as_handled()
