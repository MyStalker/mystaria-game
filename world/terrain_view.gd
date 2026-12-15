class_name TerrainView
extends Node2D
## Presentation of a TerrainMap: a TileMapLayer whose tiles (and collision) mirror the
## simulation. Tile art is generated from TerrainDef placeholder colours unless a TerrainDef
## provides a texture. Listens to TerrainMap.cell_changed, so gameplay code never touches tiles.

const SOURCE_ID := 0
const SOLID_COLLISION_LAYER := 1  # physics layer bit 1 = "terrain"

var map: TerrainMap
var layer: TileMapLayer
## Terrain ids whose tile art is not drawn because a painted layer draws them instead
## (features/cave_art). Their tiles, collision and every listener stay exactly as before.
var hidden_art: Array[StringName] = []


func _ready() -> void:
	layer = TileMapLayer.new()
	layer.name = "Tiles"
	layer.tile_set = _build_tile_set()
	add_child(layer)


func bind(p_map: TerrainMap) -> void:
	if map != null and map.cell_changed.is_connected(_on_cell_changed):
		map.cell_changed.disconnect(_on_cell_changed)
	map = p_map
	map.cell_changed.connect(_on_cell_changed)
	layer.clear()
	for y in map.size.y:
		for x in map.size.x:
			_paint(Vector2i(x, y))
	# A one-tile rim of boundary terrain so the edge of the map is solid and visible.
	for x in range(-1, map.size.x + 1):
		_paint(Vector2i(x, -1))
		_paint(Vector2i(x, map.size.y))
	for y in map.size.y:
		_paint(Vector2i(-1, y))
		_paint(Vector2i(map.size.x, y))


func _on_cell_changed(cell: Vector2i) -> void:
	_paint(cell)


func _paint(cell: Vector2i) -> void:
	layer.set_cell(cell, SOURCE_ID, Vector2i(map.get_terrain_index(cell), 0))


## Stops drawing the tile art of these terrains (their tiles become transparent). Collision,
## navigation and cell_changed handling are untouched; pass [] to restore the art.
func hide_tile_art(ids: Array[StringName]) -> void:
	hidden_art = ids.duplicate()
	var source := layer.tile_set.get_source(SOURCE_ID) as TileSetAtlasSource
	source.texture = ImageTexture.create_from_image(_build_atlas())


func _build_atlas() -> Image:
	var count := Defs.terrain_count()
	var atlas := Image.create(Grid.TILE_SIZE * count, Grid.TILE_SIZE, false, Image.FORMAT_RGBA8)
	for i in count:
		var def := Defs.terrain_by_index(i)
		if hidden_art.has(def.id):
			continue
		var tile := _tile_image(def, i)
		atlas.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i(i * Grid.TILE_SIZE, 0))
	return atlas


func _build_tile_set() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(Grid.TILE_SIZE, Grid.TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, SOLID_COLLISION_LAYER)
	ts.set_physics_layer_collision_mask(0, 0)

	var count := Defs.terrain_count()
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(_build_atlas())
	source.texture_region_size = Vector2i(Grid.TILE_SIZE, Grid.TILE_SIZE)
	ts.add_source(source, SOURCE_ID)

	var h := Grid.TILE_SIZE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for i in count:
		source.create_tile(Vector2i(i, 0))
		if Defs.terrain_by_index(i).solid:
			var data := source.get_tile_data(Vector2i(i, 0), 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, square)
	return ts


## Placeholder art: base colour with deterministic speckle; solid tiles get a bevelled edge so
## walls read as raised blocks from the three-quarter camera.
static func _tile_image(def: TerrainDef, salt: int) -> Image:
	var s := Grid.TILE_SIZE
	if def.texture != null:
		var img := def.texture.get_image()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_size() != Vector2i(s, s):
			img.resize(s, s)
		# Art with a transparent background (surface boulders) sits on the ground it breaks into.
		if img.detect_alpha() != Image.ALPHA_NONE and def.broken_into != def.id and Defs.terrain(def.broken_into) != null:
			var under := _tile_image(Defs.terrain(def.broken_into), salt)
			under.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
			return under
		return img
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(def.id) + salt
	var base := def.placeholder_color
	for y in s:
		for x in s:
			var c := base.darkened(rng.randf_range(0.0, 0.12)) if rng.randf() < 0.35 else base
			if def.solid:
				if y < 3 or x < 2:
					c = c.lightened(0.18)
				elif y >= s - 4 or x >= s - 2:
					c = c.darkened(0.35)
			img.set_pixel(x, y, c)
	if def.drop_item != null and def.solid:
		# Ore flecks so ore-bearing rock is readable without final art.
		var fleck := def.drop_item.placeholder_color
		for n in 7:
			var p := Vector2i(rng.randi_range(5, s - 8), rng.randi_range(5, s - 8))
			img.fill_rect(Rect2i(p, Vector2i(3, 2)), fleck)
	return img
