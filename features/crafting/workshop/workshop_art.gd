class_name WorkshopArt
extends RefCounted
## Morrie's painted workshop door and anvil sign (09 workshop UI pack, Dec 17; see
## assets/crafting/workshop/ART_NOTES.md), drawn by WorkshopDoorProp in place of its shapes.
## Unlettered art: no text is baked into either piece. Cached; null when a file is missing, so the
## drawn door still runs headless or without the art.

const DIR := "res://assets/crafting/workshop/"
const DOOR := "workshop_door"
const SIGN := "workshop_anvil_sign"
## Where each piece is drawn in the door prop's local px. The door fills the existing logical
## frame (-16, -30, 32, 42); the sign hangs from its chains above it, inside the existing focus
## outline (-19, -53, 38, 69), its board just overlapping the door's lintel.
const DOOR_RECT := Rect2(-16, -30, 32, 42)
const SIGN_RECT := Rect2(-13.25, -52, 26.5, 24)

static var _cache := {}


static func tex(stem: String) -> Texture2D:
	if not _cache.has(stem):
		var path := DIR + stem + ".png"
		_cache[stem] = load(path) if ResourceLoader.exists(path) else null
	return _cache[stem]


## True when both pieces are in the project.
static func available() -> bool:
	return tex(DOOR) != null and tex(SIGN) != null
