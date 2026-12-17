class_name AlloyingArt
extends RefCounted
## Morrie's painted alloying art (candidates: the Dec 15 sinter/alloy pack, the Dec 17 paw and
## book delta, the Dec 17 grain sizes and the Dec 15 recipe illustrations): paths, the canvas
## points the minigame anchors to, and a cached loader. Missing files (or `enabled` off) give null
## and AlloyingMinigame draws its old shapes, so headless tests never depend on the art. All text
## (quantities, labels, recipe tables, the tag's words) stays live and is drawn over the blank
## paintings. Sources: assets/crafting/alloying/ART_NOTES.md.

const DIR := "res://assets/crafting/alloying/"

const CUP := "alloy_weighing_cup"
const SCALE := "alloy_scale"
const TUB := "alloy_supply_tub"
const BIN := "alloy_mixing_bin"
const PAW_REST := "alloy_paw_stir_rest"
const PAW_ACTIVE := "alloy_paw_stir_active"
const BOOK_CLOSED := "alloy_recipe_closed"
const BOOK_OPEN := "alloy_recipe_open"
const TAG := "alloy_dump_back_tag"

## The four runtime grain sizes per material (06 grains), square px.
const GRAIN_SIZES: PackedInt32Array = [5, 7, 10, 14]

# Canvas points, in px of the exported files (measured on the paintings).

## Cup (213 x 177, spout left, handle right): the glass body without spout and handle, and the
## inside of the glass the contents fill (top edge y, its left/right x; bottom edge y, left/right).
const CUP_BODY := Rect2(20, 5, 145, 170)
const CUP_IN_TOP := 20.0
const CUP_IN_TOP_X := Vector2(27, 160)
const CUP_IN_BOTTOM := 161.0
const CUP_IN_BOTTOM_X := Vector2(44, 146)
## Scale (282 x 129): the platform's width, where a cup stands on its top, and the blank display.
const SCALE_PLATFORM_X := Vector2(2.5, 280.0)
const SCALE_SEAT_Y := 19.0
const SCALE_DISPLAY := Rect2(56, 60, 170, 51)
## Supply tub (319 x 106): the inside, and the front rim the heap sits behind.
const TUB_INNER_X := Vector2(12, 307)
const TUB_RIM_Y := 68.0
## Mixing bin (604 x 227): the inside the charge fills (the backplate behind the bed).
const BIN_INNER := Rect2(21, 10.5, 562, 198)
## Paw and spoon (268 x 274 each): the spoon bowl's centre and width (the bowl goes where the
## paddle is).
const PAW_BOWL_REST := Vector2(205, 228)
const PAW_BOWL_ACTIVE := Vector2(225, 192)
const PAW_BOWL_WIDTH := 70.0
## Open book (568 x 430, the 2x master): the two blank pages' writing areas.
const BOOK_PAGES: Array[Rect2] = [Rect2(82, 52, 186, 270), Rect2(300, 52, 186, 270)]
## Closed book (215 x 241): the front cover, right of the strap.
const BOOK_COVER := Rect2(70, 20, 125, 180)
## Dump tag (239 x 165): the parchment card the words go on (the string is top left).
const TAG_CARD := Rect2(48, 42, 180, 108)

## Off: the old shapes (comparison captures).
static var enabled := true
static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
	if not enabled:
		return null
	if not _cache.has(name):
		var path := DIR + name + ".png"
		_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[name]


## The painted grain of `material` (an ingredient's item id) whose runtime size is nearest `px`,
## the size the simulation draws that grain at. The size only picks a texture; it never changes
## how big a grain is.
static func grain(material: StringName, px: float) -> Texture2D:
	var best := GRAIN_SIZES[0]
	for s in GRAIN_SIZES:
		if absf(s - px) < absf(best - px):
			best = s
	return tex("grains/%s_%d" % [material, best])


## The heap painting for an ingredient's supply tub, or null.
static func heap(material: StringName) -> Texture2D:
	return tex("heap_" + String(material))


## The recipe illustration of an alloy's charge (06 recipe illustrations), or null.
static func charge_illustration(alloy: StringName) -> Texture2D:
	return tex("illus_%s_alloy_charge" % alloy)
