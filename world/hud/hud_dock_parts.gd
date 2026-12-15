class_name HudDockParts
extends RefCounted
## Small custom-drawn pieces of the v05 dock (HudHotbar): tab chips with their live key label,
## the action pool pips, the clipped grid that scrolls by whole rows, the scroll arrows, the
## header handle and the rule under the header. Each is plain drawing over HudDockSkin art; the
## hotbar owns every rule and state.


## A plate button in the dock's style: Flow, Keys, lock, - row / + row. Display face, ivory text,
## the washed plate behind (brighter on hover, darker pressed), a gold ring on keyboard focus.
static func style_button(b: Button, font_size: int = 16) -> void:
	b.theme_type_variation = &""
	# The plate is a little darker than the dock behind it, as in the v05 reference, so each
	# button reads as a chip; hover lifts it, pressed sinks it.
	b.add_theme_stylebox_override("normal", HudDockStyle.make(HudDockSkin.PLATE, Color(0.66, 0.6, 0.74, 1.0)))
	b.add_theme_stylebox_override("hover", HudDockStyle.make(HudDockSkin.PLATE, Color(1.15, 1.08, 1.25, 1.0)))
	b.add_theme_stylebox_override("pressed", HudDockStyle.make(HudDockSkin.PLATE, Color(0.5, 0.45, 0.58, 1.0)))
	b.add_theme_stylebox_override("hover_pressed", HudDockStyle.make(HudDockSkin.PLATE, Color(0.62, 0.56, 0.7, 1.0)))
	b.add_theme_stylebox_override("disabled", HudDockStyle.make(HudDockSkin.PLATE, Color(0.6, 0.58, 0.64, 0.5)))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = UiTokens.GOLD
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(8)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_font_override("font", UiTheme.display_font())
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", UiTokens.IVORY)
	b.add_theme_color_override("font_hover_color", UiTokens.IVORY)
	b.add_theme_color_override("font_pressed_color", UiTokens.GOLD)
	b.add_theme_color_override("font_hover_pressed_color", UiTokens.GOLD)
	b.add_theme_color_override("font_focus_color", UiTokens.IVORY)
	b.add_theme_color_override("font_disabled_color", UiTokens.TEXT_DISABLED)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	b.add_theme_constant_override("outline_size", 3)
	b.add_theme_color_override("icon_normal_color", UiTokens.IVORY)


## A tab chip: "Combat [F1]". The selected chip reads by a gold label and a small gold star as
## well as its darker plate, so it never depends on colour alone. The key plate shows the tab's
## live key (first key, "+1" for more; "-" when unbound).
class Chip extends Button:
	var label := "":
		set(v):
			label = v
			_fit()
	var key_text := "":
		set(v):
			if v != key_text:
				key_text = v
				_fit()
	var key_conflict := false:
		set(v):
			if v != key_conflict:
				key_conflict = v
				queue_redraw()
	## Rebind mode: dashed outline, "listening" key plate while pointed at.
	var rebind_mode := false:
		set(v):
			if v != rebind_mode:
				rebind_mode = v
				queue_redraw()

	const KEY_FONT := 13
	const STAR := 14.0

	func _init() -> void:
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size.y = UiTokens.DOCK_CHIP_HEIGHT
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		text = ""
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		toggled.connect(func(_on: bool) -> void: queue_redraw())
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)

	func _fit() -> void:
		custom_minimum_size.x = _text_width() + _key_width() + 34.0 + STAR
		update_minimum_size()
		queue_redraw()

	func _font() -> Font:
		return UiTheme.display_font()

	func _font_size() -> int:
		return 17

	func _text_width() -> float:
		return _font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x

	func _key_width() -> float:
		var t := key_text if key_text != "" else "-"
		return maxf(UiTheme.ui_font(600).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FONT).x + 12.0, 26.0)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var on := button_pressed
		var tint := Color(0.5, 0.44, 0.5, 1.0) if on else Color(0.66, 0.6, 0.74, 1.0)
		if is_hovered() and not on:
			tint = Color(1.15, 1.08, 1.25, 1.0)
		HudDockSkin.draw_panel(self, r, HudDockSkin.PLATE, tint)
		var font := _font()
		var fs := _font_size()
		var base := (size.y + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		var x := 10.0
		if on:
			_star(Vector2(x + STAR * 0.5, size.y * 0.5), STAR * 0.5)
		x += STAR + 2.0
		var c := UiTokens.GOLD if on else UiTokens.IVORY
		draw_string_outline(font, Vector2(x, base), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(x, base), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
		# Key plate, right-aligned.
		var kw := _key_width()
		var box := Rect2(Vector2(size.x - kw - 8.0, (size.y - 18.0) * 0.5), Vector2(kw, 18.0))
		var listening := rebind_mode and is_hovered()
		draw_rect(box, Color(UiTokens.IVORY, 0.95) if listening else UiTokens.DOCK_KEY_PLATE)
		draw_rect(box, UiTokens.WARNING if key_conflict else UiTokens.DOCK_KEY_PLATE_EDGE, false, 1.0)
		var kt := key_text if key_text != "" else ("…" if listening else "-")
		var kf := UiTheme.ui_font(600)
		var kx := box.position.x + (box.size.x - kf.get_string_size(kt, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FONT).x) * 0.5
		var ink := UiTokens.INK if listening else (UiTokens.WARNING if key_conflict else UiTokens.IVORY)
		draw_string(kf, Vector2(kx, box.position.y + 14.0), kt, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FONT, ink)
		if rebind_mode:
			var c2 := UiTokens.GOLD if listening else Color(UiTokens.GOLD, 0.6)
			var b := r.grow(-2)
			var pts := [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]
			for i in 4:
				draw_dashed_line(pts[i], pts[(i + 1) % 4], c2, 1.5, 5.0)

	func _star(c: Vector2, r: float) -> void:
		var pts := PackedVector2Array()
		for i in 8:
			var a := TAU * i / 8.0 - PI * 0.5
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.38))
		draw_colored_polygon(pts, UiTokens.GOLD)

	func _make_custom_tooltip(for_text: String) -> Object:
		return UiTooltip.build(for_text)


## The action pool in the header: HotbarCost.pool_states from the hotbar (diamonds, then the
## attack sunburst a little apart).
class PoolPips extends Control:
	var hotbar: Node

	func _init() -> void:
		name = "Pips"
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		custom_minimum_size = Vector2(3 * UiTokens.DOCK_POOL_PIP_STEP + 10.0, UiTokens.DOCK_POOL_PIP)

	func _process(_delta: float) -> void:
		var n: int = hotbar.pip_states().size() if hotbar != null else 3
		var w := n * UiTokens.DOCK_POOL_PIP_STEP + 10.0
		if not is_equal_approx(custom_minimum_size.x, w):
			custom_minimum_size.x = w
		queue_redraw()

	func _draw() -> void:
		if hotbar == null:
			return
		var st: PackedStringArray = hotbar.pip_states()
		var step := UiTokens.DOCK_POOL_PIP_STEP
		var y := size.y * 0.5
		for i in st.size():
			var attack := i == st.size() - 1
			var x := step * (i + 0.5) + (10.0 if attack else 0.0)
			HudDockSkin.draw_pip(self, "attack" if attack else "action", st[i], Vector2(x, y), UiTokens.DOCK_POOL_PIP)

	func _make_custom_tooltip(for_text: String) -> Object:
		return UiTooltip.build(for_text)


## The two visible rows of the grid. Scrolls the grid inside it by whole rows; the mouse wheel
## over it scrolls a row a notch (and never reaches the camera zoom).
class GridClip extends Control:
	var hotbar: Node

	func _init() -> void:
		name = "GridClip"
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or not mb.pressed or hotbar == null:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			hotbar.scroll_rows(-1)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			hotbar.scroll_rows(1)
			accept_event()


## A small gold chevron that scrolls the grid one row (above and below the scrollbar).
class Arrow extends Control:
	signal clicked
	var up := true
	var enabled := true:
		set(v):
			if v != enabled:
				enabled = v
				queue_redraw()

	func _init(p_up: bool) -> void:
		up = p_up
		custom_minimum_size = Vector2(UiTokens.DOCK_SCROLLBAR_WIDTH, 12)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and enabled:
			clicked.emit()
			accept_event()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var d := 3.5 if up else -3.5
		var col := Color(UiTokens.GOLD, 0.9 if enabled else 0.3)
		if enabled and get_global_rect().has_point(get_global_mouse_position()):
			col = UiTokens.IVORY
		draw_polyline(PackedVector2Array([c + Vector2(-4, d * 0.5), c + Vector2(0, -d * 0.5), c + Vector2(4, d * 0.5)]), col, 1.6, true)


## The three-line handle before "In hand".
class Handle extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(20, 16)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 3:
			var y := 3.0 + i * 5.0
			draw_line(Vector2(1, y), Vector2(size.x - 2, y), Color(UiTokens.IVORY, 0.85), 2.0)


## The thin gold rule under the header.
class Rule extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := size.y * 0.5
		draw_line(Vector2(0, y), Vector2(size.x, y), UiTokens.DOCK_RULE, 1.0)
