extends TestCase
## S02: the minimap on the approved I1 ring, I2 backing and vignette and I3 markers, and the quest
## tracker on the J1 backing.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"##################",
	"#........#.......#",
	"#........#.......#",
	"##################",
]
const SPAWN := Vector2i(2, 1)

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	BountyLedger.reset_persistent()
	CombatFeature.natural_spawns = false
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = SPAWN
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _minimap() -> Minimap:
	return world.hud.find_child("Minimap", true, false) as Minimap


func _kinds(mm: Minimap) -> Array:
	return MinimapMarkers.gather(mm).map(func(m: Dictionary) -> StringName: return m.kind)


func test_minimap_layers_use_the_approved_art() -> void:
	_make_world()
	await physics_frames(3)
	var mm := _minimap()
	check(mm != null, "minimap present")
	if mm == null:
		await _cleanup()
		return
	check_eq(mm.size, Vector2(UiTokens.MINIMAP_RING_DISPLAY, UiTokens.MINIMAP_RING_DISPLAY), "ring-sized control")
	check(UiTheme.tex(UiTokens.MINIMAP_BORDER) != null and UiTheme.tex(UiTokens.MINIMAP_BACKING) != null
			and UiTheme.tex(UiTokens.MINIMAP_VIGNETTE) != null, "I1 and I2 art found")
	var cells := mm.get_node_or_null(^"Cells") as CanvasItem
	var overlay := mm.get_node_or_null(^"Overlay") as CanvasItem
	check(cells != null and cells.use_parent_material, "map cells share the disc clip")
	check(overlay != null and overlay.use_parent_material, "vignette and markers share the disc clip")
	check(not (mm.get_node(^"Border") as CanvasItem).use_parent_material, "ring is not clipped")
	check_eq(mm.disc_rect().size, Vector2(UiTokens.MINIMAP_DISC, UiTokens.MINIMAP_DISC), "264 px disc")
	for kind in [&"player", &"quest", &"turnin", &"exit", &"captive"]:
		var t := Minimap.marker_texture(kind)
		check(t != null and t.get_size() == Vector2(16, 16), "%s marker at 16 px" % kind)
	await _cleanup()


func test_player_arrow_turns_with_facing() -> void:
	_make_world()
	await physics_frames(3)
	var mm := _minimap()
	world.rascal.move_intent_override = Vector2.RIGHT
	await _settle_arrow()
	check(absf(angle_difference(mm.player_angle, PI * 0.5)) < 0.05, "right: arrow points east (%.2f)" % mm.player_angle)
	world.rascal.move_intent_override = Vector2.UP
	await _settle_arrow()
	check(absf(angle_difference(mm.player_angle, 0.0)) < 0.05, "up: arrow points north (%.2f)" % mm.player_angle)
	world.rascal.move_intent_override = null
	await _cleanup()


## The arrow eases toward the facing at a fixed turn rate per second, so wait on game time,
## not a frame count: headless frames can be far shorter than 1/60 s under load.
func _settle_arrow() -> void:
	var waited := 0.0
	while waited < 1.5:
		await get_tree().process_frame
		waited += get_process_delta_time()


func test_quest_targets_show_only_while_in_sight() -> void:
	_make_world()
	await physics_frames(3)
	var mm := _minimap()
	var f: CombatFeature = get_tree().get_first_node_in_group(&"combat")
	f.spawn_enemy(f.enemy_def(&"runt"), Vector2i(5, 2))
	f.spawn_enemy(f.enemy_def(&"runt"), Vector2i(14, 2))  # behind the wall: never seen
	await physics_frames(3)
	var kinds := _kinds(mm)
	check_eq(kinds.count(&"quest"), 1, "one quest star: the runt in sight (%s)" % [kinds])
	var star: Dictionary = MinimapMarkers.gather(mm).filter(func(m: Dictionary) -> bool: return m.kind == &"quest")[0]
	var p := mm.world_to_minimap(star.pos)
	check(mm.disc_rect().has_point(p), "star inside the disc")
	await _cleanup()


func test_quest_tracker_sits_on_the_j1_backing() -> void:
	_make_world()
	await physics_frames(3)
	await get_tree().process_frame
	var qt := world.hud.quest_tracker
	check(qt.visible, "tracker shown")
	check(UiTheme.tex(UiTokens.QUEST_TRACKER_BACKING) != null, "J1 art found")
	check(is_equal_approx(qt.size.x, UiTokens.QUEST_TRACKER_WIDTH), "tracker width %.0f" % qt.size.x)
	var mm := _minimap()
	check(absf(qt.get_global_rect().end.x - mm.get_global_rect().end.x) < 1.0, "right edges line up")
	var title := qt.find_child("Column", true, false) as Control
	check(title != null and title.position.y >= UiTokens.QUEST_TRACKER_PAD[1] - 0.5, "text starts under the hairline")
	await _cleanup()
