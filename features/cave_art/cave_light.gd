class_name CaveLight
extends Node2D
## One lit fixture: the painted wall torch or oil lantern, its flame (F00/F01 frames, a short
## loop) and a warm PointLight2D with soft shadows. Layers stay separate: fixture art, flame,
## runtime light and the rock that blocks it (LightOccluder2D per nearby rock cell, rebuilt when
## the terrain changes). Positioned at its ground contact so it y-sorts with Rascal under Props.

const LIGHT_COLOR := Color(1.0, 0.74, 0.42)
const OCCLUDE_RADIUS := 8
const FACE_OCCLUDER_DEPTH := 10.0

var kind: StringName
var map: TerrainMap
var light: PointLight2D
var flame: AnimatedSprite2D
var mount_cell := Vector2i(-1, -1)
var occluder_root: Node2D
var base_energy := 1.0
var _time := 0.0
var _phase := 0.0


func setup(entry: Dictionary, p_map: TerrainMap, library: CaveArtLibrary, p_occluder_root: Node2D) -> void:
	map = p_map
	kind = entry.kind
	mount_cell = entry.mount_cell
	occluder_root = p_occluder_root
	name = "CaveLight_%s" % kind
	add_to_group(&"cave_light")
	position = entry.pos
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_phase = float(hash(entry.cell) % 1000) * 0.01

	var fixture := Sprite2D.new()
	fixture.texture = library.texture(kind)
	fixture.centered = false
	var ws := library.world_size(kind)
	fixture.scale = Vector2.ONE / library.ppu
	fixture.offset = -library.pivot(kind) * Vector2(fixture.texture.get_size())
	if kind == &"wall_torch":
		# Hung on the face: art sits up the wall, sorting point stays at the wall foot.
		fixture.position = Vector2(0, -12)
	add_child(fixture)

	var flame_name := &"flame_torch" if kind == &"wall_torch" else &"flame_lantern"
	var frames := SpriteFrames.new()
	frames.add_animation(&"burn")
	frames.set_animation_speed(&"burn", 7.0)
	for tex in library.flame_frames(flame_name):
		frames.add_frame(&"burn", tex)
	flame = AnimatedSprite2D.new()
	flame.sprite_frames = frames
	flame.animation = &"burn"
	flame.centered = false
	var fs := library.flame_world_size(flame_name)
	var flame_scale := 1.0 if kind == &"wall_torch" else 0.55
	flame.scale = Vector2.ONE / library.ppu * flame_scale
	flame.offset = -Vector2(0.5, 0.96) * fs * library.ppu
	flame.position = Vector2(entry.flame_pos) - position
	flame.frame = int(_phase * 10.0) % frames.get_frame_count(&"burn")
	flame.play(&"burn")
	add_child(flame)

	light = PointLight2D.new()
	light.color = LIGHT_COLOR
	base_energy = 1.05 if kind == &"wall_torch" else 0.85
	light.energy = base_energy
	light.texture = _falloff_texture()
	var radius_px := (5.5 if kind == &"wall_torch" else 4.5) * Grid.TILE_SIZE
	light.texture_scale = radius_px * 2.0 / 256.0
	light.position = Vector2(entry.light_pos) - position
	light.shadow_enabled = true
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	light.shadow_filter_smooth = 3.0
	light.shadow_color = Color(0, 0, 0, 0.85)
	add_child(light)
	map.cell_changed.connect(_on_cell_changed)
	_rebuild_occluders.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	var n := sin(_time * 7.3 + _phase) * 0.5 + sin(_time * 12.9 + _phase * 2.0) * 0.3 + sin(_time * 2.1) * 0.2
	light.energy = base_energy * (0.93 + 0.05 * n)


func light_cell() -> Vector2i:
	return Grid.world_to_cell(light.global_position)


func _on_cell_changed(cell: Vector2i) -> void:
	if Grid.cell_distance(cell, light_cell()) <= OCCLUDE_RADIUS + 1:
		_rebuild_occluders()


## Rock cells near the light block it. A far-wall face keeps only a thin occluder along its top so
## the face itself still catches the light while the rock behind it stays dark.
func _rebuild_occluders() -> void:
	if not is_inside_tree():
		return
	var holder_name := "Occluders_%s" % name
	var old := occluder_root.get_node_or_null(holder_name)
	if old != null:
		occluder_root.remove_child(old)
		old.queue_free()
	var holder := Node2D.new()
	holder.name = holder_name
	occluder_root.add_child(holder)
	var centre := light_cell()
	var t := float(Grid.TILE_SIZE)
	for y in range(-OCCLUDE_RADIUS, OCCLUDE_RADIUS + 1):
		for x in range(-OCCLUDE_RADIUS, OCCLUDE_RADIUS + 1):
			var cell := centre + Vector2i(x, y)
			if not map.is_solid(cell) or cell == mount_cell:
				continue
			var rect := Rect2(Vector2(cell) * t, Vector2(t, t))
			if not map.is_solid(cell + Vector2i(0, 1)):
				rect.size.y = FACE_OCCLUDER_DEPTH
			var poly := OccluderPolygon2D.new()
			poly.polygon = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
			var occ := LightOccluder2D.new()
			occ.occluder = poly
			holder.add_child(occ)


static var _falloff: GradientTexture2D


static func _falloff_texture() -> GradientTexture2D:
	if _falloff == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
		_falloff = GradientTexture2D.new()
		_falloff.gradient = g
		_falloff.fill = GradientTexture2D.FILL_RADIAL
		_falloff.fill_from = Vector2(0.5, 0.5)
		_falloff.fill_to = Vector2(1.0, 0.5)
		_falloff.width = 256
		_falloff.height = 256
	return _falloff
