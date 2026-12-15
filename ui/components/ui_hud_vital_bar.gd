class_name UiHudVitalBar
extends UiResourceBar
## A slim, text-free vital bar for the v05 top-left plate (Stalker, Dec 15: "smaller, minimalistic
## bars that have no text unless moused over"). The painted bar art (UiResourceBar) at a slim
## height. While the pointer is over it, or it has keyboard focus, the live value shows centred on
## the bar and a small washed plate holding just the stat's name ("Health") follows the cursor; on
## keyboard focus the plate sits beside the bar instead. Idle, no text at all.
##
## `value_text` is always kept current (tests and the accessible name read it); only its label's
## visibility follows the hover. The tooltip text (status lines...) stays as data for accessibility,
## but no tooltip pops up: the name plate replaces it.

## The stat's name shown in the plate ("Health", "Mana", "Food", "Water").
var stat_label := "":
	set(v):
		stat_label = v
		if _name_label != null:
			_name_label.text = v

## Pointer offset of the name plate from the cursor (layout pixels).
const CURSOR_OFFSET := Vector2(14, 16)
## Gap between the bar and the name plate on keyboard focus.
const FOCUS_GAP := 8.0

var _hovered := false
var _click_focus := false
var _plate: UiHudPlate
var _name_label: Label


func _init() -> void:
	super()
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_entered.connect(func() -> void: _set_hovered(true))
	mouse_exited.connect(func() -> void:
		_set_hovered(false)
		# A click gave it focus: hand focus back once the pointer leaves, so the value doesn't stay.
		if _click_focus and has_focus():
			release_focus())
	focus_entered.connect(sync_reveal)
	focus_exited.connect(func() -> void:
		_click_focus = false
		sync_reveal())
	_plate = UiHudPlate.new()
	_plate.name = "NamePlate"
	_plate.margin_scale = 0.55
	_plate.padding = [10, 3, 10, 4]
	_plate.z_index = 20
	_plate.visible = false
	add_child(_plate)
	_name_label = Label.new()
	_name_label.name = "Name"
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_override("font", UiTheme.heading_font())
	_name_label.add_theme_font_size_override("font_size", UiTokens.HUD_VITAL_NAME_FONT)
	_name_label.add_theme_color_override("font_color", UiTokens.IVORY)
	_name_label.text = stat_label
	_plate.add_child(_name_label)


func _ready() -> void:
	_ensure_text_label()
	# The value is taller than the slim bar: keep it centred on the bar, growing both ways.
	var l := get_node_or_null(^"ValueText") as Label
	if l != null:
		l.grow_vertical = Control.GROW_DIRECTION_BOTH
	sync_reveal()


## True while the value and the name plate show (pointer over the bar or keyboard focus).
func revealed() -> bool:
	return _hovered or has_focus()


## True while the centred value text is on screen.
func value_shown() -> bool:
	var l := get_node_or_null(^"ValueText") as Label
	return l != null and l.visible


## The name plate (a UiHudPlate holding just the name).
func name_plate() -> UiHudPlate:
	return _plate


## For tests and controllers: as if the pointer entered or left the bar.
func set_pointer_over(on: bool) -> void:
	_set_hovered(on)


func _set_hovered(on: bool) -> void:
	_hovered = on
	sync_reveal()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_click_focus = true


func _get_tooltip(_at_position: Vector2) -> String:
	return ""


func sync_reveal() -> void:
	var show := revealed()
	var l := get_node_or_null(^"ValueText") as Label
	if l != null:
		l.visible = show and not value_text.is_empty()
	if _plate != null:
		_plate.visible = show and not stat_label.is_empty()
		if _plate.visible:
			_place_plate()


func _process(_delta: float) -> void:
	# value_text's setter shows its label whenever the text changes: keep it hidden while idle.
	var l := get_node_or_null(^"ValueText") as Label
	if l != null and l.visible != (revealed() and not value_text.is_empty()):
		l.visible = revealed() and not value_text.is_empty()
	if _plate.visible:
		_place_plate()


## Follows the cursor while hovered; beside the bar on keyboard focus. Kept on screen.
func _place_plate() -> void:
	_plate.size = _plate.get_combined_minimum_size()
	var root := get_viewport().get_visible_rect() if is_inside_tree() else Rect2()
	var xf := get_global_transform_with_canvas()
	var k := xf.get_scale().x if xf.get_scale().x > 0.0 else 1.0
	var plate_size := _plate.size * k
	var at: Vector2
	if _hovered:
		at = get_global_mouse_position() + CURSOR_OFFSET * k
	else:
		var r := get_global_rect()
		at = Vector2(r.end.x + FOCUS_GAP * k, r.get_center().y - plate_size.y * 0.5)
	if root.size.x > 0.0:
		at.x = clampf(at.x, root.position.x, root.end.x - plate_size.x)
		at.y = clampf(at.y, root.position.y, root.end.y - plate_size.y)
	_plate.global_position = at
