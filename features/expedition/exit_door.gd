class_name ExitDoor
extends Node2D
## Placeholder exit door at the end of a cave's main path: a timber frame around a dark opening
## with light spilling out. Purely visual; it does not block movement.
##
## Painted art can replace the placeholder (set_art(), used by features/cave_art): the door's
## position, use range and behaviour stay the same.

## Painted frame (null = placeholder drawing), its size in world px and ground-contact pivot.
var art: Texture2D
var art_size := Vector2.ZERO
var art_pivot := Vector2(0.5, 1.0)
## Where the painted frame stands relative to the door's cell centre.
var art_offset := Vector2.ZERO

var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


func set_art(texture: Texture2D, size: Vector2, pivot: Vector2, offset: Vector2) -> void:
	art = texture
	art_size = size
	art_pivot = pivot
	art_offset = offset
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()


func _draw() -> void:
	if art != null:
		var rect := Rect2(art_offset - art_size * art_pivot, art_size)
		# The opening behind the frame: dark passage with a faint warm spill from beyond.
		var opening := Rect2(rect.position + Vector2(rect.size.x * 0.2, rect.size.y * 0.16),
				Vector2(rect.size.x * 0.6, rect.size.y * 0.82))
		draw_rect(opening, Color(0.09, 0.07, 0.06))
		draw_rect(Rect2(opening.position + Vector2(0, opening.size.y * 0.55), Vector2(opening.size.x, opening.size.y * 0.45)), Color(0.95, 0.78, 0.48, 0.28))
		draw_texture_rect(art, rect, false)
		if highlighted:
			draw_rect(rect.grow(1.5), Color(1, 0.95, 0.6, 0.9), false, 1.0)
		return
	var t := float(Grid.TILE_SIZE)
	var frame := Rect2(-t * 0.5, -t * 0.9, t, t * 1.3)
	draw_rect(Rect2(frame.position + Vector2(2, 3), frame.size), Color(0, 0, 0, 0.35))
	draw_rect(frame, Color("6b4a2b"))
	var opening := frame.grow(-4)
	opening.size.y += 4
	draw_rect(opening, Color("f2d68a"))
	draw_rect(Rect2(opening.position, Vector2(opening.size.x, opening.size.y * 0.45)), Color("fff3c8"))
	draw_rect(Rect2(frame.position, Vector2(frame.size.x, 5)), Color("4a321c"))
	if highlighted:
		draw_rect(frame.grow(2), Color(1, 0.95, 0.6, 0.95), false, 1.5)
