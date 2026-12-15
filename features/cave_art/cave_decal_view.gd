class_name CaveDecalView
extends Node2D
## Flat ground dressing from the CaveDressingPlan (floor details, the alcove pool, mud, rails),
## drawn on the floor under props and actors. A decal is skipped while its cell is solid (after a
## cave-in), so rubble never shows a puddle on top.

var map: TerrainMap
var lib: CaveArtLibrary
var decals: Array[Dictionary] = []
var _queued := false


func setup(p_map: TerrainMap, plan: CaveDressingPlan, library: CaveArtLibrary) -> void:
	map = p_map
	lib = library
	decals = plan.decals
	name = "CaveDecals"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map.cell_changed.connect(func(_c: Vector2i) -> void:
		if not _queued:
			_queued = true
			(func() -> void:
				_queued = false
				queue_redraw()).call_deferred())
	queue_redraw()


func _draw() -> void:
	for d in decals:
		if map.is_solid(d.cell):
			continue
		var tex := lib.texture(d.sprite)
		var ws := lib.world_size(d.sprite)
		var piv := lib.pivot(d.sprite)
		var pos: Vector2 = d.pos
		var k: float = d.get("scale", 1.0)
		var tint := Color(1, 1, 1, d.get("alpha", 0.92))
		draw_set_transform(pos, 0.0, Vector2(-k if d.flip else k, k))
		draw_texture_rect(tex, Rect2(-ws * piv, ws), false, tint)
		draw_set_transform(Vector2.ZERO)
