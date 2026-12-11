extends TestCase
## Mining feature inside a real World: hold-to-swing cadence, tool selection, crack overlay,
## impact feedback, debug repair and walking through a freshly dug tunnel.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor", "$": &"copper_ore_rock", "H": &"hard_rock" }
const ROOM := [
	"##########",
	"#........#",
	"#...S#...#",
	"#........#",
	"##########",
]
const WALL := Vector2i(5, 2)

var world: World


func _make_world(rows: Array, kind: StringName = &"test") -> World:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	for y in rows.size():
		var x: int = rows[y].find("S")
		if x >= 0:
			map.metadata["spawn_cell"] = Vector2i(x, y)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	return world


func _mining() -> MiningFeature:
	return world.features.get_node_or_null(^"Mining") as MiningFeature


func _cleanup() -> void:
	world.queue_free()
	await get_tree().process_frame


func test_feature_loads_and_skips_hub() -> void:
	_make_world(ROOM)
	var m := _mining()
	check(m != null, "mining feature loaded")
	check(m.crack_overlay.get_parent() == world.terrain_view, "cracks drawn on the terrain view")
	check(world.hud.pack_panel.counter_text().contains("Mining XP"), "mining XP counter on the HUD")
	await _cleanup()
	_make_world(ROOM, &"hub")
	await physics_frames(1)
	check(_mining() == null, "no mining in the hub")
	await _cleanup()


func test_holding_swings_at_tool_cadence() -> void:
	_make_world(ROOM)
	var m := _mining()
	var pick := m.selected_pickaxe()
	m.target_override = WALL
	m.hold_override = true
	var swings := [0]
	var cb := func(_id: StringName, _p: Vector2) -> void: swings[0] += 1
	Events.tool_swung.connect(cb)
	await physics_frames(2)  # physics_frame fires before nodes process, so 2 = first tick done
	check_eq(swings[0], 1, "first swing is immediate")
	check_eq(world.context.terrain.get_damage(WALL), 1.0, "first strike landed")
	# Stone needs 4 strikes at 0.35 s: broken after 3 more intervals (1.05 s, ~63 frames).
	var interval_frames := ceili(pick.def.swing_interval * Engine.physics_ticks_per_second)
	await physics_frames(interval_frames * 3 - 5)
	check(world.context.terrain.is_solid(WALL), "not broken before the third interval")
	await physics_frames(8)
	check(not world.context.terrain.is_solid(WALL), "broken after four swings")
	check_eq(swings[0], 4, "four swings")
	check_eq(pick.durability, pick.def.max_durability - 4, "four durability used")
	# Holding over open ground does not swing or wear the tool.
	await physics_frames(60)
	Events.tool_swung.disconnect(cb)
	check_eq(swings[0], 4, "no swings at open ground")
	check_eq(pick.durability, pick.def.max_durability - 4, "no wear at open ground")
	await _cleanup()


func test_release_stops_mining() -> void:
	_make_world(ROOM)
	var m := _mining()
	m.target_override = WALL
	m.hold_override = true
	await physics_frames(2)
	m.hold_override = false
	await physics_frames(60)
	check_eq(world.context.terrain.get_damage(WALL), 1.0, "one strike only")
	# Clicking again before the interval has passed waits for it (no click-spam speedup).
	m.hold_override = true
	await physics_frames(2)
	m.hold_override = false
	await physics_frames(2)
	m.hold_override = true
	await physics_frames(4)
	check_eq(world.context.terrain.get_damage(WALL), 2.0, "one strike per interval")
	await _cleanup()


func test_prospector_selected_does_not_mine() -> void:
	_make_world(ROOM)
	var m := _mining()
	world.context.tools.select(1)
	m.target_override = WALL
	m.hold_override = true
	await physics_frames(30)
	check_eq(world.context.terrain.get_damage(WALL), 0.0, "no mining with the prospector")
	check(not m.pickaxe_visual.visible, "pickaxe hidden")
	check(world.get_node("Overlays/AimIndicator").visible, "mouse-cell outline back for other tools")
	world.context.tools.select(0)
	await physics_frames(2)
	check_eq(world.context.terrain.get_damage(WALL), 1.0, "mines once the pickaxe is selected")
	check(m.pickaxe_visual.visible, "pickaxe shown")
	await _cleanup()


func test_crack_overlay_follows_damage() -> void:
	_make_world(ROOM)
	var m := _mining()
	var pick := m.selected_pickaxe()
	m.target_override = WALL
	var seen := []
	for i in 4:
		m.swing(pick)
		seen.append(m.crack_overlay.stage_at(WALL))
	check_eq(seen, [1, 2, 3, 0], "light, heavy, nearly destroyed, then gone with the tile")
	await _cleanup()


func test_strike_feedback() -> void:
	_make_world(ROOM)
	var m := _mining()
	m.target_override = WALL
	m.swing(m.selected_pickaxe())
	var particles := m.effects.get_children().filter(func(n: Node) -> bool: return n is CPUParticles2D)
	check(particles.size() >= 1, "chips emitted")
	check_eq(m.effects.active_flash_count(), 1, "hit flash")
	check(m.pickaxe_visual.is_swinging(), "pickaxe swing animation started")
	await physics_frames(40)
	check_eq(world.camera.offset, Vector2.ZERO, "camera nudge settles back to zero")
	check_eq(m.effects.active_flash_count(), 0, "flash faded")
	await _cleanup()


func test_ore_break_awards_inventory() -> void:
	_make_world([
		"#######",
		"#..S$.#",
		"#######",
	])
	var m := _mining()
	m.target_override = Vector2i(4, 1)
	for i in 6:
		m.swing(m.selected_pickaxe())
	check_eq(world.context.inventory.count(Defs.item(&"copper_ore")), 1, "ore in the inventory")
	var particles := m.effects.get_children().filter(func(n: Node) -> bool: return n is CPUParticles2D)
	check(particles.size() >= 3, "break debris emitted")
	await _cleanup()


func test_exhausted_pickaxe_and_debug_repair() -> void:
	_make_world(ROOM)
	var m := _mining()
	var pick := m.selected_pickaxe()
	pick.durability = 1
	m.target_override = WALL
	m.hold_override = true
	await physics_frames(60)
	check_eq(pick.durability, 0, "worn out")
	check_eq(world.context.terrain.get_damage(WALL), 1.0, "stops mining when worn out")
	check(world.hud.hint_text().contains("worn out"), "hint shown (%s)" % world.hud.hint_text())
	check(world.context.tools.tools.has(pick), "worn-out pickaxe is kept")
	var ev := InputEventAction.new()
	ev.action = &"debug_repair_tool"
	ev.pressed = true
	Input.parse_input_event(ev)
	await physics_frames(3)
	# Still holding: the repaired pickaxe swings again straight away.
	check_eq(pick.durability, pick.def.max_durability - 1, "F8 repaired the pickaxe, then one strike")
	check_eq(world.context.terrain.get_damage(WALL), 2.0, "mining resumes after repair")
	await _cleanup()


func test_digs_toward_the_mouse() -> void:
	_make_world(ROOM)
	var m := _mining()
	m.direction_override = Vector2(1, 0.25)  # cursor anywhere to the right, not on the tile
	m.hold_override = true
	await physics_frames(2)
	check_eq(world.context.terrain.get_damage(WALL), 1.0, "struck the adjacent tile in that direction")
	check_eq(m.effects.target_cell, WALL, "target tile outlined")
	check(not world.get_node("Overlays/AimIndicator").visible, "mouse-cell outline hidden while digging")
	m.direction_override = Vector2.LEFT
	await physics_frames(40)
	check_eq(world.context.terrain.get_damage(WALL), 1.0, "no strike toward open ground")
	check_eq(m.effects.target_cell, null, "no outline toward open ground")
	await _cleanup()


func test_full_inventory_drops_ore_on_floor() -> void:
	_make_world([
		"########",
		"#..S$..#",
		"########",
	])
	var m := _mining()
	var inv := world.context.inventory
	var ore := Defs.item(&"copper_ore")
	var filler := Defs.item(&"wooden_support")
	while inv.free_slots() > 0:
		inv.add(filler, filler.max_stack)
	m.direction_override = Vector2.RIGHT
	for i in 6:
		m.swing(m.selected_pickaxe())
	check(not world.context.terrain.is_solid(Vector2i(4, 1)), "ore rock broken")
	check_eq(inv.count(ore), 0, "no room in the inventory")
	check_eq(m.ground_items.total(ore), 1, "ore lies on the floor")
	check(world.hud.hint_text().contains("dropped"), "hint says it was dropped")
	# Walking over it with a full inventory leaves it there.
	var r := world.rascal
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(40)
	r.move_intent_override = Vector2.ZERO
	check_eq(m.ground_items.total(ore), 1, "still on the floor while full")
	# Make room and walk back over it.
	inv.remove(filler, filler.max_stack)
	var collected: Array = []
	var cb := func(id: StringName, qty: int, _p: Vector2) -> void: collected.append([id, qty])
	Events.item_collected.connect(cb)
	r.move_intent_override = Vector2.LEFT
	await physics_frames(40)
	r.move_intent_override = Vector2.ZERO
	Events.item_collected.disconnect(cb)
	check_eq(inv.count(ore), 1, "picked up once there is room")
	check_eq(m.ground_items.total(ore), 0, "floor is clear")
	check_eq(collected, [[&"copper_ore", 1]], "item_collected on pickup")
	await _cleanup()


func test_dig_through_and_walk() -> void:
	_make_world([
		"#########",
		"#.S#....#",
		"#########",
	])
	var m := _mining()
	var r := world.rascal
	m.direction_override = Vector2.RIGHT
	m.hold_override = true
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(150)
	m.hold_override = false
	check(not world.context.terrain.is_solid(Vector2i(3, 1)), "tunnel dug")
	check(Grid.world_to_cell(r.global_position).x >= 4, "walked through the new tunnel (cell %s)" % Grid.world_to_cell(r.global_position))
	await _cleanup()
