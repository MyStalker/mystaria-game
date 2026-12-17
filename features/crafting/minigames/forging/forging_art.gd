extends RefCounted
## Painted art for the forging screen (Morrie, Dec 17, 2026; see assets/crafting/forge/ART_NOTES.md).
## Presentation only: nothing here changes a rule. Every getter returns null when a file is
## missing, so the code-drawn fallbacks still run (and headless tests never depend on the art).

const DIR := "res://assets/crafting/forge/"

## Registered paint per forging shape: a 448x256 canvas, 32 px per cell of the exact 14x8 grid.
## The base is the cold metal; the warming and hot states are the same cells painted red-hot and
## orange-hot. The crescent pick head is not here: it keeps its approved piece art.
const REGISTERED_SHAPES: Array[StringName] = [&"hammer_head", &"chisel", &"shovel_blade", &"tongs"]

## Finished (liberated) silhouettes, by item id: a 448x256 canvas laid over the same 14x8 grid.
const RELEASED := {
	&"boughsteel_hammer_head": "forge_boughsteel_hammer_head_released.png",
	&"adamantite_hammer_head": "forge_adamantite_hammer_head_released.png",
	&"boughsteel_shovel_blade": "forge_boughsteel_shovel_blade_released.png",
	&"boughsteel_chisel": "forge_boughsteel_chisel_released.png",
	&"boughsteel_chisel_blank": "forge_boughsteel_chisel_released.png",
	&"boughsteel_tongs": "forge_boughsteel_tongs_released.png",
	&"boughsteel_pick_head": "forge_boughsteel_pick_head_released.png",
	&"boughsteel_billet": "forge_boughsteel_billet_released.png",
	&"adamantite_billet": "forge_adamantite_billet_released.png",
}
## Where each silhouette's paint lies on its canvas, in grid cells (measured from the alpha).
## Used to grip it with the tongs and to fit the crescent to its traced outline.
const RELEASED_CELLS := {
	"forge_boughsteel_hammer_head_released.png": Rect2(3.44, 2.06, 7.12, 3.91),
	"forge_adamantite_hammer_head_released.png": Rect2(3.44, 2.06, 7.12, 3.91),
	"forge_boughsteel_shovel_blade_released.png": Rect2(4.47, 2.66, 5.03, 2.47),
	"forge_boughsteel_chisel_released.png": Rect2(3.06, 3.19, 7.97, 1.59),
	"forge_boughsteel_tongs_released.png": Rect2(3.13, 2.31, 7.81, 2.31),
	"forge_boughsteel_pick_head_released.png": Rect2(2.81, 2.0, 8.34, 3.97),
	"forge_boughsteel_billet_released.png": Rect2(3.41, 2.59, 7.28, 2.72),
	"forge_adamantite_billet_released.png": Rect2(3.41, 2.69, 7.13, 2.63),
}
## The shape each finished item is forged in (for a bench step with no output item).
const SHAPE_ITEMS := {
	&"hammer_head": &"hammer_head", &"shovel_blade": &"shovel_blade", &"chisel": &"chisel",
	&"tongs": &"tongs", &"pickaxe_head": &"pick_head",
}

## The soft strain stopwatch (09 Shared UI): a 96 px face, the needle turning about its lower
## centre, and the pivot cap on top.
const STOPWATCH_FACE := DIR + "forge_stopwatch_face.png"
const STOPWATCH_FACE_WARNING := DIR + "forge_stopwatch_face_warning.png"
const STOPWATCH_NEEDLE := DIR + "forge_stopwatch_needle.png"
const STOPWATCH_PIVOT := DIR + "forge_stopwatch_pivot.png"
## The face's pivot on the 96 px face, and the needle's own pivot (centre of its round base).
const STOPWATCH_FACE_PIVOT := Vector2(48.0, 57.5)
const STOPWATCH_NEEDLE_PIVOT := Vector2(5.5, 33.5)

static var _cache := {}


## The texture at `path`, loaded once and kept (a texture loaded only inside _draw would be freed
## before it is rendered). Null if the file is not there.
static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = t
	return t


## The registered cold paint for `shape`, or null (the crescent and unknown shapes have none).
static func registered(shape: StringName) -> Texture2D:
	if not REGISTERED_SHAPES.has(shape):
		return null
	return tex(DIR + "forge_reg_%s.png" % shape)


## The registered paint for `shape` in a heat state: &"warming" (red-hot) or &"hot" (orange-hot).
static func registered_state(shape: StringName, state: StringName) -> Texture2D:
	if not REGISTERED_SHAPES.has(shape):
		return null
	return tex(DIR + "forge_reg_%s_%s.png" % [shape, state])


## The file name of the finished silhouette for `item_id`, or "".
static func released_file(item_id: StringName) -> String:
	return RELEASED.get(item_id, "")


## The finished silhouette for `item_id`, or null.
static func released(item_id: StringName) -> Texture2D:
	var f := released_file(item_id)
	return tex(DIR + f) if f != "" else null


## The painted extent of a silhouette on its 14x8 canvas, in cells (the whole grid if unknown).
static func released_cells(item_id: StringName, columns: int = 14, rows: int = 8) -> Rect2:
	return RELEASED_CELLS.get(released_file(item_id), Rect2(0, 0, columns, rows))


## The item a forge step makes from `shape` in `material` ("boughsteel" + hammer_head ->
## boughsteel_hammer_head), for bench steps that name no output.
static func item_for(material_id: StringName, shape: StringName) -> StringName:
	var part: StringName = SHAPE_ITEMS.get(shape, shape)
	return StringName("%s_%s" % [material_id, part])
