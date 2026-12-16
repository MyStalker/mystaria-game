class_name CaveLight
extends Node2D
## One lit fixture: the painted wall torch or oil lantern, its flame (F00/F01 frames, a short
## loop) and a warm PointLight2D with soft shadows. Layers stay separate: fixture art, flame and
## runtime light; the rock that blocks the light is the lighting feature's LightOccluderField.
## Positioned at its ground contact so it y-sorts with Rascal under Props.
##
## A light source (group &"light_source", see LightField): it lights cells for sight and casts
## actor shadows through the lighting feature.
##
## A standing lamp (an oil lantern on the floor, not hung on a wall) can be attacked: it has `hp`
## hit points (set by the lighting feature, group &"cave_lamp"). At 0 it breaks: the light goes
## out, the lamp tips over and `broken` fires so the lighting feature can start the fire.

const LIGHT_COLOR := Color(1.0, 0.74, 0.42)
## Gameplay reach in tiles: a cell inside it (and in the flame's line) is lit and can be seen.
const RADIUS_TILES := { &"wall_torch": 5.0, &"oil_lantern": 4.0 }
## Height of the flame above the ground, world pixels (sets how long the shadows it casts are).
const HEIGHT_PX := { &"wall_torch": 30.0, &"oil_lantern": 18.0 }

var kind: StringName
var map: TerrainMap
var light: PointLight2D
var flame: AnimatedSprite2D
var mount_cell := Vector2i(-1, -1)
## Off: no light, no flame (tests and the lantern off/on captures).
var on := true
var base_energy := 1.0
var _time := 0.0
var _phase := 0.0
## The floor cell the fixture stands on.
var cell := Vector2i(-1, -1)
## Standing lamps only (0: not attackable).
var hp := 0
var max_hp := 0
var is_broken := false
var fixture: Sprite2D

signal broken(lamp: CaveLight)


func setup(entry: Dictionary, p_map: TerrainMap, library: CaveArtLibrary, _unused_occluder_root: Node2D = null) -> void:
	map = p_map
	kind = entry.kind
	mount_cell = entry.mount_cell
	cell = entry.cell
	name = "CaveLight_%s" % kind
	add_to_group(&"cave_light")
	add_to_group(&"light_source")
	position = entry.pos
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_phase = float(hash(entry.cell) % 1000) * 0.01

	fixture = Sprite2D.new()
	fixture.texture = library.texture(kind)
	fixture.centered = false
	var ws := library.world_size(kind)
	fixture.scale = Vector2.ONE / library.ppu_of(kind)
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
	var fppu := library.flame_ppu(flame_name)
	flame.scale = Vector2.ONE / fppu * flame_scale
	flame.offset = -Vector2(0.5, 0.96) * fs * fppu
	flame.position = Vector2(entry.flame_pos) - position
	flame.frame = int(_phase * 10.0) % frames.get_frame_count(&"burn")
	flame.play(&"burn")
	add_child(flame)

	light = PointLight2D.new()
	light.color = LIGHT_COLOR
	base_energy = 1.05 if kind == &"wall_torch" else 0.85
	light.energy = base_energy
	light.texture = LightLook.falloff_texture()
	light.texture_scale = LightLook.texture_scale_for(RADIUS_TILES[kind])
	light.position = Vector2(entry.light_pos) - position
	LightLook.apply_shadow(light)
	add_child(light)


func _process(delta: float) -> void:
	_time += delta
	var n := sin(_time * 7.3 + _phase) * 0.5 + sin(_time * 12.9 + _phase * 2.0) * 0.3 + sin(_time * 2.1) * 0.2
	light.energy = base_energy * (0.93 + 0.05 * n)


## True for an oil lantern standing on the floor (lamps can be attacked; wall torches cannot).
func is_standing_lamp() -> bool:
	return kind == &"oil_lantern" and mount_cell.x < 0


## Makes this lamp attackable with `p_hp` hit points (group &"cave_lamp").
func make_breakable(p_hp: int) -> void:
	hp = p_hp
	max_hp = p_hp
	add_to_group(&"cave_lamp")


## An attack lands for `amount` damage. Returns true when this blow broke the lamp.
func take_damage(amount: int) -> bool:
	if is_broken or max_hp <= 0 or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	if hp > 0:
		return false
	is_broken = true
	set_on(false)
	remove_from_group(&"light_source")
	remove_from_group(&"cave_lamp")
	# Tipped over and smashed: lying on its side, darkened.
	fixture.rotation = deg_to_rad(80.0)
	fixture.modulate = Color(0.45, 0.4, 0.38)
	broken.emit(self)
	return true


func light_cell() -> Vector2i:
	return Grid.world_to_cell(light.global_position)


func set_on(value: bool) -> void:
	on = value
	light.visible = on
	flame.visible = on


# --- Light source (LightField) -------------------------------------------------------------

func light_origin() -> Vector2:
	return light.global_position


func light_height() -> float:
	return HEIGHT_PX[kind]


func light_radius_tiles() -> float:
	return RADIUS_TILES[kind]


func light_is_on() -> bool:
	return on and is_inside_tree()
