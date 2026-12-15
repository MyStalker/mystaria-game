class_name CaveDressingPlan
extends RefCounted
## Deterministic set dressing for one generated cave. Pure data: it reads a TerrainMap and its
## generator metadata and decides where every decal, prop and light goes; the views only draw it.
## Same map seed -> same plan, so revisiting a seed shows the same dressing.
##
## The plan never touches terrain, collision or navigation. Everything here is decoration:
## Rascal walks through props, and none is placed on the spawn, entrance ladder or exit.
##
## Landmarks on every cave (when the layout allows):
## - a lit wall torch on the first wall in front of the spawn (the "first route" light);
## - the damp side alcove: the nearest side room gets a pool, mud and plants;
## - the worked mine corner: the path room about half way gets timber frames, rails, a cart,
##   rubble and a collapsed shaft against its wall;
## - the painted exit: the exit frame art on the door and a lit oil lantern beside it;
## - other rooms: dry stone (chips, cracks, pebbles) or, once, kobold traces (bedroll, fire pit,
##   crate); one set of Starspawn remains in a side or sealed room.

const SALT := 0x5ca7e

## Room themes.
const DRY := &"dry"
const DAMP := &"damp"
const WORKED := &"worked"
const KOBOLD := &"kobold"

const REMAINS: Array[StringName] = [
	&"remains_thornguard", &"remains_bloomkin", &"remains_centaur", &"skull_mossback",
	&"skull_nightfox", &"remains_nightfox",
]
const DRY_DECALS: Array[StringName] = [
	&"decal_chips", &"decal_pebbles", &"decal_split", &"decal_crack", &"decal_striation",
	&"decal_fractured_clay", &"decal_silt",
]
const DAMP_DECALS: Array[StringName] = [&"decal_damp_stain", &"decal_discolour", &"decal_root"]
const DAMP_PLANTS: Array[StringName] = [
	&"veg_moss", &"veg_mushrooms", &"veg_fern", &"veg_grass_small", &"veg_grass_pair",
	&"veg_grass_tuft", &"veg_bracket_fungus", &"veg_flowers",
]

var map: TerrainMap
var seed := 0
var rng := RandomNumberGenerator.new()

## Each entry: { sprite: StringName, pos: Vector2 (world), flip: bool, cell: Vector2i }.
var decals: Array[Dictionary] = []
## Each entry: { sprite, pos (ground contact, world), flip, cell }.
var props: Array[Dictionary] = []
## Each entry: { kind: &"wall_torch" | &"oil_lantern", pos (ground contact), light_pos, cell,
## mount_cell (solid cell the fixture hangs on, or (-1,-1)) }.
var lights: Array[Dictionary] = []
## room index -> theme; and the landmark rooms (index into map.metadata.rooms, -1 if none).
var room_themes := {}
var alcove_room := -1
var mine_room := -1
var torch_cell := Vector2i(-1, -1)
var pool_cell := Vector2i(-1, -1)

var _open := {}           # natural open cells (Vector2i -> true)
var _dist := {}           # walking distance from spawn over natural open cells
var _taken := {}          # cells already holding a prop
var _keep_clear := {}     # spawn, ladder and exit surroundings
var _rooms: Array = []
var _room_of := {}        # cell -> room index (nearest room within its radius)


static func build(p_map: TerrainMap) -> CaveDressingPlan:
	var plan := CaveDressingPlan.new()
	plan.map = p_map
	plan.seed = int(p_map.metadata.get("seed", 0))
	plan.rng.seed = hash(plan.seed) ^ SALT
	plan._run()
	return plan


func _run() -> void:
	for c: Vector2i in map.metadata.get("natural_open_cells", []):
		_open[c] = true
	if _open.is_empty():
		for c in map.cells():
			if not map.is_solid(c):
				_open[c] = true
	var spawn: Vector2i = map.metadata.get("spawn_cell", map.size / 2)
	_measure(spawn)
	for key in ["spawn_cell", "entrance_cell", "exit_cell"]:
		var c: Variant = map.metadata.get(key)
		if c != null:
			_clear_around(c, 2 if key != "exit_cell" else 3)
	_rooms = map.metadata.get("rooms", [])
	_assign_rooms()
	_place_torch(spawn)
	_place_exit_lantern()
	_dress_alcove()
	_dress_mine()
	_dress_other_rooms()
	_place_remains()
	_scatter_corridor_decals()


# --- Landmarks ----------------------------------------------------------------------------

func _place_torch(spawn: Vector2i) -> void:
	# The nearest wall face in front of the spawn, 2 to 7 cells away, not over the ladder.
	var best := Vector2i(-1, -1)
	var best_score := INF
	for c: Vector2i in _sorted_open():
		var d: float = _dist.get(c, INF)
		if d < 2 or d > 7 or not _is_wall_front(c):
			continue
		var entrance: Variant = map.metadata.get("entrance_cell")
		if entrance != null and absi(c.x - entrance.x) <= 1 and absi(c.y - entrance.y) <= 2:
			continue
		var score := absf(d - 3.5) + float(c.x) * 0.0001
		if score < best_score:
			best_score = score
			best = c
	if best.x < 0:
		return
	torch_cell = best
	var mount := best + Vector2i(0, -1)
	var face_bottom := Vector2(Grid.cell_to_world(mount).x, (mount.y + 1) * Grid.TILE_SIZE)
	lights.append({
		"kind": &"wall_torch", "pos": face_bottom, "light_pos": face_bottom + Vector2(0, 4),
		"flame_pos": face_bottom + Vector2(0, -19), "cell": best, "mount_cell": mount,
	})
	_taken[best] = true


func _place_exit_lantern() -> void:
	var exit: Variant = map.metadata.get("exit_cell")
	if exit == null:
		return
	for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-2, 0), Vector2i(2, 0)]:
		var c: Vector2i = exit + off
		if _open.has(c) and map.in_bounds(c):
			var base := Grid.cell_to_world(c) + Vector2(-6 * signf(off.x), 2)
			lights.append({
				"kind": &"oil_lantern", "pos": base, "light_pos": base + Vector2(0, -8),
				"flame_pos": base + Vector2(0, -8), "cell": c, "mount_cell": Vector2i(-1, -1),
			})
			_taken[c] = true
			return


func _dress_alcove() -> void:
	var best := -1
	var best_d := INF
	for i in _rooms.size():
		if _rooms[i].kind != &"side":
			continue
		var d: float = _dist.get(_rooms[i].centre, INF)
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return
	alcove_room = best
	room_themes[best] = DAMP
	var cells := _room_cells(best)
	# The pool: the most open cell nearest the room centre (a 3x2 patch of floor around it).
	var centre: Vector2i = _rooms[best].centre
	var pool_best := Vector2i(-1, -1)
	var pool_score := INF
	for c in cells:
		if _keep_clear.has(c) or not _patch_open(c, Vector2i(-1, 0), Vector2i(1, 1)):
			continue
		var s := Vector2(c).distance_to(Vector2(centre)) + (0.0 if _is_wall_front(c + Vector2i(0, -1)) else 0.6)
		if s < pool_score:
			pool_score = s
			pool_best = c
	if pool_best.x >= 0:
		pool_cell = pool_best
		decals.append({ "sprite": &"pool_water", "pos": Grid.cell_to_world(pool_best) + Vector2(0, 8), "flip": rng.randf() < 0.5, "cell": pool_best, "scale": 1.35, "alpha": 0.95 })
		for c in [pool_best, pool_best + Vector2i(-1, 0), pool_best + Vector2i(1, 0)]:
			_taken[c] = true
	# Mud, stains and plants along the walls.
	for c in cells:
		if _taken.has(c) or _keep_clear.has(c):
			continue
		if _solid_neighbours(c) > 0:
			var r := rng.randf()
			if r < 0.35:
				_add_prop(DAMP_PLANTS[rng.randi_range(0, DAMP_PLANTS.size() - 1)], c, _edge_offset(c, 9.0), false)
			elif r < 0.47:
				_add_decal(DAMP_DECALS[rng.randi_range(0, DAMP_DECALS.size() - 1)], c)
			elif r < 0.52:
				_add_decal(&"pool_mud_patch", c)
		elif rng.randf() < 0.04:
			_add_decal(&"decal_damp_stain", c)


func _dress_mine() -> void:
	# The path room closest to half way along the route.
	var path_rooms: Array[int] = []
	for i in _rooms.size():
		if _rooms[i].kind == &"path" and _dist.has(_rooms[i].centre):
			path_rooms.append(i)
	if path_rooms.is_empty():
		return
	var far := 1.0
	for d: float in _dist.values():
		far = maxf(far, d)
	var best := -1
	var best_score := INF
	for i in path_rooms:
		var s := absf(_dist[_rooms[i].centre] / far - 0.5)
		if s < best_score:
			best_score = s
			best = i
	mine_room = best
	room_themes[best] = WORKED
	var cells := _room_cells(best)
	var fronts: Array[Vector2i] = []
	for c in cells:
		if _is_wall_front(c) and not _keep_clear.has(c) and not _taken.has(c):
			fronts.append(c)
	# Big pieces stand against the far wall, spread out.
	var pieces: Array[StringName] = [&"collapsed_shaft", &"mine_frame", &"rubble_heap", &"crate_and_sack", &"mine_frame_broken"]
	for sprite in pieces:
		var spot := _pick_spread(fronts, 3)
		if spot.x < 0:
			break
		_add_prop(sprite, spot, Vector2(0, -8), rng.randf() < 0.5)
		_mark_taken_row(spot, 1)
	# Rails across the floor with a cart on them, then small tools and rubble at the edges.
	var centre: Vector2i = _rooms[best].centre
	var rail_cell := Vector2i(-1, -1)
	var rail_score := INF
	for c in cells:
		if _taken.has(c) or _keep_clear.has(c) or not _patch_open(c, Vector2i(-1, 0), Vector2i(1, 0)):
			continue
		var s := Vector2(c).distance_to(Vector2(centre))
		if s < rail_score:
			rail_score = s
			rail_cell = c
	if rail_cell.x >= 0:
		decals.append({ "sprite": &"mine_rails", "pos": Grid.cell_to_world(rail_cell), "flip": false, "cell": rail_cell, "alpha": 0.95 })
		_add_prop(&"mine_cart", rail_cell, Vector2(6, 2), rng.randf() < 0.5)
	var smalls: Array[StringName] = [&"pick_and_shovel", &"planks", &"rubble_small_a", &"rubble_small_b", &"bucket", &"rubble_planks"]
	for c in cells:
		if smalls.is_empty():
			break
		if _taken.has(c) or _keep_clear.has(c) or _solid_neighbours(c) == 0 or rng.randf() > 0.3:
			continue
		_add_prop(smalls.pop_front(), c, _edge_offset(c, 8.0), rng.randf() < 0.5)
	for c in cells:
		if not _taken.has(c) and rng.randf() < 0.07:
			_add_decal(DRY_DECALS[rng.randi_range(0, 3)], c)


func _dress_other_rooms() -> void:
	var kobold_done := false
	for i in _rooms.size():
		if room_themes.has(i) or _rooms[i].kind == &"exit":
			continue
		var theme := DRY
		if not kobold_done and _rooms[i].kind == &"side":
			theme = KOBOLD
			kobold_done = true
		room_themes[i] = theme
		var cells := _room_cells(i)
		if theme == KOBOLD:
			var spots: Array[Vector2i] = []
			for c in cells:
				if _solid_neighbours(c) > 0 and not _keep_clear.has(c) and not _taken.has(c):
					spots.append(c)
			for sprite: StringName in [&"bedroll", &"fire_pit", &"crate_and_sack", &"rope_coil"]:
				var spot := _pick_spread(spots, 2)
				if spot.x < 0:
					break
				var off := Vector2.ZERO if sprite == &"fire_pit" else _edge_offset(spot, 7.0)
				_add_prop(sprite, spot, off, rng.randf() < 0.5)
		for c in cells:
			if _taken.has(c) or _keep_clear.has(c):
				continue
			var edge := _solid_neighbours(c) > 0
			if rng.randf() < (0.08 if edge else 0.02):
				_add_decal(DRY_DECALS[rng.randi_range(0, DRY_DECALS.size() - 1)], c)
			elif edge and rng.randf() < 0.04:
				_add_prop(&"rubble_small_a" if rng.randf() < 0.5 else &"rubble_small_b", c, _edge_offset(c, 8.0), rng.randf() < 0.5)


func _place_remains() -> void:
	# Prefer a sealed pocket (found by digging), else a quiet side room.
	var candidates: Array[int] = []
	for i in _rooms.size():
		if _rooms[i].kind == &"sealed":
			candidates.append(i)
	if candidates.is_empty():
		for i in _rooms.size():
			if _rooms[i].kind == &"side" and i != alcove_room:
				candidates.append(i)
	if candidates.is_empty():
		return
	var room: int = candidates[rng.randi_range(0, candidates.size() - 1)]
	var sprite := REMAINS[rng.randi_range(0, REMAINS.size() - 1)]
	var spots: Array[Vector2i] = []
	for c in _room_cells(room):
		if not _taken.has(c) and not _keep_clear.has(c):
			spots.append(c)
	if spots.is_empty():
		return
	var spot := spots[rng.randi_range(0, spots.size() - 1)]
	_add_prop(sprite, spot, Vector2(0, 6), rng.randf() < 0.5)


func _scatter_corridor_decals() -> void:
	for c in _sorted_open():
		if _room_of.has(c) or _taken.has(c) or _keep_clear.has(c):
			continue
		if _solid_neighbours(c) > 0 and rng.randf() < 0.04:
			_add_decal(DRY_DECALS[rng.randi_range(0, DRY_DECALS.size() - 1)], c)


# --- Helpers ------------------------------------------------------------------------------

func _add_decal(sprite: StringName, cell: Vector2i) -> void:
	# Small floor details stay sparse: none within two cells of another, drawn at 55-80% size.
	for d in decals:
		var other: Vector2i = d.cell
		if absi(other.x - cell.x) <= 2 and absi(other.y - cell.y) <= 2:
			return
	var jitter := Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	decals.append({
		"sprite": sprite, "pos": Grid.cell_to_world(cell) + jitter, "flip": rng.randf() < 0.5,
		"cell": cell, "scale": rng.randf_range(0.55, 0.8), "alpha": 0.72,
	})


func _add_prop(sprite: StringName, cell: Vector2i, offset: Vector2, flip: bool) -> void:
	props.append({ "sprite": sprite, "pos": Grid.cell_to_world(cell) + offset, "flip": flip, "cell": cell })
	_taken[cell] = true


func _measure(start: Vector2i) -> void:
	if not _open.has(start):
		return
	_dist[start] = 0.0
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for n in Grid.NEIGHBORS_4:
			var nc := c + n
			if _open.has(nc) and not _dist.has(nc):
				_dist[nc] = _dist[c] + 1.0
				queue.append(nc)


func _assign_rooms() -> void:
	# A cell belongs to the room whose centre is nearest, within 5 cells, if it is reachable from
	# that centre without leaving the radius (so neighbouring passages are not swallowed).
	for i in _rooms.size():
		var centre: Vector2i = _rooms[i].centre
		if not _open.has(centre):
			continue
		var seen := { centre: true }
		var queue: Array[Vector2i] = [centre]
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			var d := Vector2(c).distance_to(Vector2(centre))
			if not _room_of.has(c) or d < Vector2(c).distance_to(Vector2(_rooms[_room_of[c]].centre)):
				_room_of[c] = i
			for n in Grid.NEIGHBORS_4:
				var nc := c + n
				if _open.has(nc) and not seen.has(nc) and Vector2(nc).distance_to(Vector2(centre)) <= 5.0:
					seen[nc] = true
					queue.append(nc)


func _room_cells(room: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in _sorted_open():
		if _room_of.get(c, -1) == room:
			out.append(c)
	return out


var _sorted_cache: Array[Vector2i] = []


func _sorted_open() -> Array[Vector2i]:
	if _sorted_cache.is_empty():
		for c: Vector2i in _open.keys():
			_sorted_cache.append(c)
		_sorted_cache.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return _sorted_cache


func _clear_around(cell: Vector2i, radius: int) -> void:
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			_keep_clear[cell + Vector2i(x, y)] = true


func _solid(c: Vector2i) -> bool:
	return not _open.has(c)


func _solid_neighbours(c: Vector2i) -> int:
	var n := 0
	for o in Grid.NEIGHBORS_4:
		if _solid(c + o):
			n += 1
	return n


## Open floor with a solid wall directly north: the spot in front of a far wall face.
func _is_wall_front(c: Vector2i) -> bool:
	return _open.has(c) and _solid(c + Vector2i(0, -1))


func _patch_open(c: Vector2i, from: Vector2i, to: Vector2i) -> bool:
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if not _open.has(c + Vector2i(x, y)):
				return false
	return true


## Pushes a small prop towards the wall it stands beside.
func _edge_offset(c: Vector2i, amount: float) -> Vector2:
	var off := Vector2.ZERO
	for o in Grid.NEIGHBORS_4:
		if _solid(c + o):
			off += Vector2(o)
	if off == Vector2.ZERO:
		return Vector2.ZERO
	off = off.normalized() * amount
	if off.y < 0:
		off.y = -minf(amount, 10.0)
	return off


func _pick_spread(spots: Array[Vector2i], min_gap: int) -> Vector2i:
	var free: Array[Vector2i] = []
	for s in spots:
		var ok := not _taken.has(s)
		if ok:
			for t: Vector2i in _taken.keys():
				if absi(t.x - s.x) < min_gap and absi(t.y - s.y) < min_gap:
					ok = false
					break
		if ok:
			free.append(s)
	if free.is_empty():
		return Vector2i(-1, -1)
	return free[rng.randi_range(0, free.size() - 1)]


func _mark_taken_row(c: Vector2i, half: int) -> void:
	for x in range(-half, half + 1):
		_taken[c + Vector2i(x, 0)] = true
