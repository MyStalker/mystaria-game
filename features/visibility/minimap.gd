class_name Minimap
extends Control
## Top-right minimap. Shows exactly what Rascal knows, with the same rules as the world view:
## visible cells in colour (live), remembered cells monochrome (last-observed snapshot), never-seen
## cells blank. Hidden ore never appears. A circular window of the map centred on Rascal, ringed
## by a slim gold border (MinimapBorder: the painted ui_minimap_border ring when it exists, else a
## drawn stand-in). Native 1080p, in the HUD's top-right corner above the quest tracker.
## Placeholder look: one flat colour per cell, open ground light, solid terrain in its own colour,
## exposed ore in the ore's colour.

## Diameter of the map disc (1080p pixels) and the room left around it for the border ring.
const DIAMETER := 264.0
const BORDER_PAD := 10.0
## Clips everything this control draws to the disc (soft 1 px edge).
const DISC_SHADER := """
shader_type canvas_item;
uniform vec2 centre;
uniform float radius;
varying vec2 local;
void vertex() { local = VERTEX; }
void fragment() { COLOR.a *= clamp(radius - length(local - centre) + 0.5, 0.0, 1.0); }
"""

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
	var side := DIAMETER + 2.0 * BORDER_PAD
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	var shader := Shader.new()
	shader.code = DISC_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("centre", custom_minimum_size * 0.5)
	mat.set_shader_parameter("radius", DIAMETER * 0.5)
	material = mat
	var border := MinimapBorder.new()
	border.name = "Border"
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.radius = DIAMETER * 0.5
	add_child(border)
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


## Screen pixels per map cell: the configured window of cells fills the disc.
func cell_px() -> float:
	return DIAMETER / float(maxi(config.minimap_window_cells, 1))


func _draw() -> void:
	var px := cell_px()
	var area := Rect2(Vector2.ZERO, size)
	draw_circle(size / 2.0, DIAMETER * 0.5 + 1.0, config.minimap_background)
	if vis != null and rascal != null:
		# Rascal's position in grid texels (fractional), centre of the window.
		var me := rascal.global_position / Grid.TILE_SIZE - Vector2(vis.grid_to_cell(Vector2i.ZERO))
		var half := size / px / 2.0
		var src := Rect2(me - half, half * 2.0)
		var clipped := src.intersection(Rect2(Vector2.ZERO, Vector2(vis.grid_size)))
		if clipped.has_area():
			var dst := Rect2((clipped.position - src.position) * px, clipped.size * px)
			draw_texture_rect_region(_texture, dst, clipped)
		draw_circle(size / 2.0, maxf(3.5, px * 0.75), Color.BLACK)
		draw_circle(size / 2.0, maxf(2.6, px * 0.55), config.minimap_player_color)




## The slim ring around the minimap disc. Draws the painted ring (asset ui_minimap_border, a square
## canvas whose ring sits at the disc's edge) when it exists; until then a stand-in: a gold line
## with a dark inner hairline and small diamonds at the four compass points. Not clipped by the
## disc shader (its own canvas item).
class MinimapBorder extends Control:
	var radius := 132.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _draw() -> void:
		var c := size / 2.0
		var art := UiTheme.tex("ui_minimap_border")
		if art != null:
			draw_texture_rect(art, Rect2(Vector2.ZERO, size), false)
			return
		var gold := UiTokens.GOLD
		draw_arc(c, radius + 2.5, 0.0, TAU, 128, Color(0, 0, 0, 0.55), 6.0, true)
		draw_arc(c, radius + 2.0, 0.0, TAU, 128, gold.darkened(0.25), 3.0, true)
		draw_arc(c, radius + 2.4, PI * 1.1, PI * 1.65, 48, gold.lightened(0.35), 1.2, true)
		draw_arc(c, radius - 0.5, 0.0, TAU, 128, Color(0.05, 0.04, 0.08, 0.9), 1.0, true)
		for i in 4:
			var dir := Vector2.UP.rotated(i * PI * 0.5)
			var p := c + dir * (radius + 2.0)
			var s := 6.5 if i == 0 else 4.5
			var side := dir.orthogonal()
			var pts := PackedVector2Array([p + dir * s, p + side * s * 0.7, p - dir * s, p - side * s * 0.7])
			draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
			var inner := PackedVector2Array()
			for q in pts:
				inner.append(p + (q - p) * 0.7)
			draw_colored_polygon(inner, gold.lightened(0.15) if i == 0 else gold)
