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
##
## Walls stop shadows (clip_to_walls). The shadow is cut where its centre line first meets rock it
## may not lie on, and whatever is left is clipped to the cells it may lie on, so a shadow thrown
## sideways never runs over a wall top or through a thin wall onto the floor beyond. The one wall it
## may climb is a far-wall face (rock with open floor directly south, painted inside that rock cell)
## when it is thrown mostly away from the camera: in the tilted view that face stands up facing the
## viewer, so a shadow thrown north runs up it. It stops at the top of the face.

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
## How much of a shadow's direction must point away from the camera (north, -y) for it to climb a
## far-wall face: 0.5 is within 60 degrees of straight north. Sideways shadows never climb.
const CLIMB_MIN_NORTH := 0.5
## Step along a shadow's centre line when finding the first wall it meets (world pixels).
const CUT_STEP := 1.0
## Shadows stop this far short of a wall (world pixels): the wall's painted rim reaches about this
## far over the floor cell beside it (measured on the D cave art, 2026-12-17).
const WALL_INSET := 6.0

var field: LightField
## Clip shadows to the floor (and climbable far-wall faces). On by default.
var clip_to_walls := true
## Shadows drawn last frame (for tests and captures): Array of { caster, light, dir, length, alpha,
## cut (how far along `dir` the shadow may reach before a wall), polygons (world-space pieces drawn,
## after clipping to walls) }.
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
	var to_layer := get_global_transform().affine_inverse()
	for caster in get_tree().get_nodes_in_group(&"casts_shadow"):
		if not (caster is CanvasItem) or not caster.is_visible_in_tree():
			continue
		var info: Dictionary = caster.shadow_caster_info()
		if info.is_empty() or info.get("texture") == null:
			continue
		var tex: Texture2D = info.texture
		for s in shadows_for(info):
			var g := shadow_geometry(info, s)
			var color := Color(1, 1, 1, s.alpha)
			draw_set_transform_matrix(to_layer)
			var polys: Array = g.polygons
			var uvs: Array = g.uvs
			for i in polys.size():
				var pts: PackedVector2Array = polys[i]
				var cols := PackedColorArray()
				cols.resize(pts.size())
				cols.fill(color)
				draw_polygon(pts, cols, uvs[i], tex)
			var entry := s.duplicate()
			entry["caster"] = caster
			entry["cut"] = g.cut
			entry["polygons"] = polys
			last_cast.append(entry)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Sprite-to-world transform of one shadow piece: sprite up (0, -1) goes along `dir` for `length`
## (per body height), sprite right goes across it, never mirrored (a shadow thrown toward the
## camera is the figure upside down, left still left). A light from the side sees the figure
## edge-on, so its shadow is a little slimmer.
static func shadow_transform(info: Dictionary, s: Dictionary) -> Transform2D:
	var dir: Vector2 = s.dir
	var body: float = maxf(info.height, 1.0)
	var across := Vector2(-dir.y, dir.x)
	if across.x < 0.0 or (is_zero_approx(across.x) and across.y < 0.0):
		across = -across
	across *= lerpf(1.0, 0.72, absf(dir.x))
	return Transform2D(across, -dir * (s.length / body), info.feet)


## The world-space pieces one shadow is drawn as: { polygons: Array[PackedVector2Array],
## uvs: Array[PackedVector2Array] (texture 0..1), cut: float }. Without walls in the way it is the
## one quad of the sprite laid on the ground; walls cut and clip it (see the class notes).
func shadow_geometry(info: Dictionary, s: Dictionary) -> Dictionary:
	var rect: Rect2 = info.rect
	var body: float = maxf(info.height, 1.0)
	var xf := shadow_transform(info, s)
	var dir: Vector2 = s.dir
	var terrain: TerrainMap = field.terrain if field != null else null
	var cut := INF
	var draw_rect := rect
	if clip_to_walls and terrain != null:
		# The far end of the sprite rect, as a distance along dir from the feet.
		var reach: float = -rect.position.y * s.length / body
		cut = clear_distance(terrain, info.feet, dir, reach)
		if cut < reach:
			var top: float = -cut * body / s.length
			draw_rect = Rect2(rect.position.x, top, rect.size.x, rect.end.y - top)
	var quad := PackedVector2Array([
		xf * draw_rect.position, xf * Vector2(draw_rect.end.x, draw_rect.position.y),
		xf * draw_rect.end, xf * Vector2(draw_rect.position.x, draw_rect.end.y)])
	var polys: Array = []
	if not clip_to_walls or terrain == null:
		polys.append(quad)
	elif draw_rect.size.y > 0.0:
		polys = clip_to_ground(terrain, quad, dir)
	var inv := xf.affine_inverse()
	var uvs: Array = []
	for poly: PackedVector2Array in polys:
		var uv := PackedVector2Array()
		uv.resize(poly.size())
		for i in poly.size():
			uv[i] = (inv * poly[i] - rect.position) / rect.size
		uvs.append(uv)
	return { "polygons": polys, "uvs": uvs, "cut": cut }


## May a shadow thrown along `dir` lie on `cell`? Open floor always; a far-wall face (rock with open
## floor directly south) only when the shadow is thrown mostly north.
static func shadow_may_cover(terrain: TerrainMap, cell: Vector2i, dir: Vector2) -> bool:
	if not terrain.is_solid(cell):
		return true
	return -dir.y >= CLIMB_MIN_NORTH and not terrain.is_solid(cell + Vector2i(0, 1))


## How far (world pixels, up to `reach`) a shadow's centre line runs from `feet` along `dir`
## before it meets a cell it may not lie on.
static func clear_distance(terrain: TerrainMap, feet: Vector2, dir: Vector2, reach: float) -> float:
	var d := 0.0
	while d < reach:
		var next := minf(d + CUT_STEP, reach)
		if not shadow_may_cover(terrain, Grid.world_to_cell(feet + dir * next), dir):
			return maxf(d - WALL_INSET, 0.0)
		d = next
	return reach


## `quad` (convex, world space) cut down to the cells a shadow along `dir` may lie on, as convex
## pieces (one per run of such cells in each row).
static func clip_to_ground(terrain: TerrainMap, quad: PackedVector2Array, dir: Vector2) -> Array:
	var out: Array = []
	var box := Rect2(quad[0], Vector2.ZERO)
	for p in quad:
		box = box.expand(p)
	var t := float(Grid.TILE_SIZE)
	var c0 := Grid.world_to_cell(box.position)
	var c1 := Grid.world_to_cell(box.end)
	var any_blocked := false
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			if not shadow_may_cover(terrain, Vector2i(x, y), dir):
				any_blocked = true
				break
		if any_blocked:
			break
	if not any_blocked:
		out.append(quad)
		return out
	for y in range(c0.y, c1.y + 1):
		var x := c0.x
		while x <= c1.x:
			if not shadow_may_cover(terrain, Vector2i(x, y), dir):
				x += 1
				continue
			var start := x
			while x <= c1.x and shadow_may_cover(terrain, Vector2i(x, y), dir):
				x += 1
			# Ends that meet a wall stop WALL_INSET short of it.
			var x0 := start * t + (WALL_INSET if not shadow_may_cover(terrain, Vector2i(start - 1, y), dir) else 0.0)
			var x1 := x * t - (WALL_INSET if not shadow_may_cover(terrain, Vector2i(x, y), dir) else 0.0)
			if x1 <= x0:
				continue
			var run := PackedVector2Array([
				Vector2(x0, y * t), Vector2(x1, y * t), Vector2(x1, (y + 1) * t), Vector2(x0, (y + 1) * t)])
			for piece in Geometry2D.intersect_polygons(quad, run):
				if piece.size() >= 3:
					out.append(piece)
	return out
