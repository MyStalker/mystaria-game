class_name UiItemSlot
extends Button
## One inventory or Shimmer slot: the painted slot base, the item's icon, and every per-instance
## marker as a live overlay (grade ribbon with its letter, stack count, equipped / favourite /
## protected badges, selection and focus). Nothing about the item is baked into the art.
##
## A Button, so it takes focus, works with the keyboard and emits `pressed`. Its rect is the hit
## region; the painted edge's rough alpha does not change it.
##
## Mouse handling (reusable anywhere, the hotbar included): set `drag_provider` to make the slot a
## drag source (it returns an ItemDragData, or null for "nothing to drag"), and `drop_checker` /
## `drop_handler` to make it a drop target. While a drag hovers it, the slot shows the valid or
## danger overlay. Right-click emits `secondary_pressed`.

enum Kind { PACK, SHIMMER }

## Right mouse button (equip / stow).
signal secondary_pressed

## () -> ItemDragData (or null). Unset: the slot can't be dragged.
var drag_provider: Callable
## (ItemDragData) -> bool. Unset: nothing can be dropped here.
var drop_checker: Callable
## (ItemDragData) -> void, called on a drop drop_checker accepted.
var drop_handler: Callable
## Extra tooltip lines (controls, what a right-click does), shown after the item details.
var hint_lines: PackedStringArray = []:
	set(v):
		hint_lines = v
		_update_tooltip()
## Label drawn in an empty slot ("Main hand"), so equipment outlines say what goes there.
var empty_label := "":
	set(v):
		empty_label = v
		_update_tooltip()
		queue_redraw()

## 1 while a valid drag hovers, -1 for an invalid one, 0 otherwise.
var drop_state := 0
## True on the source slot while its stack is being dragged (drawn faded).
var dragging_from := false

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
	mouse_exited.connect(func() -> void:
		drop_state = 0
		queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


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


# --- Mouse: drag, drop, right-click ------------------------------------------------------------

func _get_drag_data(_at_position: Vector2) -> Variant:
	if is_empty() or not drag_provider.is_valid():
		return null
	var data: Variant = drag_provider.call()
	if data == null:
		return null
	set_drag_preview(make_drag_ghost())
	dragging_from = true
	queue_redraw()
	return data


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is ItemDragData):
		return false
	var ok: bool = drop_checker.is_valid() and drop_checker.call(data)
	var state := 1 if ok else -1
	if state != drop_state:
		drop_state = state
		queue_redraw()
	return ok


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	drop_state = 0
	queue_redraw()
	if drop_handler.is_valid():
		drop_handler.call(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		if drop_state != 0 or dragging_from:
			drop_state = 0
			dragging_from = false
			queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		secondary_pressed.emit()
		accept_event()


## The drag ghost: this slot's stack, slightly see-through, centred on the cursor.
func make_drag_ghost() -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ghost := UiItemSlot.new()
	ghost.kind = kind
	ghost.item = item
	ghost.qty = qty
	ghost.grade = grade
	ghost.size = size
	ghost.custom_minimum_size = size
	ghost.position = -size * 0.5
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.ghost = true
	holder.add_child(ghost)
	return holder


## Drawn as a drag ghost: no slot base, just the item with its markers and a soft shadow.
var ghost := false


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var hovering := is_hovered() and not disabled
	if ghost:
		_draw_ghost(r)
		return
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
		_overlay("ui_slot_shimmer_overlay_celestial", base_id, r)

	# Icon.
	if not is_empty():
		var icon_size := UiTokens.ITEM_ICON * (size.x / UiTokens.INVENTORY_SLOT.x)
		var icon_rect := Rect2((size - icon_size) * 0.5, icon_size)
		var icon := UiTheme.item_icon(item)
		var dim := Color(1, 1, 1, 0.35) if filtered or dragging_from else Color.WHITE
		if icon != null:
			draw_texture_rect(icon, icon_rect, false, dim)
		else:
			_placeholder_icon(icon_rect, dim)

	elif not empty_label.is_empty():
		_draw_empty_label(r)
	if filtered:
		_tex("ui_slot_filtered", r, Color(1, 1, 1, 0.8))
	if tint != &"":
		_overlay("ui_slot_overlay_" + String(tint), base_id, r)
	if drop_state != 0:
		_tex_or("ui_slot_overlay_valid" if drop_state > 0 else "ui_slot_overlay_danger", r, func() -> void:
			draw_rect(r.grow(-3), Color(UiTokens.STAMINA if drop_state > 0 else UiTokens.HEALTH, 0.8), false, 3.0)
		)

	# Interaction states, under the markers so counts stay readable. Six states: normal, hover
	# (selection ring at half strength), pressed (full ring, slightly darkened), selected (full
	# ring), disabled (the disabled base, dimmed) and focused (the focus ring, drawn on top of
	# whichever of the others shows, so keyboard focus never hides hover or selection). Every
	# overlay is shifted so its painted body is centred on the slot's (pilot finding 2).
	var shimmer := kind == Kind.SHIMMER
	var ring := "ui_slot_shimmer_overlay_selected" if shimmer else "ui_slot_overlay_selected"
	if disabled:
		draw_rect(r, Color(UiTokens.NIGHT, 0.45))
	elif is_pressed() and hovering:
		_overlay(ring, base_id, r)
		draw_rect(r.grow(-6), Color(UiTokens.NIGHT, 0.12))
	elif selected:
		_overlay(ring, base_id, r)
	elif hovering:
		_overlay(ring, base_id, r, Color(1, 1, 1, 0.5))
	if has_focus():
		var focus_id := "ui_slot_shimmer_overlay_focus" if shimmer else "ui_slot_overlay_focus"
		if UiTheme.tex(focus_id) != null:
			_overlay(focus_id, base_id, r)
		else:
			UiTheme.draw_focus_ring(self, r.grow(-2))

	# Markers.
	if not is_empty():
		if grade != &"":
			_draw_grade(grade)
		_draw_badges()
		if qty > 1:
			_draw_count(qty)



func _draw_ghost(r: Rect2) -> void:
	var icon_size := UiTokens.ITEM_ICON * (size.x / UiTokens.INVENTORY_SLOT.x)
	var icon_rect := Rect2((size - icon_size) * 0.5, icon_size)
	draw_circle(r.get_center() + Vector2(0, icon_size.y * 0.38), icon_size.x * 0.34, Color(0, 0, 0, 0.28))
	var icon := UiTheme.item_icon(item)
	if icon != null:
		draw_texture_rect(icon, icon_rect, false)
	elif item != null:
		_placeholder_icon(icon_rect, Color.WHITE)
	if grade != &"":
		_draw_grade(grade)
	if qty > 1:
		_draw_count(qty)


func _draw_empty_label(r: Rect2) -> void:
	var font := UiTheme.ui_font(600)
	var s := size.x / UiTokens.INVENTORY_SLOT.x
	var fs := int(14 * s)
	var words := empty_label.split(" ")
	var y := r.get_center().y - (words.size() - 1) * fs * 0.55 + fs * 0.35
	for w in words:
		var tw := font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(r.get_center().x - tw * 0.5, y), w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(UiTokens.TEXT_ON_IVORY_DIM, 0.75))
		y += fs * 1.1


func _draw_grade(g: StringName) -> void:
	var s := size.x / UiTokens.INVENTORY_SLOT.x
	var rect := Rect2(Vector2(2, 2) * s, Vector2(44, 44) * s)
	var id := "ui_grade_ribbon_" + String(g).to_lower()
	_tex_or(id, rect, func() -> void:
		draw_colored_polygon(PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0),
				rect.position + Vector2(0, rect.size.y)]), UiTokens.grade_color(g))
	)
	var font := UiTheme.ui_font(700)
	# 19 px bold counts as large text, so every ribbon's letter clears 3:1 (F1 contrast check).
	var fs := int(19 * s)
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


## Draws overlay art over `rect`, moved so its painted body is centred on `base_id`'s body.
func _overlay(id: String, base_id: String, rect: Rect2, modulate_color: Color = Color.WHITE) -> void:
	var t := UiTheme.tex(id)
	if t == null:
		return
	var off := UiTheme.overlay_offset(id, base_id) * (rect.size.x / float(t.get_width()))
	draw_texture_rect(t, Rect2(rect.position + off, rect.size), false, modulate_color)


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
		var empty_lines := PackedStringArray([empty_label]) if not empty_label.is_empty() else PackedStringArray()
		if not empty_lines.is_empty():
			empty_lines.append("Empty")
			empty_lines.append_array(hint_lines)
		tooltip_text = "\n".join(empty_lines)
		return
	var lines := PackedStringArray([item.display_name])
	if qty > 1:
		lines.append("Quantity %d" % qty)
	if grade != &"":
		lines.append("Grade %s" % grade)
	if kind == Kind.SHIMMER:
		lines.append("In the Shimmer: weightless")
	elif item.weight > 0.0:
		if qty > 1:
			lines.append("Weight %s each, %s in all" % [CarryLoad.format_lb(item.weight), CarryLoad.format_lb(item.weight * qty)])
		else:
			lines.append("Weight %s" % CarryLoad.format_lb(item.weight))
	if not item.description.is_empty():
		lines.append(item.description)
	for h in hint_lines:
		lines.append(h)
	tooltip_text = "\n".join(lines)


## Optional () -> Dictionary: a UiItemTooltip spec (ItemInspection.spec). When set, the slot shows
## the rich item tooltip built at hover time; tooltip_text stays the plain, accessible version.
var inspect: Callable


## Rich tooltip: name in the heading face, then the details, on the ivory card.
func _make_custom_tooltip(for_text: String) -> Object:
	if inspect.is_valid() and not is_empty():
		var rich := UiItemTooltip.build(inspect.call())
		if rich != null:
			return rich
	return UiTooltip.build(for_text)
