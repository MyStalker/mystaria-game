extends TestCase
## Live lighting (features/lighting): the light field, sight that needs light, the carried
## lantern (hung at the belt since R4, no hand) and its L shutter, enemies that need light to notice Rascal, and projected actor
## shadows for Rascal and the runt.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "$": &"iron_ore_rock", "S": &"floor" }
## A long hall with a stub wall in the middle of row 2 and a closed pocket behind it.
const ROWS := [
	"######################",
	"#....................#",
	"#.S........#.........#",
	"#..........#.........#",
	"#....................#",
	"######################",
]

var world: World


func _map(rows: Array) -> TerrainMap:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	for y in rows.size():
		var x: int = rows[y].find("S")
		if x >= 0:
			map.metadata["spawn_cell"] = Vector2i(x, y)
	return map


func _make_world(kind: StringName = &"underground") -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(_map(ROWS), kind)
	return world


## Puts out every light but Rascal's lantern (the cave dressing hangs torches even in a test map).
func _only_the_lantern() -> void:
	for n in get_tree().get_nodes_in_group(&"light_source"):
		if n is CarriedLantern:
			continue
		if n is EnemyLantern:
			n.doused = true
		elif n.has_method("set_on"):
			n.set_on(false)
		else:
			n.on = false
	_lighting().update_now()
	_vis().refresh()


func _lighting() -> Node:
	return get_tree().get_first_node_in_group(&"lighting")


func _vis() -> Node:
	return get_tree().get_first_node_in_group(&"visibility")


func _teardown() -> void:
	if world != null:
		world.free()
		world = null
	await get_tree().process_frame


func _center(cell: Vector2i) -> Vector2:
	return Grid.cell_to_world(cell)


# --- Simulation ----------------------------------------------------------------------------

func test_light_field_lights_inside_radius_and_walls_block_it() -> void:
	var map := _map(ROWS)
	var field := LightField.new(map)
	var lamp := PointLightSource.new(4.0)
	lamp.position = _center(Vector2i(9, 2))
	field.update([lamp])
	check(field.is_lit(Vector2i(9, 2)), "the lamp's own cell is lit")
	check(field.is_lit(Vector2i(7, 2)), "two tiles away is lit")
	check(field.level_at(Vector2i(9, 2)) > field.level_at(Vector2i(6, 2)), "light falls off with distance")
	check(not field.is_lit(Vector2i(2, 2)), "seven tiles away is dark")
	check(field.is_lit(Vector2i(11, 2)), "the stub wall's face toward the lamp is lit")
	check(not field.is_lit(Vector2i(12, 2)), "the cell right behind the stub wall stays dark")
	lamp.on = false
	field.update([lamp])
	check(not field.is_lit(Vector2i(9, 2)), "a light switched off lights nothing")
	lamp.free()


func test_light_field_follows_mining() -> void:
	var map := _map(ROWS)
	var field := LightField.new(map)
	var lamp := PointLightSource.new(4.0)
	lamp.position = _center(Vector2i(10, 2))
	field.update([lamp])
	check(not field.is_lit(Vector2i(12, 2)), "dark behind the wall before digging")
	map.set_terrain(Vector2i(11, 2), &"floor")
	field.update([lamp])
	check(field.is_lit(Vector2i(12, 2)), "the dug hole lets the light through")
	lamp.free()


# --- In the world --------------------------------------------------------------------------

# R4 lantern (Stalker: "you don't need an off hand slot for it"): the lantern is carried in the
# pack and hangs at the belt; the off hand starts empty.
func test_rascal_starts_with_a_lit_lantern_at_the_belt() -> void:
	_make_world()
	await physics_frames(2)
	var tools: ToolBelt = world.context.tools
	check(tools.carried_lantern(world.context.inventory) != null, "the oil lantern is carried")
	check(tools.off_hand == null, "not in the off hand")
	check(tools.lit_lantern(world.context.inventory) != null, "and it starts lit")
	check(world.rascal.find_child("CarriedLantern", false, false) != null, "Rascal carries the lantern")
	check(_lighting() != null, "lighting runs underground")
	await _teardown()
	_make_world(&"hub")
	await physics_frames(2)
	check(_lighting() == null, "no live lighting on the hub")
	await _teardown()


func test_sight_needs_light_and_the_shutter_hides_tiles() -> void:
	_make_world()
	await physics_frames(2)
	_only_the_lantern()
	await physics_frames(2)
	var vis := _vis()
	var lighting := _lighting()
	check(vis.is_cell_visible(Vector2i(4, 2)), "lit by the lantern: seen")
	check(not vis.is_cell_visible(Vector2i(9, 2)), "in line of sight but dark: not seen")
	lighting.toggle_lantern()
	await physics_frames(2)
	check(world.context.tools.lit_lantern(world.context.inventory) == null, "the shutter closed")
	check(not vis.is_cell_visible(Vector2i(4, 2)), "lantern shut: the tile beside him is dark")
	check(vis.is_cell_visible(world.context.terrain.metadata["spawn_cell"]), "his own tile is always seen")
	# A light elsewhere lights its own patch, and Rascal sees it from the dark.
	var lamp := PointLightSource.new(2.0)
	lamp.position = _center(Vector2i(8, 2))
	world.add_child(lamp)
	await physics_frames(2)
	check(vis.is_cell_visible(Vector2i(8, 2)), "a lit patch across the dark is seen")
	check(not vis.is_cell_visible(Vector2i(5, 2)), "the dark between stays unseen")
	lighting.toggle_lantern()
	await physics_frames(2)
	check(vis.is_cell_visible(Vector2i(4, 2)), "shutter open again: seen")
	await _teardown()


# R4 lantern: the lantern is a carried item now, so it goes out when it leaves the pack (it was
# "taken off the off hand" before).
func test_a_lantern_that_leaves_the_pack_puts_out_its_light() -> void:
	_make_world()
	await physics_frames(2)
	_only_the_lantern()
	var inv := world.context.inventory
	var item := world.context.tools.carried_lantern(inv)
	check(item != null and item.id == &"oil_lantern", "carrying the lantern")
	inv.remove(item, 1)
	await physics_frames(2)
	check(not _lighting().is_cell_lit(Vector2i(3, 2)), "no lantern, no light")
	inv.add(item, 1)
	await physics_frames(2)
	check(_lighting().is_cell_lit(Vector2i(3, 2)), "carried again, lit again")
	await _teardown()


func test_enemies_need_light_to_notice_rascal() -> void:
	_make_world()
	await physics_frames(2)
	var combat := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	_only_the_lantern()
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(4, 2))
	await physics_frames(1)
	# This test is about Rascal's light; the runt's own lantern is tested in test_lamps_fire.gd.
	(runt.get_meta(&"lantern") as EnemyLantern).doused = true
	_lighting().toggle_lantern()
	await physics_frames(20)
	check_eq(runt.get_meta(&"notice", 0.0), 0.0, "Rascal in the dark: the runt does not notice him")
	check(not runt.combatant.aware, "and is not aware")
	_lighting().toggle_lantern()
	await physics_frames(6)
	check(runt.get_meta(&"notice", 0.0) > 0.0 or runt.combatant.aware, "lantern lit: the runt starts noticing him")
	await _teardown()


func test_shadows_fall_away_from_each_light_for_rascal_and_the_runt() -> void:
	_make_world()
	await physics_frames(2)
	_only_the_lantern()
	_lighting().toggle_lantern()  # only the test lamps light the scene
	var combat := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(7, 3))
	var lamp := PointLightSource.new(5.0, 30.0)
	lamp.position = _center(Vector2i(5, 3))
	world.add_child(lamp)
	await physics_frames(3)
	var shadows: ActorShadowLayer = _lighting().shadows
	check(runt.is_in_group(&"casts_shadow"), "the runt casts shadows")
	check(world.rascal.is_in_group(&"casts_shadow"), "Rascal casts shadows")
	var cast := shadows.shadows_for(runt.shadow_caster_info())
	check_eq(cast.size(), 1, "one light reaches the runt, one shadow")
	if cast.size() == 1:
		check(cast[0].dir.x > 0.9, "light on his left: the shadow falls to the right (%s)" % cast[0].dir)
		check(cast[0].alpha > 0.0 and cast[0].alpha < 0.8, "soft, never black (%.2f)" % cast[0].alpha)
	# Walk the light past him: the shadow swings round, it does not just flip.
	var angles: Array[float] = []
	for x in [5.0, 6.5, 7.5, 8.5, 10.0]:
		lamp.position = Vector2(x, 2.2) * Grid.TILE_SIZE
		await physics_frames(2)
		var c := shadows.shadows_for(runt.shadow_caster_info())
		if c.size() > 0:
			angles.append(c[0].dir.angle())
	check_eq(angles.size(), 5, "the runt is lit from every spot")
	if angles.size() == 5:
		check(angles[0] < angles[2] and angles[2] < angles[4], "the shadow sweeps steadily (%s)" % [angles])
		check(absf(angles[2] - PI / 2.0) < 0.8, "light behind him: the shadow falls toward the camera")
	# Two lights: two shadows, each away from its own light.
	var lamp2 := PointLightSource.new(5.0, 30.0)
	lamp2.position = _center(Vector2i(9, 3))
	lamp.position = _center(Vector2i(5, 3))
	world.add_child(lamp2)
	await physics_frames(3)
	var both := shadows.shadows_for(runt.shadow_caster_info())
	check_eq(both.size(), 2, "two lights, two shadows")
	if both.size() == 2:
		check(both[0].dir.x * both[1].dir.x < 0.0, "they fall to opposite sides")
	# A dead runt casts no shadow.
	runt.combatant.state = Combatant.State.DEAD
	check(runt.shadow_caster_info().is_empty(), "the fallen cast none")
	await _teardown()


## Every drawn piece of a shadow, nudged a hair toward its own centre, sits in a cell it may cover.
func _pieces_off_walls(polys: Array, terrain: TerrainMap, dir: Vector2) -> bool:
	for poly: PackedVector2Array in polys:
		var mid := Vector2.ZERO
		for p in poly:
			mid += p
		mid /= poly.size()
		for p in poly:
			var cell := Grid.world_to_cell(p.lerp(mid, 0.02))
			if not ActorShadowLayer.shadow_may_cover(terrain, cell, dir):
				return false
	return true


func test_walls_stop_shadows_sideways_and_far_faces_take_them_only_from_the_south() -> void:
	_make_world()
	await physics_frames(2)
	_only_the_lantern()
	_lighting().toggle_lantern()
	var combat := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	# The stub wall is (11, 2)-(11, 3), one cell thick, floor on both sides. The runt stands just
	# west of it with a lamp further west: his shadow is thrown east, straight at the wall.
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(10, 3))
	var lamp := PointLightSource.new(5.0, 30.0)
	lamp.position = _center(Vector2i(8, 3))
	world.add_child(lamp)
	await physics_frames(3)
	var shadows: ActorShadowLayer = _lighting().shadows
	var terrain: TerrainMap = world.context.terrain
	check(shadows.clip_to_walls, "walls clip shadows by default")
	var info := runt.shadow_caster_info()
	var cast := shadows.shadows_for(info)
	check_eq(cast.size(), 1, "one light, one shadow")
	if cast.size() == 1:
		var s: Dictionary = cast[0]
		check(s.dir.x > 0.9, "thrown east, at the wall (%s)" % s.dir)
		var wall_x := 11.0 * Grid.TILE_SIZE
		var reach: float = (info.feet as Vector2).x + s.length
		check(reach > (wall_x + Grid.TILE_SIZE), "unclipped it would cross the wall onto the far floor")
		var g := shadows.shadow_geometry(info, s)
		check(g.cut < wall_x - (info.feet as Vector2).x + 0.5, "cut where it meets the wall (%.1f)" % g.cut)
		check(not (g.polygons as Array).is_empty(), "the part on the floor is still drawn")
		check(_pieces_off_walls(g.polygons, terrain, s.dir), "no piece lies on the wall cells")
		var max_x := -INF
		for poly: PackedVector2Array in g.polygons:
			for p in poly:
				max_x = maxf(max_x, p.x)
		check(max_x <= wall_x + 0.01, "nothing reaches into or past the wall (%.1f vs %.1f)" % [max_x, wall_x])
		# The same shadow with clipping off runs over the wall (the old look).
		shadows.clip_to_walls = false
		var raw := shadows.shadow_geometry(info, s)
		var raw_max := -INF
		for p in (raw.polygons[0] as PackedVector2Array):
			raw_max = maxf(raw_max, p.x)
		check(raw_max > wall_x + Grid.TILE_SIZE, "unclipped, it ran past the wall")
		shadows.clip_to_walls = true
	# Thrown north (lamp south of him) against the far wall: it climbs the face in row 0, no further.
	runt.combatant.state = Combatant.State.DEAD  # casts nothing from here on
	await physics_frames(1)
	var runt2 := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(5, 1))
	lamp.position = _center(Vector2i(5, 4))
	await physics_frames(3)
	var info2 := runt2.shadow_caster_info()
	var north := shadows.shadows_for(info2)
	check_eq(north.size(), 1, "one light, one shadow (north)")
	if north.size() == 1:
		var s2: Dictionary = north[0]
		check(s2.dir.y < -0.9, "thrown north, away from the camera (%s)" % s2.dir)
		var g2 := shadows.shadow_geometry(info2, s2)
		var min_y := INF
		for poly: PackedVector2Array in g2.polygons:
			for p in poly:
				min_y = minf(min_y, p.y)
		check(min_y < float(Grid.TILE_SIZE) - 1.0, "it runs up the far-wall face in row 0 (%.1f)" % min_y)
		check(min_y >= -0.01, "and stops at the top of the face (%.1f)" % min_y)
		check(_pieces_off_walls(g2.polygons, terrain, s2.dir), "no piece on rock behind the face")
		# The same face never takes a shadow thrown sideways.
		check(not ActorShadowLayer.shadow_may_cover(terrain, Vector2i(5, 0), Vector2(1, 0)), "faces refuse sideways shadows")
	await _teardown()
