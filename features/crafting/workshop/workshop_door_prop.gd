class_name WorkshopDoorProp
extends CraftStationProp
## The workshop door beside Rascal's home (Stalker, 2026-12-15): a timber door with an anvil sign
## hanging over it. E at the door climbs into the attic, the illustrated smithy. Drawn with
## Morrie's painted door and anvil sign (WorkshopArt) in the same frame, under the same focus
## outline; the simple shapes below are the fallback without the art. Purely visual; it does not
## block movement. It extends CraftStationProp so everything that keeps clear of the workshop
## (the shop stall) still finds it.


func _init() -> void:
	kind = &"workshop_door"


func _process(_delta: float) -> void:
	pass


func _draw() -> void:
	draw_rect(Rect2(-17, 10, 34, 5), Color(0, 0, 0, 0.3))
	if WorkshopArt.available():
		draw_texture_rect(WorkshopArt.tex(WorkshopArt.DOOR), WorkshopArt.DOOR_RECT, false)
		draw_texture_rect(WorkshopArt.tex(WorkshopArt.SIGN), WorkshopArt.SIGN_RECT, false)
		if highlighted:
			draw_rect(Rect2(-19, -53, 38, 69), UiTokens.WORKSHOP_DOOR_HIGHLIGHT, false, 1.5)
		return
	# Frame and door.
	draw_rect(Rect2(-16, -30, 32, 42), UiTokens.WORKSHOP_DOOR_FRAME)
	draw_rect(Rect2(-12, -26, 24, 38), UiTokens.WORKSHOP_DOOR_WOOD)
	for x in [-4.0, 4.0]:
		draw_line(Vector2(x, -26), Vector2(x, 12), UiTokens.WORKSHOP_DOOR_WOOD_DARK, 1.0)
	for y in [-18.0, 4.0]:
		draw_rect(Rect2(-12, y, 24, 2), UiTokens.WORKSHOP_SIGN_IRON)
	draw_circle(Vector2(7, -6), 1.8, UiTokens.WORKSHOP_SIGN_IRON_LIGHT)
	# The sign: a board on two short chains from a bracket, with an anvil on it.
	draw_line(Vector2(-18, -50), Vector2(18, -50), UiTokens.WORKSHOP_SIGN_IRON, 2.0)
	draw_line(Vector2(-16, -50), Vector2(-16, -30), UiTokens.WORKSHOP_SIGN_IRON, 2.0)
	for x in [-10.0, 10.0]:
		draw_line(Vector2(x, -50), Vector2(x, -46), UiTokens.WORKSHOP_SIGN_IRON_LIGHT, 1.0)
	draw_rect(Rect2(-15, -46, 30, 14), UiTokens.WORKSHOP_SIGN_BOARD)
	draw_rect(Rect2(-15, -46, 30, 14), UiTokens.WORKSHOP_DOOR_WOOD_DARK, false, 1.0)
	draw_colored_polygon(anvil_outline(), UiTokens.WORKSHOP_SIGN_IRON)
	if highlighted:
		draw_rect(Rect2(-19, -53, 38, 69), UiTokens.WORKSHOP_DOOR_HIGHLIGHT, false, 1.5)


## The anvil on the sign, side on: horn to the left, flat face, waist, foot.
static func anvil_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-12, -43), Vector2(9, -43), Vector2(9, -40), Vector2(4, -39), Vector2(3, -37),
		Vector2(7, -35), Vector2(7, -34), Vector2(-6, -34), Vector2(-6, -35), Vector2(-2, -37),
		Vector2(-3, -39), Vector2(-6, -40),
	])
