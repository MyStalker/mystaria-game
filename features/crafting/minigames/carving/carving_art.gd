class_name CarvingArt
extends RefCounted
## Morrie's painted whittling art (assets/crafting/carving/, see ART_NOTES.md there): res:// paths,
## a cached loader and the anchors measured from each sprite's alpha. Drawing only: the cells, the
## target mask and every check stay the game's (CarvingBlock); the painted faces are sampled per
## cell on the same 120 x 30 grid (6 px a cell at runtime) and the tools are placed on the game's
## own work point and direction. A missing texture gives null and the old drawing runs.

const DIR := "res://assets/crafting/carving/"

## Painted faces: stock log and finished Trufula haft (carving shape "haft"), side and top
## (face 0 and 1), all on the 120 x 30 grid of the stock.
const STOCK := ["log_side", "log_top"]
const FINISHED := ["trufula_haft_side", "trufula_haft_top"]
const FINISHED_SHAPE := &"haft"

## Paw-held tools (pointing left; the tip at the left). For each: the tool's working point in
## the canvas, and the length in canvas px that matches the game's own blade length.
## Saw: the front of the blade on the line of the teeth; blade back to the spine bolts.
const SAW_TIP := Vector2(5, 82)
const SAW_BLADE_PX := 135.0
## Chisel: the middle of the edge; edge to the ferrule; the end of the wooden handle (where the
## mallet lands).
const CHISEL_EDGE := Vector2(6, 52)
const CHISEL_SHANK_PX := 82.0
const CHISEL_BUTT_PX := 182.0
## File: the middle of the toothed face; the toothed length.
const FILE_CENTRE := Vector2(66.5, 64)
const FILE_BLADE_PX := 123.0

## The wear bar's frame inside its 180 x 17 canvas.
const WEAR_FRAME_REGION := Rect2(43, 0, 93, 17)

const ICONS := {&"carving_saw": "tool_saw", &"carving_chisel": "tool_chisel", &"file": "tool_file"}

static var _cache := {}


## The texture `name` (file name without .png), or null when it is not in the project.
static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		var path := DIR + name + ".png"
		_cache[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[name]


## The painted icon for a tool role, or null.
static func icon(role: StringName) -> Texture2D:
	return tex(ICONS[role]) if ICONS.has(role) else null


## Draws `t` with art point `anchor` on `at`, scaled by `k`, its leftward axis (the way the tools
## point) turned onto `dir`; mirrored top to bottom when `dir` points right so the paw stays
## above the tool.
static func draw_pointing(ci: CanvasItem, t: Texture2D, at: Vector2, anchor: Vector2, k: float, dir: Vector2, colour := Color.WHITE) -> void:
	var flip := dir.x > 0.0
	var m := Transform2D(dir.angle() + PI, Vector2.ZERO) * Transform2D(Vector2(k, 0.0), Vector2(0.0, -k if flip else k), Vector2.ZERO)
	m.origin = at - m.basis_xform(anchor)
	ci.draw_set_transform_matrix(m)
	ci.draw_texture(t, Vector2.ZERO, colour)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
