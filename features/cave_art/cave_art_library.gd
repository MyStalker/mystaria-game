class_name CaveArtLibrary
extends RefCounted
## The cave art runtime files (res://assets/environment/cave/), read through their manifest:
## texture, size in world pixels and ground-contact pivot of every sprite. The files are derived
## from Morrie's approved source sheets by tools/cave_art/extract_cave_art.py; the manifest records
## each one's source file, source SHA-256 and crop box.

##
## With the D demo art on (DScaleDemo, `-- --d-art` or `--d-scale`), shared() returns the D set
## instead: Morrie's high-detail textures (res://assets/environment/cave_d/, imported by
## tools/cave_art/import_d_detail.py) over the base set as fallback, same names, world sizes and
## pivots. Their pixel density differs per texture, so draw code scales by ppu_of(sprite) /
## flame_ppu(flame), never by a global pixels-per-world-pixel.

const DIR := "res://assets/environment/cave/"
const MANIFEST := DIR + "cave_art_manifest.json"
const D_DIR := "res://assets/environment/cave_d/"
const D_MANIFEST := D_DIR + "cave_d_manifest.json"

static var _shared: CaveArtLibrary
static var _d: CaveArtLibrary

## Pixels per world pixel of the base set (every base texture uses it). Prefer ppu_of().
var ppu := 3.0
## True for the D demo set.
var is_d := false
var _sprites := {}
var _flames := {}
var _textures := {}


static func shared() -> CaveArtLibrary:
	if DScaleDemo.art_on():
		return d_detail()
	return base()


## The base (approved, current-scale) set.
static func base() -> CaveArtLibrary:
	if _shared == null:
		_shared = CaveArtLibrary.new()
		_shared._load()
	return _shared


## The D demo set (falls back to the base set for anything it lacks).
static func d_detail() -> CaveArtLibrary:
	if _d == null:
		_d = CaveArtLibrary.new()
		_d._load()
		_d._load_d()
	return _d


func _load() -> void:
	var text := FileAccess.get_file_as_string(MANIFEST)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Cave art manifest missing or unreadable: %s" % MANIFEST)
		return
	ppu = float(data.get("runtime_ppu", 3))
	_sprites = data.get("sprites", {})
	_flames = data.get("flames", {})
	for e: Dictionary in _sprites.values():
		e["path"] = DIR + String(e.file)
	for e: Dictionary in _flames.values():
		e["dir"] = DIR


func _load_d() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(D_MANIFEST))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("D cave art manifest missing or unreadable: %s" % D_MANIFEST)
		return
	is_d = true
	var sprites: Dictionary = data.get("sprites", {})
	for key: String in sprites:
		var e: Dictionary = sprites[key].duplicate()
		e["path"] = D_DIR + String(e.file)
		_sprites[key] = e
	var flames: Dictionary = data.get("flames", {})
	for key: String in flames:
		var e: Dictionary = flames[key].duplicate()
		e["dir"] = D_DIR
		_flames[key] = e


func has(sprite: StringName) -> bool:
	return _sprites.has(String(sprite))


func names() -> PackedStringArray:
	return PackedStringArray(_sprites.keys())


func texture(sprite: StringName) -> Texture2D:
	var key := String(sprite)
	if not _sprites.has(key):
		push_error("Unknown cave art sprite: %s" % key)
		return null
	return _texture_path(_sprites[key].path)


## Size in world pixels.
func world_size(sprite: StringName) -> Vector2:
	var s: Array = _sprites[String(sprite)].world_px
	return Vector2(s[0], s[1])


## Ground-contact point as a fraction of the image (0..1 on each axis).
func pivot(sprite: StringName) -> Vector2:
	var p: Array = _sprites[String(sprite)].pivot
	return Vector2(p[0], p[1])


## Image pixels per world pixel of this sprite's texture (3 for the base set; the D set varies).
func ppu_of(sprite: StringName) -> float:
	var e: Dictionary = _sprites[String(sprite)]
	if e.has("image_px"):
		return float(e.image_px[0]) / float(e.world_px[0])
	return ppu


func flame_frames(flame: StringName) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var e: Dictionary = _flames[String(flame)]
	for f: String in e.frames:
		out.append(_texture_path(String(e.dir) + f))
	return out


## Image pixels per world pixel of a flame's frames.
func flame_ppu(flame: StringName) -> float:
	var e: Dictionary = _flames[String(flame)]
	if e.has("image_px"):
		return float(e.image_px[1]) / float(e.world_px[1])
	return ppu


func flame_world_size(flame: StringName) -> Vector2:
	var s: Array = _flames[String(flame)].world_px
	return Vector2(s[0], s[1])


func _texture_path(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]
