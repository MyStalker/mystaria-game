class_name InteriorDef
extends Resource
## An illustrated interior: one painted background per variant (day, night...), the objects you
## can click (masks + distance maps), optional environmental lights, and how the cursor glow
## behaves. Rascal's attic is the first (data/interiors/attic.tres); shops and other buildings
## reuse the same view (InteriorView) with their own .tres.
##
## Coordinate contract (from the art handoff): art, masks and distance maps share one canvas,
## top-left origin, and are always scaled and cropped together.

@export var id: StringName
@export var display_name: String = ""
## Size of the painted canvas in pixels.
@export var source_size := Vector2i(1670, 942)
## Variant id -> background PNG path. The first listed is the default.
@export var art: Dictionary = {}
## Range of the distance maps, in source pixels either side of the outline.
@export var sdf_range_px: float = 64.0
## Cover (fill the window, crop the art a little) while the window's shape is within this share
## of the art's shape; beyond it, contain (letterbox) so nothing clickable is cut off.
@export_range(0.0, 0.5) var cover_tolerance: float = 0.08
## Colour behind letterboxed art.
@export var letterbox_colour := Color("0d0a0c")
@export var hotspots: Array[InteriorHotspotDef] = []
@export var lights: Array[InteriorLightDef] = []
@export var glow: InteriorGlowConfig
## Variant id -> InteriorLayerSet: a layered interior (the room, shadows, each prop, foreground,
## light glass, bottom to top). When a variant has one, the view paints the layers instead of
## `art` (which stays the variant's empty-room background) and hides the cursor glow of an
## object behind every layer painted after it. See InteriorLayer.
@export var layer_sets: Dictionary = {}


func variants() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in art.keys():
		out.append(StringName(k))
	return out


func default_variant() -> StringName:
	var v := variants()
	return v[0] if not v.is_empty() else &"day"


## The layers of `variant`, or null for a single painted background.
func layers_for(variant: StringName) -> InteriorLayerSet:
	return layer_sets.get(variant) as InteriorLayerSet


func hotspot(hotspot_id: StringName) -> InteriorHotspotDef:
	for h in hotspots:
		if h.id == hotspot_id:
			return h
	return null


func glow_config() -> InteriorGlowConfig:
	if glow == null:
		glow = InteriorGlowConfig.new()
	return glow


## Where the art sits in a view of `view_size`: cover when the shapes are close, contain
## otherwise. The same rect places masks, distance maps and the cursor.
func art_rect(view_size: Vector2) -> Rect2:
	var src := Vector2(source_size)
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return Rect2(Vector2.ZERO, src)
	var art_aspect := src.x / src.y
	var view_aspect := view_size.x / view_size.y
	var cover := absf(view_aspect / art_aspect - 1.0) <= cover_tolerance
	var k := maxf(view_size.x / src.x, view_size.y / src.y) if cover else minf(view_size.x / src.x, view_size.y / src.y)
	var size := src * k
	return Rect2((view_size - size) * 0.5, size)
