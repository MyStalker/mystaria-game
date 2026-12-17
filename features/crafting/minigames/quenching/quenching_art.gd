extends RefCounted
## Painted art for the quenching screen (Morrie's 08 Quench candidates, Dec 15, 2026; see
## assets/crafting/quench/ART_NOTES.md). It wraps the approved liquids and the crescent head
## layers in assets/ui/quench, which stay as they are. Presentation only: every getter returns null
## when a file is missing, so the code-drawn scene still runs (and headless tests never need art).

const DIR := "res://assets/crafting/quench/"

## The painted wall and floor (1672x941). Its left 1167 px are the playfield; the rest is a plain
## band behind the side panel and is not drawn.
const WALL := DIR + "quench_wall.png"
const WALL_PLAYFIELD_PX := 1167.0
## Where the painted floor meets the wall, in wall pixels: it is laid on the scene's floor line.
const WALL_FLOOR_PX := 814.0

## The tank's rear shell (rim, sides and dark interior) and its front trim (side posts and bottom
## rail), drawn as nine-slices so the sides keep the tank wall's width at any bucket size.
const TANK_REAR := DIR + "quench_tank_rear.png"
const TANK_FRONT := DIR + "quench_tank_front.png"
## Borders in texture pixels: left, top, right, bottom.
const TANK_REAR_MARGINS := [39.0, 43.0, 37.0, 18.0]
const TANK_FRONT_MARGINS := [41.0, 0.0, 39.0, 33.0]
## The water bucket uses the oil tank's shell, warmed toward the old wooden bucket's colour (the
## painted tapered bucket does not fit the rectangular liquid; see ART_NOTES.md).
const WATER_TANK_TINT := Color(1.0, 0.86, 0.72)

## The tongs: jaw (where they grip) and the middle of the handle ends, in texture pixels.
const TONGS := DIR + "quench_tongs.png"
const TONGS_JAW := Vector2(26.0, 262.0)
const TONGS_HAND := Vector2(286.0, 26.0)

static var _cache := {}


## The texture at `path`, loaded once and kept; null if the file is not there.
static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = t
	return t
