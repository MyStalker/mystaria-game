class_name Minimap
extends Control
## Top-right minimap. Shows exactly what Rascal knows, with the same rules as the world view:
## visible cells in colour (live), remembered cells monochrome (last-observed snapshot), never-seen
## cells blank. Hidden ore never appears. A square window of the map centred on Rascal.
## Placeholder look: one flat colour per cell, open ground light, solid terrain in its own colour,
## exposed ore in the ore's colour.

var vis: VisibilityMap
var rascal: Node2D
var config: VisibilityConfig
var _image: Image
var _texture: ImageTexture


func setup(p_vis: VisibilityMap, p_rascal: Node2D, p_config: VisibilityConfig) -> void:
	vis = p_vis
	rascal = p_rascal
	config = p_config
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	var side := config.minimap_window_cells * config.minimap_cell_px
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	_image = Image.create(vis.grid_size.x, vis.grid_size.y, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	vis.changed.connect(_on_changed)


## Colour currently shown for a cell. For tests.
func color_at(cell: Vector2i) -> Color:
	if not vis.in_grid(cell):
		return Color.TRANSPARENT
	return _image.get_pixelv(vis.cell_to_grid(cell))


## Minimap colour of a terrain, before memory is applied.
func terrain_color(index: int) -> Color:
	var def := Defs.terrain_by_index(index)
	if not def.solid:
		return config.minimap_open_color
	if def.drop_item != null and def.drop_quantity > 0:
		return def.drop_item.placeholder_color
	return def.placeholder_color.lightened(0.1)


func _on_changed(cells: Array[Vector2i]) -> void:
	for cell in cells:
		var c := Color.TRANSPARENT
		match vis.get_state(cell):
			VisibilityMap.VISIBLE:
				c = terrain_color(vis.remembered_terrain_index(cell))
			VisibilityMap.REMEMBERED:
				var base := terrain_color(vis.remembered_terrain_index(cell))
				var l := base.get_luminance()
				var g := l * config.remembered_brightness + config.remembered_lift
				c = Color(g, g, g) * config.remembered_tint
				c.a = 1.0
		_image.set_pixelv(vis.cell_to_grid(cell), c)
	_texture.update(_image)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var px := float(config.minimap_cell_px)
	var area := Rect2(Vector2.ZERO, size)
	draw_rect(area, config.minimap_background)
	if vis != null and rascal != null:
		# Rascal's position in grid texels (fractional), centre of the window.
		var me := rascal.global_position / Grid.TILE_SIZE - Vector2(vis.grid_to_cell(Vector2i.ZERO))
		var half := size / px / 2.0
		var src := Rect2(me - half, half * 2.0)
		var clipped := src.intersection(Rect2(Vector2.ZERO, Vector2(vis.grid_size)))
		if clipped.has_area():
			var dst := Rect2((clipped.position - src.position) * px, clipped.size * px)
			draw_texture_rect_region(_texture, dst, clipped)
		draw_circle(size / 2.0, maxf(2.5, px * 0.8), Color.BLACK)
		draw_circle(size / 2.0, maxf(1.8, px * 0.6), config.minimap_player_color)
	draw_rect(area.grow(-0.5), Color(1, 1, 1, 0.45), false, 1.0)
