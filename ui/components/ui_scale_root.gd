class_name UiScaleRoot
extends Control
## A full-screen root for native 1920x1080 UI that follows the player's UI scale (F2,
## AccessibilitySettings.ui_scale(), 75 to 150 %). It covers the visible area divided by the
## scale and is drawn scaled by it, so anchored children keep their corners and edges at every
## scale and resolution; input follows Control.scale. Put it directly under a CanvasLayer.
##
## It polls the setting (one float compare a frame) and keeps running while the tree is paused,
## so a slider in the pause menu shows on the HUD behind it at once. Set `hold` while the player
## drags a slider that sits inside this root, so the slider doesn't move under the pointer.

## Freezes the current scale (a slider inside this root is being dragged).
var hold := false
## Scale used when this root ignores the setting (tests, previews); 0 follows the setting.
var fixed_scale := 0.0

var _applied := -1.0
var _area := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_fit()


## The scale applied now.
func current_scale() -> float:
	return _applied if _applied > 0.0 else 1.0


func _process(_delta: float) -> void:
	_fit()


func _fit() -> void:
	if not is_inside_tree():
		return
	var s := fixed_scale if fixed_scale > 0.0 else AccessibilitySettings.ui_scale()
	if hold and _applied > 0.0:
		s = _applied
	var area := get_viewport().get_visible_rect().size
	if is_equal_approx(s, _applied) and area == _area:
		return
	_applied = s
	_area = area
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	scale = Vector2(s, s)
	size = area / s
