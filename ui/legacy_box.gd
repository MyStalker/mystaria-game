class_name LegacyBox
extends Container
## Holds one widget laid out for the old 1280x720 base inside a native 1920x1080 layout: the child
## keeps its own size and is drawn (and takes input) scaled up by LegacyUiRoot's factor, and this
## box reports the scaled size to its parent container. Lets old and new widgets share one column.
##
## Deprecated (F5, 2026-12-15): nothing uses it any more; the HUD's top-left column is native.
## Kept only so a branch that still wraps a widget keeps compiling; delete it once all merge.

var child_scale := 1.5


static func wrap(child: Control) -> LegacyBox:
	var box := LegacyBox.new()
	box.name = "Legacy" + child.name
	box.add_child(child)
	return box


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Old widgets keep Godot's default look, not the new UiTheme of the column around them.
	theme = ThemeDB.get_default_theme()


func _enter_tree() -> void:
	child_scale = LegacyUiRoot.factor(get_viewport())


func _get_minimum_size() -> Vector2:
	var c := _child()
	if c == null or not c.visible:
		return Vector2.ZERO
	return c.get_combined_minimum_size() * child_scale


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var c := _child()
		if c != null:
			c.scale = Vector2(child_scale, child_scale)
			c.position = Vector2.ZERO
			c.size = size / child_scale
	elif what == NOTIFICATION_CHILD_ORDER_CHANGED:
		var c := _child()
		if c != null and not c.minimum_size_changed.is_connected(update_minimum_size):
			c.minimum_size_changed.connect(update_minimum_size)
			c.visibility_changed.connect(update_minimum_size)
		update_minimum_size()


func _child() -> Control:
	return get_child(0) as Control if get_child_count() > 0 else null
