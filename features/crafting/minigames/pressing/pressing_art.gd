class_name PressingArt
extends RefCounted
## Morrie's painted crush-and-press art (assets/crafting/pressing/, see ART_NOTES.md there):
## res:// paths, a cached loader and the anchors measured from each sprite's alpha. Drawing only:
## PressingView places every sprite from the game's own rects and state; when a texture is
## missing tex() returns null and the view draws its old shapes instead.

const DIR := "res://assets/crafting/pressing/"

# Runtime canvases and anchors (pixels in the PNG).
## Die: a U of iron. Walls x 6..29 and 526..547, wall tops at y 5, floor y 140..161.
const DIE_LEFT_WALL := Rect2(6, 5, 24, 135)
const DIE_RIGHT_WALL := Rect2(526, 5, 22, 135)
const DIE_FLOOR := Rect2(6, 140, 542, 22)
const DIE_INNER_W := 496.0
## Frame: beam y 16..88, posts x 51..104 and 1136..1190, feet down to y 1155.
const FRAME_REGION := Rect2(6, 16, 1231, 1140)
const FRAME_POST_INNER := Vector2(104, 1136)
## Screw: repeat the threaded middle.
const SCREW_REGION := Rect2(3, 12, 41, 404)
const PUNCH_REGION := Rect2(3, 5, 512, 77)
const HANDLE_REGION := Rect2(3, 4, 559, 126)
const BENCH_REGION := Rect2(5, 3, 571, 79)
const BIN_REGION := Rect2(3, 5, 555, 221)
const DASH_REGION := Rect2(3, 5, 455, 36)
## Inside of the powder and pressed textures (their rough edges left out).
const POWDER_INNER := Rect2(24, 18, 298, 282)
const PRESSED_INNER := Rect2(20, 26, 296, 274)
## Tungsten lumps (whole, chipped and cracked share a 317 x 290 canvas): anchored at its centre,
## about this wide across the rock.
const LUMP_SPAN := 300.0
## Paw holding a lump: the lump's centre and width in the 1041 x 1060 canvas.
const HELD_ORE_CENTRE := Vector2(262, 250)
const HELD_ORE_SPAN := 480.0
## Brush paws (240 x 146, shared canvas): where the bristles touch the powder, calibrated against
## the painted bristle tips (Morrie: near x77.5 rest / x57.5 sweep, y133.5), and the width of the
## bristles, which is drawn as wide as the game's brush head.
const BRUSH_CONTACT_REST := Vector2(77.5, 133.5)
const BRUSH_CONTACT_SWEEP := Vector2(57.5, 133.5)
const BRUSH_BRISTLE_W := 94.0
const BRUSH_CANVAS_W := 240.0

static var _cache := {}


## The texture `name` (file name without .png), or null when it is not in the project.
static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		var path := DIR + name + ".png"
		_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[name]


## The lump sprite for a crack level (PressingTray.crack_of): whole, chipped (the view's light
## crack, 0.05 to 0.4) or cracked (past 0.4), the same thresholds the drawn lumps used.
static func lump_for(crack: float) -> Texture2D:
	if crack > 0.4:
		return tex("tungsten_cracked")
	if crack > 0.05:
		var t := tex("tungsten_chipped")
		return t if t != null else tex("tungsten_whole")
	return tex("tungsten_whole")


## Draws `t` scaled by `k` (and mirrored when `flip`), turned by `angle`, with art point `anchor`
## on `at`.
static func draw_at(ci: CanvasItem, t: Texture2D, at: Vector2, anchor: Vector2, k: float, angle := 0.0, flip := false, colour := Color.WHITE) -> void:
	var m := Transform2D(angle, Vector2.ZERO) * Transform2D(Vector2(-k if flip else k, 0.0), Vector2(0.0, k), Vector2.ZERO)
	m.origin = at - m.basis_xform(anchor)
	ci.draw_set_transform_matrix(m)
	ci.draw_texture(t, Vector2.ZERO, colour)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
