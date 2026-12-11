extends Node2D
## Draws progressive damage on terrain cells: lightly cracked, heavily cracked, nearly destroyed.
## Reads TerrainMap damage only (presentation). Lives under TerrainView so it sits on the tiles,
## below Rascal, props and any visibility overlay.
##
## Crack art is three reusable overlays shared by every terrain. Illustrated overlays can be
## supplied in MiningConfig.crack_textures; otherwise placeholder cracks are generated here.

const VARIANTS := 2

var map: TerrainMap
var config: MiningConfig
## Cell -> stage (1..3) for every damaged standing cell.
var stages: Dictionary = {}

var _textures: Array = []  # [variant][stage-1] -> Texture2D


func bind(p_map: TerrainMap, p_config: MiningConfig) -> void:
	map = p_map
	config = p_config
	_textures = _build_textures(config)
	map.damage_changed.connect(_on_damage_changed)
	map.cell_changed.connect(_on_cell_changed)
	stages.clear()
	for y in map.size.y:
		for x in map.size.x:
			_refresh(Vector2i(x, y))
	queue_redraw()


func stage_at(cell: Vector2i) -> int:
	return stages.get(cell, 0)


func _on_damage_changed(cell: Vector2i, _damage: float) -> void:
	_refresh(cell)


func _on_cell_changed(cell: Vector2i) -> void:
	_refresh(cell)


func _refresh(cell: Vector2i) -> void:
	var stage := 0
	if map.is_solid(cell) and map.get_damage(cell) > 0.0:
		stage = Excavation.damage_stage(map, cell)
	if stage == stages.get(cell, 0):
		return
	if stage == 0:
		stages.erase(cell)
	else:
		stages[cell] = stage
	queue_redraw()


func _draw() -> void:
	for cell: Vector2i in stages:
		var stage: int = stages[cell]
		var rect := Grid.cell_rect(cell)
		var variant: int = absi(hash(cell)) % _textures.size()
		var art: Texture2D = map.get_terrain(cell).texture
		if art != null and art.get_image() != null and art.get_image().detect_alpha() != Image.ALPHA_NONE:
			# Shaped art (surface boulders): darken and crack only the rock, not the ground around it.
			draw_texture_rect(art, rect, false, Color(0, 0, 0, config.stage_darkening * stage))
			draw_texture_rect(_masked(art, variant, stage), rect, false)
		else:
			draw_rect(rect, Color(0, 0, 0, config.stage_darkening * stage))
			draw_texture_rect(_textures[variant][stage - 1], rect, false)


var _masked_cache := {}


## Crack texture limited to the opaque pixels of `art` (cached per art, variant and stage).
func _masked(art: Texture2D, variant: int, stage: int) -> Texture2D:
	var key := [art.get_rid(), variant, stage]
	if _masked_cache.has(key):
		return _masked_cache[key]
	var crack: Image = _textures[variant][stage - 1].get_image()
	var mask := art.get_image()
	mask.convert(Image.FORMAT_RGBA8)
	if mask.get_size() != crack.get_size():
		mask.resize(crack.get_width(), crack.get_height())
	var out := Image.create(crack.get_width(), crack.get_height(), false, Image.FORMAT_RGBA8)
	for y in crack.get_height():
		for x in crack.get_width():
			var c := crack.get_pixel(x, y)
			var m := mask.get_pixel(x, y).a
			c.a *= 1.0 if m > 0.6 else 0.0
			out.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(out)
	_masked_cache[key] = tex
	return tex


static func _build_textures(cfg: MiningConfig) -> Array:
	if cfg.crack_textures.size() >= 3:
		return [[cfg.crack_textures[0], cfg.crack_textures[1], cfg.crack_textures[2]]]
	var out := []
	for v in VARIANTS:
		var group := []
		for stage in range(1, 4):
			group.append(ImageTexture.create_from_image(crack_image(stage, 1000 + v)))
		out.append(group)
	return out


## Placeholder crack art for a stage (1..3). Stages are cumulative: each draws the previous
## stage's cracks plus more, so damage visibly grows. Deterministic per `variant_seed`.
static func crack_image(stage: int, variant_seed: int) -> Image:
	var s := Grid.TILE_SIZE
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = variant_seed
	var dark := Color(0.06, 0.05, 0.06, 0.9)
	var light := Color(1, 1, 1, 0.22)
	var origin := Vector2(s * 0.5 + rng.randf_range(-4, 4), s * 0.5 + rng.randf_range(-4, 4))
	# Cracks per stage: a few short ones, then longer branches, then cracks reaching the edges.
	var plan := [[3, 6.0], [3, 10.0], [4, 16.0]]
	for st in stage:
		var count: int = plan[st][0]
		var length: float = plan[st][1]
		for n in count:
			var angle := rng.randf() * TAU
			var start := origin if st == 0 else origin + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2, 8)
			_crack(img, rng, start, angle, length, dark, light, st >= 1)
	if stage >= 3:
		# Nearly destroyed: chunks missing at two corners and loose fragments.
		for corner in 2:
			var cx := 0 if rng.randf() < 0.5 else s - 1
			var cy := 0 if rng.randf() < 0.5 else s - 1
			var size := rng.randi_range(4, 7)
			for y in size:
				for x in size - y:
					var px := cx + (x if cx == 0 else -x)
					var py := cy + (y if cy == 0 else -y)
					img.set_pixel(px, py, Color(0.03, 0.02, 0.03, 0.85))
	return img


static func _crack(img: Image, rng: RandomNumberGenerator, start: Vector2, angle: float, length: float, dark: Color, light: Color, wide: bool) -> void:
	var p := start
	var travelled := 0.0
	while travelled < length:
		angle += rng.randf_range(-0.6, 0.6)
		var step := rng.randf_range(2.0, 4.0)
		var next := p + Vector2.from_angle(angle) * step
		_line(img, p + Vector2(1, 1), next + Vector2(1, 1), light)
		_line(img, p, next, dark)
		if wide and travelled < length * 0.6:
			# Deeper cracks open wider near where they start.
			_line(img, p + Vector2(1, 0), next + Vector2(1, 0), dark)
		p = next
		travelled += step
		if rng.randf() < 0.18:
			# Small side branch.
			var b := p + Vector2.from_angle(angle + rng.randf_range(0.8, 1.4) * (1 if rng.randf() < 0.5 else -1)) * rng.randf_range(2, 4)
			_line(img, p, b, dark)


static func _line(img: Image, a: Vector2, b: Vector2, color: Color) -> void:
	var steps := maxi(1, ceili(a.distance_to(b) * 1.5))
	var s := img.get_width()
	for i in steps + 1:
		var q := a.lerp(b, float(i) / steps)
		var x := int(q.x)
		var y := int(q.y)
		if x >= 0 and y >= 0 and x < s and y < s:
			img.set_pixel(x, y, color)
