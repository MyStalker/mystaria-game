class_name CharacterSprites
## Registry and drawing for four-way character sprites.
##
## Every character has one image per facing, at a stable asset ID:
##   char_<character>_<down|up|left|right>
##   -> res://assets/characters/<character>/char_<character>_<facing>.png
## The current files are simple placeholders from tools/generate_character_placeholders.py. Final
## art replaces them file for file (same name, canvas and foot point, see
## assets/characters/README.md) and the game picks it up with no code change.
##
## Any CanvasItem can draw a character with `draw_character()`. A missing file draws an obvious
## magenta stand-in with an arrow, so a typo in an ID is visible rather than silent.

## Every character in the slice, by character ID.
const CHARACTERS: Array[StringName] = [
	&"rascal", &"kobold_runt", &"kobold_miner", &"kobold_hunter", &"kharak", &"vespera", &"mel",
]

const ROOT := "res://assets/characters/"
## Image pixels per world pixel. Files are 2x so they stay crisp when the camera zooms in.
const PIXELS_PER_UNIT := 2.0
## Canvas per footprint tile, in world pixels, and the foot point inside it.
const TILE_CANVAS := Vector2(32, 48)
const FOOT := Vector2(16, 44)

static var _cache := {}


static func asset_id(character: StringName, dir: int) -> StringName:
	return StringName("char_%s_%s" % [character, FacingDir.name_of(dir)])


static func asset_path(character: StringName, dir: int) -> String:
	return "%s%s/%s.png" % [ROOT, character, asset_id(character, dir)]


## The texture for a character and facing, or null when the file does not exist.
static func texture_for(character: StringName, dir: int) -> Texture2D:
	var path := asset_path(character, dir)
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache[path] = tex
	return tex


static func has_all_facings(character: StringName) -> bool:
	for d in FacingDir.ALL:
		if texture_for(character, d) == null:
			return false
	return true


## World-space size of a character's image (footprint 2 is twice as large).
static func world_size(tex: Texture2D) -> Vector2:
	return tex.get_size() / PIXELS_PER_UNIT


## Draws `character` facing `dir` on `canvas` with its feet at `feet` (canvas-local).
## `lift` raises the body off the ground (walk bob, hops) while the shadow stays put. `lying` lays
## it on its side (dead or knocked flat). Resets the canvas draw transform.
static func draw_character(canvas: CanvasItem, character: StringName, dir: int, feet: Vector2,
		tint: Color = Color.WHITE, lying: bool = false, lift: float = 0.0) -> void:
	var tex := texture_for(character, dir)
	var tiles := 1.0 if tex == null else world_size(tex).x / TILE_CANVAS.x
	draw_shadow(canvas, feet, tiles)
	if tex == null:
		_draw_missing(canvas, dir, feet + Vector2(0, -lift), tint)
		return
	var size := world_size(tex)
	var foot := FOOT * tiles
	feet.y -= lift
	if lying:
		# Pivot round the feet so the body lies along the ground.
		canvas.draw_set_transform(feet + Vector2(-size.y * 0.35, -2.0 * tiles), -PI / 2.0, Vector2.ONE)
		canvas.draw_texture_rect(tex, Rect2(-foot, size), false, tint)
	else:
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		canvas.draw_texture_rect(tex, Rect2(feet - foot, size), false, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What ActorShadowLayer needs to cast this character's shadow (see that class): the sprite, its
## draw rect with the feet at the origin, the world feet and the body height. {} if no sprite.
static func shadow_caster_info(character: StringName, dir: int, feet_world: Vector2) -> Dictionary:
	var tex := texture_for(character, dir)
	if tex == null:
		return {}
	var size := world_size(tex)
	var tiles := size.x / TILE_CANVAS.x
	var foot := FOOT * tiles
	return { "texture": tex, "rect": Rect2(-foot, size), "feet": feet_world, "height": foot.y * 0.85 }


## Soft oval shadow under the feet, `tiles` wide footprint.
static func draw_shadow(canvas: CanvasItem, feet: Vector2, tiles: float = 1.0) -> void:
	canvas.draw_set_transform(feet, 0.0, Vector2(1.0, 0.36) * tiles)
	canvas.draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.33))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_missing(canvas: CanvasItem, dir: int, feet: Vector2, tint: Color) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var c := Color(1, 0, 1).lerp(tint, 0.2)
	canvas.draw_rect(Rect2(feet + Vector2(-8, -30), Vector2(16, 30)), c)
	var v := FacingDir.to_vector(dir)
	var mid := feet + Vector2(0, -15)
	canvas.draw_line(mid, mid + v * 10.0, Color.BLACK, 2.0)
	canvas.draw_circle(mid + v * 10.0, 2.5, Color.BLACK)
