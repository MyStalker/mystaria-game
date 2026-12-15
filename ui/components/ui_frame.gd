class_name UiFrame
extends PanelContainer
## A main window: the dark watercolor wash (theme type MainFrame) with the gold ink border drawn
## over it as a separate nine-slice layer. Content sits inside the theme's content margins, so the
## border never covers controls. Decoration ignores the mouse.

var _border: StyleBox


## `compact` uses the HUD window margins (theme type HudFrame).
func _init(compact: bool = false) -> void:
	theme_type_variation = &"HudFrame" if compact else &"MainFrame"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_border = UiTheme.main_border()


func _draw() -> void:
	if _border != null:
		draw_style_box(_border, Rect2(Vector2.ZERO, size))
