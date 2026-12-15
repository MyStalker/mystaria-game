class_name CaveArtLibrary
extends RefCounted
## The cave art runtime files (res://assets/environment/cave/), read through their manifest:
## texture, size in world pixels and ground-contact pivot of every sprite. The files are derived
## from Morrie's approved source sheets by tools/cave_art/extract_cave_art.py; the manifest records
## each one's source file, source SHA-256 and crop box.

const DIR := "res://assets/environment/cave/"
const MANIFEST := DIR + "cave_art_manifest.json"

static var _shared: CaveArtLibrary

var ppu := 3.0
var _sprites := {}
var _flames := {}
var _textures := {}


static func shared() -> CaveArtLibrary:
	if _shared == null:
		_shared = CaveArtLibrary.new()
		_shared._load()
	return _shared


func _load() -> void:
	var text := FileAccess.get_file_as_string(MANIFEST)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Cave art manifest missing or unreadable: %s" % MANIFEST)
		return
	ppu = float(data.get("runtime_ppu", 3))
	_sprites = data.get("sprites", {})
	_flames = data.get("flames", {})


func has(sprite: StringName) -> bool:
	return _sprites.has(String(sprite))


func names() -> PackedStringArray:
	return PackedStringArray(_sprites.keys())


func texture(sprite: StringName) -> Texture2D:
	var key := String(sprite)
	if not _sprites.has(key):
		push_error("Unknown cave art sprite: %s" % key)
		return null
	return _texture_file(_sprites[key].file)


## Size in world pixels.
func world_size(sprite: StringName) -> Vector2:
	var s: Array = _sprites[String(sprite)].world_px
	return Vector2(s[0], s[1])


## Ground-contact point as a fraction of the image (0..1 on each axis).
func pivot(sprite: StringName) -> Vector2:
	var p: Array = _sprites[String(sprite)].pivot
	return Vector2(p[0], p[1])


func flame_frames(flame: StringName) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for f: String in _flames[String(flame)].frames:
		out.append(_texture_file(f))
	return out


func flame_world_size(flame: StringName) -> Vector2:
	var s: Array = _flames[String(flame)].world_px
	return Vector2(s[0], s[1])


func _texture_file(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load(DIR + file)
	return _textures[file]
