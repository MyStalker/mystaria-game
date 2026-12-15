class_name Minimap
extends Control
## Top-right minimap. Shows exactly what Rascal knows, with the same rules as the world view:
## visible cells in colour (live), remembered cells monochrome (last-observed snapshot), never-seen
## cells blank. Hidden ore never appears. A circular window of the map centred on Rascal, north up.
## Native 1080p, in the HUD's top-right corner above the quest tracker.
##
## Layers, bottom to top (approved art, ASSET_CATALOGUE I1 to I3):
##   this control  I2 backing disc (264 px), under unseen and never-seen cells
##   Cells         the live map texture (nearest filter: one flat colour per cell)
##   Overlay       I2 vignette, then the I3 markers (16 px) and the player arrow, which turns
##                 with Rascal's facing
##   Border        the I1 ring (568 source shown at 284), not clipped
## The control, Cells and Overlay share the disc-clip shader, so nothing but the ring draws
## outside the disc. I1's clear centre is about 508 source px against the 528 px disc at 2x, so
## the ring covers the outer ~5 px of the disc all round; that is intended (no stretching or
## recutting of the ring). The approved ring has no compass points; the map stays north-up.
## Marker data comes from MinimapMarkers (presentation only, read from other features' state).

## Diameter of the map disc (1080p pixels) and the room left around it for the border ring.
const DIAMETER := UiTokens.MINIMAP_DISC
const BORDER_PAD := (UiTokens.MINIMAP_RING_DISPLAY - UiTokens.MINIMAP_DISC) * 0.5
## Marker kind -> I3 asset id.
const MARKER_ART := {
	&"player": UiTokens.MINIMAP_PLAYER,
	&"quest": UiTokens.MINIMAP_MARKER_QUEST,
	&"turnin": UiTokens.MINIMAP_MARKER_TURNIN,
	&"exit": UiTokens.MINIMAP_MARKER_EXIT,
	&"captive": UiTokens.MINIMAP_MARKER_CAPTIVE,
}
## Drop shadow under each marker so ivory and yellow icons stay legible over light open ground.
const MARKER_SHADOW := Color(0.02, 0.02, 0.06, 0.75)
const MARKER_SHADOW_OFFSET := Vector2(1, 1)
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
## Markers shown now: dictionaries {kind: StringName, pos: Vector2 (world), pin: bool}. Rebuilt
## by MinimapMarkers every UiTokens.MINIMAP_MARKER_REFRESH seconds.
var markers: Array[Dictionary] = []
## Current player-arrow rotation (radians, 0 = north); eases toward Rascal's facing.
var player_angle := PI
var _image: Image
var _texture: ImageTexture
var _cells: Layer
var _overlay: Layer
var _marker_t := 0.0


func setup(p_vis: VisibilityMap, p_rascal: Node2D, p_config: VisibilityConfig) -> void:
	vis = p_vis
	rascal = p_rascal
	config = p_config
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
	_cells = Layer.new("Cells", CanvasItem.TEXTURE_FILTER_NEAREST, _draw_cells)
	add_child(_cells)
	_overlay = Layer.new("Overlay", CanvasItem.TEXTURE_FILTER_LINEAR, _draw_overlay)
	add_child(_overlay)
	var border := MinimapBorder.new()
	border.name = "Border"
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.radius = DIAMETER * 0.5
	add_child(border)
	_image = Image.create(vis.grid_size.x, vis.grid_size.y, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	vis.changed.connect(_on_changed)
	player_angle = _facing_angle()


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


func _process(delta: float) -> void:
	_marker_t -= delta
	if _marker_t <= 0.0:
		_marker_t = UiTokens.MINIMAP_MARKER_REFRESH
		markers = MinimapMarkers.gather(self)
	if rascal != null:
		var k := 1.0 if AccessibilitySettings.reduced_effects() else minf(1.0, delta * UiTokens.MINIMAP_ARROW_TURN_RATE)
		player_angle = lerp_angle(player_angle, _facing_angle(), k)
	queue_redraw()
	_cells.queue_redraw()
	_overlay.queue_redraw()


## The arrow's target rotation: Rascal's four-way facing (the art points north at 0).
func _facing_angle() -> float:
	if rascal == null or not ("facing" in rascal):
		return 0.0
	return FacingDir.to_vector(int(rascal.get("facing"))).angle() + PI * 0.5


## Screen pixels per map cell: the configured window of cells fills the disc.
func cell_px() -> float:
	return DIAMETER / float(maxi(config.minimap_window_cells, 1))


## The disc's rect inside this control.
func disc_rect() -> Rect2:
	return Rect2(size / 2.0 - Vector2(DIAMETER, DIAMETER) * 0.5, Vector2(DIAMETER, DIAMETER))


## Rascal's position in grid texels (fractional): the centre of the window.
func _me() -> Vector2:
	return rascal.global_position / Grid.TILE_SIZE - Vector2(vis.grid_to_cell(Vector2i.ZERO))


## Where a world position lands in this control (may be outside the disc).
func world_to_minimap(world_pos: Vector2) -> Vector2:
	if vis == null or rascal == null:
		return size / 2.0
	var texel := world_pos / Grid.TILE_SIZE - Vector2(vis.grid_to_cell(Vector2i.ZERO))
	return size / 2.0 + (texel - _me()) * cell_px()


## I2 backing under everything (unseen and never-seen cells show it).
func _draw() -> void:
	var back := UiTheme.tex(UiTokens.MINIMAP_BACKING)
	if back != null:
		draw_texture_rect(back, disc_rect(), false)
	else:
		draw_circle(size / 2.0, DIAMETER * 0.5 + 1.0, config.minimap_background)


func _draw_cells(ci: CanvasItem) -> void:
	if vis == null or rascal == null:
		return
	var px := cell_px()
	var half := size / px / 2.0
	var src := Rect2(_me() - half, half * 2.0)
	var clipped := src.intersection(Rect2(Vector2.ZERO, Vector2(vis.grid_size)))
	if clipped.has_area():
		var dst := Rect2((clipped.position - src.position) * px, clipped.size * px)
		ci.draw_texture_rect_region(_texture, dst, clipped)


## I2 vignette over the live map, then the I3 markers, then the player arrow on top.
func _draw_overlay(ci: CanvasItem) -> void:
	var vig := UiTheme.tex(UiTokens.MINIMAP_VIGNETTE)
	if vig != null:
		ci.draw_texture_rect(vig, disc_rect(), false)
	var m := UiTokens.MINIMAP_MARKER
	var centre := size / 2.0
	var rim := DIAMETER * 0.5 - UiTokens.MINIMAP_MARKER_RIM_INSET
	for mk: Dictionary in markers:
		var p := world_to_minimap(mk.pos)
		if mk.get("pin", false) and p.distance_to(centre) > rim:
			p = centre + (p - centre).normalized() * rim
		var tex := marker_texture(mk.kind)
		if tex != null:
			var r := Rect2(p - Vector2(m, m) * 0.5, Vector2(m, m))
			ci.draw_texture_rect(tex, Rect2(r.position + MARKER_SHADOW_OFFSET, r.size), false, MARKER_SHADOW)
			ci.draw_texture_rect(tex, r, false)
		else:
			ci.draw_circle(p, m * 0.35, UiTokens.QUEST)
	var arrow := marker_texture(&"player")
	if arrow != null:
		# Rotated as a textured quad in this layer's own coordinates: a draw_set_transform would move
		# the vertices out of the space the disc-clip shader measures in.
		var pts := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			pts.append(centre + (corner * m * 0.5).rotated(player_angle))
		var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		var shadow := PackedVector2Array()
		for q in pts:
			shadow.append(q + MARKER_SHADOW_OFFSET)
		ci.draw_polygon(shadow, PackedColorArray([MARKER_SHADOW]), uvs, arrow)
		ci.draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, arrow)
	else:
		ci.draw_circle(centre, 3.5, Color.BLACK)
		ci.draw_circle(centre, 2.6, config.minimap_player_color if config else UiTokens.IVORY)


## The I3 icon for a marker kind (player, quest, turnin, exit, captive), resampled to its 16 px
## display size so it stays crisp.
static func marker_texture(kind: StringName) -> Texture2D:
	var id: String = MARKER_ART.get(kind, "")
	if id.is_empty():
		return null
	var px := int(UiTokens.MINIMAP_MARKER)
	return UiTheme.tex_sized(id, Vector2i(px, px))


## Draws one child layer through a callable, so the cells (nearest filter) and the overlay (linear
## filter) can each keep their own filtering while sharing the disc clip.
class Layer extends Control:
	var paint: Callable

	func _init(p_name: String, filter: int, p_paint: Callable) -> void:
		name = p_name
		paint = p_paint
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = filter
		use_parent_material = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		paint.call(self)


## The slim ring around the minimap disc: the approved I1 art (a square canvas whose ring sits at
## the disc's edge), drawn at UiTokens.MINIMAP_RING_DISPLAY. If the file is missing, a drawn gold
## stand-in. Not clipped by the disc shader (its own canvas item).
class MinimapBorder extends Control:
	var radius := 132.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _draw() -> void:
		var c := size / 2.0
		var art := UiTheme.tex(UiTokens.MINIMAP_BORDER)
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
