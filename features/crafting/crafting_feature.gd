class_name CraftingFeature
extends Node
## Crafting in the running world (BLACKSMITHING_DESIGN.md section 15): the workshop's four
## stations stand beside Rascal's home. Pressing E at any of them climbs into Rascal's attic
## (AtticScreen, the illustrated smithy); the furnace, casting table, anvil and quench barrel
## there open the crafting screen, and closing it returns to the attic. The trapdoor (or Esc)
## leaves. open_screen() still opens the crafting screen directly (tests, debug).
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
## How close (tiles) Rascal must be to a station to use the workshop.
const USE_RANGE_TILES := 1.4

static var _progress: CraftProgress
static var _workshop: CraftWorkshop

var context: WorldContext
var session: CraftSession
var props: Array[CraftStationProp] = []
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
	_prompt.text = "E: Use the workshop"
	_prompt.visible = false
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 4)
	context.hud.add_panel(_prompt)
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
	var kinds := workshop().stations.keys()
	kinds.sort_custom(func(a: StringName, b: StringName) -> bool: return _order(a) < _order(b))
	var parent := context.world.get_node_or_null(^"Props") as Node2D if context.world else null
	if parent == null:
		parent = context.overlay_root
	for i in kinds.size():
		var prop := CraftStationProp.new()
		prop.name = "Station_%s" % kinds[i]
		prop.kind = kinds[i]
		prop.position = Grid.cell_to_world(cell + Vector2i(i, 0))
		parent.add_child(prop)
		props.append(prop)
	_refresh_props()


static func _order(kind: StringName) -> int:
	var order := [&"furnace", &"casting_bench", &"forge", &"workbench"]
	return order.find(kind) if order.has(kind) else 99


## The left end of a row of open cells near the spawn, one per station, clear of obstacles, the
## home bed and the surface signpost. Null when there is no room.
func find_workshop_cell() -> Variant:
	var map := context.terrain
	var count := workshop().stations.size()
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

func station_in_range() -> bool:
	if context == null or context.rascal == null:
		return false
	for p in props:
		if context.rascal.global_position.distance_to(p.global_position) <= USE_RANGE_TILES * Grid.TILE_SIZE:
			return true
	return false


func is_open() -> bool:
	return screen != null and screen.visible


## Opens the crafting screen over the world.
func open_screen() -> void:
	if context == null:
		return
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
		layer.add_child(LegacyUiRoot.wrap(screen))  # UI pilot: keeps the 1280x720 layout at the 1080p base
	screen.visible = true
	screen.open(session)
	context.rascal.input_enabled = false
	_prompt.visible = false
	CraftAudio.play(&"craft_open")


func close_screen() -> void:
	if screen == null or screen.is_busy():
		return
	screen.visible = false
	_refresh_props()
	if in_attic():
		# Back to the attic it was opened from.
		attic.view.input_locked = false
		return
	context.rascal.input_enabled = true


# --- The attic --------------------------------------------------------------------------------

func in_attic() -> bool:
	return attic != null and is_instance_valid(attic) and attic.visible


## Climbs into the attic: the illustrated smithy over the world, below the HUD.
func open_attic() -> void:
	if context == null:
		return
	if attic == null:
		attic_layer = CanvasLayer.new()
		attic_layer.layer = ATTIC_LAYER
		add_child(attic_layer)
		attic = AtticScreen.new()
		attic.name = "Attic"
		attic.destination_chosen.connect(_on_attic_destination)
		attic.leave_requested.connect(close_attic)
		attic_layer.add_child(attic)
	attic.visible = true
	attic.view.input_locked = false
	context.hud.set_interior_mode(true)
	context.rascal.input_enabled = false
	_prompt.visible = false
	CraftAudio.play(&"craft_open")


## Back down to the world.
func close_attic() -> void:
	if not in_attic() or is_open():
		return
	attic.visible = false
	context.hud.set_interior_mode(false)
	context.rascal.input_enabled = true
	_refresh_props()


func _on_attic_destination(id: StringName) -> void:
	match id:
		&"smelting", &"casting", &"forging", &"quenching":
			attic.view.input_locked = true
			open_screen()
		&"bed":
			var survival := get_tree().get_first_node_in_group(&"player_stats")
			if survival != null and survival.has_method(&"rest_at_home"):
				survival.rest_at_home()
				context.hud.show_hint(survival.rest_message, 4.0)
		&"storage":
			if context.hud != null and context.hud.inventory_window != null:
				context.hud.inventory_window.visible = true
		&"exit":
			close_attic()


func _refresh_props() -> void:
	for p in props:
		var st := workshop().station(p.kind)
		var tier := CraftRules.load_default().stations.find(st.tier_id) if st != null else null
		p.high_tier = tier != null and tier.like_grade >= CraftGrade.S


func _process(_delta: float) -> void:
	if context == null or is_open():
		return
	if in_attic():
		# The pack window opens over the attic; the room waits until it is closed.
		var pack_open: bool = context.hud != null and context.hud.inventory_window != null and context.hud.inventory_window.visible
		attic.view.input_locked = pack_open
		return
	var near := station_in_range()
	_prompt.visible = near
	for p in props:
		p.highlighted = near


func _unhandled_input(event: InputEvent) -> void:
	if context == null:
		return
	if is_open() or in_attic():
		# The world must not react to keys or clicks while the workshop is open (tool keys,
		# zoom, the bed's E...). The screen and its minigame have already had their turn.
		# In the attic the pack key and Esc still reach the HUD (the chest opens the pack).
		if not is_open() and (event.is_action(&"toggle_inventory") or event.is_action(&"ui_cancel")):
			return
		if event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"interact") and station_in_range():
		open_attic()
		get_viewport().set_input_as_handled()
