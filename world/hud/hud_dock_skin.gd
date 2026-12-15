class_name HudDockSkin
extends RefCounted
## Morrie's approved v05 painted HUD skin (assets/ui/hud_v05, 00_README.md, Stalker Dec 15) for
## the bottom dock: the rough-edged translucent violet watercolour window and the compact plate,
## both nine-sliced, and the cost pips. No gold perimeter.
##
## Nine-slice margins are in 1x source texels (window 26 px a side on 512x240, plate 16 px on
## 264x84). On a high-density screen (UI scale times window stretch above HI_DPI) the 2x textures
## are drawn at half scale with doubled source margins, so the logical size and padding never
## double. A rect too small for the painted corners draws the art scaled down evenly instead of
## letting the corners overlap.
##
## Pip states and art (pips_1x / pips_2x): action_ / attack_ x full / empty / preview / missing.
## The 40x40 (80x80) canvases carry the halo, so a pip is drawn larger than its gem.

const DIR := "res://assets/ui/hud_v05/"
const WINDOW := "window"
const PLATE := "plate"
## Source size and nine-slice margin (1x texels) per panel kind.
const SOURCE := { WINDOW: Vector2(512, 240), PLATE: Vector2(264, 84) }
const MARGIN := { WINDOW: 26, PLATE: 16 }
## Screen pixels per logical pixel above which the 2x art is used.
const HI_DPI := 1.25

static var _cache := {}


## Screen pixels per logical pixel for `ci` (UI scale times the window's stretch).
static func density(ci: CanvasItem) -> float:
	if ci == null or not ci.is_inside_tree():
		return 1.0
	var s := ci.get_global_transform_with_canvas().get_scale().x
	var vp := ci.get_viewport()
	if vp != null:
		s *= vp.get_final_transform().get_scale().x
	return absf(s)


static func use_2x(ci: CanvasItem) -> bool:
	return density(ci) > HI_DPI


static func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = t
	return t


static func panel_texture(kind: String, hi: bool) -> Texture2D:
	return _load("%swindow/ui_hud_washed_%s_%s.png" % [DIR, kind, "2x" if hi else "1x"])


static func _style(kind: String, hi: bool) -> StyleBoxTexture:
	var key := "sb:%s:%s" % [kind, hi]
	if _cache.has(key):
		return _cache[key]
	var t := panel_texture(kind, hi)
	var sb: StyleBoxTexture = null
	if t != null:
		sb = StyleBoxTexture.new()
		sb.texture = t
		var m := float(MARGIN[kind]) * (2.0 if hi else 1.0)
		sb.texture_margin_left = m
		sb.texture_margin_top = m
		sb.texture_margin_right = m
		sb.texture_margin_bottom = m
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	_cache[key] = sb
	return sb


## Draws a window or plate over `rect` on `ci`, in `tint`.
static func draw_panel(ci: CanvasItem, rect: Rect2, kind: String = WINDOW, tint: Color = Color.WHITE) -> void:
	var hi := use_2x(ci)
	var sb := _style(kind, hi)
	if sb == null:
		# Placeholder until the art loads: a soft violet wash, no outline.
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.24, 0.18, 0.3, 0.88) * tint
		flat.set_corner_radius_all(10)
		ci.draw_style_box(flat, rect)
		return
	sb.modulate_color = tint
	# Logical size of the painted corners; shrink the whole art evenly if the rect is smaller.
	var m := float(MARGIN[kind])
	var k := minf(1.0, minf(rect.size.x, rect.size.y) / (2.0 * m))
	var f := (0.5 if hi else 1.0) * maxf(k, 0.05)
	ci.draw_set_transform(rect.position, 0.0, Vector2(f, f))
	ci.draw_style_box(sb, Rect2(Vector2.ZERO, rect.size / f))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A cost pip: `kind` "action" or "attack", `state` HotbarCost.FULL / EMPTY / PREVIEW / MISSING.
static func pip(kind: String, state: String, hi: bool) -> Texture2D:
	return _load("%spips_%s/ui_hud_cost_%s_%s.png" % [DIR, "2x" if hi else "1x", kind, state])


## Draws one pip centred on `centre`, `size` logical px for the 40 px canvas (halo included).
## Missing art falls back to a plain diamond or star with an x for "missing".
static func draw_pip(ci: CanvasItem, kind: String, state: String, centre: Vector2, size: float, tint: Color = Color.WHITE) -> void:
	var t := pip(kind, state, use_2x(ci))
	var r := Rect2(centre - Vector2(size, size) * 0.5, Vector2(size, size))
	if t != null:
		ci.draw_texture_rect(t, r, false, tint)
		return
	var c: Color = { "full": Color("5aa7e6"), "preview": Color("9fd6ff"), "missing": Color("e0566a"),
			"empty": Color(0.45, 0.45, 0.5) }.get(state, Color.WHITE)
	if kind == "attack":
		c = { "full": Color("e8a23a"), "preview": Color("ffd27a"), "missing": Color("e0566a"),
				"empty": Color(0.45, 0.45, 0.5) }.get(state, Color.WHITE)
	var h := size * 0.25
	var pts := PackedVector2Array([centre + Vector2(0, -h), centre + Vector2(h, 0), centre + Vector2(0, h), centre + Vector2(-h, 0)])
	ci.draw_colored_polygon(pts, c * tint)
	if state == "missing":
		ci.draw_line(centre - Vector2(h, h) * 0.5, centre + Vector2(h, h) * 0.5, Color.WHITE * tint, 1.5)
		ci.draw_line(centre + Vector2(-h, h) * 0.5, centre + Vector2(h, -h) * 0.5, Color.WHITE * tint, 1.5)
