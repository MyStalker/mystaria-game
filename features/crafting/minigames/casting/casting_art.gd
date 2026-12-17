class_name CastingArt
extends RefCounted
## Morrie's painted casting art (2026-12-17 drop, "01 Casting - player-facing art"): paths, the
## registration numbers that come with it, and a cached loader. Drawing only: nothing here reads
## or changes the casting rules. Every getter returns null when a file is missing, so the minigame
## falls back to its code drawing (headless tests never depend on the art).
##
## Sources of every file: res://assets/crafting/casting/ART_NOTES.md.

const DIR := "res://assets/crafting/casting/"

## The registered mould plates are painted at 32 px a cell with 36 px of plate around the cells.
const SRC_CELL := 32.0
const SRC_PAD := 36.0
## The cavities the registered plates were painted for (casting_manifest.json). A live mould whose
## rows differ is drawn cell by cell from the same paint instead (see CastingMinigame._draw_mould).
const REGISTERED_ROWS := {
	"billet": ["2222222222", "2333333332", "2222222222"],
	"pickaxe_head": ["...2222...", ".23333332.", "1233333321", "1........1"],
}

## The tongs-held crucible: one 160 x 256 canvas per pose and level. Anchors are in canvas pixels
## (cast_delta_manifest.json gave starting points; these are calibrated in game: the stream leaves
## the painted spout lip). The grip is where the tongs' pivot rivet sits; it is kept at the same
## place on screen when the pose changes, so the crucible tips about the hand.
const CRUCIBLE_CANVAS := Vector2(160.0, 256.0)
const CRUCIBLE_GRIP := {&"upright": Vector2(80.0, 170.0), &"pour": Vector2(49.0, 165.0)}
const CRUCIBLE_SPOUT := {&"upright": Vector2(80.0, 9.0), &"pour": Vector2(101.0, 13.0)}

## The pour strip (52 x 275): wide at the spout (top), the stream's foot at STREAM_FOOT_V (the
## drips below it are left off; the impact art shows the landing).
const STREAM_FOOT_V := 0.86
## The three impact frames, one shot each (ms per frame, from the manifest).
const SPLASH_FRAME_MS := [60.0, 90.0, 100.0]
## The gauge fill (26 x 300) sits inside the frame (36 x 318) at this offset.
const GAUGE_FILL_OFFSET := Vector2(5.0, 9.0)

static var _cache: Dictionary = {}


static func tex(file: String) -> Texture2D:
	if _cache.has(file):
		return _cache[file]
	var path := DIR + file + ".png"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_cache[file] = t
	return t


static func bench() -> Texture2D:
	return tex("casting_bench")


## pose: &"upright" or &"pour"; level: &"full", &"half" or &"low".
static func crucible(pose: StringName, level: StringName) -> Texture2D:
	return tex("crucible_%s_%s" % [pose, level])


## Which painted level shows for the metal still in the crucible (share of the starting charge).
static func crucible_level(share: float) -> StringName:
	if share > 0.6:
		return &"full"
	if share > 0.25:
		return &"half"
	return &"low"


static func stream() -> Texture2D:
	return tex("pour_stream")


static func aim_cross() -> Texture2D:
	return tex("aim_cross")


static func sprue_ring() -> Texture2D:
	return tex("sprue_focus_ring")


## Impact frame 0, 1 or 2.
static func impact(frame: int) -> Texture2D:
	return tex("impact_%02d" % (frame + 1))


static func spill(hot: bool) -> Texture2D:
	return tex("spill_hot" if hot else "spill_cool")


static func gauge_frame() -> Texture2D:
	return tex("gauge_frame")


static func gauge_fill() -> Texture2D:
	return tex("gauge_fill")


## A registered mould layer: layer is "empty", "fill_molten", "fill_cooling" or "fill_<material>".
static func mould_layer(mould_id: String, layer: String) -> Texture2D:
	return tex("mould_%s_%s" % [mould_id, layer])


## True when the live mould's cavity is exactly the one Morrie's plate was registered to.
static func is_registered(mould_id: String, rows: PackedStringArray) -> bool:
	if not REGISTERED_ROWS.has(mould_id):
		return false
	var want: Array = REGISTERED_ROWS[mould_id]
	if want.size() != rows.size():
		return false
	for y in rows.size():
		if String(want[y]) != rows[y]:
			return false
	return true


## The finished piece that comes out of a mould, and where it sits, in mould cells (relative to
## the mould's top-left cell). Empty dictionary when there is no art for it.
static func released(mould_id: String, material_id: StringName) -> Dictionary:
	match mould_id:
		"pickaxe_head":
			# The approved crescent, registered on the forge grid by ForgingConfig.piece_art_rect
			# (12 x 5.729 cells from forge cell (1, 1.135)); the mould is that drawing trimmed to
			# its box, which starts at forge cell (2, 1).
			var t := load_path("res://assets/ui/forging/forge_piece_pickaxe_head.png")
			if t == null:
				return {}
			return {"tex": t, "cells": Rect2(-1.0, 0.135, 12.0, 5.729)}
		"billet":
			var mat := "adamantite" if material_id == &"adamantite" else "boughsteel"
			var t := tex("released_%s_billet" % mat)
			if t == null:
				return {}
			# 392 x 224 canvas at 28 px a cell: the 10 x 3 footprint starts at (56, 70).
			return {"tex": t, "cells": Rect2(-2.0, -2.5, 14.0, 8.0)}
	return {}


static func load_path(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_cache[path] = t
	return t
