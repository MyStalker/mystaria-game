class_name CraftScrollBar
extends Control
## The crafting scroll bar: the A07 track with the A08 Fiery Crystal handle, drawn beside a
## ScrollContainer whose own bar is hidden. The handle is a fixed share of the usable track
## (UiTokens.CRAFT_SCROLL_HANDLE_SHARE, approved 20 to 25 %) rather than the page ratio, so the
## crystal keeps its shape. Click the track to jump, drag the handle, or use the mouse wheel on
## the content as usual. Hidden while the content fits.
##
##     var pair := CraftScrollBar.wrap(content)   # HBox: [ScrollContainer(content), CraftScrollBar]

var scroll: ScrollContainer
var _dragging := false
var _drag_offset := 0.0


## Wraps `content` in a ScrollContainer with this bar beside it. Returns the row; the scroll
## container is row.get_child(0) and the bar row.get_child(1).
static func wrap(content: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	row.add_child(sc)
	var bar := CraftScrollBar.new()
	bar.bind(sc)
	row.add_child(bar)
	return row


func _init() -> void:
	custom_minimum_size = Vector2(UiTokens.CRAFT_SCROLL_WIDTH, 0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func bind(p_scroll: ScrollContainer) -> void:
	scroll = p_scroll
	var vbar := scroll.get_v_scroll_bar()
	vbar.value_changed.connect(func(_v: float) -> void: queue_redraw())
	vbar.changed.connect(_sync)
	scroll.resized.connect(_sync)


func _sync() -> void:
	# Keeps its width while hidden, so content does not jump when it starts to overflow.
	modulate.a = 1.0 if needed() else 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP if needed() else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## True while the content is taller than the view.
func needed() -> bool:
	if scroll == null:
		return false
	var vbar := scroll.get_v_scroll_bar()
	return vbar.max_value - vbar.page > 0.5


## 0..1 position of the scroll.
func ratio() -> float:
	var vbar := scroll.get_v_scroll_bar()
	var span := vbar.max_value - vbar.page
	return 0.0 if span <= 0.0 else clampf(vbar.value / span, 0.0, 1.0)


func set_ratio(r: float) -> void:
	var vbar := scroll.get_v_scroll_bar()
	vbar.value = clampf(r, 0.0, 1.0) * maxf(vbar.max_value - vbar.page, 0.0)


## The track's usable channel (inside its pointed end caps) and the handle rect, local.
func _channel() -> Rect2:
	var cap := size.x * 0.9
	return Rect2(0, cap * 0.5, size.x, maxf(size.y - cap, 1.0))


func handle_rect() -> Rect2:
	var ch := _channel()
	var h := maxf(ch.size.y * UiTokens.CRAFT_SCROLL_HANDLE_SHARE, size.x * 2.2)
	return Rect2(0, ch.position.y + (ch.size.y - h) * ratio(), size.x, h)


func _gui_input(event: InputEvent) -> void:
	if scroll == null or not needed():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var hr := handle_rect()
			_dragging = true
			_drag_offset = event.position.y - hr.position.y if hr.has_point(event.position) else hr.size.y * 0.5
			_drag_to(event.position.y)
		else:
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_drag_to(event.position.y)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var vbar := scroll.get_v_scroll_bar()
		vbar.value += (-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0) * vbar.page * 0.15
		accept_event()


func _drag_to(y: float) -> void:
	var ch := _channel()
	var h := handle_rect().size.y
	set_ratio((y - _drag_offset - ch.position.y) / maxf(ch.size.y - h, 1.0))


func _draw() -> void:
	if scroll == null or not needed():
		return
	var track := UiTheme.tex(UiTokens.CRAFT_SCROLL_TRACK)
	var r := Rect2(Vector2.ZERO, size)
	if track != null:
		_vslice(track, r, size.x * 1.1)
	else:
		draw_rect(r.grow(-size.x * 0.3), Color(UiTokens.NIGHT, 0.9))
	var handle := UiTheme.tex(UiTokens.CRAFT_SCROLL_HANDLE)
	var hr := handle_rect()
	if handle != null:
		_vslice(handle, hr, size.x * 0.9)
	else:
		draw_rect(hr.grow(-size.x * 0.15), UiTokens.WARNING)


## Draws `t` into `r` keeping the top and bottom `cap` (logical px, scaled with the width) and
## stretching only the middle.
func _vslice(t: Texture2D, r: Rect2, cap: float) -> void:
	var k := r.size.x / t.get_width()
	var src_cap := minf(cap / k, t.get_height() * 0.5)
	var dst_cap := minf(src_cap * k, r.size.y * 0.5)
	var w := float(t.get_width())
	var h := float(t.get_height())
	draw_texture_rect_region(t, Rect2(r.position, Vector2(r.size.x, dst_cap)), Rect2(0, 0, w, src_cap))
	draw_texture_rect_region(t, Rect2(r.position + Vector2(0, dst_cap), Vector2(r.size.x, r.size.y - dst_cap * 2.0)),
			Rect2(0, src_cap, w, h - src_cap * 2.0))
	draw_texture_rect_region(t, Rect2(r.position + Vector2(0, r.size.y - dst_cap), Vector2(r.size.x, dst_cap)),
			Rect2(0, h - src_cap, w, src_cap))
