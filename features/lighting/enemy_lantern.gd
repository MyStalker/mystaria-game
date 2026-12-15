class_name EnemyLantern
extends Node2D
## The lantern every enemy carries (Stalker, 2026-12-15: "enemies carry lanterns that give slightly
## less light"): reach and brightness are `enemy_lantern_ratio` of Rascal's oil lantern. A light
## source for LightField, so the tiles round an enemy are lit (Rascal can see it coming, and it can
## see him) and actors near it cast shadows away from it.
##
## Lives in the world, not under the enemy, so its glow still shows while the enemy itself is out
## of sight (a light moving in the dark); the lantern art is drawn only while the enemy is shown.
## Lit while the enemy is up and fighting; it goes out when the enemy is incapacitated, captured
## or dead (PROVISIONAL: a downed enemy drops its light).

const CAVE_LIB_SPRITE := &"oil_lantern"
const ART_SCALE := 0.5

var actor: EnemyActor
var item: LightItemDef
var ratio := 0.85
var light: PointLight2D
var _art: Texture2D
var _flames: Array[Texture2D] = []
var _t := 0.0
var _on := false
## Put out on purpose (tests, and later a doused lantern).
var doused := false


func setup(p_actor: EnemyActor, p_item: LightItemDef, p_ratio: float) -> void:
	actor = p_actor
	item = p_item
	ratio = p_ratio
	name = "EnemyLantern_%s" % actor.name
	add_to_group(&"light_source")
	add_to_group(&"enemy_lantern")
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_t = float(absi(actor.get_instance_id()) % 100) * 0.07
	var lib := CaveArtLibrary.shared()
	if lib.has(CAVE_LIB_SPRITE):
		_art = lib.texture(CAVE_LIB_SPRITE)
		_flames = lib.flame_frames(&"flame_lantern")
	light = PointLight2D.new()
	light.name = "Light"
	light.texture = LightLook.falloff_texture()
	light.color = item.light_color
	light.texture_scale = LightLook.texture_scale_for(light_radius_tiles())
	light.position = Vector2(8, -9)
	LightLook.apply_shadow(light)
	add_child(light)
	_follow()


func _process(delta: float) -> void:
	if not is_instance_valid(actor):
		queue_free()
		return
	_t += delta
	_follow()
	var on := light_is_on()
	light.visible = on
	if on:
		var n := sin(_t * 7.7) * 0.5 + sin(_t * 12.1 + 0.7) * 0.3 + sin(_t * 2.6) * 0.2
		light.energy = item.light_energy * ratio * (0.94 + 0.05 * n)
	if on != _on or on:
		_on = on
		queue_redraw()


func _follow() -> void:
	var info: Dictionary = actor.shadow_caster_info() if actor.combatant != null else {}
	# Feet of the enemy (the same point its shadow starts from).
	global_position = info.get("feet", actor.global_position) if not info.is_empty() else actor.global_position
	var side := -1.0 if actor.facing == FacingDir.LEFT else 1.0
	light.position = Vector2(8.0 * side, -9.0)


func _draw() -> void:
	if not actor.visible or not light_is_on():
		return
	var hand := light.position
	if _art == null:
		draw_rect(Rect2(hand + Vector2(-3, -4), Vector2(6, 8)), Color(0.95, 0.72, 0.36))
		return
	var lib := CaveArtLibrary.shared()
	var size := lib.world_size(CAVE_LIB_SPRITE) * ART_SCALE
	var top_left := hand + Vector2(-size.x * 0.5, -size.y * 0.25)
	draw_texture_rect(_art, Rect2(top_left, size), false)
	if _flames.size() > 0:
		var tex := _flames[int(_t * 7.0) % _flames.size()]
		var fs := lib.flame_world_size(&"flame_lantern") * ART_SCALE * 0.5
		var c := top_left + Vector2(size.x * 0.5, size.y * 0.55)
		draw_texture_rect(tex, Rect2(c - Vector2(fs.x * 0.5, fs.y * 0.9), fs), false)


# --- Light source (LightField) -------------------------------------------------------------

func light_origin() -> Vector2:
	return global_position


func light_height() -> float:
	return item.light_height_px


func light_radius_tiles() -> float:
	return item.light_radius_tiles * ratio


func light_is_on() -> bool:
	return not doused and is_inside_tree() and is_instance_valid(actor) and actor.is_inside_tree() \
		and actor.combatant != null and actor.combatant.state == Combatant.State.ACTIVE and not actor.escorting
