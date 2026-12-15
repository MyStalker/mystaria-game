class_name FogRenderer
extends Node2D
## Presentation of a VisibilityMap over the world: never-seen cells are opaque, remembered cells
## are shown monochrome, visible cells are untouched. Draws one large quad with fog.gdshader;
## the per-cell state lives in a tiny texture updated only for cells that changed.
##
## Soft edges (Stalker, 2026-12-15: "change the lighting to not display to the player in
## squares"). Gameplay stays per cell: which cells are visible, remembered or unseen is still the
## VisibilityMap's per-cell state, and sight still needs a lit cell. Only the drawing is smooth:
##   - seen: how much of the live world shows at a point (0..1). It is the product of
##       * a narrow soft edge against every cell that is not visible (exactly 0 inside such a
##         cell, so nothing in a hidden cell ever shows: no bleed through the fog),
##       * a wide blurred edge against hidden cells (bilinear, four blurred taps), so the edge
##         of the dark is a soft gradient whose outline no longer follows the cell steps,
##       * the reach of the lights: a smooth radial fade per light, full out to
##         `light_full_share` of its radius and gone `light_edge_tiles` past it, so the lit area
##         reads as the light's circle, not as the staircase of lit cells.
##     Rascal's own cell is always visible (as in the rules), so a small soft disc round him
##     always shows, even with the lantern shut.
##   - explored: the same narrow + wide edge for remembered vs never-seen, so memory fades into
##     the black of unexplored rock instead of ending in squares.
## Where seen < 1 the fog paints over the world with alpha 1 - seen: memory grey on cells out of
## sight (memory = explored x (1 - visible edge)), darkness (the unseen colour) on seen cells
## beyond the lights' reach and on never-seen cells. `soft_sample()` mirrors the shader in
## GDScript for tests.
##
## Sits above terrain and props (z 5) but below feature overlays (z 10), so aim outlines,
## particles and debug overlays stay readable. Anything world-side that must never be seen through
## the fog has to stay below z 5.

const Z := 5
const VALUE := { VisibilityMap.UNSEEN: 0, VisibilityMap.REMEMBERED: 128, VisibilityMap.VISIBLE: 255 }
## How far past the map edge the fog quad reaches, in tiles (covers any zoom level).
const MARGIN_TILES := 80
## Lights passed to the shader (must match MAX_LIGHTS in fog.gdshader). The nearest to the eye win.
const MAX_LIGHTS := 64
## Directions of the four blur taps of the wide edge (kept in step with fog.gdshader).
const BLUR_DIRS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]

var vis: VisibilityMap
var config: VisibilityConfig
## Where sight needs light (underground): the LightField whose sources limit what shows.
var light_field: LightField
## Rascal: his own cell is always seen.
var eye_node: Node2D
var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial
## Per light: x, y (world px), distance where it is fully seen, distance where it is gone (px).
var _lights := PackedVector4Array()
var _eye := Vector4.ZERO


func setup(p_vis: VisibilityMap, p_config: VisibilityConfig) -> void:
	vis = p_vis
	config = p_config
	z_index = Z
	z_as_relative = false
	# R: state (0 unseen, 128 remembered, 255 visible). G: 255 on visible cells, the wide edge's
	# mask for sight. B: 255 on explored cells, the wide edge's mask for memory. (The shader reads
	# R unfiltered for the narrow edge and G/B bilinear for the wide one.)
	_image = Image.create(vis.grid_size.x, vis.grid_size.y, false, Image.FORMAT_RGBA8)
	for y in vis.grid_size.y:
		for x in vis.grid_size.x:
			_write(vis.grid_to_cell(Vector2i(x, y)))
	_texture = ImageTexture.create_from_image(_image)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://features/visibility/fog.gdshader")
	_material.set_shader_parameter(&"state_tex", _texture)
	_material.set_shader_parameter(&"mask_tex", _texture)
	_material.set_shader_parameter(&"grid_origin", Vector2(vis.grid_to_cell(Vector2i.ZERO) * Grid.TILE_SIZE))
	_material.set_shader_parameter(&"grid_size", Vector2(vis.grid_size))
	_material.set_shader_parameter(&"tile_size", float(Grid.TILE_SIZE))
	_material.set_shader_parameter(&"remembered_brightness", config.remembered_brightness)
	_material.set_shader_parameter(&"remembered_lift", config.remembered_lift)
	_material.set_shader_parameter(&"remembered_tint", config.remembered_tint)
	_material.set_shader_parameter(&"unseen_color", config.unseen_color)
	_material.set_shader_parameter(&"edge_tiles", config.soft_edge_tiles)
	_material.set_shader_parameter(&"blur_tiles", config.soft_blur_tiles)
	material = _material
	# Fog is not a surface: lanterns must not light it up.
	light_mask = 0
	vis.changed.connect(_on_changed)
	DebugFlags.changed.connect(_on_debug_flag)
	set_debug_view(DebugFlags.is_on(&"line_of_sight"))
	refresh_lights()
	queue_redraw()


## The world's ambient (CanvasModulate colour) the remembered greys are compensated for.
func set_ambient(color: Color) -> void:
	_material.set_shader_parameter(&"ambient", Vector3(color.r, color.g, color.b))


## Sight needs light here: the lit area is drawn as the lights' own soft circles round `p_eye`.
func set_light_field(field: LightField, p_eye: Node2D) -> void:
	light_field = field
	eye_node = p_eye
	_material.set_shader_parameter(&"light_limits_sight", field != null)
	refresh_lights()


func set_debug_view(on: bool) -> void:
	_material.set_shader_parameter(&"debug_view", on)


## Fog value (0 unseen, 128 remembered, 255 visible) currently uploaded for a cell. For tests.
func value_at(cell: Vector2i) -> int:
	if not vis.in_grid(cell):
		return 0
	return _image.get_pixelv(vis.cell_to_grid(cell)).r8


func _process(_delta: float) -> void:
	# Lights and Rascal move every frame; the shader follows them smoothly between sight updates.
	if light_field != null:
		refresh_lights()


## Sends the lights' positions and reach to the shader.
func refresh_lights() -> void:
	_lights.clear()
	_eye = Vector4.ZERO
	if light_field == null:
		_upload_lights()
		return
	var t := float(Grid.TILE_SIZE)
	var has_eye := eye_node != null and is_instance_valid(eye_node) and eye_node.is_inside_tree()
	var eye := eye_node.global_position if has_eye else Vector2.ZERO
	var found: Array = []
	for src in light_field.active_sources():
		if not src.light_is_on():
			continue
		var r: float = src.light_radius_tiles()
		if r <= 0.0:
			continue
		var o: Vector2 = src.light_origin()
		found.append([o.distance_squared_to(eye), o, r])
	if found.size() > MAX_LIGHTS:
		found.sort_custom(func(a, b): return a[0] < b[0])
		found.resize(MAX_LIGHTS)
	for f in found:
		var o: Vector2 = f[1]
		var r: float = f[2]
		_lights.append(Vector4(o.x, o.y, r * config.light_full_share * t, (r + config.light_edge_tiles) * t))
	if has_eye:
		_eye = Vector4(eye.x, eye.y, config.eye_full_tiles * t, config.eye_reach_tiles * t)
	_upload_lights()


func _upload_lights() -> void:
	var arr := _lights.duplicate()
	var n := arr.size()
	arr.resize(MAX_LIGHTS)
	_material.set_shader_parameter(&"lights", arr)
	_material.set_shader_parameter(&"light_count", n)
	_material.set_shader_parameter(&"eye", _eye)


## Lights as sent to the shader (x, y, full px, gone px). For tests.
func shader_lights() -> PackedVector4Array:
	return _lights


func _write(cell: Vector2i) -> void:
	if not vis.in_grid(cell):
		return
	var s := vis.get_state(cell)
	var g := 255 if s == VisibilityMap.VISIBLE else 0
	var b := 255 if s != VisibilityMap.UNSEEN else 0
	_image.set_pixelv(vis.cell_to_grid(cell), Color8(VALUE[s], g, b, 255))


func _on_changed(cells: Array[Vector2i]) -> void:
	for cell in cells:
		_write(cell)
	_texture.update(_image)


func _on_debug_flag(flag: StringName, enabled: bool) -> void:
	if flag == &"line_of_sight":
		set_debug_view(enabled)


func _draw() -> void:
	var top_left := Vector2(vis.grid_to_cell(Vector2i.ZERO) - Vector2i(MARGIN_TILES, MARGIN_TILES)) * Grid.TILE_SIZE
	var size := Vector2(vis.grid_size + Vector2i(MARGIN_TILES, MARGIN_TILES) * 2) * Grid.TILE_SIZE
	draw_rect(Rect2(top_left, size), Color.WHITE)


# --- GDScript mirror of fog.gdshader (tests) -------------------------------------------------

## (seen, memory) at a world point, 0..1 each, as the shader draws it: how much of the live
## world shows, and how much of what covers the rest is memory grey (the rest of it is darkness).
func soft_sample(world_pos: Vector2) -> Vector2:
	var t := float(Grid.TILE_SIZE)
	var origin := Vector2(vis.grid_to_cell(Vector2i.ZERO) * Grid.TILE_SIZE)
	var g := (world_pos - origin) / t
	var c := Vector2i(floori(g.x), floori(g.y))
	var dv := 2.0
	var de := 2.0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			var s := _state_at_grid(n)
			var lo := Vector2(n)
			var q := Vector2(maxf(maxf(lo.x - g.x, g.x - lo.x - 1.0), 0.0), maxf(maxf(lo.y - g.y, g.y - lo.y - 1.0), 0.0))
			var d := q.length()
			if s < 0.75:
				dv = minf(dv, d)
			if s < 0.25:
				de = minf(de, d)
	var edge := config.soft_edge_tiles
	var h_vis := _smoothstep(0.0, edge, dv)
	var h_exp := _smoothstep(0.0, edge, de)
	var b := Vector2.ZERO
	for dir in BLUR_DIRS:
		b += _bilinear_gb(g + dir * config.soft_blur_tiles)
	b *= 0.25
	var vis_amt := h_vis * _smoothstep(0.5, 1.0, b.x)
	var exp_amt := h_exp * _smoothstep(0.5, 1.0, b.y)
	var lit := 1.0
	if light_field != null:
		var dark := 1.0
		for l in _lights:
			dark *= _smoothstep(l.z, l.w, world_pos.distance_to(Vector2(l.x, l.y)))
		lit = 1.0 - dark
	var seen := vis_amt * lit
	if _eye.w > 0.0:
		var eye_amt := (1.0 - _smoothstep(_eye.z, _eye.w, world_pos.distance_to(Vector2(_eye.x, _eye.y)))) * h_vis
		seen = maxf(seen, eye_amt)
	return Vector2(seen, exp_amt * (1.0 - vis_amt))


func _state_at_grid(p: Vector2i) -> float:
	if p.x < 0 or p.y < 0 or p.x >= vis.grid_size.x or p.y >= vis.grid_size.y:
		return 0.0
	return _image.get_pixelv(p).r


## Bilinear G/B like a linear-filtered texture with clamp-to-edge (texel centres at +0.5).
func _bilinear_gb(g: Vector2) -> Vector2:
	var gc := g - Vector2(0.5, 0.5)
	var c0 := Vector2i(floori(gc.x), floori(gc.y))
	var f := gc - Vector2(c0)
	var a := _gb(c0)
	var bb := _gb(c0 + Vector2i(1, 0))
	var cc := _gb(c0 + Vector2i(0, 1))
	var dd := _gb(c0 + Vector2i(1, 1))
	return a.lerp(bb, f.x).lerp(cc.lerp(dd, f.x), f.y)


func _gb(p: Vector2i) -> Vector2:
	var q := Vector2i(clampi(p.x, 0, vis.grid_size.x - 1), clampi(p.y, 0, vis.grid_size.y - 1))
	var col := _image.get_pixelv(q)
	return Vector2(col.g, col.b)


static func _smoothstep(e0: float, e1: float, x: float) -> float:
	var k := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)
