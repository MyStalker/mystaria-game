class_name CraftUi
## Small helpers shared by the crafting screens: plain placeholder styling in one place.

const TEXT := Color(0.92, 0.92, 0.95)
const MUTED := Color(0.68, 0.7, 0.76)
const WARN := Color(1.0, 0.72, 0.5)
const GOOD := Color(0.62, 0.9, 0.66)


static func panel_style(color: Color = Color(0.12, 0.115, 0.145, 0.98), margin: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.set_content_margin_all(margin)
	style.set_border_width_all(1)
	style.border_color = Color(1, 1, 1, 0.08)
	return style


static func panel(color: Color = Color(0.12, 0.115, 0.145, 0.98), margin: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(color, margin))
	return p


static func label(text: String, font_size: int = 14, color: Color = TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, action: Callable, min_size: Vector2 = Vector2(0, 34), tooltip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tooltip
	b.pressed.connect(action)
	return b


static func vbox(separation: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


## A coloured square with the grade letter in it. The letter always accompanies the colour.
static func grade_badge(grades: CraftGradesConfig, grade: int, side: int = 30) -> PanelContainer:
	var p := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = grades.colour(grade)
	style.set_corner_radius_all(5)
	p.add_theme_stylebox_override("panel", style)
	p.custom_minimum_size = Vector2(side, side)
	var colour := grades.colour(grade)
	var ink := Color(0.08, 0.08, 0.1) if colour.get_luminance() > 0.45 else Color(0.95, 0.95, 0.97)
	var l := label(CraftGrade.letter(grade), int(side * 0.62), ink)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## "2 Coal, 1 Wooden handle" from {item_id: qty}.
static func item_list(items: Dictionary) -> String:
	var parts := PackedStringArray()
	for item_id: StringName in items:
		parts.append("%d %s" % [items[item_id], CraftItems.base_name(item_id)])
	return ", ".join(parts)


## A number without a pointless ".0".
static func num(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
