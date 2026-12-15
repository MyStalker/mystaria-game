class_name UiHotbarSlot
extends UiActionSlot
## One hotbar slot: the shared action slot art with whatever sits in it drawn on top.
##   action  the action symbol and its cost pips (UiActionSlot)
##   tool    the tool's item art, a durability strip for tools that wear, gold edge when in hand
##   item    the item's own art (BG3-style item button), its count, the item-button ring, and a
##           grey retrieval pip when using it in combat costs +1 action (not in the Shimmer or on
##           the bandolier) or the Shimmer mark when it is free to take out
##           A light's button (lantern, torch) glows warm while it gives light (`lit`).
##   empty   a faint slot that still takes drops
## The key plate in the top-left corner shows the slot's first key ("+1" when it has more),
## orange when that key is also on another button. In rebind mode every slot gets a dashed
## outline and the hovered one shows "listening".
##
## Drag and drop is delegated to the owning HudHotbar (`hotbar`), which edits the layout.
##
## v05 dock: actions (and item buttons in combat) draw their cost under the icon with Morrie's
## pips: one diamond per action and a sunburst if it uses the attack (`pips`, states from
## HotbarCost.icon_states: full at rest, preview / missing while hovered or focused). The count
## of an item button then moves to the top-right corner so the cost row stays clear. Keyboard
## focus is kept only when it came from the keyboard (a click drops it again, so Space stays
## End Turn); Esc drops it. The tooltip draws a missing cost line (`missing_line`) in red.

const KEY_FONT := 14
const RETRIEVAL_PIP := Vector2(18, 18)

var hotbar: Node
## Position in the 2 x 12 grid.
var index := -1
## &"", &"action", &"tool" or &"item".
var kind: StringName = &"":
	set(v):
		kind = v
		queue_redraw()
var item: ItemDef:
	set(v):
		item = v
		queue_redraw()
var tool: ToolInstance
## Count shown on item buttons (-1 hides it).
var count := -1:
	set(v):
		if v != count:
			count = v
			queue_redraw()
var key_text := "":
	set(v):
		if v != key_text:
			key_text = v
			queue_redraw()
var key_conflict := false:
	set(v):
		if v != key_conflict:
			key_conflict = v
			queue_redraw()
var rebind_mode := false:
	set(v):
		if v != rebind_mode:
			rebind_mode = v
			queue_redraw()
## Using it costs one more action (item buttons out of the Shimmer / bandolier).
var retrieval := false:
	set(v):
		if v != retrieval:
			retrieval = v
			queue_redraw()
## Item is in the Shimmer (free to take out).
var from_shimmer := false:
	set(v):
		if v != from_shimmer:
			from_shimmer = v
			queue_redraw()
## Gold edge: the tool in hand.
var in_hand := false:
	set(v):
		if v != in_hand:
			in_hand = v
			queue_redraw()
## A light's button while it gives light (lantern shutter open, torch in the off hand): a warm
## glow behind the art and an amber ring. Drawn in code (placeholder until Morrie paints a lit
## state for the slot).
var lit := false:
	set(v):
		if v != lit:
			lit = v
			queue_redraw()
## Cost pips under the icon (HotbarCost states); empty draws none. The last one is the attack
## sunburst when `pip_attack` is set.
var pips := PackedStringArray():
	set(v):
		if v != pips:
			pips = v
			queue_redraw()
var pip_attack := false:
	set(v):
		if v != pip_attack:
			pip_attack = v
			queue_redraw()
## The tooltip line that names a missing cost ("1 more action needed."), drawn in red.
var missing_line := ""
## Draws a soft gold highlight while a valid drop hovers it (1) or a refusal (-1).
var drop_state := 0
var _dragging := false


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	show_cost = false
	focus_entered.connect(_on_focus_entered)


## A click focuses a button in Godot; the dock wants keyboard focus only, so a focus that came
## with a mouse button down is dropped at once (Space must stay End Turn after a click).
func _on_focus_entered() -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		release_focus.call_deferred()


func _gui_input(event: InputEvent) -> void:
	if has_focus() and event.is_action_pressed(&"ui_cancel"):
		release_focus()
		accept_event()


func is_empty() -> bool:
	return kind == &""


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var st := preview_state if preview_state != &"" else visual_state()
	if is_empty():
		var slot := UiTheme.tex("ui_action_slot_" + String(&"hover" if st == &"hover" else &"normal"))
		var faint := Color(1, 1, 1, 0.42 if st != &"hover" else 0.7)
		if slot != null:
			draw_texture_rect(slot, r, false, faint)
		else:
			draw_rect(r.grow(-4), Color(UiTokens.INDIGO, 0.5))
			draw_rect(r.grow(-4), Color(UiTokens.MIST, 0.35), false, 1.0)
	elif kind == &"action":
		super()
		_draw_pips(st)
	else:
		_draw_thing(r, st)
		draw_focus_over(st)
		_draw_pips(st)
	if drop_state != 0:
		var c := UiTokens.GOLD if drop_state > 0 else UiTokens.WARNING
		draw_rect(r.grow(-3), Color(c, 0.18))
		draw_rect(r.grow(-3), c, false, 2.0)
	if _dragging:
		draw_rect(r.grow(-4), Color(UiTokens.NIGHT, 0.55))
	if rebind_mode:
		_draw_rebind_outline(r, is_hovered())
	if has_focus() and preview_state == &"":
		# Keyboard focus: a static gold ring and corner ticks over whatever state shows (the
		# focused slot art alone is too close to normal at this size). No animation, so it reads
		# the same with reduced effects.
		UiTheme.draw_focus_ring(self, r.grow(-1), 8.0)
		var t := 9.0
		for c in [r.position + Vector2(2, 2), Vector2(r.end.x - 2, r.position.y + 2), r.end - Vector2(2, 2), Vector2(r.position.x + 2, r.end.y - 2)]:
			var sx := 1.0 if c.x < r.get_center().x else -1.0
			var sy := 1.0 if c.y < r.get_center().y else -1.0
			draw_line(c, c + Vector2(t * sx, 0), UiTokens.GOLD, 2.5)
			draw_line(c, c + Vector2(0, t * sy), UiTokens.GOLD, 2.5)
	_draw_key_plate()


## Tools and items: slot art in the right state, then the item's own art.
func _draw_thing(r: Rect2, st: StringName) -> void:
	var slot_state := st
	if kind == &"tool" and in_hand and st in [&"normal", &"hover"]:
		slot_state = &"selected"
	var slot := UiTheme.tex("ui_action_slot_" + String(slot_state))
	if slot != null:
		draw_texture_rect(slot, r, false)
	else:
		draw_rect(r.grow(-4), Color(UiTokens.INDIGO, 0.9))
		draw_rect(r.grow(-4), UiTokens.GOLD if slot_state in [&"hover", &"selected"] else UiTokens.MIST, false, 2.0)
	var dim := st == &"disabled" or (kind == &"item" and count == 0)
	var tint := Color(0.62, 0.62, 0.66, 0.55) if dim else Color.WHITE
	var icon_rect := Rect2(size * 0.14, size * 0.72)
	if lit:
		_draw_lit_glow(r)
	var art := UiTheme.item_icon(item)
	if art != null:
		draw_texture_rect(art, icon_rect, false, tint)
	elif item != null:
		_placeholder(icon_rect, tint)
	if kind == &"item":
		var ring := UiTheme.tex("ui_slot_overlay_item")
		if ring != null:
			draw_texture_rect(ring, r, false)
		else:
			draw_rect(r.grow(-7), Color(UiTokens.IVORY, 0.5), false, 1.0)
		if count >= 0:
			_draw_count(count)
		# With a cost row the +1 to take it out of the pack is already one of its diamonds.
		if pips.is_empty() and retrieval:
			_draw_retrieval_pip()
		elif pips.is_empty() and from_shimmer:
			_draw_shimmer_mark()
	if kind == &"tool" and in_hand:
		var ring := r.grow(-3)
		draw_rect(ring, UiTokens.GOLD, false, 2.0)
	if lit:
		draw_rect(r.grow(-3), UiTokens.LIT_SLOT_RING, false, 2.0)
		_draw_lit_flame()
	if kind == &"tool" and tool != null and tool.def.max_durability > 0 and tool.def.tool_type == ToolDef.ToolType.PICKAXE:
		var ratio := clampf(float(tool.durability) / tool.def.max_durability, 0.0, 1.0)
		var bar := Rect2(Vector2(8, size.y - 9), Vector2(size.x - 16, 4))
		draw_rect(bar, Color(0, 0, 0, 0.7))
		var c := Color(0.95, 0.35, 0.3) if ratio <= 0.15 else (Color(1.0, 0.78, 0.35) if ratio <= 0.4 else Color(0.55, 0.85, 0.55))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), c)


## Warm light behind a lit lantern or torch: soft rings fading out from the centre.
func _draw_lit_glow(r: Rect2) -> void:
	var c := r.get_center() + Vector2(0, -r.size.y * 0.04)
	var steps := 8
	for i in steps:
		var t := 1.0 - float(i) / steps
		draw_circle(c, r.size.x * 0.47 * t, Color(UiTokens.LIT_SLOT_GLOW, UiTokens.LIT_SLOT_GLOW.a / steps * 2.2))


## A small flame in the bottom-left corner of a lit light's button (reads without colour too).
func _draw_lit_flame() -> void:
	var base := Vector2(13, size.y - 7)
	var h := 15.0
	var w := 5.5
	var outer := PackedVector2Array([base + Vector2(0, -h), base + Vector2(w, -h * 0.35), base + Vector2(w * 0.6, 0),
			base + Vector2(-w * 0.6, 0), base + Vector2(-w, -h * 0.35)])
	draw_colored_polygon(outer, UiTokens.LIT_SLOT_RING)
	outer.append(outer[0])
	draw_polyline(outer, UiTokens.INK, 1.2, true)
	var inner := PackedVector2Array([base + Vector2(0, -h * 0.55), base + Vector2(w * 0.45, -h * 0.15),
			base + Vector2(0, -1.5), base + Vector2(-w * 0.45, -h * 0.15)])
	draw_colored_polygon(inner, UiTokens.IVORY)


func _placeholder(rect: Rect2, tint: Color) -> void:
	var c := rect.get_center()
	var radius := rect.size.x * 0.36
	draw_circle(c, radius, item.placeholder_color * tint)
	draw_arc(c, radius, 0, TAU, 32, Color(UiTokens.GOLD.darkened(0.3), 0.8 * tint.a), 2.0, true)
	var initials := ""
	for w in item.display_name.split(" ", false).slice(0, 2):
		initials += w.substr(0, 1).to_upper()
	var font := UiTheme.heading_font()
	var fs := int(rect.size.x * 0.32)
	var w := font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := UiTokens.INK if item.placeholder_color.get_luminance() > 0.45 else UiTokens.IVORY
	draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, tint.a))


func _draw_count(n: int) -> void:
	var font := UiTheme.ui_font(600)
	var fs := 15
	var label := str(n)
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := 3.0 if not pips.is_empty() else size.y - 22.0
	var box := Rect2(Vector2(size.x - w - 13, y), Vector2(w + 8, 17))
	draw_rect(box, Color(UiTokens.INK, 0.88))
	draw_rect(box, Color(UiTokens.GOLD, 0.5), false, 1.0)
	draw_string(font, box.position + Vector2(4, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			UiTokens.IVORY if n > 0 else UiTokens.WARNING)


## The v05 cost row: diamonds then the sunburst, centred along the bottom edge over the icon.
func _draw_pips(st: StringName) -> void:
	if pips.is_empty():
		return
	var step := UiTokens.DOCK_ICON_PIP_STEP
	var n := pips.size()
	var y := size.y - 8.0
	var x0 := size.x * 0.5 - step * (n - 1) * 0.5
	# Dimmed with a disabled slot, except while it shows a live preview / missing answer.
	var live := pips.has(HotbarCost.MISSING) or pips.has(HotbarCost.PREVIEW)
	var tint := Color(0.7, 0.7, 0.74, 0.6) if st == &"disabled" and not live else Color.WHITE
	for i in n:
		var is_attack := pip_attack and i == n - 1
		HudDockSkin.draw_pip(self, "attack" if is_attack else "action", pips[i],
				Vector2(x0 + step * i, y), UiTokens.DOCK_ICON_PIP, tint)


## The grey "+1 action" diamond in the bottom-left corner.
func _draw_retrieval_pip() -> void:
	var at := Vector2(5, size.y - RETRIEVAL_PIP.y - 5)
	var t := UiTheme.tex("ui_cost_pip_retrieval")
	if t != null:
		draw_texture_rect(t, Rect2(at, RETRIEVAL_PIP), false)
		return
	var c := at + RETRIEVAL_PIP * 0.5
	var h := RETRIEVAL_PIP.x * 0.5
	var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0)])
	draw_colored_polygon(pts, UiTokens.MIST)
	pts.append(pts[0])
	draw_polyline(pts, UiTokens.INK, 1.5)
	var font := UiTheme.ui_font(700)
	draw_string(font, c + Vector2(-4, 4), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTokens.INK)


func _draw_shimmer_mark() -> void:
	var at := Vector2(5, size.y - RETRIEVAL_PIP.y - 5)
	var t := UiTheme.tex("icon_source_shimmer")
	if t != null:
		draw_texture_rect(t, Rect2(at, RETRIEVAL_PIP), false)
		return
	var c := at + RETRIEVAL_PIP * 0.5
	draw_circle(c, 6.0, UiTokens.SHIMMER)
	draw_circle(c + Vector2(2.5, -1.5), 4.6, Color(UiTokens.INDIGO, 1.0))


func _draw_rebind_outline(r: Rect2, listening: bool) -> void:
	var t := UiTheme.tex("ui_slot_overlay_rebind")
	if t != null:
		draw_texture_rect(t, r, false)
	else:
		var box := r.grow(-2)
		var c := UiTokens.GOLD if listening else Color(UiTokens.GOLD, 0.6)
		var dash := 6.0
		var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
		for i in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], c, 2.0 if listening else 1.5, dash)
	if listening:
		draw_rect(r.grow(-4), Color(UiTokens.GOLD, 0.16))


## Key plate in the top-left corner (normal, listening or conflict look).
func _draw_key_plate() -> void:
	var listening := rebind_mode and is_hovered()
	var text := key_text
	if text.is_empty() and not listening:
		return
	if text.is_empty():
		text = "…"
	var font := UiTheme.ui_font(600)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FONT).x
	var box := Rect2(Vector2(3, 3), Vector2(maxf(w + 8, 18), 18))
	var plate_id := "ui_keybind_plate_" + ("listening" if listening else ("conflict" if key_conflict else "normal"))
	var plate := UiTheme.tex(plate_id)
	var ink := UiTokens.IVORY
	if plate != null:
		draw_texture_rect(plate, box, false)
		if listening:
			ink = UiTokens.INK
	elif listening:
		draw_rect(box, Color(UiTokens.IVORY, 0.95))
		draw_dashed_line(box.position, Vector2(box.end.x, box.position.y), UiTokens.GOLD, 1.0, 3.0)
		draw_dashed_line(Vector2(box.position.x, box.end.y), box.end, UiTokens.GOLD, 1.0, 3.0)
		ink = UiTokens.INK
	else:
		draw_rect(box, Color(UiTokens.INK, 0.86))
		draw_rect(box, UiTokens.WARNING if key_conflict else Color(UiTokens.GOLD, 0.55), false, 1.5 if key_conflict else 1.0)
	if key_conflict and not listening:
		ink = UiTokens.WARNING
	draw_string(font, box.position + Vector2((box.size.x - w) * 0.5, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FONT, ink)


# --- Drag and drop (the hotbar decides) ---------------------------------------------------------

func _get_drag_data(_at_position: Vector2) -> Variant:
	if is_empty() or hotbar == null or rebind_mode:
		return null
	var data: Variant = hotbar.drag_from(index)
	if data == null:
		return null
	_dragging = true
	set_drag_preview(_ghost())
	queue_redraw()
	return data


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok: bool = hotbar != null and hotbar.can_drop(index, data)
	var state := 1 if ok else -1
	if state != drop_state:
		drop_state = state
		queue_redraw()
	return ok


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	drop_state = 0
	queue_redraw()
	if hotbar != null:
		hotbar.drop(index, data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and drop_state != 0:
		drop_state = 0
		queue_redraw()
	elif what == NOTIFICATION_DRAG_END:
		if _dragging:
			_dragging = false
			if not get_viewport().gui_is_drag_successful() and hotbar != null:
				hotbar.dropped_outside(index)
		if drop_state != 0:
			drop_state = 0
		queue_redraw()


func _ghost() -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := UiHotbarSlot.new()
	g.kind = kind
	g.item = item
	g.tool = tool
	g.icon_id = icon_id
	g.cost = cost
	g.count = count
	g.size = size
	g.custom_minimum_size = size
	g.position = -size * 0.5
	g.modulate = Color(1, 1, 1, 0.85)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(g)
	return holder


func _make_custom_tooltip(for_text: String) -> Object:
	var tip := UiTooltip.build(for_text)
	if tip != null and missing_line != "":
		for l in tip.find_children("*", "Label", true, false):
			if (l as Label).text == missing_line:
				(l as Label).add_theme_color_override("font_color", UiTokens.DOCK_MISSING_TEXT)
	return tip
