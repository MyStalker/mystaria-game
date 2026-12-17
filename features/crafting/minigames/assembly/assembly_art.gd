class_name AssemblyArt
extends RefCounted
## Morrie's painted assembly art (assets/crafting/assembly/, see ART_NOTES.md there): res:// paths,
## a cached loader and the anchors measured from each sprite's alpha. Drawing only: the minigame
## places every sprite on the rects its shapes used (anchors.json in the pack matches them), so the
## fit mechanics, aim and hit point are unchanged. A missing texture gives null and the minigame
## draws its old shapes instead. The shared hammer is SharedHammerArt.

const DIR := "res://assets/crafting/assembly/"
const TRUFULA_SIDE := "res://assets/crafting/carving/trufula_haft_side.png"

## Backdrop (1672 x 941): the top edge of its painted bench, registered to the bench line.
const BACKDROP_BENCH_Y := 656.0
## Wooden haft (320 x 41): wrapped grip at the left, the short tenon at the right.
const HAFT_REGION := Rect2(1, 1, 318, 40)
## Trufula haft side face (720 x 180): the finished piece, flared end at the left.
const TRUFULA_REGION := Rect2(35, 26, 650, 128)
## Pick head (crescent, 412 x 201): the middle of the eye slot the handle passes through.
const CRESCENT_EYE := Vector2(228, 86)
const CRESCENT_SCALE := 0.6
## Hammer head (320 x 320): the eye collar's centre line and the bottom of the head's body.
const HAMMER_HEAD_FOOT := Vector2(160, 200)
const HAMMER_HEAD_SCALE := 0.8
const BLOCK_REGION := Rect2(5, 0, 357, 324)
const JAW_LEFT_REGION := Rect2(1, 6, 296, 327)
const JAW_RIGHT_REGION := Rect2(8, 6, 285, 325)
const VICE_BASE_REGION := Rect2(4, 0, 698, 301)
const SPLIT_REGION := Rect2(7, 4, 341, 130)
## The sparks (214 x 220) burst from their lower left.
const SPARKS_ORIGIN := Vector2(40, 205)

static var _cache := {}


## The texture `name` (file name without .png), or null when it is not in the project.
static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		var path := DIR + name + ".png"
		_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[name]


static func trufula_side() -> Texture2D:
	if not _cache.has(&"trufula"):
		_cache[&"trufula"] = load(TRUFULA_SIDE) as Texture2D if ResourceLoader.exists(TRUFULA_SIDE) else null
	return _cache[&"trufula"]


## The painted head for the step's head item, or null (no art yet: the drawn head stays).
static func head_for(inputs: Dictionary) -> Texture2D:
	if inputs.has(&"boughsteel_pick_head_hardened"):
		return tex("boughsteel_crescent_assembly_head")
	if inputs.has(&"boughsteel_hammer_head_hardened"):
		return tex("boughsteel_hammer_assembly_head")
	return null


## Draws region `src` of `t` stretched along the segment a -> b (the texture's x runs from a to b)
## and `width` across it, in the space of `base`.
static func draw_bar(ci: CanvasItem, base: Transform2D, t: Texture2D, src: Rect2, a: Vector2, b: Vector2, width: float, colour := Color.WHITE) -> void:
	var d := b - a
	var len := d.length()
	if len <= 0.0:
		return
	var u := d / len
	var v := Vector2(-u.y, u.x)
	var m := Transform2D(u * len / src.size.x, v * width / src.size.y, Vector2.ZERO)
	m.origin = a - m.basis_xform(src.position + Vector2(0.0, src.size.y * 0.5))
	ci.draw_set_transform_matrix(base * m)
	ci.draw_texture_rect_region(t, Rect2(src.position, src.size), src, colour)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
