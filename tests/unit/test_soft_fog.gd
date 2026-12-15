extends TestCase
## Soft lighting and fog edges (Stalker, 2026-12-15: "change the lighting to not display to the
## player in squares"). Sight stays per cell; only the drawing is smooth. These check the fog's
## soft_sample(), the GDScript mirror of fog.gdshader: the light fades smoothly with distance
## (no step at a cell border), follows the light's circle rather than the cells, never shows
## anything inside a hidden cell, and memory fades softly into the never-seen dark.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
## An open hall with a pillar east of the spawn (row 8) and rock all round.
const ROWS := [
	"##########################",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#.....S.....##...........#",
	"#...........##...........#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"##########################",
]
const SPAWN := Vector2i(6, 8)

var world: World


func _make_world(kind: StringName = &"underground") -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = SPAWN
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)


func _teardown() -> void:
	if world != null:
		world.free()
		world = null
	await get_tree().process_frame


func _lighting() -> Node:
	return get_tree().get_first_node_in_group(&"lighting")


func _vis() -> Node:
	return get_tree().get_first_node_in_group(&"visibility")


## Only Rascal's lantern lights the hall (the cave dressing hangs torches even in a test map).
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
	_vis().fog.refresh_lights()


## Rascal stands at the centre of `cell`, lights and sight brought up to date.
func _stand(cell: Vector2i) -> void:
	world.rascal.global_position = Grid.cell_to_world(cell)
	await physics_frames(2)
	_only_the_lantern()


func _seen(p: Vector2) -> float:
	return _vis().fog.soft_sample(p).x


func _memory(p: Vector2) -> float:
	return _vis().fog.soft_sample(p).y


func test_light_varies_smoothly_between_cell_centres() -> void:
	_make_world()
	await physics_frames(2)
	await _stand(SPAWN)
	var eye := world.rascal.global_position
	var t := float(Grid.TILE_SIZE)
	# Walk north from Rascal one pixel at a time, across six cell borders (open floor all the way).
	var prev := _seen(eye)
	var biggest_step := 0.0
	var drops := 0
	for i in range(1, int(6.5 * t)):
		var v := _seen(eye + Vector2(0, -i))
		biggest_step = maxf(biggest_step, absf(v - prev))
		if v < prev - 0.0001:
			drops += 1
		elif v > prev + 0.0001:
			check(false, "the light never brightens walking away from the lantern (%.3f -> %.3f at %d px)" % [prev, v, i])
			break
		prev = v
	check(biggest_step < 0.03, "no step anywhere along the way: largest change per pixel %.4f" % biggest_step)
	check(drops > int(1.5 * t), "it fades over many pixels, not in one jump (%d)" % drops)
	# At each cell border the two sides match; between two cell centres the value moves.
	for k in range(1, 6):
		var border_y := (float(SPAWN.y) - k + 1.0) * t  # top edge of the k-th cell north
		var inside := _seen(Vector2(eye.x, border_y + 0.25))
		var outside := _seen(Vector2(eye.x, border_y - 0.25))
		check(absf(inside - outside) < 0.01, "no hard step at the border %d tiles north (%.3f vs %.3f)" % [k, inside, outside])
	var c4 := _seen(Grid.cell_to_world(SPAWN + Vector2i(0, -4)))
	var c5 := _seen(Grid.cell_to_world(SPAWN + Vector2i(0, -5)))
	var mid := _seen(Grid.cell_to_world(SPAWN + Vector2i(0, -4)) + Vector2(0, -t * 0.5))
	check(c4 > mid and mid > c5, "between two cell centres the light falls off steadily (%.3f > %.3f > %.3f)" % [c4, mid, c5])
	await _teardown()


func test_the_lit_area_is_the_lights_circle_not_its_cells() -> void:
	_make_world()
	await physics_frames(2)
	await _stand(SPAWN)
	var eye := world.rascal.global_position
	var t := float(Grid.TILE_SIZE)
	var radius: float = _lighting().lantern.light_radius_tiles()
	# The same distance in several directions (all open floor, away from the pillar) gives the
	# same brightness, wherever the point falls inside its cell.
	var d := radius * 0.75 * t
	var values: Array[float] = []
	for deg in [-90.0, -135.0, -160.0, 100.0, 135.0, 170.0]:
		values.append(_seen(eye + Vector2.from_angle(deg_to_rad(deg)) * d))
	var lo: float = values.min()
	var hi: float = values.max()
	check(lo > 0.05 and hi < 0.95, "that distance is in the soft edge of the light (%s)" % [values])
	check(hi - lo < 0.02, "the soft edge is round: equal at equal distance (%s)" % [values])
	# Well inside the light everything shows; past its reach nothing does.
	check(_seen(eye + Vector2(0, -1.5 * t)) > 0.99, "fully seen close to the lantern")
	check(_seen(eye + Vector2(-radius - 0.5, 0) * t) == 0.0, "nothing past the lantern's reach")
	await _teardown()


func test_nothing_shows_inside_a_hidden_cell() -> void:
	_make_world()
	await physics_frames(2)
	await _stand(SPAWN)
	var vis: VisibilityMap = _vis().vis
	var hidden := 0
	var seen_hidden := 0
	var unseen_memory := 0
	for y in range(-1, ROWS.size() + 1):
		for x in range(-1, ROWS[0].length() + 1):
			var c := Vector2i(x, y)
			if vis.is_visible(c):
				continue
			hidden += 1
			for sy in 5:
				for sx in 5:
					var p := (Vector2(c) + Vector2(0.02 + sx * 0.24, 0.02 + sy * 0.24)) * Grid.TILE_SIZE
					var s: Vector2 = _vis().fog.soft_sample(p)
					if s.x > 0.0:
						seen_hidden += 1
					if not vis.is_explored(c) and s.y > 0.0:
						unseen_memory += 1
	check(hidden > 50, "plenty of hidden cells round the lantern (%d)" % hidden)
	check_eq(seen_hidden, 0, "no point inside a hidden cell shows the live world")
	check_eq(unseen_memory, 0, "no point inside a never-seen cell shows memory: it is fully dark")
	# The pillar hides the cells straight behind it from Rascal's eye; their edge is soft too.
	var behind := SPAWN + Vector2i(8, 0)
	check(not vis.is_visible(behind), "the cell behind the pillar is hidden")
	await _teardown()


func test_fog_edges_are_soft_where_sight_ends() -> void:
	_make_world()
	await physics_frames(2)
	await _stand(SPAWN)
	var vis: VisibilityMap = _vis().vis
	var t := float(Grid.TILE_SIZE)
	# Find a visible open cell with a hidden open cell to its east (the light's far edge).
	var edge := Vector2i(-1, -1)
	for x in range(SPAWN.x, ROWS[0].length()):
		var c := Vector2i(x, SPAWN.y + 2)
		if vis.is_visible(c) and not vis.is_visible(c + Vector2i(1, 0)):
			edge = c
			break
	check(edge.x >= 0, "the light ends somewhere east of Rascal")
	if edge.x >= 0:
		var border := (edge.x + 1.0) * t
		var y := (edge.y + 0.5) * t
		check(_seen(Vector2(border - 1.0, y)) < 0.05, "a pixel short of the hidden cell is almost dark")
		check_eq(_seen(Vector2(border + 1.0, y)), 0.0, "and the hidden cell is dark")
	# Walk away: the old spot is remembered; memory fades softly into the never-seen dark.
	await _stand(Vector2i(20, 8))
	var mem_inside := _memory(Grid.cell_to_world(SPAWN))
	check(vis.get_state(SPAWN) == VisibilityMap.REMEMBERED, "the spawn is remembered")
	check(mem_inside > 0.99, "memory shows fully inside the remembered area (%.3f)" % mem_inside)
	var last := Vector2i(-1, -1)
	for x in range(SPAWN.x, -2, -1):
		var c := Vector2i(x, SPAWN.y)
		if vis.is_explored(c) and not vis.is_explored(c + Vector2i(-1, 0)):
			last = c
			break
	if last.x >= 0 and not vis.terrain.blocks_vision(last + Vector2i(-1, 0)):
		var bx := float(last.x) * t
		var y := (last.y + 0.5) * t
		check(_memory(Vector2(bx + 1.0, y)) < 0.05, "memory fades out at the never-seen edge")
		check(_memory(Vector2(bx + 0.5 * t, y)) > 0.05 and _memory(Vector2(bx + 0.5 * t, y)) < 0.95, "with a soft gradient across the cell")
	await _teardown()


func test_shader_follows_the_lights_and_rascal_always_shows() -> void:
	_make_world()
	await physics_frames(2)
	await _stand(SPAWN)
	var fog: FogRenderer = _vis().fog
	check(fog.light_field != null, "underground, the fog draws the lights' reach")
	check_eq(fog.shader_lights().size(), 1, "only the lantern is on: one light sent to the shader")
	check_eq(fog.material.get_shader_parameter(&"light_count"), 1, "the shader is told so")
	# Lantern shut, no light anywhere: Rascal's own cell is still seen, as a soft disc.
	_lighting().toggle_lantern()
	await physics_frames(2)
	_vis().refresh()
	fog.refresh_lights()
	check_eq(fog.shader_lights().size(), 0, "no lights on")
	var feet := world.rascal.global_position
	check(_seen(feet) > 0.99, "Rascal's feet show")
	check(_seen(feet + Vector2(0, -0.45 * Grid.TILE_SIZE)) < 0.6, "the disc fades towards his cell's edge")
	check_eq(_seen(feet + Vector2(Grid.TILE_SIZE * 1.5, 0)), 0.0, "and nothing beyond it")
	await _teardown()


func test_without_light_rules_only_sight_shapes_the_fog() -> void:
	_make_world(&"sandbox")
	await physics_frames(2)
	var fog: FogRenderer = _vis().fog
	check(fog.light_field == null, "no lighting on a sandbox map: the fog is sight alone")
	world.rascal.global_position = Grid.cell_to_world(SPAWN)
	await physics_frames(2)
	check(_seen(Grid.cell_to_world(SPAWN + Vector2i(-3, -3))) > 0.99, "open floor in sight shows fully")
	await _teardown()


func test_actor_shadow_fades_out_at_the_edge_of_a_light() -> void:
	_make_world()
	await physics_frames(2)
	await _stand(SPAWN)
	_lighting().toggle_lantern()
	var combat := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), SPAWN + Vector2i(0, 4))
	await physics_frames(2)
	if runt.has_meta(&"lantern"):
		runt.get_meta(&"lantern").doused = true
	var lamp := PointLightSource.new(5.0, 30.0)
	world.add_child(lamp)
	var shadows: ActorShadowLayer = _lighting().shadows
	var alphas: Array[float] = []
	for d in [2.0, 3.6, 4.2, 4.8]:
		lamp.position = runt.global_position + Vector2(-d * Grid.TILE_SIZE, 0)
		await physics_frames(2)
		var cast := shadows.shadows_for(runt.shadow_caster_info())
		var a := 0.0
		for s in cast:
			if s.light == lamp:
				a = s.alpha
		alphas.append(a)
	check(alphas[0] > alphas[1] and alphas[1] > alphas[2] and alphas[2] > alphas[3], "the shadow fades out towards the light's reach (%s)" % [alphas])
	check(alphas[3] < 0.05, "almost gone at its very edge (%s)" % [alphas])
	await _teardown()
