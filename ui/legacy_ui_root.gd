class_name LegacyUiRoot
extends Control
## Hosts UI that was laid out for the old 1280x720 base viewport, now that the base is 1920x1080.
## It is a 1280x720-proportioned box scaled up to fill the viewport, so the screens inside keep
## their exact layout, text size and input mapping (Control.scale is respected by GUI input and
## by get_local_mouse_position()). New UI built for 1080p goes beside it, not inside.
##
## Each screen moves to native 1080p as it gets the new theme; then it leaves this root.

const LEGACY_SIZE := Vector2(1280, 720)


## Wraps `child` in a new root and returns the root (for `layer.add_child(LegacyUiRoot.wrap(x))`).
static func wrap(child: Control) -> LegacyUiRoot:
	var root := LegacyUiRoot.new()
	root.add_child(child)
	return root


func _init() -> void:
	name = "LegacyUi"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	if get_viewport().size_changed.is_connected(_fit):
		get_viewport().size_changed.disconnect(_fit)


## The scale between the old layout and the current visible area (1.5 at the 1920x1080 base). The
## old layout always gets at least 1280x720 of room, on wide and on tall screens.
static func factor(viewport: Viewport) -> float:
	var area := viewport.get_visible_rect().size
	return minf(area.x / LEGACY_SIZE.x, area.y / LEGACY_SIZE.y)


func _fit() -> void:
	var area := get_viewport().get_visible_rect().size
	var f := factor(get_viewport())
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	scale = Vector2(f, f)
	size = area / f
