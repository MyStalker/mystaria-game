class_name UiItemSlot
extends Button
## One inventory or Shimmer slot: the painted slot base, the item's icon, and every per-instance
## marker as a live overlay (grade ribbon with its letter, stack count, equipped / favourite /
## protected badges, selection and focus). Nothing about the item is baked into the art.
##
## A Button, so it takes focus, works with the keyboard and emits `pressed`. Its rect is the hit
## region; the painted edge's rough alpha does not change it.

enum Kind { PACK, SHIMMER }

var kind: Kind = Kind.PACK:
	set(v):
		kind = v
		queue_redraw()
## The item shown, or null for an empty slot.
var item: ItemDef:
	set(v):
		item = v
		_update_tooltip()
		queue_redraw()
var qty := 0:
	set(v):
		qty = v
		_update_tooltip()
		queue_redraw()
## Grade letter (&"S", &"A", &"B", &"C", &"F") from the instance, or &"" when ungraded.
var grade: StringName = &"":
	set(v):
		grade = v
		_update_tooltip()
		queue_redraw()
var equipped := false:
	set(v):
		equipped = v
		queue_redraw()
var favorite := false:
	set(v):
		favorite = v
		queue_redraw()
## Protected from bulk actions (shown with the lock badge).
var protected := false:
	set(v):
		protected = v
		queue_redraw()
## Ordinary selection (gold).
var selected := false:
	set(v):
		selected = v
		queue_redraw()
## Dimmed with the hatch because the active filter excludes it.
var filtered := false:
	set(v):
		filtered = v
		queue_redraw()
## A slot that cannot be used at all.
var unavailable := false:
	set(v):
		unavailable = v
		queue_redraw()
## Optional semantic tint: &"valid", &"danger", &"marked", &"special" or &"".
var tint: StringName = &"":
	set(v):
		tint = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = UiTokens.INVENTORY_SLOT
	focus_mode = Control.FOCUS_ALL
	text = ""
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func is_empty() -> bool:
	return item == null or qty <= 0


## Shows one stack ({ "item": ItemDef, "qty": int, optional "grade" }) or null for empty.
func show_stack(stack: Variant) -> void:
	if stack == null:
		item = null
		qty = 0
		grade = &""
		return
	item = stack.item
	qty = stack.qty
	grade = StringName(stack.get("grade", ""))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var hovering := is_hovered() and not disabled
	# Base.
	var base_id := "ui_slot_inventory_empty"
	if unavailable:
		base_id = "ui_slot_disabled"
	elif kind == Kind.SHIMMER:
		base_id = "ui_slot_shimmer_base"
	elif not is_empty():
		base_id = "ui_slot_inventory_occupied"
	_tex_or(base_id, r, func() -> void:
		draw_rect(r.grow(-4), UiTokens.SHIMMER.darkened(0.4) if kind == Kind.SHIMMER else UiTokens.MIST)
	)
	if kind == Kind.SHIMMER:
		_tex("ui_slot_shimmer_overlay_celestial", r)

	# Icon.
	if not is_empty():
		var icon_size := UiTokens.ITEM_ICON * (size.x / UiTokens.INVENTORY_SLOT.x)
		var icon_rect := Rect2((size - icon_size) * 0.5, icon_size)
		var icon := UiTheme.item_icon(item)
		var dim := Color(1, 1, 1, 0.35) if filtered else Color.WHITE
		if icon != null:
			draw_texture_rect(icon, icon_rect, false, dim)
		else:
			_placeholder_icon(icon_rect, dim)

	if filtered:
		_tex("ui_slot_filtered", r, Color(1, 1, 1, 0.8))
	if tint != &"":
		_tex("ui_slot_overlay_" + String(tint), r)

	# Selection and focus, under the markers so counts stay readable (focus is a static outline; no animation needed for reduced effects).
	var shimmer := kind == Kind.SHIMMER
	if selected:
		_tex("ui_slot_shimmer_overlay_selected" if shimmer else "ui_slot_overlay_selected", r)
	elif hovering:
		_tex("ui_slot_shimmer_overlay_selected" if shimmer else "ui_slot_overlay_selected", r, Color(1, 1, 1, 0.5))
	if has_focus() and not hovering:
		_tex("ui_slot_shimmer_overlay_focus" if shimmer else "ui_slot_overlay_focus", r)

	# Markers.
	if not is_empty():
		if grade != &"":
			_draw_grade(grade)
		_draw_badges()
		if qty > 1:
			_draw_count(qty)



func _draw_grade(g: StringName) -> void:
	var s := size.x / UiTokens.INVENTORY_SLOT.x
	var rect := Rect2(Vector2(2, 2) * s, Vector2(44, 44) * s)
	var id := "ui_grade_ribbon_" + String(g).to_lower()
	_tex_or(id, rect, func() -> void:
		draw_colored_polygon(PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0),
				rect.position + Vector2(0, rect.size.y)]), UiTokens.grade_color(g))
	)
	var font := UiTheme.ui_font(700)
	var fs := int(18 * s)
	var letter_pos := rect.position + Vector2(11, 21) * s
	var ink: Color = UiTokens.GRADE_TEXT.get(g, UiTokens.INK)
	draw_string_outline(font, letter_pos, String(g), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3,
			Color(UiTokens.NIGHT, 0.55) if ink == UiTokens.IVORY else Color(UiTokens.IVORY, 0.6))
	draw_string(font, letter_pos, String(g), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	if g == &"F":
		# F always gets a cross as well as its letter (never colour alone).
		var c := rect.position + Vector2(26, 8) * s
		var d := 3.5 * s
		draw_line(c - Vector2(d, d), c + Vector2(d, d), UiTokens.IVORY, 2.0 * s)
		draw_line(c + Vector2(-d, d), c + Vector2(d, -d), UiTokens.IVORY, 2.0 * s)


func _draw_badges() -> void:
	var s := size.x / UiTokens.INVENTORY_SLOT.x
	var badge := Vector2(24, 24) * s
	var pos := Vector2(size.x - badge.x - 6 * s, 6 * s)
	for pair: Array in [[equipped, "ui_badge_equipped"], [favorite, "ui_badge_favorite"], [protected, "ui_badge_lock"]]:
		if pair[0]:
			_tex(pair[1], Rect2(pos, badge))
			pos.y += badge.y + 2 * s


func _draw_count(n: int) -> void:
	var s := size.x / UiTokens.INVENTORY_SLOT.x
	# The pill's painted body is 51x21 at 22,9 inside its 96x40 canvas.
	var body := Rect2(Vector2(size.x - (6 + 51) * s, size.y - (6 + 21) * s), Vector2(51, 21) * s)
	var canvas := Rect2(body.position - Vector2(22, 9) * s, Vector2(96, 40) * s)
	_tex_or("ui_badge_stack_count", canvas, func() -> void:
		draw_rect(body, Color(UiTokens.INK, 0.9))
	)
	var font := UiTheme.ui_font(600)
	var fs := int(UiTokens.FONT_DENSE * s)
	var label := str(n) if n < 1000 else "%dk" % (n / 1000)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := body.position + Vector2((body.size.x - w) * 0.5, body.size.y * 0.5 + fs * 0.36)
	draw_string(font, base, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTokens.IVORY)


## Items without art yet: a soft disc in the item's placeholder colour with its initials.
func _placeholder_icon(rect: Rect2, modulate_color: Color) -> void:
	var c := rect.get_center()
	var radius := rect.size.x * 0.36
	draw_circle(c, radius, item.placeholder_color * modulate_color)
	draw_arc(c, radius, 0, TAU, 32, Color(UiTokens.GOLD.darkened(0.3), 0.8 * modulate_color.a), 2.0, true)
	var words := item.display_name.split(" ", false)
	var initials := ""
	for w in words.slice(0, 2):
		initials += w.substr(0, 1).to_upper()
	var font := UiTheme.heading_font()
	var fs := int(rect.size.x * 0.3)
	var w := font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := UiTokens.INK if item.placeholder_color.get_luminance() > 0.45 else UiTokens.IVORY
	draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(ink, modulate_color.a))


func _tex(id: String, rect: Rect2, modulate_color: Color = Color.WHITE) -> void:
	var t := UiTheme.tex(id)
	if t != null:
		draw_texture_rect(t, rect, false, modulate_color)


func _tex_or(id: String, rect: Rect2, fallback: Callable) -> void:
	var t := UiTheme.tex(id)
	if t != null:
		draw_texture_rect(t, rect, false)
	else:
		fallback.call()


func _update_tooltip() -> void:
	if is_empty():
		tooltip_text = ""
		return
	var lines := PackedStringArray([item.display_name])
	if qty > 1:
		lines.append("Quantity %d" % qty)
	if grade != &"":
		lines.append("Grade %s" % grade)
	if kind == Kind.SHIMMER:
		lines.append("In the Shimmer: weightless")
	elif item.weight > 0.0:
		lines.append("Weight %s each" % String.num(item.weight, 2))
	if not item.description.is_empty():
		lines.append(item.description)
	tooltip_text = "\n".join(lines)


## Rich tooltip: name in the heading face, then the details, on the ivory card.
func _make_custom_tooltip(for_text: String) -> Object:
	if for_text.is_empty():
		return null
	var lines := for_text.split("\n")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	var title := Label.new()
	title.text = lines[0]
	title.add_theme_font_override("font", UiTheme.heading_font())
	title.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	title.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY)
	col.add_child(title)
	for i in range(1, lines.size()):
		var l := Label.new()
		l.text = lines[i]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 280
		l.add_theme_font_override("font", UiTheme.ui_font())
		l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE + 2)
		l.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY_DIM if i > 1 else UiTokens.TEXT_ON_IVORY)
		col.add_child(l)
	return col
