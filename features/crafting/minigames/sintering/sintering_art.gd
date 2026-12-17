class_name SinteringArt
extends RefCounted
## Morrie's painted sintering art (Dec 15 sinter/alloy pack, candidates): the refractory tray and
## the tungsten compact in four states. Paths, the canvas points the view anchors to, and a cached
## loader. Missing files (or `enabled` off) give null and SinteringView draws the old shapes, so
## headless tests never depend on the art. Sources: assets/crafting/sintering/ART_NOTES.md.

const DIR := "res://assets/crafting/sintering/"
const TRAY := "sinter_tray"
## Compact states, joined at bottom centre (the view chooses by soak, heat and slump).
const PRESSED := "tungsten_pressed"
const SOAKING := "tungsten_soaking"
const FINISHED := "tungsten_finished"
const SLUMPED := "tungsten_slumped"

## Tray canvas (702 x 53): the top surface the compacts stand on, as a share of its height.
const TRAY_SEAT := 0.27
## Compact canvases are about 205 x 80; the painted foot is 2 px above the canvas bottom.
const COMPACT_FOOT := 2.0
const COMPACT_WIDTH := 205.0

## Off: the old all-shapes tray (comparison captures).
static var enabled := true
static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
	if not enabled:
		return null
	if not _cache.has(name):
		var path := DIR + name + ".png"
		_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[name]


## True when the tray and every compact state are in the project.
static func available() -> bool:
	for n in [TRAY, PRESSED, SOAKING, FINISHED, SLUMPED]:
		if tex(n) == null:
			return false
	return true
