class_name UiItemTooltip
extends RefCounted
## The rich item tooltip shared by the pack, the shop, storage and crafting: shown directly on
## mouseover, no submenu (UI_REFERENCE_DIRECTION.md, "Author approval: item inspection").
##
## It draws a spec Dictionary, so it knows nothing about inventories or recipes; ItemInspection
## (ui/inventory/) builds specs from a stack. Every key is optional except "title":
##   title        String
##   grade        StringName   grade letter, shown on its coloured chip (never colour alone)
##   subtitle     String       kind and quality ("Tool", "Material")
##   props        Array        [label, value] rows (weight each / in all, durability, value)
##   water        Dictionary   { fill (0..1), dry, payload, total } in lb: a water payload bar
##   sources      Array        "where it comes from" lines
##   uses         Array        "what it is for" lines
##   diagram      Array        up to two { inputs: Array[ItemDef], output: ItemDef } rows,
##                             drawn as small icons with an arrow (the miniature diagram)
##   compare      Dictionary   { against: String, rows: [[label, this, equipped, sign]] }
##                             sign 1 = this is better, -1 = worse, 0 = same
##   burden       String       projected load line ("Load 64 → 30 lb, Comfortable")
##   flags        Array        corner-marker states in words ("Equipped", "Reserved")
##   description  String
##   hints        Array        control hints, drawn in italics
##
## `to_text(spec)` is the same content as plain lines: the slot's tooltip_text, which screen
## readers, tests and the plain UiTooltip fallback use.


static func build(spec: Dictionary) -> Control:
	if spec.is_empty() or str(spec.get("title", "")).is_empty():
		return null
	var col := VBoxContainer.new()
	col.name = "ItemTooltip"
	col.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	col.custom_minimum_size.x = UiTokens.TOOLTIP_WIDTH

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTokens.SPACE_S)
	col.add_child(head)
	var g := StringName(spec.get("grade", &""))
	if g != &"":
		head.add_child(GradeChip.make(g))
	var title := _label(spec.title, UiTheme.display_font(), UiTokens.FONT_SECTION, UiTokens.TEXT_ON_IVORY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.custom_minimum_size.x = UiTokens.TOOLTIP_WIDTH - UiTokens.TOOLTIP_GRADE_CHIP.x - UiTokens.SPACE_S
	head.add_child(title)
	if spec.has("subtitle"):
		col.add_child(_small(spec.subtitle, UiTokens.TEXT_ON_IVORY_DIM))
	for f in spec.get("flags", []):
		col.add_child(_small("◆ " + str(f), UiTokens.TEXT_ON_IVORY))

	var props: Array = spec.get("props", [])
	if not props.is_empty():
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
		grid.add_theme_constant_override("v_separation", 0)
		for p: Array in props:
			grid.add_child(_cell(str(p[0]), UiTokens.TEXT_ON_IVORY_DIM))
			grid.add_child(_cell(str(p[1]), UiTokens.TEXT_ON_IVORY))
		col.add_child(grid)

	if spec.has("water"):
		col.add_child(WaterBar.make(spec.water))

	if spec.has("compare"):
		var cmp: Dictionary = spec.compare
		col.add_child(_heading("Compared with %s" % cmp.get("against", "equipped")))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", UiTokens.SPACE_M)
		grid.add_theme_constant_override("v_separation", 0)
		for r: Array in cmp.get("rows", []):
			grid.add_child(_cell(str(r[0]), UiTokens.TEXT_ON_IVORY_DIM))
			var sign := int(r[3])
			var mine := _cell(str(r[1]) + (" ▲" if sign > 0 else (" ▼" if sign < 0 else "")),
					UiTokens.COMPARE_BETTER.darkened(0.45) if sign > 0 else
					(UiTokens.COMPARE_WORSE.darkened(0.3) if sign < 0 else UiTokens.TEXT_ON_IVORY))
			grid.add_child(mine)
			grid.add_child(_cell("vs " + str(r[2]), UiTokens.TEXT_ON_IVORY_DIM))
		col.add_child(grid)

	for section: Array in [["From", spec.get("sources", [])], ["Used for", spec.get("uses", [])]]:
		if (section[1] as Array).is_empty():
			continue
		col.add_child(_heading(section[0]))
		for line in section[1]:
			col.add_child(_small("· " + str(line), UiTokens.TEXT_ON_IVORY))
	for row: Dictionary in spec.get("diagram", []):
		col.add_child(_diagram_row(row))

	if spec.has("burden"):
		col.add_child(_small(spec.burden, UiTokens.TEXT_ON_IVORY))
	if not str(spec.get("description", "")).is_empty():
		col.add_child(_small(spec.description, UiTokens.TEXT_ON_IVORY_DIM))
	for h in spec.get("hints", []):
		var l := _small(str(h), UiTokens.TEXT_ON_IVORY_DIM)
		var italic := FontVariation.new()
		italic.base_font = UiTheme.display_font()
		italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		l.add_theme_font_override("font", italic)
		col.add_child(l)
	return col


## The spec as plain lines (title first), in the same order as the drawn tooltip.
static func to_text(spec: Dictionary) -> String:
	if spec.is_empty():
		return ""
	var lines := PackedStringArray([str(spec.get("title", ""))])
	if spec.get("grade", &"") != &"":
		lines.append("Grade %s" % spec.grade)
	if spec.has("subtitle"):
		lines.append(spec.subtitle)
	for f in spec.get("flags", []):
		lines.append(str(f))
	for p: Array in spec.get("props", []):
		lines.append("%s: %s" % [p[0], p[1]])
	if spec.has("water"):
		var w: Dictionary = spec.water
		lines.append(WaterBar.text(w))
	if spec.has("compare"):
		lines.append("Compared with %s" % spec.compare.get("against", "equipped"))
		for r: Array in spec.compare.get("rows", []):
			lines.append("%s: %s vs %s" % [r[0], r[1], r[2]])
	for s in spec.get("sources", []):
		lines.append("From: " + str(s))
	for u in spec.get("uses", []):
		lines.append("Used for: " + str(u))
	if spec.has("burden"):
		lines.append(spec.burden)
	if not str(spec.get("description", "")).is_empty():
		lines.append(spec.description)
	for h in spec.get("hints", []):
		lines.append(str(h))
	return "\n".join(lines)


static func _label(text: String, font: Font, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A full-width wrapped line.
static func _small(text: String, color: Color) -> Label:
	var l := _label(text, UiTheme.display_font(), UiTokens.FONT_DENSE + 2, color)
	l.custom_minimum_size.x = UiTokens.TOOLTIP_WIDTH
	return l


## A grid cell or inline piece: one line, no wrapping.
static func _cell(text: String, color: Color) -> Label:
	var l := _label(text, UiTheme.display_font(), UiTokens.FONT_DENSE + 2, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


static func _heading(text: String) -> Label:
	var l := _label(text, UiTheme.heading_font(), UiTokens.FONT_DENSE + 2, UiTokens.TEXT_ON_IVORY)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## One miniature diagram row: input icons, an arrow, the output icon.
static func _diagram_row(row: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	for it in row.get("inputs", []):
		h.add_child(_icon(it))
	h.add_child(_cell("→", UiTokens.TEXT_ON_IVORY_DIM))
	if row.get("output") != null:
		h.add_child(_icon(row.output))
	return h


static func _icon(item: ItemDef) -> Control:
	var tex := UiTheme.item_icon(item) if item != null else null
	if tex != null:
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = UiTokens.TOOLTIP_DIAGRAM_ICON
		return r
	var c := ColorRect.new()
	c.color = item.placeholder_color if item != null else UiTokens.MIST
	c.custom_minimum_size = UiTokens.TOOLTIP_DIAGRAM_ICON * 0.75
	return c


## The grade letter on its grade colour (with the F cross), like the slot ribbon.
class GradeChip:
	extends Control

	var grade: StringName

	static func make(g: StringName) -> GradeChip:
		var c := GradeChip.new()
		c.grade = g
		c.custom_minimum_size = UiTokens.TOOLTIP_GRADE_CHIP
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return c

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, UiTokens.grade_color(grade))
		draw_rect(r, UiTokens.INK, false, 1.0)
		var font := UiTheme.ui_font(700)
		var fs := int(size.y * 0.7)
		var w := font.get_string_size(String(grade), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 + fs * 0.36), String(grade),
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTokens.GRADE_TEXT.get(grade, UiTokens.INK))
		if grade == &"F":
			var d := size.x * 0.14
			var c := Vector2(size.x - d * 1.6, d * 1.6)
			draw_line(c - Vector2(d, d), c + Vector2(d, d), UiTokens.IVORY, 1.5)
			draw_line(c + Vector2(-d, d), c + Vector2(d, -d), UiTokens.IVORY, 1.5)


## Water payload: a fill bar with dry, water and total weight (approved reservoir inspection).
class WaterBar:
	extends VBoxContainer

	static func text(w: Dictionary) -> String:
		return "Water %d%%: dry %s + water %s = %s" % [roundi(float(w.get("fill", 0.0)) * 100.0),
				CarryLoad.format_lb(w.get("dry", 0.0)), CarryLoad.format_lb(w.get("payload", 0.0)),
				CarryLoad.format_lb(w.get("total", 0.0))]

	static func make(w: Dictionary) -> WaterBar:
		var bar := WaterBar.new()
		bar.add_theme_constant_override("separation", 2)
		var fill := ProgressBar.new()
		fill.min_value = 0.0
		fill.max_value = 1.0
		fill.value = clampf(float(w.get("fill", 0.0)), 0.0, 1.0)
		fill.show_percentage = false
		fill.custom_minimum_size = Vector2(UiTokens.TOOLTIP_WIDTH, UiTokens.SPACE_M)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(UiTokens.INK, 0.25)
		var fg := StyleBoxFlat.new()
		fg.bg_color = UiTokens.HYDRATION
		fill.add_theme_stylebox_override("background", bg)
		fill.add_theme_stylebox_override("fill", fg)
		bar.add_child(fill)
		bar.add_child(UiItemTooltip._small(text(w), UiTokens.TEXT_ON_IVORY))
		return bar
