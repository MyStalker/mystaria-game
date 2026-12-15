class_name UiHudPlate
extends PanelContainer
## The v05 washed plate (Morrie, approved 2026-12-15): the compact, rough-edged translucent violet
## watercolor plate with no gold perimeter, drawn as a nine-slice behind its content. Used for the
## top-left vitals, the food and water plate, the "Your turn" plate and the small name plate that
## follows the cursor over a vital bar.
##
## Art: assets/ui/hud_v05/window/ui_hud_washed_plate_1x.png (264x84) and _2x.png (528x168).
## Margins are 16 px per edge at 1x; when the plate lands on screen at more than one physical pixel
## per layout pixel (a big window or the 150 % UI scale) the 2x texture is drawn with 32-texel
## margins at half scale, so the logical margins stay 16 px (the padding is never doubled).
## `margin_scale` shrinks the margins for small plates (the name plate). Passive: ignores the mouse.

const TEX_1X := "res://assets/ui/hud_v05/window/ui_hud_washed_plate_1x.png"
const TEX_2X := "res://assets/ui/hud_v05/window/ui_hud_washed_plate_2x.png"
## Nine-slice margin per edge in layout pixels (source texels at 1x).
const MARGIN := 16.0

## Scales the drawn margins (1 = the art's 16 px). Small plates use less.
var margin_scale := 1.0:
	set(v):
		margin_scale = v
		queue_redraw()
## Content padding inside the plate (layout pixels): left, top, right, bottom.
var padding: Array = [12, 8, 12, 8]:
	set(v):
		padding = v
		_apply_padding()

static var _tex := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_apply_padding()
	item_rect_changed.connect(queue_redraw)


func _apply_padding() -> void:
	var box := StyleBoxEmpty.new()
	box.content_margin_left = padding[0]
	box.content_margin_top = padding[1]
	box.content_margin_right = padding[2]
	box.content_margin_bottom = padding[3]
	add_theme_stylebox_override("panel", box)


static func texture(two_x: bool) -> Texture2D:
	var path := TEX_2X if two_x else TEX_1X
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


## Physical screen pixels per layout pixel where this plate is drawn (window stretch times the UI
## scale).
func screen_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var t := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	return absf(t.get_scale().x)


## True when the 2x art is drawn (more than one physical pixel per layout pixel).
func uses_2x() -> bool:
	return screen_scale() > 1.01


func _draw() -> void:
	var two := uses_2x()
	_drawn_2x = two
	var t := texture(two)
	var m := MARGIN * (2.0 if two else 1.0)
	var s := (0.5 if two else 1.0) * margin_scale
	UiNineSlice.draw_on(self, t, Rect2(Vector2.ZERO, size), [m, m, m, m], s)


var _drawn_2x := false


func _process(_delta: float) -> void:
	# The window size or UI scale can change without resizing this control: redraw on a switch.
	if uses_2x() != _drawn_2x:
		queue_redraw()
