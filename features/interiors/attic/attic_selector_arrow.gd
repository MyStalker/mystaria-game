class_name AtticSelectorArrow
extends Control
## The selector arrow over the station to click next while smithing in the attic: a warm ivory
## arrow with a dark edge on a soft gold disc, bobbing gently above `tip`, pointing down at the
## station. Placeholder shape (no selector-arrow art yet; the B11 triangle read too faint over
## the painting). Reduced effects: it holds still. It never takes the mouse.

## Where the arrow points (parent's local px): the point just above the station.
var tip := Vector2.ZERO:
	set(v):
		tip = v
		queue_redraw()
## -1 follows AccessibilitySettings; 0 / 1 force it off / on (tests, captures).
var reduced_override := -1

var _t := 0.0


func _init() -> void:
	name = "SelectorArrow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func reduced() -> bool:
	return reduced_override == 1 if reduced_override >= 0 else AccessibilitySettings.reduced_effects()


## How far above the tip the arrow sits now (the bob).
func bob() -> float:
	return 0.0 if reduced() else (sin(_t * UiTokens.ATTIC_ARROW_BOB_SPEED) * 0.5 + 0.5) * UiTokens.ATTIC_ARROW_BOB


## The arrow's height (px) with the most it bobs: how far above its tip it can reach.
func reach() -> float:
	return _height() + UiTokens.ATTIC_ARROW_BOB + UiTokens.SPACE_S


func _height() -> float:
	return UiTokens.ATTIC_ARROW_WIDTH * 1.1


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var pts := outline(tip - Vector2(0, bob()))
	var c := Vector2(tip.x, tip.y - bob() - _height() * 0.55)
	# Soft disc of light behind it, so it reads on dark and light parts of the painting.
	for i in 6:
		draw_circle(c, UiTokens.ATTIC_ARROW_WIDTH * (0.95 - i * 0.12), Color(UiTokens.ATTIC_ARROW_GLOW, UiTokens.ATTIC_ARROW_GLOW.a * 0.35))
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, 5))
	draw_colored_polygon(shadow, UiTokens.ATTIC_ARROW_SHADOW)
	draw_colored_polygon(pts, UiTokens.ATTIC_ARROW_TINT)
	draw_polyline(pts + PackedVector2Array([pts[0]]), UiTokens.INK, 3.0, true)


## The arrow's shape with its point at `point`: a broad head with a short shaft above it.
static func outline(point: Vector2) -> PackedVector2Array:
	var w := UiTokens.ATTIC_ARROW_WIDTH
	var head := w * 0.6
	var shaft_w := w * 0.34
	var shaft_h := w * 0.5
	return PackedVector2Array([
		point,
		point + Vector2(-w * 0.5, -head),
		point + Vector2(-shaft_w * 0.5, -head),
		point + Vector2(-shaft_w * 0.5, -head - shaft_h),
		point + Vector2(shaft_w * 0.5, -head - shaft_h),
		point + Vector2(shaft_w * 0.5, -head),
		point + Vector2(w * 0.5, -head),
	])
