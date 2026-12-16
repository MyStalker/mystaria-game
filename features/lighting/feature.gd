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
## - CarriedLantern: the lantern Rascal carries, hung at his belt (no hand needed); its hotbar
##   button or L opens or closes its shutter. It starts lit and reaches 6.2 tiles, at least half
##   the screen at the default zoom. A second CarriedLantern (`torch`) is the torch held in his
##   off hand: only a held torch gives light (R4 lantern).
## - EnemyLantern: every enemy carries one, `enemy_lantern_ratio` (0.85) as strong as Rascal's.
## - Lamps: standing oil lanterns scattered at random (seeded per cave) until the fixed lights
##   (wall torch, exit lantern, lamps) keep `lamp_coverage` (a quarter) of the open floor lit.
##   Every standing lamp can be attacked (`lamp_hp` 10). A broken lamp sets its tile and the
##   eight round it on fire (CaveFire) and the combat feature deals the burst damage.
## - CaveFire: burning tiles give light; they burn out after 18 s out of combat or one round
##   (6 s) of combat.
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
## The torch in Rascal's off hand (a CarriedLantern on the off-hand source).
var torch: CarriedLantern
var ambient: CanvasModulate
var fire: CaveFire
## Every attackable standing lamp (the exit lantern and the scattered ones), broken or not.
var lamps: Array[CaveLight] = []
## How many lamps this feature scattered (the exit lantern is not counted).
var lamps_placed := 0
## Share of open floor the fixed lights kept lit when the cave was made (0..1).
var fixed_coverage := 0.0
var _lantern_item: LightItemDef

signal lamp_broken(lamp: CaveLight, cells: Array)

const LANTERN_ITEM_PATH := "res://data/items/oil_lantern.tres"
const LAMP_SALT := 0x1a4b5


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
		lantern.setup(context.rascal, context.tools, context.inventory, CarriedLantern.SOURCE_LANTERN)
		torch = CarriedLantern.new()
		context.rascal.add_child(torch)
		torch.setup(context.rascal, context.tools, context.inventory, CarriedLantern.SOURCE_OFF_HAND)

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

	_lantern_item = load(LANTERN_ITEM_PATH)
	fire = CaveFire.new()
	var env_node := get_tree().get_first_node_in_group(&"environment")
	fire.setup(config, context.terrain, env_node.env if env_node != null and "env" in env_node else null)
	context.world.add_child(fire)
	_place_lamps()
	update_now()


func _exit_tree() -> void:
	for n in [occluders, shadows, lantern, torch, fire]:
		if n != null and is_instance_valid(n):
			n.queue_free()


## Re-traces every light now (tests, and after a teleport).
func update_now() -> bool:
	if field == null:
		return false
	return field.update(get_tree().get_nodes_in_group(&"light_source"))


func _physics_process(delta: float) -> void:
	_give_enemies_lanterns()
	# Out of combat fire burns down in real time; in combat the combat feature ages it per turn.
	if fire != null and not _in_combat():
		fire.age_seconds(delta)
	# Runs before visibility (feature order), so sight sees this frame's light.
	update_now()


func _in_combat() -> bool:
	var combat := get_tree().get_first_node_in_group(&"combat")
	return combat != null and combat.get(&"in_combat") == true


## Every enemy gets its lantern the first frame it exists (spawned at load, mid-run or as a captive).
func _give_enemies_lanterns() -> void:
	if _lantern_item == null:
		return
	for a in get_tree().get_nodes_in_group(&"combat_enemies"):
		if a is EnemyActor and not a.has_meta(&"lantern"):
			var l := EnemyLantern.new()
			context.world.add_child(l)
			l.setup(a, _lantern_item, config.enemy_lantern_ratio)
			a.set_meta(&"lantern", l)


# --- Lamps ----------------------------------------------------------------------------------

## Scatters standing lamps until the fixed lights keep `lamp_coverage` of the open floor lit.
## Seeded by the cave seed, so a cave always gets the same lamps.
func _place_lamps() -> void:
	var map := context.terrain
	var props := context.world.get_node_or_null("Props") as Node2D
	var cave_art := get_tree().get_first_node_in_group(&"cave_art")
	# Lamps already standing (the exit lantern) are attackable too.
	for n in get_tree().get_nodes_in_group(&"cave_light"):
		if n is CaveLight and n.is_standing_lamp():
			_adopt_lamp(n)
	var open := {}
	for c in map.cells():
		if not map.is_solid(c):
			open[c] = true
	if open.is_empty():
		return
	var lit := {}
	for n in get_tree().get_nodes_in_group(&"light_source"):
		if n is CaveLight and n.light_is_on():
			for c in lit_cells(n.light_origin(), n.light_radius_tiles()):
				lit[c] = true
	var target := int(ceil(open.size() * config.lamp_coverage))
	if props == null or not CaveArtLibrary.shared().has(&"oil_lantern"):
		fixed_coverage = float(lit.size()) / open.size()
		return
	# Cells to keep free: spawn, ladder, exit and their surroundings; props already placed.
	var blocked := {}
	var md := map.metadata
	for key in ["spawn_cell", "entrance_cell", "exit_cell"]:
		if md.has(key):
			var k: Vector2i = md[key]
			for dy in range(-config.lamp_clear_tiles, config.lamp_clear_tiles + 1):
				for dx in range(-config.lamp_clear_tiles, config.lamp_clear_tiles + 1):
					blocked[k + Vector2i(dx, dy)] = true
	if cave_art != null and cave_art.plan != null:
		for c in cave_art.plan._taken:
			blocked[c] = true
		for c in cave_art.plan._keep_clear:
			blocked[c] = true
	for n in get_tree().get_nodes_in_group(&"cave_light"):
		blocked[n.cell] = true
	var candidates: Array[Vector2i] = []
	for c: Vector2i in open:
		if not blocked.has(c):
			candidates.append(c)
	candidates.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(md.get("seed", 0))) ^ LAMP_SALT
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = t
	var radius: float = CaveLight.RADIUS_TILES[&"oil_lantern"]
	# First pass spreads lamps out (most of each lamp's light must fall on dark floor); a second
	# pass fills any gap left on a cramped map.
	for min_share in [config.lamp_min_fresh_share, 0.15]:
		for c in candidates:
			if lit.size() >= target or lamps_placed >= config.lamp_max:
				break
			if blocked.has(c):
				continue
			var origin := Grid.cell_to_world(c) + Vector2(0, -6)
			var cells := lit_cells(origin, radius)
			var fresh := 0
			for lc in cells:
				if not lit.has(lc):
					fresh += 1
			if cells.is_empty() or float(fresh) / cells.size() < min_share:
				continue
			for lc in cells:
				lit[lc] = true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					blocked[c + Vector2i(dx, dy)] = true
			_spawn_lamp(c, props)
	fixed_coverage = float(lit.size()) / open.size()


func _spawn_lamp(c: Vector2i, props: Node2D) -> CaveLight:
	var base := Grid.cell_to_world(c) + Vector2(0, 2)
	var l := CaveLight.new()
	l.setup({ "kind": &"oil_lantern", "pos": base, "light_pos": base + Vector2(0, -8),
		"flame_pos": base + Vector2(0, -8), "cell": c, "mount_cell": Vector2i(-1, -1) },
		context.terrain, CaveArtLibrary.shared())
	l.name = "CaveLamp_%d_%d" % [c.x, c.y]
	props.add_child(l)
	lamps_placed += 1
	_adopt_lamp(l)
	return l


func _adopt_lamp(l: CaveLight) -> void:
	if lamps.has(l):
		return
	l.make_breakable(config.lamp_hp)
	l.broken.connect(_on_lamp_broken)
	lamps.append(l)


## Open cells a light at `origin` (world) with `radius` tiles reaches with its light falling on
## the cell's centre, ignoring other lights. Stricter than "lit" for sight (which counts a cell
## whose near edge is in reach), so the quarter-of-the-map promise holds by either measure.
func lit_cells(origin: Vector2, radius: float) -> Array[Vector2i]:
	var map := context.terrain
	var sight := VisibilityMap.new(map, radius + 0.75)
	sight.update(origin)
	var o := origin / float(Grid.TILE_SIZE)
	var out: Array[Vector2i] = []
	for c in sight.visible_cells():
		if map.in_bounds(c) and not map.is_solid(c) and LightField.falloff(o.distance_to(Vector2(c) + Vector2(0.5, 0.5)), radius) > 0.0:
			out.append(c)
	return out


## Share of open floor lit right now by the fixed lights (torches, lamps, fire), not by
## anyone's carried lantern.
func fixed_coverage_now() -> float:
	var map := context.terrain
	var open := 0
	var lit := {}
	for c in map.cells():
		if not map.is_solid(c):
			open += 1
	for n in get_tree().get_nodes_in_group(&"light_source"):
		if (n is CaveLight or n is CaveFire.FireTile) and n.light_is_on():
			for c in lit_cells(n.light_origin(), n.light_radius_tiles()):
				lit[c] = true
	return 0.0 if open == 0 else float(lit.size()) / open


## The unbroken lamp standing on `cell`, or null.
func lamp_at(cell: Vector2i) -> CaveLight:
	for l in lamps:
		if is_instance_valid(l) and not l.is_broken and l.cell == cell:
			return l
	return null


## Unbroken lamps, for targeting.
func standing_lamps() -> Array[CaveLight]:
	var out: Array[CaveLight] = []
	for l in lamps:
		if is_instance_valid(l) and not l.is_broken:
			out.append(l)
	return out


## The 3x3 block a broken lamp sets alight.
static func burst_cells(centre: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			out.append(centre + Vector2i(dx, dy))
	return out


func _on_lamp_broken(lamp: CaveLight) -> void:
	var area := burst_cells(lamp.cell)
	if fire != null:
		fire.ignite(area)
	Audio.play(&"impact_soft", lamp.global_position)
	update_now()
	lamp_broken.emit(lamp, area)
	var combat := get_tree().get_first_node_in_group(&"combat")
	if combat != null and combat.has_method(&"lamp_burst"):
		combat.lamp_burst(lamp, area)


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


## Opens or closes the carried lantern's shutter (no hand needed). Returns whether it is now lit.
func toggle_lantern() -> bool:
	if context.tools == null or context.tools.carried_lantern(context.inventory) == null:
		return false
	# In combat: on Rascal's turn, once per turn (Stalker, December 16), like its hotbar button.
	var combat := get_tree().get_first_node_in_group(&"combat") if is_inside_tree() else null
	if combat != null and combat.has_method(&"lantern_toggle_blocked") and combat.lantern_toggle_blocked() != "":
		return context.tools.lit_lantern(context.inventory) != null
	var lit := context.tools.toggle_lantern(context.inventory)
	if combat != null and combat.has_method(&"note_lantern_toggled"):
		combat.note_lantern_toggled()
	update_now()
	return lit


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_lantern") and not event.is_echo():
		toggle_lantern()
		get_viewport().set_input_as_handled()
