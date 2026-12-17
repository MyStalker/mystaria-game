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

## D-scale demo (DScaleDemo): draw the characters that have D facings (res://assets/characters_d/,
## Morrie's 384x384 Rascal and runt) from those, at the projected size of the current set.
static var use_detail := false
## D-scale demo: draw size multiplier for every character and its shadow (1 normally).
static var actor_scale := 1.0
static var _used_cache := {}
const D_ROOT := "res://assets/characters_d/"
const D_MANIFEST := D_ROOT + "characters_d.json"

static var _cache := {}
static var _detail: Dictionary = {}
static var _detail_loaded := false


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


## D facings by character: { character: { facings {name: path}, feet_px, world_per_px } }.
static func detail_manifest() -> Dictionary:
	if not _detail_loaded:
		_detail_loaded = true
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(D_MANIFEST)) \
				if FileAccess.file_exists(D_MANIFEST) else null
		if typeof(data) == TYPE_DICTIONARY:
			_detail = data.get("characters", {})
	return _detail


## How to draw `character` facing `dir`: { texture, size (world px), foot (world px from the
## image's top left to the feet), tiles (footprint) } at the current actor_scale, or {} when the
## character has no image.
static func sprite_frame(character: StringName, dir: int) -> Dictionary:
	var s := actor_scale
	if use_detail:
		var d: Dictionary = detail_manifest().get(String(character), {})
		var rel: String = d.get("facings", {}).get(FacingDir.name_of(dir), "")
		if rel != "":
			var path := D_ROOT + rel
			if not _cache.has(path):
				_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
			var dtex: Texture2D = _cache[path]
			if dtex != null:
				var k := float(d.world_per_px) * s
				var feet: Array = d.feet_px
				return { "texture": dtex, "size": dtex.get_size() * k, "foot": Vector2(feet[0], feet[1]) * k, "tiles": s }
	var tex := texture_for(character, dir)
	if tex == null:
		return {}
	var size := world_size(tex)
	var tiles := size.x / TILE_CANVAS.x
	return { "texture": tex, "size": size * s, "foot": FOOT * tiles * s, "tiles": tiles * s }


## Draws `character` facing `dir` on `canvas` with its feet at `feet` (canvas-local).
## `lift` raises the body off the ground (walk bob, hops) while the shadow stays put. `lying` lays
## it on its side (dead or knocked flat). Resets the canvas draw transform.
static func draw_character(canvas: CanvasItem, character: StringName, dir: int, feet: Vector2,
		tint: Color = Color.WHITE, lying: bool = false, lift: float = 0.0) -> void:
	var frame := sprite_frame(character, dir)
	if frame.is_empty():
		draw_shadow(canvas, feet, actor_scale)
		_draw_missing(canvas, dir, feet + Vector2(0, -lift), tint)
		return
	var tex: Texture2D = frame.texture
	var tiles: float = frame.tiles
	draw_shadow(canvas, feet, tiles)
	var size: Vector2 = frame.size
	var foot: Vector2 = frame.foot
	feet.y -= lift * actor_scale
	if lying:
		# Pivot round the feet so the body lies along the ground.
		canvas.draw_set_transform(feet + Vector2(-size.y * 0.35, -2.0 * tiles), -PI / 2.0, Vector2.ONE)
		canvas.draw_texture_rect(tex, Rect2(-foot, size), false, tint)
	else:
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		canvas.draw_texture_rect(tex, Rect2(feet - foot, size), false, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Height (world px, at the current actor_scale) of the drawn body of `character`: the opaque part
## of its sprite, tallest of its facings (so it does not change as it turns). 0 with no image.
static func body_height(character: StringName) -> float:
	var best := 0.0
	for d in FacingDir.ALL:
		var frame := sprite_frame(character, d)
		if frame.is_empty():
			continue
		var tex: Texture2D = frame.texture
		var used: Rect2i = _used_rect(tex)
		best = maxf(best, float(used.size.y) * (frame.size as Vector2).y / tex.get_size().y)
	return best


## The opaque part of a texture, in texels (cached per texture; the whole image if unreadable).
static func _used_rect(tex: Texture2D) -> Rect2i:
	var key := tex.resource_path if not tex.resource_path.is_empty() else str(tex.get_instance_id())
	if _used_cache.has(key):
		return _used_cache[key]
	var r := Rect2i(Vector2i.ZERO, Vector2i(tex.get_size()))
	var img := tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		if not img.is_compressed():
			r = img.get_used_rect()
	_used_cache[key] = r
	return r


## What ActorShadowLayer needs to cast this character's shadow (see that class): the sprite, its
## draw rect with the feet at the origin, the world feet and the body height. {} if no sprite.
static func shadow_caster_info(character: StringName, dir: int, feet_world: Vector2) -> Dictionary:
	var frame := sprite_frame(character, dir)
	if frame.is_empty():
		return {}
	var foot: Vector2 = frame.foot
	var height: float = FOOT.y * float(frame.tiles) * 0.85
	return { "texture": frame.texture, "rect": Rect2(-foot, frame.size), "feet": feet_world, "height": height }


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
