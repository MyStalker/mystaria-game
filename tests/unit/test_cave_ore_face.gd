extends TestCase
## Coal seams on exposed wall faces (features/cave_art/cave_ore_face_view.gd, Morrie's ore pilot):
## only on coal that shows its face, never the cap, floor or a hidden vein; one world-anchored
## phase along a run; mining removes only that face's pieces and still drops coal.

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

var root: Node2D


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


func _pieces_in(faces: CaveOreFaceView, cell: Vector2i) -> Array:
	return faces.drawn.filter(func(p: Dictionary) -> bool: return p.cell == cell).map(func(p: Dictionary) -> Rect2: return p.rect)


func test_seam_only_on_exposed_coal_faces() -> void:
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	var faces := _build(map)
	faces.layout()
	check_eq(faces.seam_cells, 6, "six coal cells show a face (row 1)")
	var t := float(Grid.TILE_SIZE)
	for p in faces.drawn:
		var cell: Vector2i = p.cell
		var r: Rect2 = p.rect
		check(faces.is_ore_face(cell), "piece on an exposed coal face %s" % cell)
		check(r.position.y >= cell.y * t and r.end.y <= (cell.y + 1) * t, "piece inside its face, not on the cap or the floor %s" % r)
		check(r.position.x >= cell.x * t - 0.01 and r.end.x <= (cell.x + 1) * t + 0.01, "piece clipped to its cell %s" % r)
	check(_pieces_in(faces, Vector2i(1, 3)).is_empty(), "coal with rock below it (no face) shows nothing")
	check(_pieces_in(faces, Vector2i(2, 4)).is_empty(), "a hidden vein shows nothing")
	for x in range(1, 5):
		check(not _pieces_in(faces, Vector2i(x, 1)).is_empty(), "the run reads as one seam: piece on cell %d" % x)
	root.free()


func test_phase_is_world_anchored_and_mining_only_changes_that_face() -> void:
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	var faces := _build(map)
	faces.layout()
	var before := _pieces_in(faces, Vector2i(2, 1))
	# Reload: a fresh map and view with the same rows lay the seam at the same places.
	root.free()
	var map2 := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	faces = _build(map2)
	faces.layout()
	check_eq(_pieces_in(faces, Vector2i(2, 1)), before, "no offset jump on reload")
	# Mine the end of the run with a pickaxe: coal drops as before, only that face loses its seam.
	var inv := Inventory.new()
	var ex := Excavation.new(map2, inv, MINING)
	var broke := false
	for i in 30:
		var r := ex.strike(Vector2i(4, 1), ToolInstance.new(Defs.item(&"basic_pickaxe")), Grid.cell_to_world(Vector2i(4, 2)))
		if r.status == Excavation.Status.BROKE:
			broke = true
			break
	check(broke, "coal seam is still excavatable")
	check_eq(inv.count(Defs.item(&"coal")), 1, "and still drops its coal")
	check(map2.get_terrain(Vector2i(4, 0)).blocks_vision, "rock above stays solid")
	faces.layout()
	check(_pieces_in(faces, Vector2i(4, 1)).is_empty(), "the mined face lost its seam")
	check_eq(_pieces_in(faces, Vector2i(2, 1)), before, "neighbouring faces kept theirs")
	check_eq(faces.seam_cells, 5, "five coal faces left")
	root.free()
