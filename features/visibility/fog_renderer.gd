class_name FogRenderer
extends Node2D
## Presentation of a VisibilityMap over the world: never-seen cells are opaque, remembered cells
## are shown monochrome, visible cells are untouched. Draws one large quad with fog.gdshader;
## the per-cell state lives in a tiny texture updated only for cells that changed.
##
## Sits above terrain and props (z 5) but below feature overlays (z 10), so aim outlines,
## particles and debug overlays stay readable. Anything world-side that must never be seen through
## the fog has to stay below z 5.

const Z := 5
const VALUE := { VisibilityMap.UNSEEN: 0, VisibilityMap.REMEMBERED: 128, VisibilityMap.VISIBLE: 255 }
## How far past the map edge the fog quad reaches, in tiles (covers any zoom level).
const MARGIN_TILES := 80

var vis: VisibilityMap
var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial


func setup(p_vis: VisibilityMap, config: VisibilityConfig) -> void:
	vis = p_vis
	z_index = Z
	z_as_relative = false
	_image = Image.create(vis.grid_size.x, vis.grid_size.y, false, Image.FORMAT_R8)
	_texture = ImageTexture.create_from_image(_image)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://features/visibility/fog.gdshader")
	_material.set_shader_parameter(&"state_tex", _texture)
	_material.set_shader_parameter(&"grid_origin", Vector2(vis.grid_to_cell(Vector2i.ZERO) * Grid.TILE_SIZE))
	_material.set_shader_parameter(&"grid_size", Vector2(vis.grid_size))
	_material.set_shader_parameter(&"tile_size", float(Grid.TILE_SIZE))
	_material.set_shader_parameter(&"remembered_brightness", config.remembered_brightness)
	_material.set_shader_parameter(&"remembered_lift", config.remembered_lift)
	_material.set_shader_parameter(&"remembered_tint", config.remembered_tint)
	_material.set_shader_parameter(&"unseen_color", config.unseen_color)
	material = _material
	# Fog is not a surface: lanterns must not light it up.
	light_mask = 0
	vis.changed.connect(_on_changed)
	DebugFlags.changed.connect(_on_debug_flag)
	set_debug_view(DebugFlags.is_on(&"line_of_sight"))
	queue_redraw()


## The world's ambient (CanvasModulate colour) the remembered greys are compensated for.
func set_ambient(color: Color) -> void:
	_material.set_shader_parameter(&"ambient", Vector3(color.r, color.g, color.b))


func set_debug_view(on: bool) -> void:
	_material.set_shader_parameter(&"debug_view", on)


## Fog value (0 unseen, 128 remembered, 255 visible) currently uploaded for a cell. For tests.
func value_at(cell: Vector2i) -> int:
	if not vis.in_grid(cell):
		return 0
	return _image.get_pixelv(vis.cell_to_grid(cell)).r8


func _on_changed(cells: Array[Vector2i]) -> void:
	for cell in cells:
		var v: int = VALUE[vis.get_state(cell)]
		_image.set_pixelv(vis.cell_to_grid(cell), Color8(v, 0, 0))
	_texture.update(_image)


func _on_debug_flag(flag: StringName, enabled: bool) -> void:
	if flag == &"line_of_sight":
		set_debug_view(enabled)


func _draw() -> void:
	var top_left := Vector2(vis.grid_to_cell(Vector2i.ZERO) - Vector2i(MARGIN_TILES, MARGIN_TILES)) * Grid.TILE_SIZE
	var size := Vector2(vis.grid_size + Vector2i(MARGIN_TILES, MARGIN_TILES) * 2) * Grid.TILE_SIZE
	draw_rect(Rect2(top_left, size), Color.WHITE)
