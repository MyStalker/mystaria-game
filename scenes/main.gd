extends Node
## Entry point. Opens the sandbox movement room by default. The integration pass will replace
## this with the test hub (underground / surface expeditions, restoration, debug).
##
## Procedural expeditions (caves thread):
## - F9 leaves the current map and starts a brand-new underground expedition with a random seed.
##   The old map is discarded; the seed is printed so the cave can be reproduced.
## - Launch with `-- --seed=12345` to open that exact expedition directly.
## - The exit door at the end of a cave's main path (Events.expedition_exit_requested) discards
##   the cave and returns to the start area.

const WORLD_SCENE := preload("res://world/world.tscn")

var world: World


func _ready() -> void:
	Events.expedition_exit_requested.connect(return_to_start, CONNECT_DEFERRED)
	var seed := _seed_from_args()
	if seed >= 0:
		start_expedition(seed)
	else:
		_open(SandboxMap.build(), &"sandbox")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_new_expedition"):
		start_expedition(CaveGenerator.random_seed())
		get_viewport().set_input_as_handled()


## Discards the current map and generates a new underground expedition. Inventory and tools
## carry over.
func start_expedition(seed: int) -> void:
	var map := CaveGenerator.generate(seed)
	print("Underground expedition seed %d (reproduce with: -- --seed=%d)" % [seed, seed])
	_open(map, &"underground")
	Events.expedition_started.emit(&"underground", seed)


## Leaves the current expedition (discarding it) and returns to the start area.
func return_to_start() -> void:
	_open(SandboxMap.build(), &"sandbox")


func _open(map: TerrainMap, kind: StringName) -> void:
	var inventory: Inventory = null
	var tools: ToolBelt = null
	if world != null:
		inventory = world.context.inventory
		tools = world.context.tools
		if world.context.kind in [&"underground", &"surface"]:
			Events.expedition_ended.emit(world.context.kind)
		remove_child(world)
		world.queue_free()
	world = WORLD_SCENE.instantiate()
	add_child(world)
	world.start(map, kind, inventory, tools)


static func _seed_from_args() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and arg.trim_prefix("--seed=").is_valid_int():
			return absi(arg.trim_prefix("--seed=").to_int())
	return -1
