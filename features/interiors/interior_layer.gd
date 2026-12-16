class_name InteriorLayer
extends Resource
## One painted layer of a layered interior (Morrie's eight-layer attic, December 16): the empty
## room, contact shadows, one prop, foreground clutter, a light's glass. Layers are drawn in the
## order they are listed, all under the same room transform as the masks and distance maps.
##
## Registration contract (from the art pack's registration.json): the room canvas is
## InteriorDef.source_size (1670 x 942); a prop's native art (larger than its footprint) is
## drawn scaled into `rect`, its world rectangle on that canvas, so native detail is kept and the
## position matches the registered layer exactly. A full-canvas layer leaves `rect` empty.

@export var id: StringName
@export_file("*.png") var path: String = ""
## Where the art sits on the room canvas, in source pixels. Size zero: the whole canvas.
@export var rect := Rect2()
## Added over what is below (a lantern's glass glow) instead of painted over it.
@export var additive := false
## The hotspot this layer is the art of (&"" for room, shadows, clutter, lights). The cursor
## glow of that hotspot is hidden behind every opaque layer listed after this one.
@export var hotspot: StringName = &""


func draw_rect_for(source_size: Vector2) -> Rect2:
	return rect if rect.size != Vector2.ZERO else Rect2(Vector2.ZERO, source_size)
