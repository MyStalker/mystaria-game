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
##
## Surface mining area (surface thread):
## - F11, or the signpost beside Rascal's start (Events.surface_area_requested), opens a fresh
##   surface mining area with a random seed. Its signpost home returns to the start area.
## - Launch with `-- --surface` (optionally with `--seed=N`) to open it directly.
##
## Repeatable scenarios: `-- --combat-test` (features/combat) and `-- --environment-test`
## (features/environment) open cave seed 12345 (or `--seed=N`).

const WORLD_SCENE := preload("res://world/world.tscn")

var world: World


func _ready() -> void:
	Events.expedition_exit_requested.connect(return_to_start, CONNECT_DEFERRED)
	Events.surface_area_requested.connect(_on_surface_requested, CONNECT_DEFERRED)
	var seed := _seed_from_args()
	if OS.get_cmdline_user_args().has("--combat-test") or OS.get_cmdline_user_args().has("--environment-test"):
		# Repeatable tactical combat scenario (features/combat): fixed cave, fixed dice.
		start_expedition(seed if seed >= 0 else 12345)
	elif OS.get_cmdline_user_args().has("--surface"):
		start_surface(seed if seed >= 0 else SurfaceGenerator.random_seed())
	elif seed >= 0:
		start_expedition(seed)
	else:
		_open(SandboxMap.build(), &"sandbox")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_new_expedition"):
		start_expedition(CaveGenerator.random_seed())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"debug_surface_area"):
		start_surface(SurfaceGenerator.random_seed())
		get_viewport().set_input_as_handled()


## Discards the current map and generates a new underground expedition. Inventory and tools
## carry over.
func start_expedition(seed: int) -> void:
	var map := CaveGenerator.generate(seed)
	print("Underground expedition seed %d (reproduce with: -- --seed=%d)" % [seed, seed])
	_open(map, &"underground")
	Events.expedition_started.emit(&"underground", seed)


## Discards the current map and opens a new surface mining area. Inventory and tools carry over.
func start_surface(seed: int) -> void:
	var map := SurfaceGenerator.generate(seed)
	print("Surface mining area seed %d (reproduce with: -- --surface --seed=%d)" % [seed, seed])
	_open(map, &"surface")
	Events.expedition_started.emit(&"surface", seed)


func _on_surface_requested() -> void:
	start_surface(SurfaceGenerator.random_seed())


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
