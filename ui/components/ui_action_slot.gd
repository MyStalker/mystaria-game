class_name UiActionSlot
extends BaseButton
## One action in the combat hotbar (combat UI pack 1.1): the 64x64 slot art in six states
## (normal, hover, pressed, selected, disabled, focused), a 48x48 action symbol centred on it and
## one small cost pip per action it costs. The label, cost and keybind stay live (tooltip and the
## label under the slot); nothing is baked into the art.
##
## All six slot states share one canvas and pivot, so the clickable area is the fixed 64x64 rect,
## whatever the painted edge does. Toggle mode: "selected" is the toggled-on state.

const SIZE := Vector2(64, 64)
const ICON := Vector2(48, 48)
const COST_PIP := Vector2(16, 16)

## Texture id of the symbol (icon_action_*).
var icon_id := "":
	set(v):
		icon_id = v
		queue_redraw()
## Actions this costs; one small pip each.
var cost := 1:
	set(v):
		cost = v
		queue_redraw()
## Draws the old small cost pips (the v05 dock's hotbar slots draw their own diamond / sunburst
## row instead and switch this off).
var show_cost := true
## Draws only the symbol (no slot art) at rest: the v05 dock's plain Cancel cross. Hover,
## pressed and focus still show the slot art so the state stays obvious.
var bare := false
var _down := false


func _init() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(func() -> void:
		_down = false
		queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	toggled.connect(func(_on: bool) -> void: queue_redraw())
	button_down.connect(func() -> void:
		_down = true
		queue_redraw())
	button_up.connect(func() -> void:
		_down = false
		queue_redraw())


## Which slot state is showing (also used by tests and the preview).
func visual_state() -> StringName:
	if disabled:
		return &"disabled"
	if _down:
		return &"pressed"
	if toggle_mode and button_pressed:
		return &"selected"
	if is_hovered():
		return &"hover"
	if has_focus():
		return &"focused"
	return &"normal"


## Forces a state for previews (empty = live).
var preview_state: StringName = &"":
	set(v):
		preview_state = v
		queue_redraw()


func _draw() -> void:
	var st := preview_state if preview_state != &"" else visual_state()
	var r := Rect2(Vector2.ZERO, size)
	var slot := UiTheme.tex("ui_action_slot_" + String(st))
	if bare and st in [&"normal", &"disabled"]:
		slot = null
	elif slot != null:
		draw_texture_rect(slot, r, false)
	else:
		draw_rect(r.grow(-4), Color(UiTokens.INDIGO, 0.9))
		draw_rect(r.grow(-4), UiTokens.GOLD if st in [&"hover", &"selected"] else UiTokens.MIST, false, 2.0)
	draw_focus_over(st)
	var icon := UiTheme.tex(icon_id) if icon_id != "" else null
	var tint := Color(0.62, 0.62, 0.66, 0.55) if st == &"disabled" else Color.WHITE
	if icon != null:
		var isz := ICON.min(size * 0.86)
		draw_texture_rect(icon, Rect2((size - isz) * 0.5, isz), false, tint)
	if not show_cost:
		return
	var pip := UiTheme.tex("ui_cost_pip_small")
	for i in cost:
		var at := Vector2(size.x - 6.0 - COST_PIP.x * (i + 1) + 4.0 * i, size.y - 4.0 - COST_PIP.y)
		if pip != null:
			draw_texture_rect(pip, Rect2(at, COST_PIP), false, tint)
		else:
			draw_circle(at + COST_PIP * 0.5, 3.0, UiTokens.GOLD * tint)


## The six states are exclusive in the art, so a focused slot that is also hovered, pressed or
## selected would lose its focus cue. Draws the flat focus ring over those (F1).
func draw_focus_over(st: StringName) -> void:
	if preview_state == &"" and has_focus() and st != &"focused":
		UiTheme.draw_focus_ring(self, Rect2(Vector2.ZERO, size).grow(-2), 10.0)
