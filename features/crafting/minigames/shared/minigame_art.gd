class_name MinigameArt
extends RefCounted
## Shared presentation helpers for the crafting minigame views (S09): the workshop backdrop under
## each view's own colour, and the theme's fonts. Drawing only; nothing here reads or changes a
## minigame's state.


## Draws the painted workshop backdrop covering `rect`, then the view's own background colour over
## it at `wash` opacity, so each view keeps its palette with the workshop showing through.
## Falls back to the plain colour when the art is missing.
static func draw_backdrop(ci: CanvasItem, rect: Rect2, colour: Color, wash := 0.8) -> void:
	var back := UiTheme.tex(UiTokens.SMELT_BACKDROP)
	if back == null:
		ci.draw_rect(rect, colour)
		return
	var ts := back.get_size()
	var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y)
	var src_size := rect.size / k
	ci.draw_texture_rect_region(back, rect, Rect2((ts - src_size) * 0.5, src_size))
	var over := colour
	over.a = wash
	ci.draw_rect(rect, over)


## The theme's body face for minigame text.
static func font() -> Font:
	return UiTheme.ui_font()
