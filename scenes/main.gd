extends Node
## Entry point and owner of maps. Opens the test hub; every expedition starts and ends there.
##
## Maps (each one replaces the last; pack, tools and Rascal's stats carry over):
## - Hub (HubMap, kind &"hub"): the start. F12 returns to it from anywhere.
## - Underground expedition (CaveGenerator): the hub's cave entrance, F9, or `-- --seed=12345`
##   for that exact cave. Leaving (exit door at the end, ladder at the entrance, F12) discards
##   the cave; the next one is new. The seed is printed so a cave can be reproduced.
## - Surface mining area (SurfaceGenerator): the hub's signpost, F11, or `-- --surface`
##   (optionally with `--seed=N`).
## - Practice room (SandboxMap, kind &"sandbox"): the hub's practice door or `-- --practice`.
##
## Also hosts the test and debug panel (F10), which lives here so it survives map changes.
##
## `-- --peaceful` turns off wandering cave enemies for a walkthrough; `-- --classic-cave` shows
## the placeholder cave art instead of the painted cave (features/cave_art).
##
## Repeatable scenarios: `-- --combat-test`, `-- --bounty-test` (features/combat) and
## `-- --environment-test` (features/environment) open cave seed 12345 (or `--seed=N`).

const WORLD_SCENE := preload("res://world/world.tscn")

var world: World
var debug_panel: DebugPanel


func _ready() -> void:
	debug_panel = DebugPanel.new()
	debug_panel.main = self
	add_child(debug_panel)
	Events.expedition_exit_requested.connect(return_to_start, CONNECT_DEFERRED)
	Events.surface_area_requested.connect(_on_surface_requested, CONNECT_DEFERRED)
	Events.underground_expedition_requested.connect(_on_cave_requested, CONNECT_DEFERRED)
	Events.practice_room_requested.connect(open_practice_room, CONNECT_DEFERRED)
	Events.debug_panel_requested.connect(debug_panel.toggle)
	var args := OS.get_cmdline_user_args()
	var seed := _seed_from_args()
	if args.has("--peaceful"):
		# Walkthrough mode: caves without wandering enemies (normal play keeps them).
		CombatFeature.natural_spawns = false
	if args.has("--combat-test") or args.has("--bounty-test") or args.has("--environment-test"):
		# Repeatable tactical combat scenarios: fixed cave, fixed dice. --combat-test: Milestone 1
		# test runt. --bounty-test: Milestone 2 runts, miner and hunter. --environment-test:
		# Milestone 3 water, ice, steam and smoke (features/environment).
		start_expedition(seed if seed >= 0 else 12345)
	elif args.has("--surface"):
		start_surface(seed if seed >= 0 else SurfaceGenerator.random_seed())
	elif seed >= 0:
		start_expedition(seed)
	elif args.has("--practice"):
		open_practice_room()
	else:
		return_to_start()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_new_expedition"):
		start_expedition(CaveGenerator.random_seed())
	elif event.is_action_pressed(&"debug_surface_area"):
		start_surface(SurfaceGenerator.random_seed())
	elif event.is_action_pressed(&"debug_return_hub"):
		return_to_start()
	elif event.is_action_pressed(&"debug_panel"):
		debug_panel.toggle()
	else:
		return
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


## Leaves the current map (an expedition is discarded) and returns to the test hub.
func return_to_start() -> void:
	_open(HubMap.build(), &"hub")


## Opens the hand-made practice room (every rock type, corridors, obstacles).
func open_practice_room() -> void:
	_open(SandboxMap.build(), &"sandbox")


func _on_surface_requested() -> void:
	start_surface(SurfaceGenerator.random_seed())


func _on_cave_requested() -> void:
	start_expedition(CaveGenerator.random_seed())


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
