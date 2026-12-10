extends TestCase
## Prospector: underground cone scan, surface radius scan, the feature in a real World, and the
## F5 hidden-ore overlay.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "H": &"hard_rock", "$": &"copper_ore_rock", "S": &"floor" }

## Rascal at S (5, 5). One ore tile 5 tiles east of him behind solid stone.
const BURIED_EAST := [
	"########################",
	"########################",
	"########################",
	"########################",
	"########################",
	"####...S####$###########",
	"########################",
	"########################",
	"########################",
	"########################",
	"########################",
]

var world: World


func _map(rows: Array) -> TerrainMap:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	for y in rows.size():
		var x: int = rows[y].find("S")
		if x >= 0:
			map.metadata["spawn_cell"] = Vector2i(x, y)
	return map


func _origin(map: TerrainMap) -> Vector2:
	return Grid.cell_to_world(map.metadata["spawn_cell"])


func test_cone_detects_ore_through_walls() -> void:
	var map := _map(BURIED_EAST)
	var r := ProspectorScan.scan_cone(map, _origin(map), Vector2.RIGHT, 12.0, 30.0)
	check(r.positive, "ore 5 tiles east behind stone is detected")
	check_eq(r.direction, Vector2.RIGHT, "reading points along the aim")
	check(not ProspectorScan.scan_cone(map, _origin(map), Vector2.LEFT, 12.0, 30.0).positive, "nothing to the west")
	check(not ProspectorScan.scan_cone(map, _origin(map), Vector2.UP, 12.0, 30.0).positive, "nothing to the north")
	check(not ProspectorScan.scan_cone(map, _origin(map), Vector2.RIGHT, 4.0, 30.0).positive, "out of range with a 4-tile reach")


func test_cone_width_is_respected() -> void:
	var map := _map(BURIED_EAST)
	var origin := _origin(map)
	var ore := Grid.cell_to_world(Vector2i(12, 5))
	var to_ore := (ore - origin).normalized()
	# Aim 10 degrees off the ore: inside a 30-degree cone (15 each side), outside a 16-degree one.
	var aim := to_ore.rotated(deg_to_rad(10.0))
	check(ProspectorScan.scan_cone(map, origin, aim, 12.0, 30.0).positive, "10 deg off axis, 30 deg cone: found")
	check(not ProspectorScan.scan_cone(map, origin, aim, 12.0, 16.0).positive, "10 deg off axis, 16 deg cone: missed")
	# A wider cone catches it at 20 degrees off.
	var wide := to_ore.rotated(deg_to_rad(-20.0))
	check(not ProspectorScan.scan_cone(map, origin, wide, 12.0, 30.0).positive, "20 deg off, 30 deg cone: missed")
	check(ProspectorScan.scan_cone(map, origin, wide, 12.0, 45.0).positive, "20 deg off, 45 deg cone: found")


## A positive reading carries only the aim axis, never the bearing to the ore, so the player
## can't read a hidden tile position from it.
func test_reading_does_not_reveal_ore_position() -> void:
	var map := _map(BURIED_EAST)
	var origin := _origin(map)
	var ore := Grid.cell_to_world(Vector2i(12, 5))
	var aim := (ore - origin).normalized().rotated(deg_to_rad(12.0))
	var r := ProspectorScan.scan_cone(map, origin, aim, 12.0, 30.0)
	check(r.positive, "found")
	check(r.direction.is_equal_approx(aim), "direction is the aim, not the bearing to the ore")
	check_eq(r.distance_tiles, -1.0, "no distance underground")
	var text: String = load("res://features/prospector/prospector_feature.gd").hud_text(r, ProspectorScan.Mode.UNDERGROUND)
	check(not text.contains("12") and not text.contains("tile"), "HUD text carries no coordinates or distances: '%s'" % text)


func test_terrain_is_never_mistaken_for_ore() -> void:
	var rows := BURIED_EAST.duplicate()
	rows[5] = "####...S####H###########"
	var map := _map(rows)
	check(not ProspectorScan.scan_cone(map, _origin(map), Vector2.RIGHT, 12.0, 30.0).positive, "hard rock is not ore")
	map.set_terrain(Vector2i(12, 5), &"rubble")
	check(not ProspectorScan.scan_cone(map, _origin(map), Vector2.RIGHT, 12.0, 30.0).positive, "rubble is not ore")


func test_surface_points_to_nearest_deposit() -> void:
	var map := TerrainMap.new(Vector2i(60, 60), &"floor")
	var origin := Grid.cell_to_world(Vector2i(30, 30))
	map.set_terrain(Vector2i(30, 50), &"copper_ore_rock")  # 20 tiles south
	map.set_terrain(Vector2i(38, 30), &"copper_ore_rock")  # 8 tiles east (nearest)
	var r := ProspectorScan.scan_surface(map, origin, 40.0)
	check(r.positive, "deposit found")
	check(r.direction.is_equal_approx(Vector2.RIGHT), "points east to the nearest one (got %s)" % r.direction)
	check_near(r.distance_tiles, 8.0, 0.01, "distance to nearest")
	check_eq(ProspectorScan.compass(r.direction), "east", "compass word")
	# Mine out the nearest; the next scan points south to the remaining one.
	map.set_terrain(Vector2i(38, 30), &"floor")
	r = ProspectorScan.scan_surface(map, origin, 40.0)
	check(r.direction.is_equal_approx(Vector2.DOWN), "now points south (got %s)" % r.direction)
	# Out of range.
	r = ProspectorScan.scan_surface(map, origin, 10.0)
	check(not r.positive and r.direction == Vector2.ZERO, "no deposit within 10 tiles")
	# Extra deposit positions (surface mineral nodes) count too.
	r = ProspectorScan.scan_surface(map, origin, 10.0, [origin + Vector2(-3, -3) * Grid.TILE_SIZE])
	check(r.positive and ProspectorScan.compass(r.direction) == "north-west", "node deposits count")


func _start_world(map: TerrainMap, kind: StringName) -> Node:
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	return world.features.get_node("Prospector")


func test_feature_scans_only_with_prospector_selected() -> void:
	var feature := _start_world(_map(BURIED_EAST), &"underground")
	await physics_frames(2)
	var readings: Array = []
	var cb := func(positive: bool, direction: Vector2) -> void: readings.append([positive, direction])
	Events.prospect_reading.connect(cb)
	world.context.tools.select(0)  # pickaxe
	check(feature.scan(Vector2.RIGHT) == null, "no scan while the pickaxe is selected")
	world.context.tools.select(1)  # prospector
	var r: ProspectorScan.Reading = feature.scan(Vector2.RIGHT)
	check(r != null and r.positive, "scan east is positive")
	check(feature.scan(Vector2.LEFT) == null, "cooldown blocks an immediate second scan")
	await get_tree().create_timer(world.context.tools.selected().def.swing_interval + 0.05).timeout
	r = feature.scan(Vector2.LEFT)
	check(r != null and not r.positive, "scan west is negative")
	check_eq(readings, [[true, Vector2.RIGHT], [false, Vector2.ZERO]], "readings announced on Events")
	check(feature._panel.visible and feature._label.text.contains("nothing"), "HUD shows the negative reading")
	Events.prospect_reading.disconnect(cb)
	world.queue_free()
	await physics_frames(1)


func test_feature_uses_surface_mode_on_surface_maps() -> void:
	var map := TerrainMap.new(Vector2i(40, 40), &"floor")
	map.metadata["spawn_cell"] = Vector2i(20, 20)
	map.set_terrain(Vector2i(20, 10), &"copper_ore_rock")
	var feature := _start_world(map, &"surface")
	await physics_frames(2)
	world.context.tools.select(1)
	var r: ProspectorScan.Reading = feature.scan()
	check(r != null and r.mode == ProspectorScan.Mode.SURFACE, "surface mode")
	check(r.positive and ProspectorScan.compass(r.direction) == "north", "points north to the deposit")
	check(feature._label.text.contains("north"), "HUD names the direction: '%s'" % feature._label.text)
	world.queue_free()
	await physics_frames(1)


func test_hidden_ore_overlay_off_by_default_and_tracks_ore() -> void:
	var feature := _start_world(_map(BURIED_EAST), &"underground")
	await physics_frames(1)
	var overlay: HiddenOreOverlay = feature._ore_overlay
	check(not overlay.visible, "F5 overlay off by default")
	DebugFlags.set_flag(&"hidden_ore", true)
	check(overlay.visible and overlay.ore_cell_count() == 1, "shows the one buried ore tile")
	world.context.terrain.set_terrain(Vector2i(12, 5), &"floor")
	check_eq(overlay.ore_cell_count(), 0, "updates when ore is mined out")
	DebugFlags.set_flag(&"hidden_ore", false)
	world.queue_free()
	await physics_frames(1)


## Every seed's ore is findable: from the spawn, a sweep of cone scans finds the nearest vein.
func test_cone_finds_ore_in_generated_caves() -> void:
	var tool: ToolDef = Defs.item(&"prospector")
	var found := 0
	for s in range(1, 31):
		var map := CaveGenerator.generate(s)
		var origin := Grid.cell_to_world(map.metadata["spawn_cell"])
		var any := false
		var steps := int(ceil(360.0 / tool.scan_cone_degrees))
		for i in steps:
			var dir := Vector2.RIGHT.rotated(deg_to_rad(i * tool.scan_cone_degrees))
			if ProspectorScan.scan_cone(map, origin, dir, tool.scan_range_tiles, tool.scan_cone_degrees).positive:
				any = true
				break
		if any:
			found += 1
	print("    full sweep from the entrance finds ore in %d of 30 caves" % found)
	check_eq(found, 30, "a sweep from the entrance always finds the guaranteed nearby ore")
