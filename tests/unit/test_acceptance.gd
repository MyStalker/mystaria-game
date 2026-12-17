extends TestCase
## Assignment 001 section 16: one test per acceptance criterion, played in the real game.
##
## Each test boots scenes/main.tscn and drives it the way a player does: movement, sprint,
## mouse buttons, tool keys and E arrive as real input events, the mouse is aimed by moving it,
## and outcomes are read from the running game (positions, stats, terrain, events, sounds).
## Rascal is only teleported to set a scene up (to a rock face, a vein, the exit door); the
## behaviour under test is always played. Tests avoid naming specific ores, so they survive ore
## changes. Criterion 21 (standalone launch) is checked on the exported build, not here.
##
## Where Stalker's approved changes replaced the assignment's wording, the test follows the
## approved rule and says so in its name.

const MAIN := preload("res://scenes/main.tscn")
const SEED := 12345
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

## Sound cues heard while playing, across this whole file (test 19 checks the full list).
static var heard: Dictionary = {}
## Cues whose player had no stream or wasn't playing when announced.
static var silent: Dictionary = {}

var main: Node
var _held: Dictionary = {}


# --- Setup ------------------------------------------------------------------------------------

func _boot() -> void:
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	HubActions.stockpile.clear()
	Audio.cue_played.connect(_on_cue)
	main = MAIN.instantiate()
	add_child(main)
	await physics_frames(3)


func _on_cue(id: StringName, player: Node) -> void:
	heard[id] = int(heard.get(id, 0)) + 1
	if player == null or player.get("stream") == null or not player.get("playing"):
		silent[id] = true


func _cleanup() -> void:
	_release_all()
	await physics_frames(2)
	if Audio.cue_played.is_connected(_on_cue):
		Audio.cue_played.disconnect(_on_cue)
	for f in DebugFlags.FLAGS:
		DebugFlags.set_flag(f, false)
	if is_instance_valid(main):
		main.queue_free()
	for p in Audio.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D:
			p.stop()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _world() -> World:
	return main.world


func _ctx() -> WorldContext:
	return _world().context


func _inv() -> Inventory:
	return _world().context.inventory


func _hud() -> Hud:
	return _world().hud


func _rascal() -> Rascal:
	return _world().rascal


func _map() -> TerrainMap:
	return _ctx().terrain


func _stats() -> PlayerStats:
	return (_world().features.get_node(^"Survival") as SurvivalFeature).stats


func _feature(feature_name: String) -> Node:
	var n: Node = _world().features.get_node_or_null(NodePath(feature_name))
	return n if n != null and not n.is_queued_for_deletion() else null


func _cell() -> Vector2i:
	return Grid.world_to_cell(_rascal().global_position)


func _speed() -> float:
	return _rascal().velocity.length() / Grid.TILE_SIZE


# --- Player input -----------------------------------------------------------------------------

func _hold(action: StringName, pressed: bool = true) -> void:
	if _held.get(action, false) == pressed:
		return
	_held[action] = pressed
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _release_all() -> void:
	for action: StringName in _held.keys():
		_hold(action, false)


## Presses and releases a real key (hotbar keys are key presses, not input actions).
func _tap_key(key: int) -> void:
	Input.parse_input_event(Keybinds.event_for(key))
	await get_tree().process_frame
	await get_tree().process_frame
	var up := Keybinds.event_for(key)
	up.pressed = false
	Input.parse_input_event(up)
	await physics_frames(2)


func _tap(action: StringName) -> void:
	_hold(action, true)
	# Real frames too: after a slow frame (a cave being generated) Godot runs several physics
	# steps at once, before the next frame delivers the key press.
	await get_tree().process_frame
	await get_tree().process_frame
	await physics_frames(3)
	_hold(action, false)
	await physics_frames(2)


## Moves the mouse so it points at a world position (through the camera, like a real mouse).
func _aim(world_pos: Vector2) -> void:
	var on_screen := get_viewport().get_canvas_transform() * world_pos
	var e := InputEventMouseMotion.new()
	e.position = get_tree().root.get_final_transform() * on_screen
	e.global_position = e.position
	Input.parse_input_event(e)


func _steer(delta: Vector2) -> void:
	_hold(&"move_right", delta.x > 2.0)
	_hold(&"move_left", delta.x < -2.0)
	_hold(&"move_down", delta.y > 2.0)
	_hold(&"move_up", delta.y < -2.0)


func _stop() -> void:
	for a in MOVES:
		_hold(a, false)
	await physics_frames(10)


## Walks (WASD) to the centre of `cell`. True if Rascal got there.
func _walk_to(cell: Vector2i, max_frames: int = 420) -> bool:
	var target := Grid.cell_to_world(cell)
	for i in max_frames:
		var d := target - _rascal().global_position
		if d.length() <= 3.0:
			break
		_steer(d)
		await get_tree().physics_frame
	await _stop()
	return _rascal().global_position.distance_to(target) <= 10.0


## Holds the left mouse button aimed at `cell` until it breaks (or time runs out). Returns the
## damage stage reported by each strike that landed on it.
func _dig(cell: Vector2i, max_seconds: float = 14.0) -> Array:
	var stages: Array = []
	var cb := func(c: Vector2i, _cat: StringName, stage: int) -> void:
		if c == cell:
			stages.append(stage)
	Events.tile_struck.connect(cb)
	_aim(Grid.cell_to_world(cell))
	await physics_frames(2)
	_hold(&"primary_action", true)
	for i in int(max_seconds * 60.0):
		_aim(Grid.cell_to_world(cell))
		await get_tree().physics_frame
		if not _map().is_solid(cell):
			break
	_hold(&"primary_action", false)
	Events.tile_struck.disconnect(cb)
	await physics_frames(2)
	return stages


## Puts Rascal on a cell without playing the walk there (scene setup only).
func _place(cell: Vector2i) -> void:
	_rascal().global_position = Grid.cell_to_world(cell)
	_rascal().velocity = Vector2.ZERO
	_world().camera.snap_to_target()
	await physics_frames(3)


func _wait_until(condition: Callable, max_seconds: float) -> bool:
	for i in int(max_seconds * 60.0):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


# --- Scene helpers ----------------------------------------------------------------------------

## [open natural cell, direction]: `length` diggable tiles in a row beyond it, walled on both
## sides and with no ore, so a tunnel dug there is only held up from its mouth.
func _find_tunnel(length: int = 7, skip: int = 0) -> Array:
	var map := _map()
	var from: Vector2i = map.metadata["spawn_cell"]
	var found := 0
	for r in range(0, 14):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var start := from + Vector2i(dx, dy)
				if map.is_solid(start):
					continue
				for d: Vector2i in Grid.NEIGHBORS_4:
					if _tunnel_ok(start, d, length):
						if found == skip:
							return [start, d]
						found += 1
	return []


func _tunnel_ok(start: Vector2i, d: Vector2i, length: int) -> bool:
	var map := _map()
	var side := Vector2i(d.y, d.x)
	for k in range(1, length + 2):
		var c := start + d * k
		var def := map.get_terrain(c)
		if not def.solid or not def.excavatable or def.mineral:
			return false
		if k <= length and (not map.is_solid(c + side) or not map.is_solid(c - side)):
			return false
	return true


## Digs `count` tiles of the tunnel for real: dig the tile ahead, step into it, repeat.
## Rascal ends standing in the last tile dug.
func _dig_tunnel(tunnel: Array, count: int, first: int = 1) -> void:
	var start: Vector2i = tunnel[0]
	var d: Vector2i = tunnel[1]
	for k in range(first, first + count):
		await _dig(start + d * k)
		await _walk_to(start + d * k)


## Open cells reachable from `from` on foot (4-way), up to `limit` cells.
func _reachable(from: Vector2i, limit: int = 6000) -> Dictionary:
	var map := _map()
	var seen := { from: true }
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size() and seen.size() < limit:
		var c := queue[head]
		head += 1
		for n: Vector2i in Grid.NEIGHBORS_4:
			var next := c + n
			if not seen.has(next) and map.in_bounds(next) and not map.is_solid(next):
				seen[next] = true
				queue.append(next)
	return seen


func _saturation(c: Color) -> float:
	return c.s


# --- 1 ----------------------------------------------------------------------------------------

func test_01_rascal_moves_smoothly_without_snapping_to_tiles() -> void:
	await _boot()
	var r := _rascal()
	await _place(Vector2i(4, 5))
	var walk: float = r.config.walk_speed_tiles
	_hold(&"move_right")
	_hold(&"move_down")
	var steps: Array[float] = []
	var off_centre := 0
	var last := r.global_position
	for i in 37:
		await get_tree().physics_frame
		steps.append(r.global_position.distance_to(last))
		last = r.global_position
		var in_tile := Vector2(fposmod(last.x, Grid.TILE_SIZE), fposmod(last.y, Grid.TILE_SIZE))
		if in_tile.distance_to(Vector2(16, 16)) > 1.0:
			off_centre += 1
	var biggest: float = steps.max()
	check(biggest < Grid.TILE_SIZE * 0.25, "no frame jumps more than a quarter tile (largest step %.2f px)" % biggest)
	check(steps.filter(func(s: float) -> bool: return s > 0.01).size() >= 34, "he moves on nearly every frame, not in hops")
	check(off_centre >= 32, "he passes through positions between tile centres (%d of 37 frames)" % off_centre)
	check_near(_speed(), walk, 0.1, "diagonal speed equals walking speed (normalized)")
	check(absf(r.velocity.x) > 1.0 and absf(r.velocity.y) > 1.0, "he really moves diagonally")
	await _stop()
	var rest := r.global_position
	await physics_frames(30)
	check(r.global_position.distance_to(rest) < 0.01, "after stopping he stays put, with no snap to a tile")
	var in_tile := Vector2(fposmod(rest.x, Grid.TILE_SIZE), fposmod(rest.y, Grid.TILE_SIZE))
	check(in_tile.distance_to(Vector2(16, 16)) > 1.0, "he rests off-centre in the tile (%.1f, %.1f)" % [in_tile.x, in_tile.y])
	# Solid walls stop him.
	_hold(&"move_up")
	await physics_frames(200)
	await _stop()
	check(not _map().is_solid(_cell()), "walking into a wall leaves him on open ground")
	check_eq(_cell().y, 1, "he stops against the hub's top wall")
	await _cleanup()


# --- 2 ----------------------------------------------------------------------------------------

func test_02_walking_and_sprinting_behave_distinctly() -> void:
	await _boot()
	var r := _rascal()
	await _place(Vector2i(2, 5))
	heard.erase(&"footstep_walk")
	heard.erase(&"footstep_sprint")
	_hold(&"move_right")
	await physics_frames(50)
	var walk_speed := _speed()
	check_near(walk_speed, r.config.walk_speed_tiles, 0.1, "walking speed")
	check_eq(r.move_state, Rascal.MoveState.WALK, "state is WALK")
	check(heard.has(&"footstep_walk") and not heard.has(&"footstep_sprint"), "walking footsteps only")
	_hold(&"sprint")
	await physics_frames(40)
	check_near(_speed(), r.config.walk_speed_tiles * r.config.sprint_multiplier, 0.2, "sprinting speed")
	check(_speed() > walk_speed * 1.5, "sprinting is clearly faster (%.1f against %.1f tiles/s)" % [_speed(), walk_speed])
	check_eq(r.move_state, Rascal.MoveState.SPRINT, "state is SPRINT")
	check(heard.has(&"footstep_sprint"), "sprinting footsteps play")
	_hold(&"sprint", false)
	await physics_frames(20)
	check_near(_speed(), walk_speed, 0.15, "releasing Shift returns to walking")
	check_eq(r.move_state, Rascal.MoveState.WALK, "state is WALK again")
	await _cleanup()


# --- 3 ----------------------------------------------------------------------------------------

## Assignment wording: "Sprint resource consumption depends on danger proximity."
## Replaced by Stalker (2026-12-10): sprinting always drains the reserve; there is no danger zone.
func test_03_sprint_always_drains_the_reserve_then_mana_approved_change() -> void:
	await _boot()
	var st := _stats()
	var r := _rascal()
	await _place(Vector2i(2, 5))
	var reserve := st.sprint_reserve
	var mana := st.mana
	check_near(reserve, st.max_mana() * 0.4, 0.01, "the reserve is 40% of maximum mana (doubled from 20%, Stalker Dec 17)")
	# Walking costs nothing.
	_hold(&"move_right")
	await physics_frames(40)
	check_near(st.sprint_reserve, reserve, 0.001, "walking does not use the reserve")
	# Sprinting drains it, per tile covered, with no danger anywhere.
	var from := r.global_position
	_hold(&"sprint")
	await physics_frames(45)
	var tiles := r.global_position.distance_to(from) / Grid.TILE_SIZE
	check(st.sprint_reserve < reserve - 1.0, "sprinting drains the reserve (%.1f to %.1f)" % [reserve, st.sprint_reserve])
	check_near(reserve - st.sprint_reserve, tiles * st.config.sprint_cost_per_tile, 0.6, "the cost follows the distance sprinted")
	check_near(st.mana, mana, 0.001, "mana is untouched while the reserve lasts")
	check_near(st.food, st.config.max_food, 0.001, "sprinting costs no food")
	await _stop()
	_hold(&"sprint", false)
	# Reserve empty: sprinting continues on ordinary mana.
	await _place(Vector2i(2, 7))
	st.debug_set(&"sprint", 0.0)
	_hold(&"sprint")
	_hold(&"move_right")
	await physics_frames(40)
	check_eq(r.move_state, Rascal.MoveState.SPRINT, "still sprinting with an empty reserve")
	check(st.mana < mana - 0.5, "ordinary mana pays for it (%.1f to %.1f)" % [mana, st.mana])
	# Nothing left: he drops to a walk.
	st.debug_set(&"mana", 0.0)
	st.debug_set(&"sprint", 0.0)
	await physics_frames(30)
	check_eq(r.move_state, Rascal.MoveState.WALK, "with no reserve and no mana he can only walk")
	await _cleanup()


# --- 4 ----------------------------------------------------------------------------------------

func test_04_sprint_reserve_regenerates_through_ordinary_walking() -> void:
	await _boot()
	var st := _stats()
	await _place(Vector2i(2, 5))
	# The reserve is 40% of maximum mana (the hero's 19 MP: 7.6), so measure a third of a second.
	st.debug_set(&"sprint", 0.0)
	var food := st.food
	var water := st.water
	var mana := st.mana
	_hold(&"move_right")
	await physics_frames(20)
	check_eq(_rascal().move_state, Rascal.MoveState.WALK, "walking")
	check(st.sprint_reserve > 0.5, "the reserve refills while walking (0 to %.2f in a third of a second)" % st.sprint_reserve)
	check_near(st.sprint_reserve * 3.0, st.config.sprint_regen_per_second, 1.0, "at the configured rate")
	check(st.food == food and st.water == water and st.mana == mana, "walking costs no food, water or mana")
	# Sprinting stops the refill.
	_hold(&"sprint")
	await physics_frames(10)
	var mid := st.sprint_reserve
	await physics_frames(20)
	check(st.sprint_reserve < mid, "no refill while sprinting")
	await _stop()
	_hold(&"sprint", false)
	# Approved change (Stalker, 2026-12-10): it also refills standing still.
	st.debug_set(&"sprint", 0.0)
	await physics_frames(20)
	check(st.sprint_reserve > 0.5, "it also refills standing still, by Stalker's approved change (%.2f)" % st.sprint_reserve)
	await _wait_until(func() -> bool: return st.sprint_reserve >= st.max_sprint_reserve() - 0.01, 8.0)
	check_near(st.sprint_reserve, st.max_sprint_reserve(), 0.01, "and stops at its maximum")
	await _cleanup()


# --- 5 ----------------------------------------------------------------------------------------

func test_05_mining_consumes_work_resources_and_can_exhaust_mana() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var st := _stats()
	var tunnel := _find_tunnel()
	check(not tunnel.is_empty(), "a rock face to dig near the entrance")
	if tunnel.is_empty():
		await _cleanup()
		return
	var start: Vector2i = tunnel[0]
	var d: Vector2i = tunnel[1]
	await _place(start)
	var food := st.food
	var water := st.water
	var mana := st.mana
	var strikes := (await _dig(start + d)).size()
	check(strikes >= 2, "the tile took several strikes (%d)" % strikes)
	check_near(food - st.food, strikes * st.config.food_per_work_unit, 0.001, "each strike costs food")
	check_near(water - st.water, strikes * st.config.water_per_work_unit, 0.001, "each strike costs water")
	check_near((water - st.water) / (food - st.food), 2.0, 0.001, "food and water are used one to two")
	check_near(st.mana, mana, 0.001, "mana is untouched while there is food and water")
	# No food or water: mana pays.
	st.debug_set(&"food", 0.0)
	st.debug_set(&"water", 0.0)
	await _walk_to(start + d)
	strikes = (await _dig(start + d * 2)).size()
	var per_strike: float = st.config.food_per_work_unit * st.config.mana_per_missing_food \
			+ st.config.water_per_work_unit * st.config.mana_per_missing_water
	check_near(mana - st.mana, strikes * per_strike, 0.001, "with no food or water each strike costs mana (%.2f)" % per_strike)
	# Run mana out: mining stops, walking doesn't.
	st.debug_set(&"mana", per_strike * 1.5)
	await _walk_to(start + d * 2)
	var exhausted := [false]
	var on_out := func() -> void: exhausted[0] = true
	Events.work_energy_exhausted.connect(on_out)
	var target := start + d * 3
	var landed := (await _dig(target, 2.5)).size()
	Events.work_energy_exhausted.disconnect(on_out)
	check_eq(landed, 1, "one last strike, then no more")
	check(st.mana < per_strike, "mana is exhausted (%.2f left)" % st.mana)
	check(_map().is_solid(target), "the tile still stands")
	check(exhausted[0], "exhaustion announced")
	check(_hud().hint_text().contains("tired"), "the HUD says he is too tired (%s)" % _hud().hint_text())
	check(await _walk_to(start), "he can still walk back")
	await _cleanup()


# --- 6 ----------------------------------------------------------------------------------------

func test_06_walls_correctly_obstruct_vision() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var vis := _feature("Visibility")
	var tunnel := _find_tunnel()
	if tunnel.is_empty() or vis == null:
		check(false, "cave with visibility and a rock face")
		await _cleanup()
		return
	var start: Vector2i = tunnel[0]
	var d: Vector2i = tunnel[1]
	await _place(start)
	check(vis.is_cell_visible(start + d), "the wall face in front of him is seen")
	check(not vis.is_cell_visible(start + d * 2), "the rock behind the wall face is not")
	check(not vis.is_cell_explored(start + d * 3), "nor has he ever seen deeper rock")
	# Every open tile he sees has a clear straight line from his eyes to some part of it (its
	# centre or a point just inside one of its edges): nothing is seen through a wall.
	var samples: Array[Vector2] = [Vector2.ZERO]
	for f in [-15.0, -8.0, 0.0, 8.0, 15.0]:
		samples.append_array([Vector2(f, -15.5), Vector2(f, 15.5), Vector2(-15.5, f), Vector2(15.5, f)])
	var eye := _rascal().global_position
	var blocked_but_seen := 0
	var seen_open := 0
	var hidden_in_range := 0
	for c: Vector2i in vis.vis.visible_cells():
		if _map().is_solid(c):
			continue
		seen_open += 1
		var clear := false
		for sample in samples:
			var to: Vector2 = Grid.cell_to_world(c) + sample
			var steps := maxi(2, ceili(eye.distance_to(to) / 1.0))
			var ray_clear := true
			for i in range(1, steps):
				var at := Grid.world_to_cell(eye.lerp(to, float(i) / steps))
				if at != c and _map().is_solid(at):
					ray_clear = false
					break
			if ray_clear:
				clear = true
				break
		if not clear:
			blocked_but_seen += 1
	for dy in range(-10, 11):
		for dx in range(-10, 11):
			if not vis.is_cell_visible(_cell() + Vector2i(dx, dy)):
				hidden_in_range += 1
	check(seen_open > 20, "he sees the room he stands in (%d open tiles)" % seen_open)
	check_eq(blocked_but_seen, 0, "no open tile is seen through a wall (%d of %d)" % [blocked_but_seen, seen_open])
	check(hidden_in_range > 100, "rock within ten tiles hides what is behind it (%d tiles hidden)" % hidden_in_range)
	# Digging opens the view at once.
	await _dig(start + d)
	check(vis.is_cell_visible(start + d * 2), "breaking the wall face shows the rock behind it straight away")
	check(not vis.is_cell_visible(start + d * 3), "but not the rock behind that")
	await _cleanup()


# --- 7 ----------------------------------------------------------------------------------------

func test_07_previously_explored_terrain_becomes_monochrome() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var vis := _feature("Visibility")
	var map := _map()
	var spawn: Vector2i = map.metadata["spawn_cell"]
	var first_view: Array[Vector2i] = vis.vis.visible_cells()
	check(first_view.size() > 30, "he sees the entrance room")
	# Walk away down the main path until the entrance is out of sight.
	var far := spawn
	var region := _reachable(spawn)
	for c: Vector2i in map.metadata["main_path_cells"]:
		if region.has(c) and Vector2(c - spawn).length() > Vector2(far - spawn).length() and Vector2(c - spawn).length() < 45.0:
			far = c
	await _place(far)
	var remembered := 0
	var still_seen := 0
	for c in first_view:
		if vis.is_cell_visible(c):
			still_seen += 1
		elif vis.is_cell_explored(c) and vis.vis.get_state(c) == VisibilityMap.REMEMBERED:
			remembered += 1
	check(remembered > first_view.size() / 2, "most of the entrance room is now remembered, not seen (%d of %d)" % [remembered, first_view.size()])
	# The memory layer draws the remembered snapshot; the fog shader turns it monochrome
	# (pixel colours are checked in tests/acceptance_visual.gd, which needs a display).
	var memory: TileMapLayer = vis.memory
	var drawn := 0
	for c in first_view:
		if vis.vis.get_state(c) == VisibilityMap.REMEMBERED and memory.get_cell_source_id(c) != -1:
			drawn += 1
	check_eq(drawn, remembered, "every remembered tile is drawn from the snapshot")
	check(vis.fog != null and vis.fog.is_inside_tree(), "the fog renderer is running")
	# A change he cannot see does not reach his memory.
	var changed := spawn
	for c in first_view:
		if map.is_solid(c) and map.get_terrain(c).excavatable and vis.vis.get_state(c) == VisibilityMap.REMEMBERED:
			changed = c
			break
	var before_index: int = vis.vis.remembered_terrain_index(changed)
	map.set_terrain(changed, &"floor")
	await physics_frames(3)
	check_eq(vis.vis.remembered_terrain_index(changed), before_index, "a wall removed out of sight is still remembered as a wall")
	await _place(spawn)
	check(vis.is_cell_visible(changed) or not map.is_solid(changed), "back in the room")
	if vis.is_cell_visible(changed):
		check_eq(memory.get_cell_source_id(changed), -1, "seeing it again replaces the memory with the truth")
	# Unexplored stays concealed.
	check(not vis.is_cell_explored(Vector2i(map.size.x - 2, map.size.y - 2)), "the far corner of the cave is still unexplored")
	await _cleanup()


# --- 8 ----------------------------------------------------------------------------------------

func test_08_hidden_deposits_cannot_be_seen_through_walls() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var vis := _feature("Visibility")
	var map := _map()
	var buried: Array = []  # veins with no tile touching open ground
	for vein: Array in map.metadata["veins"]:
		var exposed := false
		for c: Vector2i in vein:
			for n: Vector2i in Grid.NEIGHBORS_8:
				if not map.is_solid(c + n):
					exposed = true
		if not exposed:
			buried.append(vein)
	check(buried.size() > 0, "the cave has buried veins (%d)" % buried.size())
	if buried.is_empty():
		await _cleanup()
		return
	# Stand on the open tile nearest to a buried vein and look around.
	var region := _reachable(map.metadata["spawn_cell"])
	var best_vein: Array = buried[0]
	var best_cell: Vector2i = map.metadata["spawn_cell"]
	var best_d := INF
	for vein: Array in buried:
		for open: Vector2i in region:
			var dist := Vector2(open - (vein[0] as Vector2i)).length()
			if dist < best_d:
				best_d = dist
				best_vein = vein
				best_cell = open
	await _place(best_cell)
	check(best_d < 12.0, "standing %.1f tiles from a buried vein" % best_d)
	var minimap: Minimap = vis.minimap
	for c: Vector2i in best_vein:
		check(not vis.is_cell_visible(c), "buried ore tile %s is not seen" % c)
		check(not vis.is_cell_explored(c), "nor remembered")
		check(minimap.color_at(c).a < 0.01 or minimap.color_at(c) == minimap.color_at(Vector2i(-50, -50)), "nor on the minimap")
	var overlay: Node2D = _feature("Prospector")._ore_overlay
	check(not overlay.visible, "the hidden-ore debug overlay is off")
	# Walking right round it changes nothing while the rock stands.
	for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if region.has(best_cell + step):
			await _walk_to(best_cell + step)
	var leaked := 0
	for vein: Array in buried:
		for c: Vector2i in vein:
			if vis.is_cell_explored(c):
				leaked += 1
	check_eq(leaked, 0, "no buried ore tile anywhere in the cave has been seen")
	await _cleanup()


# --- 9 ----------------------------------------------------------------------------------------

func test_09_prospector_provides_useful_directional_information() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var vis := _feature("Visibility")
	var prospector := _feature("Prospector")
	var map := _map()
	var tool: ToolInstance = _ctx().tools.tools[1]
	var reach: float = tool.def.scan_range_tiles
	# Stand where one direction holds ore within range and the opposite direction holds none.
	var region := _reachable(map.metadata["spawn_cell"], 3000)
	var spot := Vector2i(-1, -1)
	var toward := Vector2.ZERO
	var minerals: Array[Vector2i] = []
	for vein: Array in map.metadata["veins"]:
		for c: Vector2i in vein:
			minerals.append(c)
	for open: Vector2i in region:
		var near: Array[Vector2i] = minerals.filter(func(c: Vector2i) -> bool: return Vector2(c - open).length() <= reach + 2.0)
		if near.is_empty():
			continue
		var dir := Vector2(near[0] - open).normalized()
		if Vector2(near[0] - open).length() < 4.0 or Vector2(near[0] - open).length() > reach - 2.0:
			continue
		var clear_behind := true
		for c in near:
			if Vector2(c - open).normalized().dot(-dir) > 0.5:
				clear_behind = false
		if clear_behind:
			spot = open
			toward = dir
			break
	check(spot.x >= 0, "a place with ore on one side only")
	if spot.x < 0:
		await _cleanup()
		return
	await _place(spot)
	var explored_before := 0
	for y in map.size.y:
		for x in map.size.x:
			if vis.is_cell_explored(Vector2i(x, y)):
				explored_before += 1
	var readings: Array = []
	var on_reading := func(positive: bool, direction: Vector2, strength: int) -> void: readings.append([positive, direction, strength])
	Events.prospect_reading.connect(on_reading)
	await _tap_key(KEY_2)
	check(_ctx().tools.selected() == tool, "key 2 selects the prospector")
	heard.erase(&"prospect_negative")
	# Aim at the ore and click.
	_aim(_rascal().global_position + toward * 96.0)
	await physics_frames(3)
	await _tap(&"primary_action")
	check_eq(readings.size(), 1, "a click makes one reading")
	if readings.size() == 1:
		check(readings[0][0], "ore that way: positive reading")
		check(readings[0][2] >= 1, "with a signal strength (%d)" % readings[0][2])
	check(prospector._label.text.to_lower().contains("ore signal"), "the HUD reports it (%s)" % prospector._label.text)
	check(heard.has(&"prospect_faint") or heard.has(&"prospect_moderate") or heard.has(&"prospect_strong"), "a positive tone plays")
	# Aim the other way and click.
	await _wait_until(func() -> bool: return prospector._cooldown <= 0.0, 3.0)
	_aim(_rascal().global_position - toward * 96.0)
	await physics_frames(3)
	await _tap(&"primary_action")
	check_eq(readings.size(), 2, "a second reading")
	if readings.size() == 2:
		check(not readings[1][0], "no ore the other way: negative reading")
	check(prospector._label.text.contains("nothing"), "the HUD reports nothing that way (%s)" % prospector._label.text)
	check(heard.has(&"prospect_negative"), "a negative tone plays")
	Events.prospect_reading.disconnect(on_reading)
	# It tells direction, not tiles: nothing new is revealed.
	var explored_after := 0
	for y in map.size.y:
		for x in map.size.x:
			if vis.is_cell_explored(Vector2i(x, y)):
				explored_after += 1
	check_eq(explored_after, explored_before, "scanning reveals no terrain")
	check(not prospector._ore_overlay.visible, "and shows no ore tiles")
	# Closer means stronger (or at least as strong).
	var far_reading: ProspectorScan.Reading = prospector.last_reading
	check(far_reading != null, "reading kept")

	# Surface: the arrow points at the nearest deposit.
	main.start_surface(SEED)
	await physics_frames(3)
	prospector = _feature("Prospector")
	map = _map()
	var nearest := Vector2.INF
	for node: Array in map.metadata["nodes"]:
		for c: Vector2i in node:
			var at := Grid.cell_to_world(c)
			if at.distance_to(_rascal().global_position) < nearest.distance_to(_rascal().global_position):
				nearest = at
	readings.clear()
	Events.prospect_reading.connect(on_reading)
	await _tap(&"primary_action")
	Events.prospect_reading.disconnect(on_reading)
	check_eq(readings.size(), 1, "one surface reading")
	if readings.size() == 1:
		var want := (nearest - _rascal().global_position).normalized()
		check(readings[0][0], "a deposit is found on the surface")
		check((readings[0][1] as Vector2).dot(want) > 0.97, "the arrow points at the nearest deposit")
	await _cleanup()


# --- 10 ---------------------------------------------------------------------------------------

func test_10_terrain_visibly_deteriorates_through_multiple_strikes() -> void:
	await _boot()
	main.open_practice_room()
	await physics_frames(3)
	var mining := _feature("Mining") as MiningFeature
	var stone := Vector2i(16, 3)
	check_eq(_map().get_terrain(stone).id, &"stone", "a stone tile to strike")
	await _place(Vector2i(15, 3))
	check_eq(mining.crack_overlay.stage_at(stone), 0, "undamaged at first")
	# Strike by strike: hold the mouse just long enough for one swing each time.
	var seen_stages: Array = []
	var shown: Array = []
	var on_strike := func(c: Vector2i, _cat: StringName, stage: int) -> void:
		if c == stone:
			seen_stages.append(stage)
	Events.tile_struck.connect(on_strike)
	_hold(&"primary_action")
	var guard := 0
	while _map().is_solid(stone) and guard < 600:
		guard += 1
		_aim(Grid.cell_to_world(stone))
		var count := seen_stages.size()
		await get_tree().physics_frame
		if seen_stages.size() > count and _map().is_solid(stone):
			shown.append(mining.crack_overlay.stage_at(stone))
	_hold(&"primary_action", false)
	Events.tile_struck.disconnect(on_strike)
	check_eq(seen_stages, [1, 2, 3, 4], "strikes report lightly cracked, heavily cracked, nearly destroyed, broken")
	check_eq(shown, [1, 2, 3], "the crack overlay shows each stage on the tile")
	check(not _map().is_solid(stone), "broken tile is open ground")
	check_eq(mining.crack_overlay.stage_at(stone), 0, "no cracks left on the floor")
	check(heard.has(&"impact_stone") and heard.has(&"terrain_break") and heard.has(&"pickaxe_swing"), "swing, impact and break sounds played")
	# The three crack pictures really differ.
	var pictures: Array = []
	for stage in [1, 2, 3]:
		pictures.append(mining.crack_overlay.crack_image(stage, 7).get_data())
	check(pictures[0] != pictures[1] and pictures[1] != pictures[2], "each stage has its own crack picture")
	# Damage stays on a tile he walks away from.
	var hard := Vector2i(17, 3)
	await _walk_to(stone)
	_hold(&"primary_action")
	for i in 600:
		_aim(Grid.cell_to_world(hard))
		await get_tree().physics_frame
		if _map().get_damage(hard) >= 3.0:
			break
	_hold(&"primary_action", false)
	var damage := _map().get_damage(hard)
	check(damage >= 3.0 and _map().is_solid(hard), "hard rock partly dug (%.0f of %.0f)" % [damage, _map().get_terrain(hard).hardness])
	await _walk_to(Vector2i(12, 3))
	await physics_frames(60)
	check_eq(_map().get_damage(hard), damage, "the damage is still there after walking away")
	check(mining.crack_overlay.stage_at(hard) >= 1, "and still shown")
	await _cleanup()


# --- 11 ---------------------------------------------------------------------------------------

func test_11_different_terrain_types_require_different_effort() -> void:
	await _boot()
	main.open_practice_room()
	await physics_frames(3)
	var map := _map()
	var power: float = _ctx().tools.tools[0].def.mining_power
	# [stand on, dig] for each rock in the practice room.
	var cases := {
		&"soft_earth": [Vector2i(3, 2), Vector2i(2, 2)],
		&"stone": [Vector2i(15, 3), Vector2i(16, 3)],
		&"hard_rock": [Vector2i(16, 3), Vector2i(17, 3)],
	}
	var counts := {}
	for id: StringName in cases:
		var dig_cell: Vector2i = cases[id][1]
		check_eq(map.get_terrain(dig_cell).id, id, "%s where expected" % id)
		await _place(cases[id][0])
		counts[id] = (await _dig(dig_cell)).size()
		check_eq(counts[id], map.get_terrain(dig_cell).strikes_needed(power) if map.is_solid(dig_cell) else counts[id], "%s broke" % id)
	check_eq(counts[&"soft_earth"], 2, "soft earth: 2 strikes")
	check_eq(counts[&"stone"], 4, "ordinary stone: 4 strikes")
	check_eq(counts[&"hard_rock"], 8, "hard rock: 8 strikes")
	# Ore-bearing rock: whichever ore the practice room holds.
	var ore_cell := Vector2i(30, 13)
	var ore_def := map.get_terrain(ore_cell)
	check(ore_def.mineral, "ore rock in the practice room")
	var want := ore_def.strikes_needed(power)
	await _place(Vector2i(29, 13))
	var ore_strikes := (await _dig(ore_cell)).size()
	check_eq(ore_strikes, want, "%s: %d strikes" % [ore_def.display_name, want])
	check(ore_strikes > counts[&"stone"], "ore rock takes more work than stone")
	check(heard.has(&"impact_soft") and heard.has(&"impact_stone") and heard.has(&"impact_hard") and heard.has(&"impact_ore"),
			"each rock has its own impact sound")
	await _cleanup()


# --- 12 ---------------------------------------------------------------------------------------

func test_12_large_ore_veins_can_be_uncovered_and_harvested() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var map := _map()
	var vis := _feature("Visibility")
	var structure := _feature("Structure") as StructureFeature
	var veins: Array = map.metadata["veins"]
	var sizes: Array = veins.map(func(v: Array) -> int: return v.size())
	check(veins.size() >= 3, "the cave holds several veins (%d)" % veins.size())
	check(sizes.min() >= 1 and sizes.max() <= 16, "vein sizes %d to %d tiles" % [sizes.min(), sizes.max()])
	# The nearest vein of at least five tiles that touches ground he can walk to.
	var region := _reachable(map.metadata["spawn_cell"])
	var vein: Array = []
	var access := Vector2i(-1, -1)
	var best := INF
	for v: Array in veins:
		if v.size() < 5:
			continue
		for c: Vector2i in v:
			for n: Vector2i in Grid.NEIGHBORS_4:
				var open := c + n
				var dist := Vector2(open - (map.metadata["spawn_cell"] as Vector2i)).length()
				if region.has(open) and dist < best:
					best = dist
					vein = v
					access = open
	check(not vein.is_empty(), "a vein of five or more tiles can be reached on foot")
	if vein.is_empty():
		await _cleanup()
		return
	var ore_def := map.get_terrain(vein[0])
	var item := ore_def.drop_item
	# One connected body.
	var joined := { vein[0]: true }
	var grew := true
	while grew:
		grew = false
		for c: Vector2i in vein:
			if joined.has(c):
				continue
			for n: Vector2i in Grid.NEIGHBORS_8:
				if joined.has(c + n):
					joined[c] = true
					grew = true
	check_eq(joined.size(), vein.size(), "the vein is one connected body of %d tiles" % vein.size())
	var hidden_at_start := vein.filter(func(c: Vector2i) -> bool: return not vis.is_cell_explored(c)).size()
	await _place(access)
	var pick: ToolInstance = _ctx().tools.tools[0]
	var xp_before := MiningFeature.persistent_xp
	var carried_before := _inv().count(item)
	heard.erase(&"resource_collect")
	# Dig every tile: strike the ore beside him, step in, brace the roof when it turns unsafe.
	var guard := 0
	while vein.any(func(c: Vector2i) -> bool: return map.is_solid(c)) and guard < 40:
		guard += 1
		var here := _cell()
		var next := Vector2i(-1, -1)
		for n: Vector2i in Grid.NEIGHBORS_4:
			if vein.has(here + n) and map.is_solid(here + n):
				next = here + n
				break
		if next.x < 0:
			# Nothing beside him: walk to an open tile that touches remaining ore.
			var open_now := _reachable(here, 400)
			var goal := Vector2i(-1, -1)
			for c: Vector2i in vein:
				if not map.is_solid(c):
					continue
				for n: Vector2i in Grid.NEIGHBORS_4:
					if open_now.has(c + n) and (goal.x < 0 or Vector2(c + n - here).length() < Vector2(goal - here).length()):
						goal = c + n
			if goal.x < 0:
				break
			await _place(goal)
			continue
		pick.durability = maxi(pick.durability, 50)
		_stats().debug_restore(&"all")
		await _dig(next)
		await _walk_to(next)
		if structure.on_unstable_ground() and structure.supports_carried() > 0 and structure.system.can_place_support(_cell()):
			structure.act_on(_cell())
	var left := vein.filter(func(c: Vector2i) -> bool: return map.is_solid(c)).size()
	check_eq(left, 0, "every tile of the vein was dug out")
	check_eq(_inv().count(item) - carried_before, vein.size() * ore_def.drop_quantity,
			"%d %s collected, one per tile" % [vein.size() * ore_def.drop_quantity, item.display_name])
	check_eq(MiningFeature.persistent_xp - xp_before, vein.size() * ore_def.mining_xp, "mining XP counted for each tile")
	check(heard.has(&"resource_collect"), "collection sound played")
	check(hidden_at_start > 0, "part of the vein was hidden before digging (%d of %d tiles)" % [hidden_at_start, vein.size()])
	await _cleanup()


# --- 13 ---------------------------------------------------------------------------------------

func test_13_pickaxes_degrade_through_use() -> void:
	await _boot()
	main.open_practice_room()
	await physics_frames(3)
	var pick: ToolInstance = _ctx().tools.tools[0]
	var bar: HudHotbar = _hud().hotbar
	check_eq(pick.durability, pick.def.max_durability, "a new pickaxe is at full durability")
	await _place(Vector2i(15, 3))
	var strikes := (await _dig(Vector2i(16, 3))).size()
	check_eq(pick.def.max_durability - pick.durability, strikes, "each strike costs one durability (%d strikes)" % strikes)
	await get_tree().process_frame
	await get_tree().process_frame
	check(bar.slot_text(0).contains("%d/%d" % [pick.durability, pick.def.max_durability]), "the HUD shows it (%s)" % bar.slot_text(0))
	# Wear it out on the hard rock behind.
	pick.durability = 3
	await _walk_to(Vector2i(16, 3))
	heard.erase(&"tool_exhausted")
	var hard := Vector2i(17, 3)
	var landed := (await _dig(hard, 3.0)).size()
	check_eq(landed, 3, "three more strikes land")
	check_eq(pick.durability, 0, "durability reaches zero")
	check(not pick.is_usable(), "the pickaxe is unusable")
	check(_map().is_solid(hard), "the rock still stands")
	check(_ctx().tools.tools.has(pick), "but he still owns it")
	check(heard.has(&"tool_exhausted"), "a worn-out sound plays")
	await get_tree().process_frame
	await get_tree().process_frame
	check(bar.slot_text(0).contains("WORN OUT"), "the HUD says worn out")
	var damage := _map().get_damage(hard)
	await _dig(hard, 1.5)
	check_eq(_map().get_damage(hard), damage, "holding the mouse does nothing more")
	# Repair (debug key; the hub anvil does the same).
	await _tap(&"debug_repair_tool")
	check_eq(pick.durability, pick.def.max_durability, "repair restores full durability")
	check((await _dig(hard, 1.0)).size() >= 1, "and mining works again")
	await _cleanup()


# --- 14 ---------------------------------------------------------------------------------------

func test_14_supports_prevent_local_instability() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var structure := _feature("Structure") as StructureFeature
	var tunnel := _find_tunnel(8)
	check(not tunnel.is_empty(), "room for a tunnel near the entrance")
	if tunnel.is_empty():
		await _cleanup()
		return
	var start: Vector2i = tunnel[0]
	var d: Vector2i = tunnel[1]
	var levels := structure.system.stability
	var warnings: Array = []
	var on_warning := func(cells: Array[Vector2i], seconds: float) -> void: warnings.append([cells, seconds])
	Events.collapse_warning.connect(on_warning)
	var supports := Defs.item(&"wooden_support")
	var carried := _inv().count(supports)
	check_eq(carried, 10, "ten supports at the start of the cave")
	await _place(start)
	await _dig_tunnel(tunnel, 4)
	structure.system.refresh()
	for k in range(1, 4):
		check_eq(levels.level(start + d * k), StabilityMap.Level.STABLE, "tile %d from the passage is stable" % k)
	check_eq(levels.level(start + d * 4), StabilityMap.Level.UNSTABLE, "tile 4 is unstable")
	await get_tree().process_frame
	await get_tree().process_frame
	check(structure.panel.danger_text().contains("Unstable"), "the HUD warns of the unstable roof (%s)" % structure.panel.danger_text())
	check_eq(warnings.size(), 0, "nothing is falling yet")
	# Place a support on tile 4 with the right mouse button held.
	heard.erase(&"support_place")
	_aim(Grid.cell_to_world(start + d * 4) + Vector2(3, 3))
	await physics_frames(3)
	_hold(&"secondary_action")
	await _wait_until(func() -> bool: return structure.system.has_support(start + d * 4), 2.0)
	_hold(&"secondary_action", false)
	await physics_frames(3)
	check(structure.system.has_support(start + d * 4), "holding right mouse puts a support up")
	check_eq(_inv().count(supports), carried - 1, "it uses one support")
	check(heard.has(&"support_place"), "placement sound played")
	check_eq(levels.level(start + d * 4), StabilityMap.Level.STABLE, "the unstable tile is now stable")
	# Three more tiles are safe because of it.
	await _dig_tunnel(tunnel, 3, 5)
	structure.system.refresh()
	for k in range(5, 8):
		check_eq(levels.level(start + d * k), StabilityMap.Level.STABLE, "tile %d is stable thanks to the support" % k)
	check_eq(warnings.size(), 0, "no cave-in with the support in place")
	# It is local: a second tunnel elsewhere is not helped by this support.
	var other := _find_tunnel(6, 1)
	var tries := 1
	while not other.is_empty() and (other[0] as Vector2i).distance_to(start) < 6.0 and tries < 12:
		tries += 1
		other = _find_tunnel(6, tries)
	if not other.is_empty():
		for k in range(1, 5):
			_map().set_terrain((other[0] as Vector2i) + (other[1] as Vector2i) * k, &"floor")
		structure.system.refresh()
		check_eq(levels.level((other[0] as Vector2i) + (other[1] as Vector2i) * 4), StabilityMap.Level.UNSTABLE,
				"an unsupported tunnel elsewhere is still unstable at tile 4")
		check_eq(levels.level(start + d * 7), StabilityMap.Level.STABLE, "and digging there did not disturb this one")
	# A support that isn't holding anything up comes down again and returns the item.
	await _walk_to(start + d * 2)
	_aim(Grid.cell_to_world(start + d * 1) + Vector2(3, 3))
	await physics_frames(3)
	_hold(&"secondary_action")
	await _wait_until(func() -> bool: return structure.system.has_support(start + d * 1), 2.0)
	_hold(&"secondary_action", false)
	await physics_frames(5)
	check(structure.system.has_support(start + d * 1), "a second support near the mouth")
	heard.erase(&"support_remove")
	_hold(&"secondary_action")
	await _wait_until(func() -> bool: return not structure.system.has_support(start + d * 1), 2.5)
	_hold(&"secondary_action", false)
	await physics_frames(3)
	check(not structure.system.has_support(start + d * 1), "holding right mouse on it takes it down")
	check_eq(_inv().count(supports), carried - 1, "and the support comes back")
	check(heard.has(&"support_remove"), "removal sound played")
	Events.collapse_warning.disconnect(on_warning)
	await _cleanup()


# --- 15 ---------------------------------------------------------------------------------------

func test_15_cave_ins_provide_sufficient_warning_to_escape() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var structure := _feature("Structure") as StructureFeature
	var st := _stats()
	var tunnel := _find_tunnel(7)
	if tunnel.is_empty():
		check(false, "room for a tunnel near the entrance")
		await _cleanup()
		return
	var start: Vector2i = tunnel[0]
	var d: Vector2i = tunnel[1]
	var warned: Array = []
	var fallen: Array = []
	var clock := [0, 0]  # msec at warning, msec at collapse
	var on_warning := func(cells: Array[Vector2i], seconds: float) -> void:
		warned.append([cells.duplicate(), seconds])
		clock[0] = Time.get_ticks_msec()
	var on_fall := func(cells: Array[Vector2i]) -> void:
		fallen.append(cells.duplicate())
		clock[1] = Time.get_ticks_msec()
	Events.collapse_warning.connect(on_warning)
	Events.collapse_happened.connect(on_fall)
	await _place(start)
	await _dig_tunnel(tunnel, 4)
	check_eq(warned.size(), 0, "four tiles in: no cave-in yet")
	heard.erase(&"structure_rumble")
	# The fifth tile is one too many.
	await _dig(start + d * 5)
	check_eq(warned.size(), 1, "breaking the fifth tile starts one warning")
	if warned.is_empty():
		Events.collapse_warning.disconnect(on_warning)
		Events.collapse_happened.disconnect(on_fall)
		await _cleanup()
		return
	check(warned[0][1] >= 2.5, "the warning lasts about three seconds (%.1f)" % warned[0][1])
	check(_map().get_terrain(start + d * 5).id == &"floor", "nothing has fallen yet")
	await get_tree().process_frame
	await get_tree().process_frame
	check(structure.panel.danger_text().contains("CAVE-IN"), "the HUD shows the countdown (%s)" % structure.panel.danger_text())
	check(Audio.is_rumbling() and heard.has(&"structure_rumble"), "the rumble is playing")
	check(structure.system.zones.size() == 1 and structure.view.is_inside_tree(), "the endangered tiles are marked")
	check((warned[0][0] as Array).has(_cell()), "Rascal is standing in the endangered area")
	# Walk out.
	var health := st.health
	check(await _walk_to(start), "he walks back to the passage")
	var escape_ms: int = Time.get_ticks_msec() - clock[0]
	check(fallen.is_empty(), "he is out before it falls (%.1f s after the warning began)" % (escape_ms / 1000.0))
	await _wait_until(func() -> bool: return not fallen.is_empty(), 5.0)
	check_eq(fallen.size(), 1, "then the roof comes down")
	check((clock[1] - clock[0]) / 1000.0 >= 2.5, "not before the warning ran its course (%.1f s)" % ((clock[1] - clock[0]) / 1000.0))
	check_eq(st.health, health, "escaping costs no health")
	check_eq(_cell(), start, "and he is where he walked to")
	if not fallen.is_empty():
		for c: Vector2i in fallen[0]:
			check_eq(_map().get_terrain(c).id, &"rubble", "fallen tile %s is rubble" % c)
		check((fallen[0] as Array).has(start + d * 5), "the tile that was one too many fell")
	check(heard.has(&"cave_in"), "cave-in sound played")
	check(not heard.has(&"player_hurt") or st.health == health, "no hurt sound")
	Events.collapse_warning.disconnect(on_warning)
	Events.collapse_happened.disconnect(on_fall)
	await _cleanup()


# --- 16 ---------------------------------------------------------------------------------------

func test_16_cave_ins_damage_and_safely_relocate_rascal() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var structure := _feature("Structure") as StructureFeature
	var vis := _feature("Visibility")
	var st := _stats()
	var tunnel := _find_tunnel(7)
	if tunnel.is_empty():
		check(false, "room for a tunnel near the entrance")
		await _cleanup()
		return
	var start: Vector2i = tunnel[0]
	var d: Vector2i = tunnel[1]
	var fallen: Array = []
	var on_fall := func(cells: Array[Vector2i]) -> void: fallen.append(cells.duplicate())
	Events.collapse_happened.connect(on_fall)
	await _place(start)
	await _dig_tunnel(tunnel, 4)
	await _dig(start + d * 5)
	await _walk_to(start + d * 5)
	check_eq(_cell(), start + d * 5, "he stands at the far end, under the falling roof")
	var health := st.health
	heard.erase(&"player_hurt")
	await _wait_until(func() -> bool: return not fallen.is_empty(), 5.0)
	Events.collapse_happened.disconnect(on_fall)
	check_eq(fallen.size(), 1, "the roof came down")
	await physics_frames(3)
	check_near(health - st.health, structure.config.collapse_damage, 0.01, "he takes the configured damage")
	check_near(health - st.health, 70.0, 0.01, "which is 70")
	check(heard.has(&"player_hurt"), "hurt sound played")
	var here := _cell()
	check(not _map().is_solid(here), "he ends on open ground, not in the rubble")
	check(vis.is_cell_explored(here), "on a tile he had already seen")
	check(_reachable(start).has(here), "joined on foot to the passage he came from, so not through a wall")
	check(Vector2(here - (start + d * 5)).length() <= structure.config.relocation_max_tiles, "a short distance away (%.1f tiles)" % Vector2(here - (start + d * 5)).length())
	check(not fallen.is_empty() and not (fallen[0] as Array).has(here), "outside the fallen area")
	check(await _walk_to(start), "and he can walk away")
	# Stalker's approved rule: nothing happens at 0 health.
	st.apply_damage(500.0, &"test")
	check_eq(st.health, 0.0, "health can reach 0")
	await _place(start)
	_hold(&"move_left" if d.x >= 0 and d.y == 0 else &"move_right")
	await physics_frames(20)
	await _stop()
	check(is_instance_valid(_rascal()) and _rascal().input_enabled, "and at 0 health he still moves (approved: nothing happens)")
	await _cleanup()


# --- 17 ---------------------------------------------------------------------------------------

func test_17_collapsed_rubble_cannot_be_exploited_to_generate_resources() -> void:
	await _boot()
	main.start_expedition(SEED)
	await physics_frames(3)
	var st := _stats()
	var tunnel := _find_tunnel(7)
	if tunnel.is_empty():
		check(false, "room for a tunnel near the entrance")
		await _cleanup()
		return
	var start: Vector2i = tunnel[0]
	var d: Vector2i = tunnel[1]
	var rubble := Defs.terrain(&"rubble")
	check(rubble.drop_item == null and rubble.drop_quantity == 0, "rubble is defined with no drop")
	check(not rubble.mineral, "rubble is not a mineral, so the prospector ignores it")
	check_eq(rubble.mining_xp, 0, "rubble gives no mining XP")
	var fallen: Array = []
	var on_fall := func(cells: Array[Vector2i]) -> void: fallen.append(cells.duplicate())
	Events.collapse_happened.connect(on_fall)
	var collected: Array = []
	var on_item := func(id: StringName, qty: int, _at: Vector2) -> void: collected.append([id, qty])
	await _place(start)
	await _dig_tunnel(tunnel, 4)
	await _dig(start + d * 5)
	await _walk_to(start)
	await _wait_until(func() -> bool: return not fallen.is_empty(), 6.0)
	check(not fallen.is_empty(), "a cave-in left rubble")
	# Dig the rubble out, let it fall again, dig it again: three rounds, nothing gained.
	Events.item_collected.connect(on_item)
	var pack_before: Array = _inv().totals().duplicate(true)
	var xp_before := MiningFeature.persistent_xp
	var rubble_dug := 0
	for round in 3:
		st.debug_restore(&"all")
		var guard := 0
		while guard < 8:
			guard += 1
			# The rubble tile nearest the passage that he can reach from where he stands.
			var here := _cell()
			var target := Vector2i(-1, -1)
			for n: Vector2i in Grid.NEIGHBORS_4:
				if _map().get_terrain(here + n).id == &"rubble":
					target = here + n
			if target.x < 0:
				var next := here + d
				if _map().is_solid(next) or not _map().in_bounds(next) or Vector2(next - start).length() > 5.0:
					break
				await _walk_to(next)
				continue
			var strikes := (await _dig(target)).size()
			check_eq(strikes, rubble.strikes_needed(1.0), "rubble digs out in %d strikes" % rubble.strikes_needed(1.0))
			rubble_dug += 1
		await _walk_to(start)
		fallen.clear()
		await _wait_until(func() -> bool: return not fallen.is_empty(), 5.0)
	Events.item_collected.disconnect(on_item)
	Events.collapse_happened.disconnect(on_fall)
	check(rubble_dug >= 3, "rubble was dug out several times (%d tiles)" % rubble_dug)
	check_eq(collected.size(), 0, "digging rubble never gives an item")
	check_eq(_inv().totals(), pack_before, "the pack is unchanged")
	check_eq(MiningFeature.persistent_xp, xp_before, "no mining XP from rubble")
	for c: Vector2i in fallen[0] if not fallen.is_empty() else []:
		check(not _map().get_terrain(c).mineral, "fallen ground holds no ore")
	await _cleanup()


# --- 18 ---------------------------------------------------------------------------------------

func test_18_surface_mining_works_without_cave_ins() -> void:
	await _boot()
	main.start_surface(SEED)
	await physics_frames(3)
	var map := _map()
	var st := _stats()
	check_eq(_ctx().kind, &"surface", "on the surface")
	check(_feature("Structure") == null, "no supports or cave-ins feature on the surface")
	check(_feature("Visibility") == null, "no underground fog on the surface")
	check(_feature("Mining") != null, "the same mining feature runs here")
	var warnings := [0]
	var on_warning := func(_cells: Array[Vector2i], _s: float) -> void: warnings[0] += 1
	Events.collapse_warning.connect(on_warning)
	var pick: ToolInstance = _ctx().tools.tools[0]
	var nodes: Array = map.metadata["nodes"]
	check(nodes.size() >= 3, "visible mineral nodes on the meadow (%d)" % nodes.size())
	var open_ground := _reachable(map.metadata["spawn_cell"])
	var mined := 0
	var gained := {}
	for node: Array in nodes:
		if mined >= 3:
			break
		var cell: Vector2i = node[0]
		var stand := Vector2i(-1, -1)
		for n: Vector2i in Grid.NEIGHBORS_4:
			if open_ground.has(cell + n):
				stand = cell + n
		if stand.x < 0:
			continue
		var def := map.get_terrain(cell)
		check(def.mineral and def.solid, "%s is a solid mineral node" % def.display_name)
		await _place(stand)
		var durability := pick.durability
		var food := st.food
		var before := _inv().count(def.drop_item)
		var stages := await _dig(cell)
		check_eq(stages.size(), def.strikes_needed(pick.def.mining_power), "%s takes %d strikes" % [def.display_name, def.strikes_needed(pick.def.mining_power)])
		check(stages.size() >= 2 and stages.front() < stages.back(), "it cracks more with each strike")
		check_eq(durability - pick.durability, stages.size(), "the shared pickaxe wears the same way")
		check_near(food - st.food, stages.size() * st.config.food_per_work_unit, 0.001, "and the work costs the same food")
		check_eq(_inv().count(def.drop_item) - before, def.drop_quantity, "its ore goes into the shared pack")
		gained[def.drop_item.display_name] = true
		mined += 1
	check_eq(mined, 3, "three nodes mined")
	# Stand around a while on the dug ground: nothing rumbles, nothing falls.
	await physics_frames(240)
	check_eq(warnings[0], 0, "no cave-in warning on the surface")
	check(not Audio.is_rumbling(), "no rumble")
	Events.collapse_warning.disconnect(on_warning)
	# Right mouse does nothing here (no supports on the surface).
	var supports := _inv().count(Defs.item(&"wooden_support"))
	_aim(_rascal().global_position + Vector2(40, 0))
	_hold(&"secondary_action")
	await physics_frames(60)
	_hold(&"secondary_action", false)
	check_eq(_inv().count(Defs.item(&"wooden_support")), supports, "supports cannot be placed on the surface")
	await _cleanup()


# --- 20 ---------------------------------------------------------------------------------------

func test_20_leaving_an_expedition_permits_generating_a_new_one() -> void:
	await _boot()
	var started: Array = []
	var ended: Array = []
	var on_start := func(kind: StringName, seed: int) -> void: started.append([kind, seed])
	var on_end := func(kind: StringName) -> void: ended.append(kind)
	Events.expedition_started.connect(on_start)
	Events.expedition_ended.connect(on_end)
	# In through the hub's cave entrance.
	var hub := _feature("Hub") as HubFeature
	await _place(Grid.world_to_cell(hub.station(&"cave").global_position) + Vector2i(-1, 0))
	await _tap(&"interact")
	check_eq(_ctx().kind, &"underground", "E at the cave entrance starts an expedition")
	var first: World = main.world
	var first_seed: int = _map().metadata["seed"]
	var first_veins := var_to_bytes(_map().metadata["veins"])
	# Dig something so the cave is changed, then leave by the exit door at the far end.
	var tunnel := _find_tunnel()
	if not tunnel.is_empty():
		await _place(tunnel[0])
		await _dig((tunnel[0] as Vector2i) + (tunnel[1] as Vector2i))
	await _place(_map().metadata["exit_cell"])
	await get_tree().process_frame
	await _tap(&"interact")
	check_eq(_ctx().kind, &"hub", "E at the exit door returns to the hub")
	await physics_frames(2)
	check(not is_instance_valid(first), "the old cave is gone")
	check_eq(ended, [&"underground"], "the expedition ended once")
	# In again: a different cave.
	hub = _feature("Hub") as HubFeature
	await _place(Grid.world_to_cell(hub.station(&"cave").global_position) + Vector2i(-1, 0))
	await _tap(&"interact")
	check_eq(_ctx().kind, &"underground", "the entrance starts another expedition")
	check(_map().metadata["seed"] != first_seed, "with a new seed (%d, then %d)" % [first_seed, _map().metadata["seed"]])
	check(var_to_bytes(_map().metadata["veins"]) != first_veins, "and different veins")
	check_eq(started.size(), 2, "two expeditions started")
	if not tunnel.is_empty():
		var again := _find_tunnel()
		check(again.is_empty() or _map().get_damage((again[0] as Vector2i) + (again[1] as Vector2i)) == 0.0, "nothing dug carries over")
	# The ladder at the entrance and F9 work too.
	var ladder := (_feature("Hub") as HubFeature).station(&"way_out")
	await _place(Grid.world_to_cell(ladder.global_position) + Vector2i(0, 1))
	await _tap(&"interact")
	check_eq(_ctx().kind, &"hub", "the ladder at the entrance also leaves")
	await _tap(&"debug_new_expedition")
	check_eq(_ctx().kind, &"underground", "F9 starts a new cave from anywhere")
	await _tap(&"debug_new_expedition")
	check_eq(started.size(), 4, "and another")
	Events.expedition_started.disconnect(on_start)
	Events.expedition_ended.disconnect(on_end)
	await _cleanup()


# --- 19 (last, so it can look back over everything played above) ----------------------------------

func test_19_placeholder_sound_effects_play_appropriately() -> void:
	# Each sound was checked beside the action that causes it in the tests above. This looks
	# back over the whole run: every sound the assignment lists was heard, through a real player
	# with a sound loaded, and the rarer ones were not spammed.
	var wanted := {
		"walking": [&"footstep_walk"], "sprinting": [&"footstep_sprint"], "pickaxe swing": [&"pickaxe_swing"],
		"soft terrain impact": [&"impact_soft"], "hard stone impact": [&"impact_stone", &"impact_hard"],
		"ore impact": [&"impact_ore"], "terrain breaking": [&"terrain_break"],
		"resource collection": [&"resource_collect"], "support placement": [&"support_place"],
		"support removal": [&"support_remove"],
		"positive prospecting": [&"prospect_faint", &"prospect_moderate", &"prospect_strong"],
		"negative prospecting": [&"prospect_negative"], "structural rumbling": [&"structure_rumble"],
		"cave-in": [&"cave_in"], "taking damage": [&"player_hurt"],
	}
	if heard.is_empty():
		# Run on its own (filter): nothing was played, so there is nothing to look back on.
		check(false, "run the whole acceptance file so the sounds are played first")
		return
	for what: String in wanted:
		var ids: Array = wanted[what]
		check(ids.any(func(id: StringName) -> bool: return heard.has(id)), "%s sound was heard" % what)
		for id: StringName in ids:
			check(Audio.cues.has(id) and not (Audio.cues[id] as SoundCue).streams.is_empty(), "%s has a sound file" % id)
	check(silent.is_empty(), "every sound started on a player with a sound loaded (silent: %s)" % str(silent.keys()))
	check(int(heard.get(&"cave_in", 0)) <= 12, "cave-in sounds only for real cave-ins (%d)" % int(heard.get(&"cave_in", 0)))
	check(int(heard.get(&"footstep_walk", 0)) > 20, "footsteps repeat while walking (%d)" % int(heard.get(&"footstep_walk", 0)))
	for bus in [&"Master", &"SFX", &"Ambience"]:
		check(AudioServer.get_bus_index(bus) >= 0, "%s bus exists" % bus)
	heard.clear()
	silent.clear()
