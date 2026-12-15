class_name ActorShadowLayer
extends Node2D
## Cast shadows for every actor, from every light that reaches it. Drawn on the ground (inside
## TerrainView, above the floor and wall art, below every prop and actor).
##
## Any node can cast: join group &"casts_shadow" and answer shadow_caster_info() with
##   { texture: Texture2D, rect: Rect2 (the sprite's draw rect, feet at the origin),
##     feet: Vector2 (world position of the feet), height: float (body height, world pixels) }
## or {} to cast nothing this frame (dead, hidden, carried). Rascal and every EnemyActor (the
## runt, miner, hunter and any enemy added later) already do.
##
## For each light (LightField source) that reaches the actor's cell, the silhouette is laid on the
## ground pointing straight away from that light: a light to the west throws the shadow east, a
## light behind him throws it toward the camera. Its length follows the flame's height and the
## distance to it (a low flame close by throws a long shadow, as a real one does), its strength
## follows how much of the actor's light comes from that light, so two lamps give two lighter
## shadows. Shadows are soft and tinted, never solid black (actor_shadow.gdshader).

## Strongest shadow, alpha (with a single light right beside the actor).
const MAX_ALPHA := 0.58
## Light from elsewhere that fills a shadow in (as a share of one full light).
const FILL := 0.22
## Shadow length limits, in body heights.
const MIN_LENGTH := 0.35
const MAX_LENGTH := 2.1
## Lights dimmer than this at the actor cast no visible shadow.
const MIN_LEVEL := 0.05
## A light's shadow fades out over this many tiles before the edge of its reach.
const EDGE_FADE_TILES := 1.5

var field: LightField
## Shadows drawn last frame (for tests and captures): Array of { caster, light, dir, length, alpha }.
var last_cast: Array[Dictionary] = []


func setup(p_field: LightField) -> void:
	field = p_field
	name = "ActorShadows"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://features/lighting/actor_shadow.gdshader")
	material = mat
	# The shadows are darkness: they take no light themselves.
	light_mask = 0


func _process(_delta: float) -> void:
	queue_redraw()


## Shadow pieces for one caster: Array of { light, dir, length, alpha }.
func shadows_for(info: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if field == null or info.is_empty():
		return out
	var feet: Vector2 = info.feet
	var levels: Array[float] = []
	var lights: Array[Node] = []
	var total := 0.0
	for src in field.active_sources():
		var lv := field.source_level_at(src, feet)
		if lv < MIN_LEVEL:
			continue
		lights.append(src)
		levels.append(lv)
		total += lv
	for i in lights.size():
		var src := lights[i]
		var lv := levels[i]
		var from: Vector2 = src.light_origin()
		var d := feet - from
		var dist := d.length()
		if dist < 1.0:
			# A light the actor carries at its own feet (an enemy's lantern) throws no shadow of
			# it; it still washes out the shadows other lights throw (counted in `total`).
			continue
		var dir := d / dist
		var body: float = maxf(info.height, 1.0)
		var flame: float = maxf(src.light_height(), 1.0)
		# Similar triangles: a flame at height H, a body of height h at distance D throws a shadow
		# h * D / (H - h) long; flames lower than the head are clamped to the longest shadow.
		var length := body * MAX_LENGTH
		if flame > body * 0.55:
			length = body * dist / maxf(flame - body * 0.45, 1.0)
		length = clampf(length, body * MIN_LENGTH, body * MAX_LENGTH)
		# A light right on top of the actor washes the cast shadow out to a pool at the feet.
		var alpha := MAX_ALPHA * lv / (total + FILL)
		if dist < 6.0:
			alpha *= dist / 6.0
		# Fades out smoothly over the last tiles of the light's reach (the lit test is per cell, so
		# without this the shadow would pop on or off as the actor crosses a cell border).
		var reach: float = src.light_radius_tiles()
		alpha *= 1.0 - smoothstep(reach - EDGE_FADE_TILES, reach, dist / Grid.TILE_SIZE)
		out.append({ "light": src, "dir": dir, "length": length, "alpha": alpha })
	return out


func _draw() -> void:
	last_cast.clear()
	for caster in get_tree().get_nodes_in_group(&"casts_shadow"):
		if not (caster is CanvasItem) or not caster.is_visible_in_tree():
			continue
		var info: Dictionary = caster.shadow_caster_info()
		if info.is_empty() or info.get("texture") == null:
			continue
		var tex: Texture2D = info.texture
		var rect: Rect2 = info.rect
		var body: float = maxf(info.height, 1.0)
		var feet_local := to_local(info.feet)
		for s in shadows_for(info):
			var dir: Vector2 = s.dir
			# Sprite up (0, -1) goes along `dir` for `length`; sprite right goes across it, never
			# mirrored (a shadow thrown toward the camera is the figure upside down, left still
			# left). A light from the side sees the figure edge-on, so its shadow is a little slimmer.
			var across := Vector2(-dir.y, dir.x)
			if across.x < 0.0 or (is_zero_approx(across.x) and across.y < 0.0):
				across = -across
			across *= lerpf(1.0, 0.72, absf(dir.x))
			var xf := Transform2D(across, -dir * (s.length / body), feet_local)
			draw_set_transform_matrix(xf)
			draw_texture_rect(tex, rect, false, Color(1, 1, 1, s.alpha))
			var entry := s.duplicate()
			entry["caster"] = caster
			last_cast.append(entry)
	draw_set_transform_matrix(Transform2D.IDENTITY)
