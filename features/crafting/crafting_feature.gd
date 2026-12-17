class_name CraftingFeature
extends Node
## Crafting in the running world (BLACKSMITHING_DESIGN.md section 15; Stalker, 2026-12-15): the
## workshop door, a door with an anvil sign over it, stands beside Rascal's home. E at the door
## goes through into Rascal's attic (AtticScreen, the illustrated smithy, his default room):
## the bed sleeps, the chest opens home storage, the forge opens the Blacksmithing menu (the
## crafting screen as a menu, plays_in_room). The run chosen there is played back in the room:
## the attic's arrow points at each station, and clicking it plays that step's minigame on the
## crafting screen, which then hands back. Esc in the room leaves through the door.
## open_screen() still opens the crafting screen on its own (tests, debug).
##
## The workshop and Rascal's crafting progress (records, XP, level, learned transmutations,
## silver) outlive a single World, like survival's stats: they live in static vars here.
## Other features reach them with CraftingFeature.progress() and CraftingFeature.workshop().
## Crafting spends the same mana, food and water as mining, through survival.
##
## The rules live in res://features/crafting/core/ and every number in
## res://data/config/crafting/ (docs/CRAFTING_TUNING.md).

const PANEL_LAYER := 20
## The attic sits below the HUD (layer 10), so vitals and the pack window stay on top of it.
const ATTIC_LAYER := 9
## How close (tiles) Rascal must be to the workshop door to go in.
const USE_RANGE_TILES := 1.4

static var _progress: CraftProgress
static var _workshop: CraftWorkshop

var context: WorldContext
var session: CraftSession
## What stands in the world for the workshop: the door (kept as a list so everything that keeps
## clear of the workshop still finds it).
var props: Array[CraftStationProp] = []
var door: WorkshopDoorProp
var screen: CraftScreen
var layer: CanvasLayer
var attic: AtticScreen
var attic_layer: CanvasLayer

var _prompt: Label


## Rascal's crafting progress, shared by every world (and the shop). Made on first use.
static func progress() -> CraftProgress:
	if _progress == null:
		_progress = CraftProgress.new()
		for op in CraftRules.load_default().transmutation.unlocked_at_start:
			_progress.learn_transmutation(op)
	return _progress


## The workshop beside Rascal's home, shared by every world. Made on first use.
static func workshop() -> CraftWorkshop:
	if _workshop == null:
		_workshop = CraftWorkshop.build_default(CraftRules.load_default(), CraftCatalog.load_default())
	return _workshop


## A fresh character (new game, tests).
static func reset_persistent() -> void:
	_progress = null
	_workshop = null


func setup(p_context: WorldContext) -> void:
	context = p_context
	_prompt = Label.new()
	_prompt.text = "E: Go into the workshop"
	_prompt.visible = false
	context.hud.add_prompt(_prompt)
	var cell: Variant = context.terrain.metadata.get("workshop_cell")
	if cell == null and not CraftRules.load_default().stations_in_world_kinds().has(context.kind):
		return
	# After the bed and the surface signpost are placed, so the workshop can keep clear of them.
	_place_workshop.call_deferred.call_deferred()


func _exit_tree() -> void:
	if context != null and context.rascal != null and ((screen != null and screen.visible) or in_attic()):
		context.rascal.input_enabled = true
	if in_attic() and context.hud != null and is_instance_valid(context.hud):
		context.hud.set_interior_mode(false)
	if _prompt != null and is_instance_valid(_prompt):
		_prompt.queue_free()
	for p in props:
		if is_instance_valid(p):
			p.queue_free()


# --- Placement --------------------------------------------------------------------------------

func _place_workshop() -> void:
	if context == null or not is_inside_tree():
		return
	var cell: Variant = context.terrain.metadata.get("workshop_cell")
	if cell == null:
		cell = find_workshop_cell()
	if cell == null:
		push_warning("CraftingFeature: no room for the workshop near the spawn")
		return
	var parent := context.world.get_node_or_null(^"Props") as Node2D if context.world else null
	if parent == null:
		parent = context.overlay_root
	door = WorkshopDoorProp.new()
	door.name = "WorkshopDoor"
	door.position = Grid.cell_to_world(cell)
	parent.add_child(door)
	props.append(door)


## An open cell near the spawn for the workshop door, with open floor in front, clear of
## obstacles, the home bed and the surface signpost. Null when there is no room.
func find_workshop_cell() -> Variant:
	var map := context.terrain
	var count := 1
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	var blocked := {}
	for c in map.metadata.get("obstacles", []):
		blocked[c] = true
	var avoid: Array[Vector2] = []
	for path in [^"Props/HomeBed", ^"Props/SurfaceTrailSign"]:
		var n := context.world.get_node_or_null(path) as Node2D if context.world else null
		if n != null:
			avoid.append(n.global_position)
	var keep_clear := (USE_RANGE_TILES + 1.8) * Grid.TILE_SIZE
	var best: Variant = null
	var best_d := INF
	var seen := {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var d := Vector2(c - spawn).length()
		if d >= 2.0 and d < best_d and _row_fits(c, count, blocked, avoid, keep_clear):
			best = c
			best_d = d
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = c + off
			if seen.has(n) or not map.in_bounds(n) or map.is_solid(n) or Vector2(n - spawn).length() > 14.0:
				continue
			seen[n] = true
			queue.append(n)
	return best


func _row_fits(start: Vector2i, count: int, blocked: Dictionary, avoid: Array[Vector2], keep_clear: float) -> bool:
	var map := context.terrain
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	for i in count:
		var c := start + Vector2i(i, 0)
		# Open, not an obstacle, with open floor in front (below) so Rascal can reach it.
		if not map.in_bounds(c) or map.is_solid(c) or blocked.has(c) or c == spawn:
			return false
		var front := c + Vector2i.DOWN
		if not map.in_bounds(front) or map.is_solid(front) or blocked.has(front):
			return false
		for p in avoid:
			if p.distance_to(Grid.cell_to_world(c)) < keep_clear:
				return false
	return true


# --- Using it ---------------------------------------------------------------------------------

## True when Rascal stands at the workshop door.
func door_in_range() -> bool:
	if context == null or context.rascal == null or door == null or not is_instance_valid(door):
		return false
	return context.rascal.global_position.distance_to(door.global_position) <= USE_RANGE_TILES * Grid.TILE_SIZE


func is_open() -> bool:
	return screen != null and screen.visible


## Opens the crafting screen over the world, on its own (tests, debug; the game goes through the
## door and the attic's forge).
func open_screen() -> void:
	if context == null:
		return
	_ensure_screen()
	screen.plays_in_room = false
	screen.visible = true
	screen.open(session)
	context.rascal.input_enabled = false
	_prompt.visible = false
	CraftAudio.play(&"craft_open")


func _ensure_screen() -> void:
	if session == null:
		session = CraftSession.new()
		session.rules = CraftRules.load_default()
		session.catalog = CraftCatalog.load_default()
		session.inventory = context.inventory
		session.workshop = workshop()
		session.progress = progress()
		var survival := get_tree().get_first_node_in_group(&"player_stats")
		session.vitals = CraftVitals.from_stats(survival.stats) if survival != null and "stats" in survival else CraftVitals.standalone()
		session.finish_setup()
	if screen == null:
		layer = CanvasLayer.new()
		layer.layer = PANEL_LAYER
		add_child(layer)
		screen = CraftScreen.new()
		screen.belt = context.tools
		screen.close_requested.connect(close_screen)
		screen.run_ready.connect(_on_run_ready)
		screen.step_played.connect(_on_step_played)
		screen.run_put_down.connect(_on_run_put_down)
		screen.practice_ready.connect(_on_practice_ready)
		screen.practice_closed.connect(_on_practice_closed)
		layer.add_child(screen)  # native 1080p (S08); CraftSkin themes it


func close_screen() -> void:
	if screen == null or screen.is_busy():
		return
	screen.visible = false
	if in_attic():
		if screen.plays_in_room:
			# The Blacksmithing menu closed: back to the default room.
			attic.exit_forge()
		attic.view.input_locked = attic.overlay_open()
		return
	context.rascal.input_enabled = true


# --- The attic --------------------------------------------------------------------------------

func in_attic() -> bool:
	return attic != null and is_instance_valid(attic) and attic.visible


## Through the workshop door into the attic: the illustrated smithy over the world, below the
## HUD, in its default room.
func open_attic() -> void:
	if context == null:
		return
	if attic == null:
		attic_layer = CanvasLayer.new()
		attic_layer.layer = ATTIC_LAYER
		add_child(attic_layer)
		attic = AtticScreen.new()
		attic.name = "Attic"
		attic.storage_requested.connect(_on_storage_requested)
		attic.smithing_menu_requested.connect(_open_smithing_menu)
		attic.play_requested.connect(_on_play_requested)
		attic.practice_requested.connect(_on_practice_requested)
		attic.leave_requested.connect(close_attic)
		attic_layer.add_child(attic)
	attic.survival = get_tree().get_first_node_in_group(&"player_stats")
	attic.visible = true
	attic.open_room()
	context.hud.set_interior_mode(true)
	context.rascal.input_enabled = false
	_prompt.visible = false
	CraftAudio.play(&"craft_open")


## Back out through the door into the world.
func close_attic() -> void:
	if not in_attic() or is_open():
		return
	attic.visible = false
	context.hud.set_interior_mode(false)
	context.rascal.input_enabled = true


func _on_storage_requested() -> void:
	# Home storage: the pack beside the workshop rack (N04), no weight limit.
	attic.open_storage(context.inventory, workshop().rack, context.carry_load)
	attic.view.input_locked = true


## The Blacksmithing menu over the room: choose what to make.
func _open_smithing_menu() -> void:
	_ensure_screen()
	screen.plays_in_room = true
	screen.visible = true
	screen.open(session)
	attic.view.input_locked = true


## A run was chosen (or picked up) in the menu: play it in the room.
func _on_run_ready(run: CraftRun) -> void:
	if not in_attic():
		return
	screen.visible = false
	attic.begin_work(run, session)


## The arrow's station was clicked: its minigame on the crafting screen.
func _on_play_requested(run: CraftRun) -> void:
	_ensure_screen()
	screen.plays_in_room = true
	screen.visible = true
	if not screen.play_step(run):
		screen.visible = false


func _on_step_played(review: CraftStepReview) -> void:
	if not in_attic():
		return
	screen.visible = false
	attic.after_step(review)


## Practice was chosen in the menu: close it and point at the station (Stalker, 2026-12-17).
func _on_practice_ready(recipe_id: StringName, step_id: StringName) -> void:
	if not in_attic():
		return
	screen.visible = false
	attic.begin_practice(session, recipe_id, step_id)


## The practice station was clicked: its minigame on the crafting screen, as practice.
func _on_practice_requested(recipe_id: StringName, step_id: StringName) -> void:
	_ensure_screen()
	screen.plays_in_room = true
	screen.visible = true
	screen.play_practice(recipe_id, step_id)


## The practice card was closed: the menu is showing.
func _on_practice_closed() -> void:
	if in_attic():
		attic.enter_menu()
		attic.view.input_locked = true


## The step was put down part-way: the menu stays up with the note (Unfinished Projects).
func _on_run_put_down(_workpiece: CraftWorkpiece) -> void:
	if in_attic():
		attic.enter_menu()


func _process(_delta: float) -> void:
	if context == null or is_open():
		return
	if in_attic():
		# The pack window, the bed panel and storage open over the attic; the room waits until
		# they are closed.
		var pack_open: bool = context.hud != null and context.hud.inventory_window != null and context.hud.inventory_window.visible
		attic.view.input_locked = pack_open or attic.overlay_open()
		return
	var near := door_in_range()
	_prompt.visible = near
	if door != null and is_instance_valid(door):
		door.highlighted = near


func _unhandled_input(event: InputEvent) -> void:
	if context == null:
		return
	if is_open() or in_attic():
		# The world must not react to keys or clicks while the workshop is open (tool keys,
		# zoom, the bed's E...). The screen and its minigame have already had their turn.
		# In the attic the pack key and Esc still reach the HUD.
		if not is_open() and (event.is_action(&"toggle_inventory") or event.is_action(&"ui_cancel")):
			return
		if event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"interact") and door_in_range():
		open_attic()
		get_viewport().set_input_as_handled()
