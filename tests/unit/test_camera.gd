extends TestCase
## The world camera (actors/rascal/follow_camera.gd): the close-up zoom where Rascal fills the
## screen (Stalker, 2026-12-17), and holding Ctrl to look around, snapping back on release.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
const ROOM := [
	"##############################",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#..............S.............#",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"##############################",
]

var world: World


func _make_world(kind: StringName) -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROOM), LEGEND)
	for y in ROOM.size():
		var x: int = ROOM[y].find("S")
		if x >= 0:
			map.metadata["spawn_cell"] = Vector2i(x, y)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	return world


func _teardown() -> void:
	for a in [&"camera_look", &"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)
	if world != null:
		world.free()
		world = null
	CharacterSprites.use_detail = false
	CharacterSprites.actor_scale = 1.0
	await get_tree().process_frame


func _vp() -> Vector2:
	return world.camera.get_viewport_rect().size


## Zooms all the way in and lets the zoom settle.
func _close_up() -> void:
	world.camera.zoom_to_closest()
	await physics_frames(90)


func _check_fills(label: String) -> void:
	var cam := world.camera
	var body := cam.target_body_height()
	check(body > 10.0, "%s: Rascal's body is measured (%.1f world px)" % [label, body])
	var on_screen := body * cam.zoom.y
	check_near(on_screen / _vp().y, 1.0, 0.02, "%s: at the closest zoom Rascal is the screen's height (%.0f of %.0f px)" % [label, on_screen, _vp().y])
	# Centred on his middle, not his feet, so all of him is on screen.
	var mid := world.rascal.global_position - Vector2(0.0, body * 0.5)
	check(cam.global_position.distance_to(mid) < 1.0, "%s: centred on his body (%s vs %s)" % [label, cam.global_position, mid])


func test_close_up_fills_the_screen_with_rascal_in_the_cave() -> void:
	_make_world(&"underground")
	await physics_frames(3)
	var cam := world.camera
	check(CharacterSprites.use_detail and is_equal_approx(cam.zoom_factor, DScaleDemo.SPACING), "D-scale is on in the cave")
	var old_max := 3.0 * cam.view_scale * cam.zoom_factor
	var lv := cam.levels()
	check(lv.size() > cam.zoom_levels.size(), "close-up levels past the old closest (%s)" % [lv])
	for i in range(1, lv.size()):
		check(lv[i] > lv[i - 1], "levels keep getting closer")
		if i >= cam.zoom_levels.size():
			check(lv[i] / lv[i - 1] < 1.6, "close-up steps stay even (x%.2f)" % (lv[i] / lv[i - 1]))
	await _close_up()
	check(cam.zoom.x > old_max * 4.0, "far closer than before (%.1f vs %.1f)" % [cam.zoom.x, old_max])
	_check_fills("cave")
	# The wheel can't go further, and zooming out walks back through the levels to the old ones.
	cam.step_zoom(1)
	check_near(cam.current_zoom_level(), lv[lv.size() - 1] * cam.view_scale * cam.zoom_factor, 0.001, "nothing closer than full screen")
	cam.step_zoom(-(lv.size() - cam.zoom_levels.size()))
	check_near(cam.current_zoom_level(), old_max, 0.001, "back at the old closest zoom")
	await physics_frames(90)
	check(cam.global_position.distance_to(world.rascal.global_position) < 1.0, "at ordinary zooms the view is on his feet again")
	# Sight for gameplay (seen or ambushed) is never cut down by a close-up.
	cam.zoom_to_closest()
	await physics_frames(90)
	var vis := get_tree().get_first_node_in_group(&"visibility")
	if vis != null:
		var half := _vp() / (2.0 * cam.default_zoom_level() * Grid.TILE_SIZE)
		check(vis.sight_extent() >= half.length(), "close-up keeps the default zoom's sight (%.1f)" % vis.sight_extent())
	await _teardown()


func test_close_up_fills_the_screen_without_d_scale() -> void:
	_make_world(&"test")
	await physics_frames(3)
	check(not CharacterSprites.use_detail, "plain sprites outside the cave")
	await _close_up()
	_check_fills("plain")
	await _teardown()


func test_ctrl_pans_the_view_and_rascal_stays_put_then_snaps_back() -> void:
	_make_world(&"test")
	await physics_frames(30)
	var cam := world.camera
	var r := world.rascal
	var vp := _vp()
	cam.mouse_override = vp * 0.5  # mouse in the middle: no edge pan
	var start := r.global_position
	check(cam.global_position.distance_to(start) < 1.0, "the view starts on Rascal")
	Input.action_press(&"camera_look")
	Input.action_press(&"move_right")
	await physics_frames(20)
	check(cam.is_looking(), "holding Ctrl looks around")
	check(cam.look_offset.x > 20.0, "D (move right) pans the view right (%.1f)" % cam.look_offset.x)
	check(absf(cam.look_offset.y) < 0.01, "and only right")
	check(r.global_position.distance_to(start) < 0.5, "Rascal does not move while the keys pan (%s)" % (r.global_position - start))
	check(r.velocity.length() < 0.5, "and is not walking")
	check(cam.global_position.distance_to(start + cam.look_offset) < 1.0, "the view is where the look offset says")
	Input.action_release(&"move_right")
	# The screen edge pans too: mouse at the top edge.
	var before := cam.look_offset
	cam.mouse_override = Vector2(vp.x * 0.5, 2.0)
	await physics_frames(10)
	check(cam.look_offset.y < before.y - 10.0, "mouse at the top edge pans up (%s)" % cam.look_offset)
	check_near(cam.look_offset.x, before.x, 0.01, "and not sideways")
	# Held long enough, it stops at the limit and the map edge.
	cam.mouse_override = Vector2(vp.x - 1.0, 1.0)
	await physics_frames(240)
	var limit := vp / cam.default_zoom_level() * cam.look_range_screens
	check(absf(cam.look_offset.x) <= limit.x + 0.01 and absf(cam.look_offset.y) <= limit.y + 0.01, "capped at %.1f screens (%s)" % [cam.look_range_screens, cam.look_offset])
	var map_rect := world.context.terrain.world_rect()
	check(map_rect.grow(0.01).has_point(cam.global_position), "never past the map edge (%s in %s)" % [cam.global_position, map_rect])
	check(r.global_position.distance_to(start) < 0.5, "Rascal still where he was")
	# Release: the view eases back onto him in look_return_time.
	cam.mouse_override = vp * 0.5
	var far := cam.look_offset.length()
	Input.action_release(&"camera_look")
	await physics_frames(2)
	check(not cam.is_looking(), "released")
	var mid := cam.look_offset.length()
	check(mid > 0.0 and mid < far, "eases back, not a jump (%.1f of %.1f)" % [mid, far])
	await physics_frames(int(ceil(cam.look_return_time * Engine.physics_ticks_per_second)) + 2)
	check_eq(cam.look_offset, Vector2.ZERO, "back on Rascal")
	check(cam.global_position.distance_to(r.global_position) < 1.0, "the view snapped back onto him")
	# Without Ctrl the same key walks him again.
	Input.action_press(&"move_right")
	await physics_frames(10)
	check(r.global_position.x > start.x + 2.0, "without Ctrl, D walks Rascal")
	await _teardown()


func test_ctrl_does_nothing_while_a_station_has_his_controls() -> void:
	_make_world(&"test")
	await physics_frames(5)
	var cam := world.camera
	cam.mouse_override = _vp() * 0.5
	world.rascal.input_enabled = false
	Input.action_press(&"camera_look")
	Input.action_press(&"move_right")
	await physics_frames(10)
	check(not cam.is_looking(), "no looking around while his controls are taken")
	check_eq(cam.look_offset, Vector2.ZERO, "the view stays on him")
	world.rascal.input_enabled = true
	await _teardown()
