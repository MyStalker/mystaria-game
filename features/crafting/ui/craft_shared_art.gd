class_name CraftSharedArt
extends RefCounted
## Painted art shared by the crafting screens (Morrie's 09 packs, Dec 15 to 17; see
## assets/crafting/shared_ui/ART_NOTES.md): operation badges and icons, grade discs, material
## status marks, the painted Blacksmithing heading, step chip and process node skins, the
## connectors, the ledger ring, the guide swatch and the tool tray backing.
##
## Presentation only: every caller keeps its drawn fallback for when a texture is missing (headless
## tests never depend on the art), and every label, quantity, grade letter and keycap stays live
## text or tooltip text next to the art.

const DIR := "res://assets/crafting/shared_ui/"
## Operations with a painted badge pair and icon (the nine operation ids in the recipe data).
const OPERATIONS := [&"alloy", &"smelt", &"cast", &"forge", &"quench", &"assemble", &"press",
		&"sinter", &"carve"]
## Grade disc sizes delivered (px); the smallest one at least as big as the display is used.
const GRADE_SIZES := [32, 64, 128]
## Tool roles with forge rack art (the role id, or the item a role uses, to its rack icon).
const RACK := {&"hammer": "forge_rack_hammer", &"tongs": "forge_rack_tongs",
		&"shovel": "forge_rack_shovel", &"chisel": "forge_rack_chisel"}

static var _cache := {}


## A texture from the shared folder by file stem, or null.
static func tex(stem: String) -> Texture2D:
	if _cache.has(stem):
		return _cache[stem]
	var path := DIR + stem + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[stem] = t
	return t


## A copy of `stem` resampled to `size` (Lanczos), for art much larger than it displays (no
## mipmaps in the import, so drawing it straight down would shimmer). Null without the art.
static func sized(stem: String, size: Vector2i) -> Texture2D:
	size = Vector2i(maxi(1, size.x), maxi(1, size.y))
	var key := "%s@%dx%d" % [stem, size.x, size.y]
	if _cache.has(key):
		return _cache[key]
	var src := tex(stem)
	var out: Texture2D = null
	if src != null:
		var img := src.get_image()
		if img != null:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
			out = ImageTexture.create_from_image(img)
	_cache[key] = out
	return out


## `stem` resampled to `side` px square (icons, badges, discs).
static func square(stem: String, side: float) -> Texture2D:
	var s := roundi(side)
	return sized(stem, Vector2i(s, s))


## The painted operation icon (09 craft icons), or null.
static func operation_icon(operation: StringName, side: float) -> Texture2D:
	if not OPERATIONS.has(operation):
		return null
	return square("craft_icon_%s" % operation, side)


## The 64 px operation badge (09 shared UI): lit for the step in hand, rest otherwise.
static func badge(operation: StringName, lit: bool, side: float) -> Texture2D:
	if not OPERATIONS.has(operation):
		return null
	return square("craft_badge_%s_%s" % [operation, "lit" if lit else "rest"], side)


## The grade disc for a letter (S A B C F) at `side` px, from the nearest delivered size.
static func grade(letter: String, side: float) -> Texture2D:
	var l := letter.to_lower()
	if not (l in ["s", "a", "b", "c", "f"]):
		return null
	var pick: int = GRADE_SIZES[-1]
	for s in GRADE_SIZES:
		if s >= side:
			pick = s
			break
	return square("grade_%s_%d" % [l, pick], side)


## Material status mark: 0 ready (tick), 1 short (split disc), 2 missing (cross).
static func status_icon(status: int, side: float) -> Texture2D:
	var stem: String = ["craft_icon_material_available", "craft_icon_material_partial", "craft_icon_material_missing"][clampi(status, 0, 2)]
	return square(stem, side)


## The lettering and its glow inside the 720x104 heading canvases (the rest is transparent).
const HEADING_BODY := Rect2i(193, 3, 333, 95)


## The painted BLACKSMITHING heading (idle or lit), cut to its lettering and glow and resampled to
## `height` px tall, or null.
static func heading(lit: bool, height: float) -> Texture2D:
	var stem := "blacksmithing_title_lit" if lit else "blacksmithing_title_idle"
	var key := "heading:%s:%s" % [stem, height]
	if _cache.has(key):
		return _cache[key]
	var src := tex(stem)
	var out: Texture2D = null
	var img := src.get_image() if src != null else null
	if img != null:
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		var body := HEADING_BODY.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		img = img.get_region(body)
		img.resize(roundi(height * body.size.x / float(body.size.y)), roundi(height), Image.INTERPOLATE_LANCZOS)
		out = ImageTexture.create_from_image(img)
	_cache[key] = out
	return out


## Forge rack icon for a tool role, or null.
static func rack_icon(role: StringName, side: float) -> Texture2D:
	if not RACK.has(role):
		return null
	return square(RACK[role], side)


## A nine-slice box from `stem` resampled so its painted height is `height`; `cap` is the
## unstretched edge in display px (all four sides). Null without the art.
static func nine(stem: String, height: float, cap: float, tint := Color.WHITE) -> StyleBoxTexture:
	var key := "nine:%s:%s:%s:%s" % [stem, height, cap, tint]
	if _cache.has(key):
		return _cache[key]
	var src := tex(stem)
	var out: StyleBoxTexture = null
	if src != null:
		var k := height / float(src.get_height())
		var t := sized(stem, Vector2i(roundi(src.get_width() * k), roundi(height)))
		if t != null:
			out = StyleBoxTexture.new()
			out.texture = t
			out.set_texture_margin_all(cap)
			out.modulate_color = tint
	_cache[key] = out
	return out


## A nine-slice box keeping the art's own scale `k` (display px per source px) for its edges,
## for backings much taller than wide (the tool tray): edges stay their painted size, the middle
## stretches. Null without the art.
static func nine_scaled(stem: String, k: float, cap_src: float) -> StyleBoxTexture:
	var key := "nines:%s:%s:%s" % [stem, k, cap_src]
	if _cache.has(key):
		return _cache[key]
	var src := tex(stem)
	var out: StyleBoxTexture = null
	if src != null:
		var t := sized(stem, Vector2i(roundi(src.get_width() * k), roundi(src.get_height() * k)))
		if t != null:
			out = StyleBoxTexture.new()
			out.texture = t
			out.set_texture_margin_all(cap_src * k)
	_cache[key] = out
	return out
