extends TestCase
## Coal veins on exposed wall faces (features/cave_art/cave_ore_face_view.gd, Morrie's coal vein
## rendering decision): only on coal that shows its face, never the cap, floor or a hidden vein;
## one seeded path shared across a run, kept inside the painted face; tapered ends (short of an
## exposed wall end); mining clears one section, gives its neighbours new ends and re-rolls
## nothing; coal in a dirt wall sits in a dirt face; mining still drops coal.

const LEGEND := { ".": &"floor", "#": &"stone", "c": &"coal_ore_rock", ",": &"soft_earth" }
const MINING := preload("res://features/mining/mining_config.tres")
const ROWS := [
	"############",
	"#cccc#,,cc##",
	"#..........#",
	"#c##.......#",
	"##c#########",
	"############",
]
## A free-standing coal block: both ends are exposed wall ends (outer corners).
const CORNER_ROWS := [
	"##########",
	"#...cc...#",
	"#........#",
	"##########",
]
## Coal inside a dirt wall.
const DIRT_ROWS := [
	",,,,,,,,,,",
	",,,,cc,,,,",
	",........,",
	",,,,,,,,,,",
]

var root: Node2D


func _map(rows: Array, seed := 4242) -> TerrainMap:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	map.metadata["seed"] = seed
	return map


func _build(map: TerrainMap) -> CaveOreFaceView:
	root = Node2D.new()
	add_child(root)
	var lib := CaveArtLibrary.shared()
	var ground := CaveGroundView.new()
	ground.setup(map, lib)
	root.add_child(ground)
	var walls := CaveWallView.new()
	walls.setup(map, ground, lib)
	root.add_child(walls)
	var faces := CaveOreFaceView.new()
	faces.setup(map, walls)
	walls.add_child(faces)
	return faces


func _seg(faces: CaveOreFaceView, cell: Vector2i) -> Dictionary:
	for s in faces.drawn:
		if s.cell == cell:
			return s
	return {}


func _mine(map: TerrainMap, cell: Vector2i, inv: Inventory) -> bool:
	var ex := Excavation.new(map, inv, MINING)
	for i in 30:
		var r := ex.strike(cell, ToolInstance.new(Defs.item(&"basic_pickaxe")), Grid.cell_to_world(cell + Vector2i(0, 1)))
		if r.status == Excavation.Status.BROKE:
			return true
	return false


func test_vein_only_on_exposed_coal_faces() -> void:
	var faces := _build(_map(ROWS))
	faces.layout()
	check_eq(faces.seam_cells, 6, "six coal cells show a face (row 1)")
	check_eq(faces.pieces, 6, "one vein section per coal face")
	var t := float(Grid.TILE_SIZE)
	for s in faces.drawn:
		var cell: Vector2i = s.cell
		var r: Rect2 = s.rect
		check(faces.is_ore_face(cell), "section on an exposed coal face %s" % cell)
		check(r.position.y >= cell.y * t - 0.01 and r.end.y <= (cell.y + 1) * t + 0.01, "section inside its face, not the cap or the floor %s" % r)
		check(r.position.x >= cell.x * t - 0.01 and r.end.x <= (cell.x + 1) * t + 0.01, "section inside its cell %s" % r)
	check(_seg(faces, Vector2i(1, 3)).is_empty(), "coal with rock below it (no face) shows nothing")
	check(_seg(faces, Vector2i(2, 4)).is_empty(), "a hidden vein shows nothing")
	root.free()


func test_one_path_across_a_run_inside_the_painted_face() -> void:
	var faces := _build(_map(ROWS))
	faces.layout()
	var t := float(Grid.TILE_SIZE)
	for x in range(1, 4):
		check_eq(_seg(faces, Vector2i(x, 1)).right, CaveOreFaceView.End.CONTINUES, "cell %d carries the vein on" % x)
		var edge := (x + 1) * t
		check_near(faces.taper_at(Vector2i(x, 1), edge - 0.01), 1.0, 0.001, "no fade at the shared edge (left side) %d" % x)
		check_near(faces.taper_at(Vector2i(x + 1, 1), edge + 0.01), 1.0, 0.001, "no fade at the shared edge (right side) %d" % x)
	# The centre line is one smooth function of world x: no step at a cell edge.
	var worst := 0.0
	var prev := faces.vein_centre(1, 1 * t)
	var xw := 1 * t + 0.5
	while xw <= 5 * t:
		var y := faces.vein_centre(1, xw)
		worst = maxf(worst, absf(y - prev))
		prev = y
		xw += 0.5
	check(worst < 0.5, "vein centre moves smoothly along the run (largest step %.3f px)" % worst)
	# It wanders (not a straight stamp line) but stays inside the painted face, clear of the cap
	# and of the floor line.
	var lo := INF
	var hi := -INF
	var bottom := 2 * t
	var face_h := minf(CaveArtLibrary.shared().world_size(&"wall_stone_strip").y, t)
	xw = 1 * t
	while xw <= 5 * t:
		var c := faces.vein_centre(1, xw)
		var hw := faces.vein_half_width(1, xw)
		lo = minf(lo, c - hw)
		hi = maxf(hi, c + hw)
		check(hw > 1.5 and hw < 7.0, "vein thickness stays in range at x=%.0f (%.2f)" % [xw, hw])
		xw += 1.0
	check(hi - lo > 6.0, "the vein wanders up and down along the run")
	check(lo > bottom - face_h + CaveOreFaceView.ERODE, "vein stays below the painted top edge (top %.1f)" % lo)
	check(hi < bottom - 1.0, "vein stays above the floor line (bottom %.1f)" % hi)
	root.free()


func test_ends_taper_against_walls_and_short_of_outer_corners() -> void:
	var faces := _build(_map(ROWS))
	faces.layout()
	var t := float(Grid.TILE_SIZE)
	var first := _seg(faces, Vector2i(1, 1))
	check_eq(first.left, CaveOreFaceView.End.WALL, "run starts against a plain wall")
	check_near(faces.taper_at(Vector2i(1, 1), t + CaveOreFaceView.WALL_MARGIN), 0.0, 0.001, "vein comes to a point at the wall")
	check_near(faces.taper_at(Vector2i(1, 1), t + CaveOreFaceView.WALL_MARGIN + CaveOreFaceView.TAPER), 1.0, 0.001, "full width after the taper")
	check_eq(_seg(faces, Vector2i(9, 1)).right, CaveOreFaceView.End.WALL, "the short run ends against stone")
	check_eq(_seg(faces, Vector2i(8, 1)).left, CaveOreFaceView.End.WALL, "and starts against the dirt face")
	root.free()
	faces = _build(_map(CORNER_ROWS))
	faces.layout()
	var a := _seg(faces, Vector2i(4, 1))
	var b := _seg(faces, Vector2i(5, 1))
	check_eq(a.left, CaveOreFaceView.End.EXPOSED, "open floor beside the block: an outer corner")
	check_eq(b.right, CaveOreFaceView.End.EXPOSED, "outer corner on the other side too")
	check_near(float(a.x0), 4 * t + CaveOreFaceView.END_MARGIN, 0.001, "vein stops short of the end piece")
	check_near(faces.taper_at(Vector2i(4, 1), 4 * t + CaveOreFaceView.END_MARGIN), 0.0, 0.001, "tapered to nothing there")
	check_near(faces.taper_at(Vector2i(5, 1), 6 * t - CaveOreFaceView.END_MARGIN), 0.0, 0.001, "and at the far corner")
	root.free()


func test_mining_clears_one_section_and_rerolls_nothing() -> void:
	var map := _map(ROWS)
	var faces := _build(map)
	faces.layout()
	var path := []
	for i in 65:
		path.append(faces.vein_centre(1, 32.0 + i * 2.0))
	var inv := Inventory.new()
	check(_mine(map, Vector2i(2, 1), inv), "a coal vein is still excavatable")
	check_eq(inv.count(Defs.item(&"coal")), 1, "and still drops its coal")
	check(map.get_terrain(Vector2i(2, 0)).blocks_vision, "rock above stays solid")
	faces.layout()
	check(_seg(faces, Vector2i(2, 1)).is_empty(), "the mined face lost its section")
	check_eq(faces.seam_cells, 5, "five coal faces left")
	check_eq(_seg(faces, Vector2i(1, 1)).right, CaveOreFaceView.End.EXPOSED, "left neighbour gets a new end at the opening")
	check_eq(_seg(faces, Vector2i(3, 1)).left, CaveOreFaceView.End.EXPOSED, "right neighbour too")
	check_eq(_seg(faces, Vector2i(3, 1)).right, CaveOreFaceView.End.CONTINUES, "the rest of the run is untouched")
	check_eq(_seg(faces, Vector2i(1, 1)).left, CaveOreFaceView.End.WALL, "the run's far end is untouched")
	var same := true
	for i in 65:
		if not is_equal_approx(faces.vein_centre(1, 32.0 + i * 2.0), path[i]):
			same = false
	check(same, "the vein's path is not re-rolled by mining")
	root.free()


func test_path_comes_from_the_seed() -> void:
	var faces := _build(_map(ROWS, 12345))
	var a := faces.vein_centre(1, 70.0)
	root.free()
	faces = _build(_map(ROWS, 12345))
	check_near(faces.vein_centre(1, 70.0), a, 0.0001, "same seed, same vein on reload")
	var differs := false
	for row: int in [2, 3]:
		var other: float = faces.vein_centre(row, 70.0) - (row - 1) * Grid.TILE_SIZE
		if absf(other - a) > 0.05:
			differs = true
	check(differs, "rows do not repeat one another")
	root.free()
	faces = _build(_map(ROWS, 777))
	check(absf(faces.vein_centre(1, 70.0) - a) > 0.001, "another seed lays another vein")
	root.free()


func test_coal_in_a_dirt_wall_sits_in_a_dirt_face() -> void:
	var faces := _build(_map(DIRT_ROWS))
	faces.layout()
	check_eq(_seg(faces, Vector2i(4, 1)).style, &"earth", "coal surrounded by dirt takes the dirt face")
	check_eq(faces.walls.style_of(Vector2i(5, 1)), &"earth", "both cells of the vein")
	root.free()
	faces = _build(_map(ROWS))
	faces.layout()
	check_eq(_seg(faces, Vector2i(2, 1)).style, &"stone", "coal in a stone wall keeps the stone face")
	root.free()


func test_mining_does_not_change_the_host_of_the_rest_of_the_vein() -> void:
	var map := _map(DIRT_ROWS)
	var faces := _build(map)
	faces.layout()
	var before := faces.walls.style_of(Vector2i(4, 1))
	check(_mine(map, Vector2i(5, 1), Inventory.new()), "mined one cell of the dirt vein")
	faces.layout()
	check_eq(faces.walls.style_of(Vector2i(4, 1)), before, "the rest of the vein keeps its host face")
	root.free()
