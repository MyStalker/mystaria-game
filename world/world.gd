class_name World
extends Node2D
## A playable map: terrain simulation + presentation, Rascal, camera, HUD and every feature
## found under res://features/. Call start(map, kind) once after adding to the tree.
##
## Features: each res://features/<name>/feature.tscn is instanced under $Features (alphabetical)
## and receives setup(context: WorldContext). Features decide for themselves whether they apply
## to context.kind (e.g. cave-ins only underground). This keeps parallel work out of shared scenes.

const FEATURES_DIR := "res://features/"

var context: WorldContext

@onready var terrain_view: TerrainView = $TerrainView
@onready var props: Node2D = $Props
@onready var overlays: Node2D = $Overlays
@onready var rascal: Rascal = $Props/Rascal
@onready var camera: FollowCamera = $FollowCamera
@onready var hud: Hud = $Hud
@onready var features: Node = $Features


## `inventory` and `tools` carry over between maps; pass null for a fresh starting kit.
func start(map: TerrainMap, kind: StringName = &"sandbox", inventory: Inventory = null, tools: ToolBelt = null) -> void:
	context = WorldContext.new()
	context.world = self
	context.terrain = map
	context.terrain_view = terrain_view
	context.rascal = rascal
	context.camera = camera
	context.overlay_root = overlays
	context.hud = hud
	context.inventory = inventory if inventory != null else Inventory.starting_pack()
	context.tools = tools if tools != null else ToolBelt.starting_kit()
	context.carry_load = CarryLoad.new(context.inventory, context.tools)
	context.kind = kind

	terrain_view.bind(map)
	for cell in map.metadata.get("obstacles", []):
		var o := Obstacle.new()
		o.position = Grid.cell_to_world(cell)
		props.add_child(o)
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	rascal.global_position = Grid.cell_to_world(spawn)
	camera.target = rascal
	camera.map_rect = map.world_rect()
	camera.snap_to_target()
	$Overlays/AimIndicator.rascal = rascal
	$Overlays/GridOverlay.camera = camera
	hud.context = context

	for scene in _feature_scenes():
		var node := scene.instantiate()
		features.add_child(node)
		if node.has_method("setup"):
			node.setup(context)
	if inventory == null:
		# A fresh game: the lit oil lantern (hotbar, no hand needed) and a torch for the off hand,
		# after the features' own starting items so those keep their pack slots.
		ToolBelt.starting_lights(context.inventory)
	Events.world_ready.emit(context)


static func _feature_scenes() -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	var names := Array(ResourceLoader.list_directory(FEATURES_DIR))
	names.sort()
	for entry: String in names:
		if not entry.ends_with("/"):
			continue
		var path := FEATURES_DIR + entry + "feature.tscn"
		if ResourceLoader.exists(path):
			out.append(load(path))
	return out
