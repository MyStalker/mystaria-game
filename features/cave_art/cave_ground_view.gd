class_name CaveGroundView
extends Node2D
## Painted cave floor (compacted earth blending into slate) and rock tops, drawn as one quad with
## cave_ground.gdshader under the terrain tiles. Per-cell state lives in a tiny image that is
## updated only around cells that change (excavation, collapse), so it always matches TerrainMap.

const EARTH_RADIUS := 3
const CLASS_OPEN := 0
const CLASS_EARTH := 1
const CLASS_STONE := 2
const CLASS_HARD := 3
const CLASS_BEDROCK := 4
const CLASS_ORE := 5
const CLASS_TILE := 6

## Terrain id -> class for solid terrain that the painted layer draws itself (its tile art is
## hidden). Anything solid that is not listed keeps its own tile art (CLASS_TILE).
const PAINTED_SOLID := {
	&"soft_earth": CLASS_EARTH, &"stone": CLASS_STONE, &"hard_rock": CLASS_HARD,
	&"bedrock": CLASS_BEDROCK, &"coal_ore_rock": CLASS_ORE, &"iron_ore_rock": CLASS_ORE,
	&"tungsten_ore_rock": CLASS_ORE,
}

var map: TerrainMap
var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial
var _origin := Vector2i(-1, -1)  # cell of texel (0, 0)
var _class_by_index := PackedInt32Array()
var _cls := PackedByteArray()  # class per texel, mirrors the R channel
var _ore_host := {}  # cell -> true when that ore sits in a dirt wall (settled at setup)


static func painted_terrain_ids() -> Array[StringName]:
	var out: Array[StringName] = [&"floor"]
	for id: StringName in PAINTED_SOLID:
		out.append(id)
	return out


func setup(p_map: TerrainMap, library: CaveArtLibrary) -> void:
	map = p_map
	name = "CaveGround"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_class_by_index.resize(Defs.terrain_count())
	for i in Defs.terrain_count():
		var def := Defs.terrain_by_index(i)
		if not def.solid:
			_class_by_index[i] = CLASS_OPEN
		else:
			_class_by_index[i] = PAINTED_SOLID.get(def.id, CLASS_TILE)
	var size := map.size + Vector2i(2, 2)
	_image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	_cls.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			_write_class(Vector2i(x, y) + _origin)
	_write_all_earth(size)
	_settle_ore_hosts()
	_texture = ImageTexture.create_from_image(_image)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://features/cave_art/cave_ground.gdshader")
	_material.set_shader_parameter(&"cell_tex", _texture)
	_material.set_shader_parameter(&"grid_origin", Vector2(_origin * Grid.TILE_SIZE))
	_material.set_shader_parameter(&"grid_size", Vector2(size))
	_material.set_shader_parameter(&"tile_size", float(Grid.TILE_SIZE))
	_material.set_shader_parameter(&"earth_tex", library.texture(&"floor_earth"))
	_material.set_shader_parameter(&"stone_tex", library.texture(&"floor_stone"))
	_material.set_shader_parameter(&"tex_span", library.world_size(&"floor_earth").x)
	material = _material
	map.cell_changed.connect(_on_cell_changed)
	queue_redraw()


func class_at(cell: Vector2i) -> int:
	return _class_by_index[map.get_terrain_index(cell)]


## Earthiness at `cell` (0 all slate .. 1 all compacted earth), the same value the floor blend uses.
func earth_at(cell: Vector2i) -> float:
	var t := _texel(cell)
	if not _inside(t):
		return 0.5
	return _image.get_pixelv(t).g


## True when ore at `cell` sits in a dirt wall rather than slate. Settled once when the cave is
## built, one answer for each horizontal run of ore (so a vein never switches host halfway along
## its own run), and never changed by mining, so digging out one cell re-rolls nothing nearby.
func ore_host_is_earth(cell: Vector2i) -> bool:
	if _ore_host.has(cell):
		return _ore_host[cell]
	return earth_at(cell) > 0.5


func _settle_ore_hosts() -> void:
	_ore_host.clear()
	for y in map.size.y:
		var x := 0
		while x < map.size.x:
			if class_at(Vector2i(x, y)) != CLASS_ORE:
				x += 1
				continue
			var x0 := x
			var sum := 0.0
			while x < map.size.x and class_at(Vector2i(x, y)) == CLASS_ORE:
				sum += earth_at(Vector2i(x, y))
				x += 1
			var earth := sum / (x - x0) > 0.5
			for k in range(x0, x):
				_ore_host[Vector2i(k, y)] = earth


func _draw() -> void:
	var rect := Rect2(Vector2(_origin * Grid.TILE_SIZE), Vector2((map.size + Vector2i(2, 2)) * Grid.TILE_SIZE))
	draw_rect(rect, Color.WHITE)


func _on_cell_changed(cell: Vector2i) -> void:
	_write_class(cell)
	for y in range(-EARTH_RADIUS, EARTH_RADIUS + 1):
		for x in range(-EARTH_RADIUS, EARTH_RADIUS + 1):
			_write_earth(cell + Vector2i(x, y))
	_texture.update(_image)


func _texel(cell: Vector2i) -> Vector2i:
	return cell - _origin


func _inside(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < _image.get_width() and t.y < _image.get_height()


func _write_class(cell: Vector2i) -> void:
	var t := _texel(cell)
	if not _inside(t):
		return
	var cls := class_at(cell)
	_cls[t.y * _image.get_width() + t.x] = cls
	var c := _image.get_pixelv(t)
	c.r8 = cls
	c.b8 = 255 if cls == CLASS_OPEN else 0
	c.a8 = 255
	_image.set_pixelv(t, c)


## Earthiness: share of compacted earth among the rock within EARTH_RADIUS cells (box), or 0.5
## where there is no rock nearby.
func _write_earth(cell: Vector2i) -> void:
	var t := _texel(cell)
	if not _inside(t):
		return
	var w := _image.get_width()
	var h := _image.get_height()
	var earth := 0
	var total := 0
	for y in range(maxi(0, t.y - EARTH_RADIUS), mini(h, t.y + EARTH_RADIUS + 1)):
		for x in range(maxi(0, t.x - EARTH_RADIUS), mini(w, t.x + EARTH_RADIUS + 1)):
			var cls := _cls[y * w + x]
			if cls == CLASS_OPEN or cls == CLASS_TILE:
				continue
			total += 1
			if cls == CLASS_EARTH:
				earth += 1
	_set_earth(t, float(earth) / total if total > 0 else 0.5)


## The same box average for the whole image, as two separable passes.
func _write_all_earth(size: Vector2i) -> void:
	var w := size.x
	var h := size.y
	var rock := PackedInt32Array()
	var earth := PackedInt32Array()
	rock.resize(w * h)
	earth.resize(w * h)
	for y in h:
		for x in w:
			var r := 0
			var e := 0
			for k in range(maxi(0, x - EARTH_RADIUS), mini(w, x + EARTH_RADIUS + 1)):
				var cls := _cls[y * w + k]
				if cls != CLASS_OPEN and cls != CLASS_TILE:
					r += 1
					if cls == CLASS_EARTH:
						e += 1
			rock[y * w + x] = r
			earth[y * w + x] = e
	for y in h:
		for x in w:
			var r := 0
			var e := 0
			for k in range(maxi(0, y - EARTH_RADIUS), mini(h, y + EARTH_RADIUS + 1)):
				r += rock[k * w + x]
				e += earth[k * w + x]
			_set_earth(Vector2i(x, y), float(e) / r if r > 0 else 0.5)


func _set_earth(t: Vector2i, value: float) -> void:
	var c := _image.get_pixelv(t)
	c.g8 = int(round(255.0 * value))
	_image.set_pixelv(t, c)
