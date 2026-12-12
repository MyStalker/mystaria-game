class_name UiWeightBar
extends VBoxContainer
## Carried weight against capacity, with the encumbrance tiers marked on the bar
## (INVENTORY_DESIGN.md): comfortable up to 75%, burdened to 100%, overloaded to 125%, straining
## to 150%, then too heavy to pick anything up. The bar spans 0 to the last threshold; ticks mark
## the others and the 100% tick is the strongest. The fill takes the tier's colour.
##
## Header: weight symbol, "Load", the tier name in its colour, and "carried / capacity lb".
## A projected change (set_preview) draws as a pale extension for weight coming in, or a faded
## stretch for weight leaving, and the numbers show where it would land. Used for drag and drop
## and hover previews (moving a stack into the Shimmer makes it weightless).
##
## `compact` drops the header to one small line for the HUD corner panel.

var compact := false
var load: CarryLoad

var bar: UiResourceBar
var _marks: Control
var _icon: Control
var _title: Label
var _tier_label: Label
var _numbers: Label
var _preview := 0.0


func _init(p_compact: bool = false) -> void:
	compact = p_compact
	name = "WeightBar"
	# The compact HUD bar is passive (never blocks the world); the window bar shows a tooltip.
	mouse_filter = Control.MOUSE_FILTER_IGNORE if compact else Control.MOUSE_FILTER_PASS
	add_theme_constant_override("separation", 2 if compact else UiTokens.SPACE_XS)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTokens.SPACE_S)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	_icon = Control.new()
	_icon.custom_minimum_size = Vector2(13, 13) if compact else Vector2(26, 26)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	head.add_child(_icon)
	_title = _label("Load", 12 if compact else UiTokens.FONT_BODY, UiTokens.TEXT)
	_title.add_theme_font_override("font", UiTheme.display_font())
	head.add_child(_title)
	_tier_label = _label("", 11 if compact else UiTokens.FONT_DENSE, UiTokens.LOAD_COLORS[0])
	_tier_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_tier_label)
	_numbers = _label("", 12 if compact else UiTokens.FONT_DENSE + 2, UiTokens.TEXT)
	_numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_numbers)

	bar = UiResourceBar.new()
	bar.custom_minimum_size = Vector2(120 if compact else 160, 10 if compact else UiTokens.BAR_HEIGHT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	bar.add_child(_marks)


func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 2 if compact else 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func bind(p_load: CarryLoad) -> void:
	load = p_load
	refresh()


## Shows where the load would be after a change of `delta_lb` (0 clears the preview).
func set_preview(delta_lb: float) -> void:
	if is_equal_approx(delta_lb, _preview):
		return
	_preview = delta_lb
	refresh()


func preview() -> float:
	return _preview


func _process(_delta: float) -> void:
	# Tools come and go without a signal; cheap enough to recompute while visible.
	if is_visible_in_tree():
		refresh()


func refresh() -> void:
	if load == null:
		return
	var carried := load.carried()
	var t := load.tier(carried)
	var top: float = load.thresholds()[CarryLoad.Tier.IMMOBILE]
	bar.max_value = maxf(top, 0.01)
	bar.value = minf(carried, top)
	bar.kind = UiTokens.LOAD_FILLS[t]
	var color: Color = UiTokens.LOAD_COLORS[t]
	_tier_label.text = CarryLoad.TIER_NAMES[t]
	_tier_label.add_theme_color_override("font_color", color)
	var text := "%s / %s" % [_num(carried), CarryLoad.format_lb(load.capacity)]
	if not is_zero_approx(_preview):
		var after := maxf(carried + _preview, 0.0)
		var t2 := load.tier(after)
		text = "%s  →  %s" % [_num(carried), CarryLoad.format_lb(after)]
		if t2 != t:
			_tier_label.text = "%s  →  %s" % [CarryLoad.TIER_NAMES[t], CarryLoad.TIER_NAMES[t2]]
	_numbers.text = text
	tooltip_text = _tooltip(carried, t)
	_marks.queue_redraw()
	_icon.queue_redraw()


func tier_text() -> String:
	return _tier_label.text


func numbers_text() -> String:
	return _numbers.text


static func _num(w: float) -> String:
	return CarryLoad.format_lb(w).trim_suffix(" lb")


func _tooltip(carried: float, t: CarryLoad.Tier) -> String:
	var th := load.thresholds()
	var lines := PackedStringArray(["Load: %s" % CarryLoad.TIER_NAMES[t]])
	lines.append("Carrying %s of %s (%d%%). Pack %s, tools %s; the Shimmer is weightless." % [
			CarryLoad.format_lb(carried), CarryLoad.format_lb(load.capacity), roundi(load.share(carried) * 100.0),
			CarryLoad.format_lb(load.pack_weight()), CarryLoad.format_lb(load.tools_weight())])
	lines.append(CarryLoad.TIER_EFFECTS[t])
	var names := CarryLoad.TIER_NAMES
	lines.append("%s up to %s, %s up to %s, %s up to %s, %s up to %s." % [
			names[0], _num(th[1]), names[1], _num(th[2]), names[2], _num(th[3]), names[3], CarryLoad.format_lb(th[4])])
	lines.append("Capacity: 20 lb per STR and END, 10 lb per DEX and INT.")
	return "\n".join(lines)


func _make_custom_tooltip(for_text: String) -> Object:
	return UiTooltip.build(for_text)


## Tier ticks and the preview stretch, over the bar.
func _draw_marks() -> void:
	if load == null:
		return
	var r := Rect2(Vector2.ZERO, bar.size)
	var top: float = load.thresholds()[CarryLoad.Tier.IMMOBILE]
	var k := r.size.y / UiResourceBar.CANVAS.y
	var inner := r.grow(-UiResourceBar.RIM * k)
	var x_of := func(w: float) -> float: return inner.position.x + inner.size.x * clampf(w / top, 0.0, 1.0)
	# Preview.
	if not is_zero_approx(_preview):
		var carried := load.carried()
		var a: float = x_of.call(carried)
		var b: float = x_of.call(carried + _preview)
		var band := Rect2(minf(a, b), inner.position.y, absf(b - a), inner.size.y)
		if _preview > 0.0:
			_marks.draw_rect(band, Color(UiTokens.IVORY, 0.45))
		else:
			_marks.draw_rect(band, Color(UiTokens.NIGHT, 0.6))
			_marks.draw_rect(band, Color(UiTokens.IVORY, 0.5), false, 1.0)
	# Tier ticks (75%, 100%, 125%).
	var th := load.thresholds()
	for i in [1, 2, 3]:
		var x: float = x_of.call(th[i])
		var strong: bool = i == CarryLoad.Tier.OVERLOADED
		var w := 3.0 if strong else 2.0
		_marks.draw_line(Vector2(x, r.position.y - (3 if strong else 0)), Vector2(x, r.end.y + (3 if strong else 0)),
				Color(UiTokens.NIGHT, 0.85), w + 2.0)
		_marks.draw_line(Vector2(x, r.position.y - (2 if strong else 0)), Vector2(x, r.end.y + (2 if strong else 0)),
				UiTokens.GOLD if strong else Color(UiTokens.MIST, 0.8), w)


## The weight symbol: painted art "icon_weight" when it exists, else a small drawn weight.
func _draw_icon() -> void:
	var s := _icon.size
	var t := UiTheme.tex("icon_weight")
	if t != null:
		_icon.draw_texture_rect(t, Rect2(Vector2.ZERO, s), false)
		return
	var color: Color = UiTokens.LOAD_COLORS[load.tier() if load != null else 0]
	var body := PackedVector2Array([
		Vector2(s.x * 0.22, s.y * 0.38), Vector2(s.x * 0.78, s.y * 0.38),
		Vector2(s.x * 0.95, s.y * 0.95), Vector2(s.x * 0.05, s.y * 0.95)])
	_icon.draw_colored_polygon(body, color.darkened(0.15))
	_icon.draw_polyline(body + PackedVector2Array([body[0]]), UiTokens.GOLD.darkened(0.2), 1.5, true)
	_icon.draw_arc(Vector2(s.x * 0.5, s.y * 0.3), s.x * 0.17, PI, TAU, 12, UiTokens.GOLD, 2.0, true)
