class_name AtticSelectorArrow
extends Control
## The selector arrow over the station to click next while smithing in the attic: a warm ivory
## arrow with a dark edge on a soft gold disc, bobbing gently above `tip`, pointing down at the
## station. The arrow is the approved B11 disclosure art (crafting_b11_disclosure.png, Morrie's
## 09 workshop UI pack: "keep approved B11 selector"), pointing down, over a dark edge and drop
## shadow cut from the same art so it reads on light and dark parts of the painting. Without the
## art it falls back to the drawn broad-headed arrow. Reduced effects: it holds still. It never
## takes the mouse.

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
	var tex := art()
	if tex != null:
		return UiTokens.ATTIC_ARROW_WIDTH * tex.get_height() / float(tex.get_width())
	return UiTokens.ATTIC_ARROW_WIDTH * 1.1


## The approved B11 arrow art (points down), or null when it is missing.
static func art() -> Texture2D:
	return UiTheme.tex(UiTokens.CRAFT_DISCLOSURE)


## Where the B11 art is drawn for an arrow pointing at `point` (its tip at the bottom centre).
func art_rect(point: Vector2) -> Rect2:
	var w := UiTokens.ATTIC_ARROW_WIDTH
	var h := _height()
	return Rect2(point - Vector2(w * 0.5, h), Vector2(w, h))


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
	var tex := art()
	if tex != null:
		var r := art_rect(tip - Vector2(0, bob()))
		# Drop shadow, then a dark edge (the same art grown a little in ink), then the art.
		draw_texture_rect(tex, Rect2(r.position + Vector2(0, 5), r.size), false, UiTokens.ATTIC_ARROW_SHADOW)
		var edge := 3.0
		draw_texture_rect(tex, Rect2(r.position - Vector2(edge * 1.6, edge * 1.6), r.size + Vector2(edge * 3.2, edge * 2.4)), false, UiTokens.INK)
		draw_texture_rect(tex, r, false)
		return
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
